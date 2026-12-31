BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../../Source/ProjectVerification/ProjectVerification.psd1') -Force
}

Describe 'Unified native Node verification' {
    BeforeEach {
        $root = Join-Path $TestDrive "Node fixture $([guid]::NewGuid().ToString('N'))"
        $null = New-Item -ItemType Directory -Path $root
        $file = Join-Path $root 'sample.test.cjs'
    }

    It 'infers Node from exact metadata and does not widen selection' {
        Set-Content -LiteralPath (Join-Path $root 'package.json') -Value '{"scripts":{"test":"node --test"}}'
        Set-Content -LiteralPath (Join-Path $root 'other.test.cjs') -Value "throw Error('not selected')"
        Set-Content -LiteralPath $file -Value @'
const test = require('node:test');
const assert = require('node:assert/strict');
test('pass', () => assert.equal(process.cwd(), __dirname));
test.skip('skip', () => {});
'@
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath sample.test.cjs | ConvertFrom-Json
        $result.framework | Should -Be 'NodeTest'
        $result.resolution | Should -Be 'inferred'
        $result.outcome | Should -Be 'passed'
        $result.counts.passed | Should -Be 1
        $result.counts.skipped | Should -Be 1
    }

    It 'does not pass on failed, empty, or unloaded tests' -ForEach @(
        @{ content = "require('node:test')('fail',()=>{throw Error('marker')});"; outcome = 'failed'; code = 1 }
        @{ content = '// empty'; outcome = 'blocked'; code = 3 }
        @{ content = "throw Error('load error')"; outcome = 'execution-error'; code = 2 }
    ) {
        Set-Content -LiteralPath $file -Value $content
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework NodeTest -TestPath sample.test.cjs |
            ConvertFrom-Json
        $result.outcome | Should -Be $outcome
        $result.exitCode | Should -Be $code
        if ($outcome -eq 'failed') {
            $result.nativeExitCode | Should -Be 1
            $result.counts.failed | Should -Be 1
            ($result.diagnostics.message -join ' ') | Should -Match 'marker'
        }
    }

    It 'blocks a missing literal file before starting Node' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework NodeTest -TestPath missing.test.cjs |
            ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.exitCode | Should -Be 3
        $result.nativeExitCode | Should -BeNullOrEmpty
        $result.diagnostics.message | Should -Match 'missing\.test\.cjs'
    }

    It 'terminates a still-running descendant on timeout' {
        Set-Content -LiteralPath $file -Value @'
const { spawn } = require('node:child_process');
const fs = require('node:fs');
const test = require('node:test');
test('wait', async () => {
    const child = spawn(process.execPath, ['-e', 'setInterval(() => {}, 1000)'], {stdio:'ignore'});
    fs.writeFileSync('descendant.pid', String(child.pid));
    await new Promise(resolve => setTimeout(resolve, 30000));
});
'@
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework NodeTest -TestPath sample.test.cjs -TimeoutSeconds 3 |
            ConvertFrom-Json
        $result.outcome | Should -Be 'execution-error'
        $result.timedOut | Should -BeTrue
        $result.counts | Should -BeNullOrEmpty
        $pidFile = Join-Path $root 'descendant.pid'
        Test-Path -LiteralPath $pidFile | Should -BeTrue
        $childId = [int](Get-Content -LiteralPath $pidFile)
        $child = Get-Process -Id $childId -ErrorAction SilentlyContinue
        if ($child) {
            # Reap only the fixture process if the assertion fails.
            try { $child.WaitForExit(2000) | Should -BeTrue -Because ($result.diagnostics.message -join '; ') }
            finally { if (!$child.HasExited) { $child.Kill() }; $child.Dispose() }
        }
    }
}
