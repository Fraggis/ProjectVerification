BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../../Source/ProjectVerification/ProjectVerification.psd1') -Force
    $root = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'project')).FullName
    $history = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'history')).FullName
    Set-Content -LiteralPath (Join-Path $root 'Selection.Tests.ps1') -Value @'
Describe 'group [literal]' {
    It 'passes' -Tag 'pv-id:example.pass' { 1 | Should -Be 1 }
    It 'skips' -Tag 'pv-id:example.skip' -Skip { throw 'must stay skipped' }
    It 'fails' -Tag 'pv-id:example.fail' { 1 | Should -Be 2 }
}
'@
}

Describe 'Pester execution history' {
    It 'retains native cases, excludes skips from execution counts and preserves failed attempts' {
        $paths = @(foreach ($attempt in 1, 2) {
            $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath Selection.Tests.ps1 `
                -Serial -HistoryDirectory $history | ConvertFrom-Json
            $result.outcome | Should -Be 'failed'
            $result.nativeExitCode | Should -Be 1
            $result.details.workerCount | Should -Be 1
            $saved = Get-Content -LiteralPath $result.details.historyPath -Raw | ConvertFrom-Json
            $saved.verification.outcome | Should -Be 'failed'
            $saved.telemetry.executionMode | Should -Be 'serial'
            $saved.telemetry.discovered | Should -Be 3
            $saved.telemetry.selected | Should -Be 3
            $saved.telemetry.executed | Should -Be 2
            $skipped = $saved.telemetry.cases | Where-Object outcome -eq Skipped
            $skipped.executed | Should -BeFalse
            $skipped.userSeconds | Should -BeNullOrEmpty
            $passed = $saved.telemetry.cases | Where-Object outcome -eq Passed
            $passed.userSeconds | Should -BeGreaterOrEqual 0
            $failed = $saved.telemetry.cases | Where-Object outcome -eq Failed
            $failed.failureAttribution | Should -Be 'unclassified'
            $result.details.historyPath
        })
        $paths[0] | Should -Not -Be $paths[1]
        @(Get-ChildItem -LiteralPath $history -File).Count | Should -Be 2
    }

    It 'blocks a history directory in the project instead of writing raw evidence there' {
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath Selection.Tests.ps1 `
            -Serial -HistoryDirectory $root | ConvertFrom-Json
        $result.outcome | Should -Be 'blocked'
        $result.details.historyPath | Should -BeNullOrEmpty
    }

    It 'uses the same ID when the case moves and its display name changes' {
        $renamedHistory = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'renamed-history')).FullName
        $renamed = Join-Path $root 'Renamed.Tests.ps1'
        @'
BeforeDiscovery { Add-Content -LiteralPath (Join-Path $PSScriptRoot 'discoveries.txt') -Value 'discovered' }
Describe 'renamed block' {
    It 'renamed case' -Tag 'pv-id:example.pass' { 1 | Should -Be 1 }
    It 'unselected' -Tag 'pv-id:example.pass-longer' { throw 'must never execute' }
}
'@ | Set-Content -LiteralPath $renamed
        $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath Renamed.Tests.ps1 `
            -TestId example.pass -Serial -HistoryDirectory $renamedHistory -SourceRevision ('a' * 40) | ConvertFrom-Json
        $result.outcome | Should -Be 'passed'
        $result.counts.discovered | Should -Be 2
        $result.details.selection.counts.discovered | Should -Be 1
        $saved = Get-Content -LiteralPath $result.details.historyPath -Raw | ConvertFrom-Json
        $saved.sourceRevision | Should -Be ('a' * 40)
        $saved.selectedTestId | Should -Be 'example.pass'
        @($saved.telemetry.cases | Where-Object executed).testId | Should -Be 'example.pass'
        @(Get-Content -LiteralPath (Join-Path $root 'discoveries.txt')).Count | Should -Be 1
    }

    It 'does not run a partially discovered matching case or a case selected by a group tag' {
        @'
Describe 'group' -Tag 'pv-id:group' {
    It 'must not run' { Set-Content -LiteralPath (Join-Path $PSScriptRoot 'ran.txt') -Value 'ran' }
}
'@ | Set-Content -LiteralPath (Join-Path $root 'Group.Tests.ps1')
        @'
Describe 'valid prefix' {
    It 'must not run' -Tag 'pv-id:partial' {
        Set-Content -LiteralPath (Join-Path $PSScriptRoot 'ran.txt') -Value 'ran'
    }
}
throw 'incomplete discovery'
'@ | Set-Content -LiteralPath (Join-Path $root 'Partial.Tests.ps1')
        $group = Invoke-ProjectVerification -ProjectRoot $root -TestPath Group.Tests.ps1 -TestId group |
            ConvertFrom-Json
        $group.outcome | Should -Be 'blocked'
        $group.details.selection.status | Should -Be 'ambiguous'
        $partial = Invoke-ProjectVerification -ProjectRoot $root -TestPath Partial.Tests.ps1 -TestId partial |
            ConvertFrom-Json
        $partial.outcome | Should -Be 'execution-error'
        Test-Path -LiteralPath (Join-Path $root 'ran.txt') | Should -BeFalse
    }

    It 'keeps native failure and skip semantics for the exact selected case' {
        $failed = Invoke-ProjectVerification -ProjectRoot $root -TestPath Selection.Tests.ps1 -TestId example.fail |
            ConvertFrom-Json
        $failed.outcome | Should -Be 'failed'
        $failed.nativeExitCode | Should -Be 1
        $failed.details.selection.counts.failed | Should -Be 1
        $skipped = Invoke-ProjectVerification -ProjectRoot $root -TestPath Selection.Tests.ps1 -TestId example.skip |
            ConvertFrom-Json
        $skipped.outcome | Should -Be 'blocked'
        $skipped.details.selection.counts.skipped | Should -Be 1
    }

    It 'blocks missing or ambiguous IDs without executing any candidate case' {
        $duplicateHistory = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'duplicate-history')).FullName
        @'
Describe 'duplicate' {
    It 'first' -Tag 'pv-id:duplicate' { throw 'must not run first' }
    It 'second' -Tag 'PV-ID:DUPLICATE' { throw 'must not run second' }
}
'@ | Set-Content -LiteralPath (Join-Path $root 'Duplicate.Tests.ps1')
        foreach ($example in @(
            @{ id = 'missing'; status = 'no-match' }
            @{ id = 'duplicate'; status = 'ambiguous' }
        )) {
            $result = Invoke-ProjectVerification -ProjectRoot $root -TestPath Duplicate.Tests.ps1 `
                -TestId $example.id | ConvertFrom-Json
            $result.outcome | Should -Be 'blocked'
            $result.details.selection.status | Should -Be $example.status
            if ($example.status -eq 'no-match') {
                $result.counts.discovered | Should -Be 2
                $result.details.files[0].discovered | Should -Be 2
                $result.details.selection.selected | Should -Be 0
            }
            Get-Content -LiteralPath $result.logPath -Raw | Should -Not -Match 'must not run (first|second)'
        }
        $all = Invoke-ProjectVerification -ProjectRoot $root -TestPath Duplicate.Tests.ps1 -HistoryDirectory $duplicateHistory |
            ConvertFrom-Json
        $all.outcome | Should -Be 'failed'
        $saved = Get-Content -LiteralPath $all.details.historyPath -Raw | ConvertFrom-Json
        @($saved.telemetry.cases | Where-Object testId).Count | Should -Be 0
    }

    It 'counts confirmed concurrency only against reliability and deduplicates genuine defects' {
        $analytics = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'analytics')).FullName
        $attributionPath = Join-Path $TestDrive 'attribution.json'
        $labels = @(foreach ($sample in @(
            @{ category = 'product-defect'; defectId = 'issue-27' }
            @{ category = 'product-defect'; defectId = 'issue-27' }
            @{ category = 'test-concurrency' }
            @{ category = 'infrastructure' }
            @{ category = 'product-defect'; defectId = 'issue-28'; notExecuted = $true }
            @{ category = $null }
        )) {
            $runId = [guid]::NewGuid().ToString('N')
            @{
                schemaVersion = 1; runId = $runId; startedUtc = [DateTimeOffset]::UtcNow
                telemetry = @{ discovered = 1; cases = @(@{
                    testId = 'example.fail'; outcome = 'Failed'; selected = $true; executed = !$sample.notExecuted
                    userSeconds = 0.75; frameworkSeconds = 0.25
                }) }
            } | ConvertTo-Json -Depth 6 | Set-Content -LiteralPath (Join-Path $analytics "$runId.json")
            if ($sample.category) {
                @{ runId = $runId; testId = 'example.fail'; category = $sample.category
                    defectId = $sample.defectId; evidence = 'Confirmed by targeted reproduction' }
            }
        })
        @{ schemaVersion = 1; failures = $labels } | ConvertTo-Json -Depth 5 |
            Set-Content -LiteralPath $attributionPath
        $summary = Measure-ProjectVerificationHistory -HistoryDirectory $analytics -AttributionPath $attributionPath
        $summary.attempts | Should -Be 6
        $summary.unappliedAttributions | Should -Be 1
        $summary.tests.Count | Should -Be 1
        $case = $summary.tests[0]
        $case.executions | Should -Be 5
        $case.meanDurationSeconds | Should -Be 1
        $case.failures | Should -Be 6
        $case.defectDetections | Should -Be 2
        $case.distinctDefects | Should -Be 1
        $case.reliabilityFailures | Should -Be 1
        $case.concurrencyFailures | Should -Be 1
        $case.infrastructureFailures | Should -Be 1
        $case.unclassifiedFailures | Should -Be 2
    }
}
