BeforeAll {
    $mocha = $env:PROJECT_VERIFICATION_TEST_MOCHA
    if (!$mocha -or !(Test-Path -LiteralPath (Join-Path $mocha 'package.json') -PathType Leaf)) {
        throw 'Set PROJECT_VERIFICATION_TEST_MOCHA to an existing Mocha 11 package directory.'
    }

    $builder = Join-Path $PSScriptRoot '../../../Build/New-ProjectVerificationPackage.ps1'
    $output = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'archive')).FullName
    $package = & $builder -OutputDirectory $output
    $modules = Join-Path $TestDrive 'modules'
    Expand-Archive -LiteralPath $package.Path -DestinationPath $modules
    $manifest = Join-Path $modules "ProjectVerification/$($package.Version)/ProjectVerification.psd1"
    $module = Import-Module $manifest -PassThru -Force
    $invoke = $module.ExportedCommands['Invoke-ProjectVerification']

    $project = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'host project')).FullName
    @'
const { spawnSync } = require('node:child_process');
const path = require('node:path');
const result = spawnSync(process.execPath, [path.join(__dirname, 'hosted.cjs')], {stdio: 'inherit'});
if (result.error) throw result.error;
process.exitCode = result.status ?? 2;
'@ | Set-Content -LiteralPath (Join-Path $project 'host launcher.cjs')
    @'
const Mocha = require(process.env.PROJECT_VERIFICATION_TEST_MOCHA);
const mocha = new Mocha({ reporter: process.env.PROJECT_VERIFICATION_MOCHA_REPORTER });
const files = JSON.parse(process.env.PROJECT_VERIFICATION_MOCHA_FILES);
for (const file of files) mocha.addFile(file);
mocha.run(failures => { process.exitCode = failures ? 1 : 0; });
'@ | Set-Content -LiteralPath (Join-Path $project 'hosted.cjs')

    function New-MochaFixture($Name, $Source) {
        $Source | Set-Content -LiteralPath (Join-Path $project $Name)
    }

    function Invoke-MochaFixture($Files, $Seconds = 15, $Entry = 'host launcher.cjs') {
        $raw = & $invoke -ProjectRoot $project -Framework Mocha -TestPath $Files -MochaLauncher $Entry -TimeoutSeconds $Seconds
        $code = $LASTEXITCODE
        $result = $raw | ConvertFrom-Json
        $result.schemaVersion | Should -Be 1
        $result.framework | Should -BeExactly 'Mocha'
        $result.exitCode | Should -Be $code
        $result
    }
}

Describe 'Hosted Mocha packaged adapter' {
    It 'runs only literal selected files in the hosted process and retains native skip counts' {
        New-MochaFixture 'selected [fixture].cjs' "describe('suite', () => { it('pass', () => {}); it.skip('skip'); });"
        New-MochaFixture 'unselected.cjs' "throw new Error('an unselected file was loaded');"
        $result = Invoke-MochaFixture 'selected [fixture].cjs'
        $result.outcome | Should -BeExactly 'passed'
        $result.nativeExitCode | Should -Be 0
        $result.counts.discovered | Should -Be 2
        $result.counts.passed | Should -Be 1
        $result.counts.skipped | Should -Be 1
        $result.counts.notRun | Should -Be 0
    }

    It 'preserves native failures and bounds diagnostics' {
        New-MochaFixture 'fail.cjs' "for (let i = 0; i < 7; i++) it('failure ' + i, () => { throw Error('x'.repeat(500)); });"
        $result = Invoke-MochaFixture 'fail.cjs'
        $result.outcome | Should -BeExactly 'failed'
        $result.nativeExitCode | Should -Be 1
        $result.counts.failed | Should -Be 7
        $result.diagnostics.Count | Should -Be 5
        $result.diagnostics[0].message.Length | Should -Be 240
        $result.omittedDiagnostics | Should -Be 2
    }

    It 'blocks <name> without passing evidence' -TestCases @(
        @{ name = 'empty evidence'; source = '// no tests'; discovered = 0 }
        @{ name = 'all skipped tests'; source = "it.skip('skip');"; discovered = 1 }
    ) {
        New-MochaFixture 'blocked.cjs' $source
        $result = Invoke-MochaFixture 'blocked.cjs'
        $result.outcome | Should -BeExactly 'blocked'
        $result.counts.discovered | Should -Be $discovered
        $result.nativeExitCode | Should -Be 0
    }

    It 'rejects <name> as an execution error' -TestCases @(
        @{ name = 'a hook failure'; source = "before(() => { throw Error('hook'); }); it('never runs', () => {});" }
        @{ name = 'only filtering'; source = "it.only('filtered', () => {}); it('other', () => {});" }
        @{ name = 'a runner load failure'; source = "throw Error('load');" }
    ) {
        New-MochaFixture 'error.cjs' $source
        $result = Invoke-MochaFixture 'error.cjs'
        $result.outcome | Should -BeExactly 'execution-error'
        $result.nativeExitCode | Should -Be 1
        $result.counts | Should -BeNullOrEmpty
    }

    It 'rejects an incomplete file selection even if one selected file has a passing test' {
        New-MochaFixture 'complete.cjs' "it('pass', () => {});"
        New-MochaFixture 'empty.cjs' '// no tests'
        $result = Invoke-MochaFixture @('complete.cjs', 'empty.cjs')
        $result.outcome | Should -BeExactly 'execution-error'
        $result.counts | Should -BeNullOrEmpty
    }

    It 'rejects <name> terminal evidence' -TestCases @(
        @{ name = 'missing'; source = '// bypasses Mocha' }
        @{ name = 'malformed'; source = "require('node:fs').writeFileSync(process.env.PROJECT_VERIFICATION_RESULT, '{}');" }
    ) {
        New-MochaFixture 'bad-report.cjs' $source
        $result = Invoke-MochaFixture 'bad-report.cjs' 15 'bad-report.cjs'
        $result.outcome | Should -BeExactly 'execution-error'
        $result.nativeExitCode | Should -Be 0
        $result.counts | Should -BeNullOrEmpty
    }

    It 'rejects an extra hook-only file before the hook runs' {
        New-MochaFixture 'selected.cjs' "it('selected', () => {});"
        New-MochaFixture 'extra.cjs' "before(() => require('node:fs').writeFileSync('executed-extra', 'yes'));"
        New-MochaFixture 'widen.cjs' @'
const Mocha = require(process.env.PROJECT_VERIFICATION_TEST_MOCHA);
const mocha = new Mocha({ reporter: process.env.PROJECT_VERIFICATION_MOCHA_REPORTER });
mocha.addFile('selected.cjs').addFile('extra.cjs').run();
'@
        $result = Invoke-MochaFixture 'selected.cjs' 15 'widen.cjs'
        $result.outcome | Should -BeExactly 'execution-error'
        Test-Path -LiteralPath (Join-Path $project 'executed-extra') | Should -BeFalse
    }

    It 'rejects dry-run successes without executed test bodies' {
        New-MochaFixture 'dry.cjs' "it('would fail', () => { throw Error('not executed'); });"
        $source = (Get-Content -LiteralPath (Join-Path $project 'hosted.cjs') -Raw).Replace('mocha.run(', 'mocha.dryRun().run(')
        New-MochaFixture 'dry-host.cjs' $source
        $result = Invoke-MochaFixture 'dry.cjs' 15 'dry-host.cjs'
        $result.outcome | Should -BeExactly 'execution-error'
        $result.counts | Should -BeNullOrEmpty
    }

    It 'counts a successful retry as one native test' {
        New-MochaFixture 'retry.cjs' @'
it('retry', function () {
    this.retries(1);
    if (!this.test.currentRetry()) throw Error('retry once');
});
'@
        $result = Invoke-MochaFixture 'retry.cjs'
        $result.outcome | Should -BeExactly 'passed'
        $result.counts.discovered | Should -Be 1
        $result.counts.passed | Should -Be 1
    }

    It 'rejects duplicate native terminal outcomes as an execution error' {
        New-MochaFixture 'duplicate.cjs' "it('duplicate', done => { done(); done(); }); it('never runs', () => {});"
        $source = (Get-Content -LiteralPath (Join-Path $project 'hosted.cjs') -Raw).Replace('mocha.run(', 'mocha.bail().run(')
        New-MochaFixture 'bail-host.cjs' $source
        $result = Invoke-MochaFixture 'duplicate.cjs' 15 'bail-host.cjs'
        $result.outcome | Should -BeExactly 'execution-error'
        $result.nativeExitCode | Should -Be 1
        $result.counts | Should -BeNullOrEmpty
    }

    It 'rejects a host exit inconsistent with a completed native pass' {
        New-MochaFixture 'passing.cjs' "it('pass', () => {});"
        $source = (Get-Content -LiteralPath (Join-Path $project 'hosted.cjs') -Raw).Replace('failures ? 1 : 0', '1')
        New-MochaFixture 'wrong-exit.cjs' $source
        $result = Invoke-MochaFixture 'passing.cjs' 15 'wrong-exit.cjs'
        $result.outcome | Should -BeExactly 'execution-error'
        $result.nativeExitCode | Should -Be 1
        $result.counts | Should -BeNullOrEmpty
        Test-Path -LiteralPath $result.resultPath | Should -BeTrue
    }

    It 'times out an unfinished host and permits a fresh run of the same selection' {
        New-MochaFixture 'deadline.cjs' "it('hang', () => { setInterval(() => {}, 1000); return new Promise(() => {}); }).timeout(0);"
        $result = Invoke-MochaFixture 'deadline.cjs' 3
        $result.outcome | Should -BeExactly 'execution-error'
        $result.timedOut | Should -BeTrue
        $result.counts | Should -BeNullOrEmpty

        New-MochaFixture 'deadline.cjs' "it('pass', () => {});"
        $retry = Invoke-MochaFixture 'deadline.cjs'
        $retry.outcome | Should -BeExactly 'passed'
        $retry.resultPath | Should -Not -Be $result.resultPath
    }
}
