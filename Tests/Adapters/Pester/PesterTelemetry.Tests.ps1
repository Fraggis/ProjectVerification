BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '../../../Source/ProjectVerification/ProjectVerification.psd1') -Force
    $root = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'project')).FullName
    $history = (New-Item -ItemType Directory -Path (Join-Path $TestDrive 'history')).FullName
    Set-Content -LiteralPath (Join-Path $root 'Selection.Tests.ps1') -Value @'
Describe 'group [literal]' {
    It 'passes' { 1 | Should -Be 1 }
    It 'skips' -Skip { throw 'must stay skipped' }
    It 'fails' { 1 | Should -Be 2 }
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
}
