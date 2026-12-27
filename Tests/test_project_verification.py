"""Acceptance tests for wrapper exit, counts, and compact diagnostics."""
import json
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import unittest

VERIFY = Path(__file__).resolve().parents[1] / "VerifyProject.py"


class VerificationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)

    def verify(self, *args):
        p = subprocess.run([sys.executable, str(VERIFY), "--project-root", str(self.root), *args],
                           capture_output=True, text=True, timeout=30)
        value = json.loads(p.stdout)
        self.assertEqual(value["exitCode"], p.returncode)
        for check in value.get("checks", []):
            path = Path(check["logPath"])
            if path.exists():
                self.addCleanup(shutil.rmtree, path.parent, True)
                self.assertNotIn(self.root, path.parents)
        return value

    def py(self, content):
        (self.root / "test_sample.py").write_text(content, encoding="utf-8")
        return self.verify("--python-discover", ".")

    def node(self, content, *args):
        if not shutil.which("node"):
            self.skipTest("Node unavailable")
        (self.root / "sample.test.cjs").write_text(content, encoding="utf-8")
        return self.verify("--node-test", "sample.test.cjs", *args)

    def test_python_success_skip_and_log(self):
        v = self.py("import unittest\nclass T(unittest.TestCase):\n def test_ok(self): print('full log only')\n @unittest.skip('demo')\n def test_skip(self): pass\n")
        self.assertEqual(v["counts"], dict(discovered=2,passed=1,failed=0,skipped=1,notRun=0))
        self.assertNotIn("full log only", json.dumps(v))
        self.assertIn("full log only", Path(v["checks"][0]["logPath"]).read_text())
        self.assertEqual(v["outcome"], "passed")

    def test_python_failure(self):
        v = self.py("import unittest\nclass T(unittest.TestCase):\n def test_bad(self): self.fail('expected diagnostic')\n")
        self.assertEqual(v["outcome"], "failed")
        self.assertEqual(v["counts"]["failed"], 1)
        self.assertIn("expected diagnostic", json.dumps(v))

    def test_python_import_error(self):
        v = self.py("raise RuntimeError('import failed')\n")
        self.assertEqual(v["outcome"], "execution-error")
        self.assertIsNone(v["counts"])

    def test_python_no_tests(self):
        self.assertEqual(self.py("# no tests\n")["outcome"], "blocked")

    def test_node_success(self):
        v = self.node("const {test}=require('node:test');test('ok',()=>{});test.skip('skip',()=>{});")
        self.assertEqual(v["outcome"], "passed")
        self.assertEqual(v["counts"]["passed"], 1)
        self.assertEqual(v["counts"]["skipped"], 1)

    def test_node_failure(self):
        v = self.node("const {test}=require('node:test');test('bad',()=>{throw Error('expected diagnostic')});")
        self.assertEqual(v["outcome"], "failed")
        self.assertEqual(v["counts"]["failed"], 1)
        self.assertIn("expected diagnostic", json.dumps(v))

    def test_node_empty_file_is_not_pass(self):
        self.assertEqual(self.node("// empty")["outcome"], "blocked")

    def test_node_load_error(self):
        self.assertEqual(self.node("throw Error('load error')")["outcome"], "execution-error")

    def test_timeout(self):
        v = self.node("const {test}=require('node:test');test('hang',async()=>{await new Promise(r=>setTimeout(r,20000))});","--timeout-seconds","1")
        self.assertEqual(v["outcome"], "execution-error")
        self.assertEqual(v["checks"][0]["executionError"], "verification timed out")

    def test_missing_file(self):
        self.assertEqual(self.verify("--node-test","missing.js")["outcome"], "blocked")


if __name__ == "__main__":
    unittest.main()
