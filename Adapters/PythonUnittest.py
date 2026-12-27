"""Worker: native unittest result objects, no parsing of human output."""
import json
import sys
import unittest
from pathlib import Path


class Result(unittest.TextTestResult):
    def __init__(self, *args, **kwargs):
        super().__init__(*args, **kwargs)
        self.outcomes = {}
        self.diagnostics = []
        self.diagnostic_count = 0

    def mark(self, test, outcome):
        key = getattr(test, "test_case", test).id()
        rank = {"passed": 0, "skipped": 1, "failed": 2}
        if rank[outcome] >= rank.get(self.outcomes.get(key), -1):
            self.outcomes[key] = outcome

    def diagnostic(self, test, err):
        self.diagnostic_count += 1
        if len(self.diagnostics) < 5:
            self.diagnostics.append({
                "name": test.id()[:160],
                "message": str(err[1])[:240] if err else "unexpected success",
            })

    def addSuccess(self, test):
        super().addSuccess(test)
        self.mark(test, "passed")

    def addFailure(self, test, err):
        super().addFailure(test, err)
        self.mark(test, "failed")
        self.diagnostic(test, err)

    def addError(self, test, err):
        super().addError(test, err)
        self.mark(test, "failed")
        self.diagnostic(test, err)

    def addSkip(self, test, reason):
        super().addSkip(test, reason)
        self.mark(test, "skipped")

    def addExpectedFailure(self, test, err):
        super().addExpectedFailure(test, err)
        self.mark(test, "skipped")

    def addUnexpectedSuccess(self, test):
        super().addUnexpectedSuccess(test)
        self.mark(test, "failed")
        self.diagnostic(test, None)

    def addSubTest(self, test, subtest, err):
        super().addSubTest(test, subtest, err)
        if err:
            self.mark(test, "failed")
            self.diagnostic(subtest, err)


def main():
    directory, output = sys.argv[1:]
    sys.path.insert(0, str(Path.cwd()))
    loader = unittest.TestLoader()
    tests = loader.discover(directory, pattern="test*.py")
    discovered = tests.countTestCases()
    result = unittest.TextTestRunner(verbosity=2, resultclass=Result).run(tests)
    counts = {key: list(result.outcomes.values()).count(key)
              for key in ("passed", "failed", "skipped")}
    not_run = discovered - sum(counts.values())
    invalid = bool(loader.errors) or not_run < 0 or len(result.outcomes) != result.testsRun
    payload = {
        "counts": {"discovered": discovered, **counts, "notRun": max(0, not_run)},
        "failures": result.diagnostics,
        "omittedDiagnostics": max(0, result.diagnostic_count - len(result.diagnostics)),
        "success": result.wasSuccessful(),
        "executionError": invalid,
    }
    Path(output).write_text(json.dumps(payload), encoding="utf-8")
    return 2 if invalid else 0 if result.wasSuccessful() else 1


if __name__ == "__main__":
    sys.exit(main())
