#!/usr/bin/env python3
"""Compact deterministic project verification. Python 3.11+, Node 24 for JS."""
import argparse
import json
import os
from pathlib import Path
import shutil
import signal
import subprocess
import sys
import tempfile
import time

ADAPTERS = Path(__file__).resolve().parent / "Adapters"
KEYS = ("discovered", "passed", "failed", "skipped", "notRun")
EXIT = {"passed": 0, "failed": 1, "execution-error": 2, "blocked": 3}


def check(root, directory, language, selection, timeout):
    started = time.monotonic()
    report = directory / (language + ".json")
    log = directory / (language + ".log")
    result = {"language": language, "outcome": "execution-error", "counts": None,
              "logPath": str(log)}
    env = os.environ.copy()
    if language == "javascript":
        node = shutil.which("node")
        if not node:
            result["executionError"] = "node unavailable"
            return finish(result, started)
        env["PROJECT_VERIFICATION_RESULT"] = str(report)
        env["PROJECT_VERIFICATION_NODE_FILES"] = json.dumps([str(p) for p in selection])
        command = [node, "--test", "--test-concurrency=1", "--test-reporter=spec",
                   "--test-reporter-destination=stdout",
                   "--test-reporter=" + str(ADAPTERS / "NodeReporter.cjs"),
                   "--test-reporter-destination=stderr", *map(str, selection)]
    else:
        command = [sys.executable, str(ADAPTERS / "PythonUnittest.py"),
                   str(selection), str(report)]
    try:
        with log.open("wb") as stream:
            process = subprocess.Popen(command, cwd=root, env=env, stdout=stream,
                                       stderr=subprocess.STDOUT, start_new_session=os.name != "nt")
            try:
                code = process.wait(timeout=timeout)
            except subprocess.TimeoutExpired:
                if os.name == "nt":
                    try:
                        subprocess.run(["taskkill", "/PID", str(process.pid), "/T", "/F"],
                                       stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                       timeout=5, check=False)
                    except (OSError, subprocess.TimeoutExpired):
                        pass
                else:
                    try:
                        os.killpg(process.pid, signal.SIGKILL)
                    except ProcessLookupError:
                        pass
                if process.poll() is None:
                    process.kill()
                process.wait()
                result["executionError"] = "verification timed out"
                return finish(result, started)
        result["nativeExitCode"] = code
        if not report.is_file() or report.stat().st_size > 65536:
            result["executionError"] = "missing or oversized structured result"
            return finish(result, started)
        raw = json.loads(report.read_text(encoding="utf-8"))
        counts = raw.get("counts")
        if (not isinstance(counts, dict) or set(counts) != set(KEYS)
                or any(type(counts[k]) is not int or counts[k] < 0 for k in KEYS)
                or counts["discovered"] != sum(counts[k] for k in KEYS[1:])):
            result["executionError"] = "inconsistent structured counts"
            return finish(result, started)
        result["counts"] = counts
        if raw.get("executionError") or code not in (0, 1):
            result["counts"] = None
            result["executionError"] = "runner execution or discovery error"
        elif raw.get("missingFiles"):
            result["counts"] = None
            result["outcome"] = "blocked" if code == 0 else "execution-error"
            result["executionError"] = "selected Node file missing native test summary"
        elif counts["notRun"]:
            result["executionError"] = "tests did not complete"
        elif counts["failed"] and code == 1 and raw.get("success") is False:
            result["outcome"] = "failed"
        elif counts["failed"] or code != 0 or raw.get("success") is not True:
            result["executionError"] = "runner status does not reconcile"
        elif not counts["passed"]:
            result["outcome"] = "blocked"
            result["executionError"] = "no passing tests executed"
        else:
            result["outcome"] = "passed"
        if result["outcome"] != "passed":
            result["failures"] = raw.get("failures", [])[:5]
            result["omittedDiagnostics"] = raw.get("omittedDiagnostics", 0)
    except (OSError, ValueError, TypeError, AttributeError) as exc:
        result["executionError"] = type(exc).__name__
    return finish(result, started)


def finish(result, started):
    result["durationSeconds"] = round(time.monotonic() - started, 3)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--project-root", required=True, type=Path)
    parser.add_argument("--node-test", action="append", default=[], type=Path)
    parser.add_argument("--python-discover", type=Path)
    parser.add_argument("--timeout-seconds", type=int, default=120)
    args = parser.parse_args()
    root = args.project_root.resolve()
    try:
        if not root.is_dir() or not (args.node_test or args.python_discover):
            raise ValueError("existing project root and explicit test selection required")
        if not 1 <= args.timeout_seconds <= 3600:
            raise ValueError("timeout must be 1–3600 seconds")
        selected = [(root / f).resolve() for f in args.node_test]
        if len(set(selected)) != len(selected) or any(not f.is_file() for f in selected):
            raise ValueError("Node paths must be unique existing test files")
        python_dir = (root / args.python_discover).resolve() if args.python_discover else None
        if python_dir and not python_dir.is_dir():
            raise ValueError("Python discovery directory must exist")
        temp_root = Path(tempfile.gettempdir()).resolve()
        if temp_root == root or root in temp_root.parents:
            raise ValueError("temporary log directory must be outside project root")
        directory = Path(tempfile.mkdtemp(prefix="project-verification-", dir=temp_root))
    except (OSError, ValueError) as exc:
        print(json.dumps({"schemaVersion": 1, "outcome": "blocked", "exitCode": 3,
                          "executionError": str(exc)[:240]}, separators=(",", ":")))
        return 3
    checks = []
    if selected:
        checks.append(check(root, directory, "javascript", selected, args.timeout_seconds))
    if python_dir:
        checks.append(check(root, directory, "python", python_dir, args.timeout_seconds))
    statuses = {c["outcome"] for c in checks}
    outcome = next(s for s in ("execution-error", "failed", "blocked", "passed") if s in statuses)
    counts = {k: sum(c["counts"][k] for c in checks) for k in KEYS} if all(c["counts"] is not None for c in checks) else None
    result = {"schemaVersion": 1, "outcome": outcome, "exitCode": EXIT[outcome],
              "counts": counts, "checks": checks}
    print(json.dumps(result, separators=(",", ":")))
    return EXIT[outcome]


if __name__ == "__main__":
    sys.exit(main())
