BeforeAll {
    $builder = Join-Path $PSScriptRoot '../../Build/New-ProjectVerificationPackage.ps1'
    $first = Join-Path $TestDrive 'package-one'
    $second = Join-Path $TestDrive 'package-two'
    $modules = Join-Path $TestDrive 'modules'
    $consumer = Join-Path $TestDrive 'consumer project'
    $null = New-Item -ItemType Directory -Path $first, $second, $modules, $consumer
    $package = & $builder -OutputDirectory $first
    Expand-Archive -LiteralPath $package.Path -DestinationPath $modules
    $installed = Join-Path $modules "ProjectVerification/$($package.Version)"
    Set-Content -LiteralPath (Join-Path $consumer 'pass.Tests.ps1') -Value "Describe 'fixture' { It 'passes' { 1 | Should -Be 1 } }"
    Set-Content -LiteralPath (Join-Path $consumer 'pass.test.cjs') -Value "require('node:test')('pass',()=>{});"
    Set-Content -LiteralPath (Join-Path $consumer 'fail.test.cjs') -Value "require('node:test')('fail',()=>{throw Error('fixture')});"
    Set-Content -LiteralPath (Join-Path $consumer 'test_sample.py') -Value @'
import unittest
class Fixture(unittest.TestCase):
    def test_pass(self):
        self.assertTrue(True)
'@

    function Invoke-PackagedVerification($Framework, $Selection) {
        $binary = if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' }
        $prior = $env:PSModulePath
        $PSNativeCommandUseErrorActionPreference = $false
        try {
            $env:PSModulePath = $modules + [IO.Path]::PathSeparator + $prior
            $raw = & (Join-Path $PSHOME $binary) -NoLogo -NoProfile -NonInteractive -CommandWithArgs '
                $ErrorActionPreference = "Stop"
                Set-Location -LiteralPath $args[0]
                Import-Module ProjectVerification -RequiredVersion $args[1]
                if ((Get-Module ProjectVerification).ModuleBase -ne $args[2]) { exit 19 }
                $parameters = @{ ProjectRoot = $PWD.Path; Framework = $args[3] }
                if ($args[3] -eq "PythonUnittest") { $parameters.DiscoverPath = $args[4] }
                else { $parameters.TestPath = @($args[4]) }
                Invoke-ProjectVerification @parameters
                exit $LASTEXITCODE
            ' $consumer $package.Version $installed $Framework $Selection
            $code = $LASTEXITCODE
        }
        finally { $env:PSModulePath = $prior }
        @{ code = $code; value = $raw | ConvertFrom-Json }
    }
}

Describe 'Versioned ZIP package' {
    It 'produces stable bytes and includes only the declared runtime files and license' {
        $again = & $builder -OutputDirectory $second
        $again.Sha256 | Should -Be $package.Sha256
        (Get-FileHash -LiteralPath $package.Path -Algorithm SHA256).Hash | Should -Be $package.Sha256
        $manifest = Import-PowerShellDataFile -LiteralPath (Join-Path $installed 'ProjectVerification.psd1')
        $expected = @($manifest.FileList) + 'LICENSE' | Sort-Object
        $actual = Get-ChildItem -LiteralPath $installed -File -Recurse | ForEach-Object {
            [IO.Path]::GetRelativePath($installed, $_.FullName).Replace('\', '/')
        } | Sort-Object
        ($actual -join '|') | Should -BeExactly ($expected -join '|')
        { & $builder -OutputDirectory $first } | Should -Throw '*already exists*'
    }

    It 'rejects a redirected runtime directory before publishing a ZIP' {
        $fixture = Join-Path $TestDrive 'redirected checkout'
        $build = Join-Path $fixture 'Build'
        $source = Join-Path $fixture 'Source/ProjectVerification'
        $outside = Join-Path $TestDrive 'outside the checkout'
        $output = Join-Path $TestDrive 'redirected package'
        $null = New-Item -ItemType Directory -Path $build, $source, $outside, $output
        $fakeBuilder = Join-Path $build 'New-ProjectVerificationPackage.ps1'
        Copy-Item -LiteralPath $builder -Destination $fakeBuilder
        Set-Content -LiteralPath (Join-Path $source 'ProjectVerification.psd1') -Value "@{ ModuleVersion = '0.1.0'; FileList = @('Linked/fixture.txt') }"
        Set-Content -LiteralPath (Join-Path $fixture 'LICENSE') -Value 'fixture license'
        Set-Content -LiteralPath (Join-Path $outside 'fixture.txt') -Value 'not in the checkout'
        $type = if ($IsWindows) { 'Junction' } else { 'SymbolicLink' }
        $link = Join-Path $source 'Linked'
        $null = New-Item -ItemType $type -Path $link -Target $outside
        try {
            { & $fakeBuilder -OutputDirectory $output } | Should -Throw '*link or reparse point*'
            @(Get-ChildItem -LiteralPath $output -Force).Count | Should -Be 0
        }
        finally { [IO.Directory]::Delete($link) }
    }

    It 'runs a literal Pester selection using only the installed package' {
        $result = Invoke-PackagedVerification Pester 'pass.Tests.ps1'
        $result.code | Should -Be 0
        $result.value.exitCode | Should -Be $result.code
        $result.value.counts.passed | Should -Be 1
        $result.value.nativeExitCode | Should -Be 0
    }

    It 'allows a cross-language caller to verify each native result and reconcile totals' {
        $node = Invoke-PackagedVerification NodeTest 'pass.test.cjs'
        $python = Invoke-PackagedVerification PythonUnittest '.'
        foreach ($check in $node, $python) {
            $check.code | Should -Be 0
            $check.value.schemaVersion | Should -Be 1
            $check.value.outcome | Should -Be 'passed'
            $check.value.exitCode | Should -Be $check.code
            $check.value.nativeExitCode | Should -Be 0
            $check.value.counts.passed | Should -Be 1
            $check.value.counts.discovered | Should -Be 1
            $check.value.counts.skipped | Should -Be 0
            $check.value.counts.notRun | Should -Be 0
            $check.value.counts.failed | Should -Be 0
        }
        ($node.value.counts.passed + $python.value.counts.passed) | Should -Be 2
    }

    It 'preserves a native assertion failure instead of treating JSON as success' {
        $result = Invoke-PackagedVerification NodeTest 'fail.test.cjs'
        $result.code | Should -Be 1
        $result.value.outcome | Should -Be 'failed'
        $result.value.exitCode | Should -Be $result.code
        $result.value.nativeExitCode | Should -Be 1
        $result.value.counts.failed | Should -Be 1
    }
}
