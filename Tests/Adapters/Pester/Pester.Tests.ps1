BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../../Source/ProjectVerification/ProjectVerification.psd1') -Force
}

Describe 'Unified Pester verification' {
    BeforeEach {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $root
        $fixtures = @{
            'Pass [literal].Tests.ps1' = "Describe 'success' { It 'passes' { 1 | Should -Be 1 }; It 'skips' -Skip {} }"
            'Fail.Tests.ps1' = "Describe 'assertion' { It 'fails' { 1 | Should -Be 2 } }"
            'Discovery.Tests.ps1' = "BeforeDiscovery { throw 'fixture discovery error' }"
            'NoTests.Tests.ps1' = '# intentionally empty'
            'AllSkipped.Tests.ps1' = "Describe 'skip only' { It 'skips' -Skip {} }"
            'Setup.Tests.ps1' = "Describe 'setup' { BeforeAll { throw 'fixture setup error' }; It 'does not run' {} }"
            'NoResult.Tests.ps1' = 'BeforeDiscovery { [Environment]::Exit(0) }'
            'Malformed.Tests.ps1' = 'BeforeDiscovery { Set-Content -LiteralPath result.json -Value ''{''; [Environment]::Exit(0) }'
            'Terminate.Tests.ps1' = 'BeforeDiscovery { [Environment]::Exit(17) }'
            'Forged.Tests.ps1' = @'
BeforeDiscovery {
    $run = (Get-Location).Path
    $selected = $PSCommandPath
    @{
        outcome = 'passed'; exitCode = 0; logPath = Join-Path $run 'stdout.log'
        counts = @{discovered=2; passed=2; failed=0; skipped=0; notRun=0}
        versions = @{powerShell = '7.7.1'}
        files = @(@{path=$selected;discovered=1})
        failures = @(); executionErrors = @()
    } | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath result.json
    [Environment]::Exit(0)
}
'@
        }
        foreach ($fixture in $fixtures.GetEnumerator()) {
            Set-Content -LiteralPath (Join-Path $root $fixture.Key) -Value $fixture.Value
        }
    }

    It 'runs only the selected literal file and reconciles skips and counts' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath 'Pass [literal].Tests.ps1' | ConvertFrom-Json
        $result.outcome | Should -Be 'passed'
        $result.framework | Should -Be 'Pester'
        $result.counts.discovered | Should -Be 2
        $result.counts.passed | Should -Be 1
        $result.counts.skipped | Should -Be 1
        $result.details.files.Count | Should -Be 1
        $result.details.files[0].path | Should -Be (Join-Path $root 'Pass [literal].Tests.ps1')
        $result.details.files[0].discovered | Should -Be 2
        [IO.Path]::GetDirectoryName($result.logPath) | Should -Not -Be $root
    }

    It 'retains a detailed stack only in local diagnostics' {
        $raw = Invoke-ProjectVerification -ProjectRoot $root -TestPath Fail.Tests.ps1
        $result = $raw | ConvertFrom-Json
        $result.outcome | Should -Be 'failed'
        $LASTEXITCODE | Should -Be 1
        $result.nativeExitCode | Should -Be 1
        $result.counts.failed | Should -Be 1
        $result.diagnostics[0].message | Should -Match 'Expected 2'
        $raw | Should -Not -Match 'Diagnostic stack|stackTrace'
        Get-Content -LiteralPath $result.logPath -Raw | Should -Match '(?s)Diagnostic stack for assertion.fails:.+Fail\.Tests\.ps1'
    }

    It 'does not mask an empty selected file with a passing file' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath 'Pass [literal].Tests.ps1',NoTests.Tests.ps1 |
            ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.details.files[1].discovered | Should -Be 0
    }

    It 'blocks a suite with only skipped tests' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath AllSkipped.Tests.ps1 | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.exitCode | Should -Be 3
        $result.counts.passed | Should -Be 0
        $result.counts.skipped | Should -Be 1
    }

    It 'preserves setup errors instead of counting the suite as passing' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath Setup.Tests.ps1 | ConvertFrom-Json
        $result.outcome | Should -Be 'execution-error'
        $result.exitCode | Should -Be 2
        ($result.diagnostics.message -join ' ') | Should -Match 'fixture setup error'
    }

    It 'keeps native failure counts even when an assertion message is very long' {
        Set-Content -LiteralPath (Join-Path $root 'Long.Tests.ps1') -Value @'
Describe 'long diagnostic' {
    It 'fails' { throw ('long failure marker ' + ('x' * 100000)) }
}
'@
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath Long.Tests.ps1 | ConvertFrom-Json
        $result.outcome | Should -Be 'failed'
        $result.counts.failed | Should -Be 1
        $result.diagnostics[0].message | Should -Match 'long failure marker'
        $native = Get-Content -LiteralPath $result.resultPath -Raw | ConvertFrom-Json
        $native.failures[0].message.Length | Should -BeLessOrEqual 240
        Get-Content -LiteralPath $result.logPath -Raw | Should -Match 'long failure marker'
    }

    It 'distinguishes discovery errors and unstructured worker exits' -ForEach @(
        @{ file = 'Discovery.Tests.ps1'; native = 2 }
        @{ file = 'Terminate.Tests.ps1'; native = 17 }
        @{ file = 'NoResult.Tests.ps1'; native = 0 }
        @{ file = 'Malformed.Tests.ps1'; native = 0 }
        @{ file = 'Forged.Tests.ps1'; native = 0 }
    ) {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath $file | ConvertFrom-Json
        $result.outcome | Should -Be 'execution-error'
        $result.nativeExitCode | Should -Be $native
        $result.exitCode | Should -Be 2
    }
}
