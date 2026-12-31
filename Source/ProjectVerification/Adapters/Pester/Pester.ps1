function New-PesterVerificationCommand($Selection, $RunDirectory, $Result) {
    $request = Join-Path $RunDirectory 'request.json'
    @{
        testPaths = $Selection.Files
        resultPath = $Result.resultPath
        logPath = $Result.logPath
        telemetryPath = $Selection.TelemetryPath
        testId = $Selection.TestId
    } | ConvertTo-Json -Compress | Set-Content -LiteralPath $request -Encoding utf8
    $binary = if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' }
    @{
        Executable = Join-Path $PSHOME $binary
        Arguments = @('-NoLogo', '-NoProfile', '-NonInteractive', '-File',
            (Join-Path $PSScriptRoot 'PesterWorker.ps1'), '-WorkerRequest', $request)
        Version = $PSVersionTable.PSVersion.ToString()
    }
}

function Set-PesterVerificationResult($Result, $Raw, $Selection) {
    if (!(Test-VerificationCount $Raw.exitCode) -or $Raw.exitCode -ne $Result.nativeExitCode -or
        $Raw.logPath -cne $Result.logPath -or $Raw.versions.powerShell -isnot [string] -or
        $Raw.files -isnot [array] -or $Raw.failures -isnot [array] -or $Raw.executionErrors -isnot [array] -or
        $Raw.files.Count -ne $Selection.Files.Count) {
        throw 'Invalid Pester worker result metadata or selected file count.'
    }
    $outcome = switch ($Raw.exitCode) {
        0 { 'passed' }
        1 { 'failed' }
        2 { 'execution-error' }
        3 { 'blocked' }
    }
    if (!$outcome -or $outcome -cne $Raw.outcome) { throw 'Pester outcome does not reconcile with native exit.' }
    $counts = Get-VerificationCounts $Raw.counts
    $expected = [Collections.Generic.HashSet[string]]::new([string[]]$Selection.Files, [StringComparer]::Ordinal)
    $files = @(foreach ($file in $Raw.files) {
        if ($file.path -isnot [string] -or !$expected.Remove($file.path) -or
            ($null -ne $file.discovered -and !(Test-VerificationCount $file.discovered))) {
            throw 'Invalid, duplicate or unexpected Pester file evidence.'
        }
        @{ path = $file.path; discovered = $file.discovered }
    })
    $missing = @($files | Where-Object { $null -eq $_.discovered }).Count
    $empty = @($files | Where-Object { $null -ne $_.discovered -and $_.discovered -eq 0 }).Count
    $total = ($files.discovered | Measure-Object -Sum).Sum
    if ((!$missing -and $total -ne $counts.discovered) -or
        ($missing -and $outcome -notin 'execution-error', 'blocked')) {
        throw 'Pester totals do not reconcile with selected files.'
    }
    $selectedCounts = $counts
    if ($Selection.TestId) {
        if ($Raw.selectionStatus -notin 'matched', 'no-match', 'ambiguous', $null) {
            throw 'Invalid Pester case selection status.'
        }
        if ($Raw.selectionStatus -eq 'matched') {
            $selectedCounts = Get-VerificationCounts $Raw.selectedCounts
            if ($selectedCounts.discovered -ne 1 -or $selectedCounts.passed -ne $counts.passed -or
                $selectedCounts.failed -ne $counts.failed -or $selectedCounts.skipped -gt $counts.skipped -or
                $selectedCounts.notRun -gt $counts.notRun) {
                throw 'Pester exact case counts do not reconcile with native totals.'
            }
        }
        elseif ($outcome -in 'passed', 'failed') {
            throw 'Pester returned a test outcome without validated exact selection.'
        }
        $Result.details.selection = @{
            testId = $Selection.TestId
            status = $Raw.selectionStatus
            selected = switch ($Raw.selectionStatus) { 'matched' { 1 } 'no-match' { 0 } }
            counts = $Raw.selectedCounts
        }
    }
    if ($outcome -eq 'passed' -and ($missing -or $empty -or !$selectedCounts.passed -or $selectedCounts.failed -or
        $selectedCounts.notRun -or $Raw.executionErrors.Count -or $Raw.failures.Count)) {
        throw 'Inconsistent successful Pester result.'
    }
    if ($outcome -eq 'failed' -and (!$counts.failed -or !$Raw.failures.Count)) {
        throw 'Inconsistent failing Pester result.'
    }
    $Result.counts = if (!$missing) { $counts }
    $Result.details.files = $files
    $Result.details.pesterVersion = $Raw.versions.pester
    if ($Raw.workerCount -eq 1) {
        $Result.details.executionMode = 'serial'
        $Result.details.workerCount = 1
    }
    $Result.outcome = $outcome
    if ($outcome -ne 'passed') {
        Add-VerificationDiagnostics $Result ($Raw.executionErrors + $Raw.failures) $Raw.omittedDiagnostics
    }
}
