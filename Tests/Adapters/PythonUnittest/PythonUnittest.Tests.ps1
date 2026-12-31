BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../../Source/ProjectVerification/ProjectVerification.psd1') -Force

    function Assert-VerificationDescendantExited($Root, $Result) {
        $pidFile = Join-Path $Root 'descendant.pid'
        Test-Path -LiteralPath $pidFile | Should -BeTrue
        $childId = [int](Get-Content -LiteralPath $pidFile)
        $child = Get-Process -Id $childId -ErrorAction SilentlyContinue
        if ($child) {
            try { $child.WaitForExit(2000) | Should -BeTrue -Because ($Result.diagnostics.message -join '; ') }
            finally { if (!$child.HasExited) { $child.Kill() }; $child.Dispose() }
        }
    }
}

Describe 'Unified unittest verification' {
    BeforeEach {
        $root = Join-Path $TestDrive "Python fixture $([guid]::NewGuid().ToString('N'))"
        $null = New-Item -ItemType Directory -Path $root
        $file = Join-Path $root 'test_sample.py'
    }

    It 'reports native counts while retaining output privately' {
        Set-Content -LiteralPath $file -Value @'
from pathlib import Path
import unittest

class Fixture(unittest.TestCase):
    def test_pass(self):
        self.assertEqual(Path.cwd(), Path(__file__).parent)
        print("private fixture log marker")

    @unittest.skip("fixture reason")
    def test_skip(self):
        pass
'@
        $raw = Invoke-ProjectVerification -ProjectRoot $root -DiscoverPath .
        $result = $raw | ConvertFrom-Json
        $result.framework | Should -Be 'PythonUnittest'
        $result.resolution | Should -Be 'inferred'
        $result.outcome | Should -Be 'passed'
        $result.counts.discovered | Should -Be 2
        $result.counts.skipped | Should -Be 1
        $raw | Should -Not -Match 'private fixture log marker'
        Get-Content -LiteralPath $result.logPath -Raw | Should -Match 'private fixture log marker'
    }

    It 'distinguishes a failing test, discovery error and empty suite' -ForEach @(
        @{ content = "import unittest`nclass T(unittest.TestCase):`n def test_fail(self): self.fail('marker')"; outcome = 'failed'; code = 1 }
        @{ content = "raise RuntimeError('discovery error')"; outcome = 'execution-error'; code = 2 }
        @{ content = '# empty'; outcome = 'blocked'; code = 3 }
    ) {
        Set-Content -LiteralPath $file -Value $content
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework PythonUnittest -DiscoverPath . | ConvertFrom-Json
        $result.outcome | Should -Be $outcome
        $result.exitCode | Should -Be $code
        if ($outcome -eq 'failed') {
            $result.nativeExitCode | Should -Be 1
            $result.counts.failed | Should -Be 1
            ($result.diagnostics.message -join ' ') | Should -Match 'marker'
        }
    }

    It 'terminates a still-running Python descendant on timeout' {
        Set-Content -LiteralPath $file -Value @'
from pathlib import Path
import subprocess
import sys
import time
import unittest

class Fixture(unittest.TestCase):
    def test_wait(self):
        child = subprocess.Popen([sys.executable, "-c", "import time; time.sleep(30)"])
        Path("descendant.pid").write_text(str(child.pid))
        time.sleep(30)
'@
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework PythonUnittest -DiscoverPath . -TimeoutSeconds 3 |
            ConvertFrom-Json
        $result.outcome | Should -Be 'execution-error'
        $result.timedOut | Should -BeTrue
        $result.counts | Should -BeNullOrEmpty
        Assert-VerificationDescendantExited $root $result
    }

    It 'cleans up an inherited pipe after the native worker has exited' {
        Set-Content -LiteralPath $file -Value @'
from pathlib import Path
import subprocess
import sys
import unittest

class Fixture(unittest.TestCase):
    def test_return(self):
        child = subprocess.Popen(
            [sys.executable, "-c", "import time; time.sleep(30)"],
            stdout=sys.stdout,
            stderr=sys.stderr,
        )
        Path("descendant.pid").write_text(str(child.pid))
'@
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework PythonUnittest -DiscoverPath . -TimeoutSeconds 3 |
            ConvertFrom-Json
        $result.outcome | Should -Be 'execution-error'
        $result.timedOut | Should -BeTrue
        $result.nativeExitCode | Should -Be 0
        $result.counts | Should -BeNullOrEmpty
        Assert-VerificationDescendantExited $root $result
    }
}
