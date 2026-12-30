BeforeAll {
    $module = Join-Path $PSScriptRoot '../../Source/ProjectVerification/ProjectVerification.psd1'
    Import-Module $module -Force
}

Describe 'Unified framework selection' {
    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $root
        foreach ($name in 'a.Tests.ps1', 'a.test.cjs', 'a.js', 'test_a.py') {
            Set-Content -LiteralPath (Join-Path $root $name) -Value '# selection fixture'
        }
    }

    It 'honors an explicit framework over even malformed configuration' {
        Set-Content -LiteralPath (Join-Path $root '.project-verification.json') -Value '{'
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework PythonUnittest -TestPath a.test.cjs |
            ConvertFrom-Json
        $result.framework | Should -Be 'PythonUnittest'
        $result.resolution | Should -Be 'explicit'
        $result.outcome | Should -Be 'blocked'
        $LASTEXITCODE | Should -Be 3
    }

    It 'uses project configuration without overriding the supplied selection' {
        Set-Content -LiteralPath (Join-Path $root '.project-verification.json') -Value '{"framework":"Pester"}'
        $result = Invoke-ProjectVerification -ProjectRoot $root -DiscoverPath . | ConvertFrom-Json
        $result.framework | Should -Be 'Pester'
        $result.resolution | Should -Be 'configuration'
        $result.outcome | Should -Be 'blocked'
    }

    It 'blocks malformed configuration instead of falling back' {
        Set-Content -LiteralPath (Join-Path $root '.project-verification.json') -Value '{"framework":"NodeTest","tests":[]}'
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath a.Tests.ps1 | ConvertFrom-Json
        $result.framework | Should -BeNullOrEmpty
        $result.diagnostics[0].message | Should -Match 'Invalid .*project-verification'
    }

    It 'blocks a mixed conventional and unclassified selection' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath a.Tests.ps1,a.js | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.diagnostics[0].message | Should -Match 'Ambiguous'
    }

    It 'reports conflicting Pester and Node evidence' {
        Set-Content -LiteralPath (Join-Path $root 'package.json') -Value '{"scripts":{"test":"node --test"}}'
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath a.Tests.ps1,a.test.cjs | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.diagnostics[0].message | Should -Match 'Conflicting'
    }

    It 'does not treat a Node script as evidence for unrelated test files' {
        Set-Content -LiteralPath (Join-Path $root 'package.json') -Value '{"scripts":{"test":"node --test"}}'
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath test_a.py | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.diagnostics[0].message | Should -Match 'No unambiguous framework evidence'
    }

    It 'does not accept an array containing the native Node command as metadata' {
        Set-Content -LiteralPath (Join-Path $root 'package.json') -Value '{"scripts":{"test":["node --test"]}}'
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath a.test.cjs | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.framework | Should -BeNullOrEmpty
        $result.nativeExitCode | Should -BeNullOrEmpty
    }

    It 'does not infer Node from a generic extension or from a filename alone' -ForEach @(
        @{ name = 'a.js' }
        @{ name = 'a.test.cjs' }
    ) {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath $name | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.framework | Should -BeNullOrEmpty
    }

    It 'rejects duplicate literal selections' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath a.Tests.ps1,./a.Tests.ps1 | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.diagnostics[0].message | Should -Match 'unique'
    }

    It 'rejects Node glob syntax without starting a runner' {
        Set-Content -LiteralPath (Join-Path $root '[literal].test.cjs') -Value 'throw Error("must not execute")'
        $result = Invoke-ProjectVerification -ProjectRoot $root -Framework NodeTest -TestPath '[literal].test.cjs' |
            ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.nativeExitCode | Should -BeNullOrEmpty
        $result.diagnostics[0].message | Should -Match 'glob'
    }
}
