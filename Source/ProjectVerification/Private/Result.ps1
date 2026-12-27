$script:verificationCountKeys = @('discovered', 'passed', 'failed', 'skipped', 'notRun')

function Read-VerificationJson($Path, [int]$MaximumBytes = 64KB) {
    $item = Get-Item -LiteralPath $Path
    if ($item -isnot [IO.FileInfo] -or $item.Length -gt $MaximumBytes) {
        throw "Expected a JSON file of at most $MaximumBytes bytes: $($item.Name)."
    }
    $value = Get-Content -LiteralPath $Path -Raw | ConvertFrom-Json -AsHashtable -NoEnumerate
    if ($value -isnot [System.Collections.IDictionary]) { throw 'Expected a JSON object.' }
    $value
}

function Test-VerificationCount($Value) {
    ($Value -is [int] -or $Value -is [long]) -and $Value -ge 0
}

function Get-VerificationCounts($Counts) {
    if ($Counts -isnot [System.Collections.IDictionary] -or $Counts.Count -ne $script:verificationCountKeys.Count) {
        throw 'Missing or malformed native counts.'
    }
    $verified = [ordered]@{}
    foreach ($key in $script:verificationCountKeys) {
        if (!(Test-VerificationCount $Counts[$key])) { throw "Invalid native count: $key." }
        $verified[$key] = $Counts[$key]
    }
    $total = [decimal]$verified.passed + $verified.failed + $verified.skipped + $verified.notRun
    if ($total -ne $verified.discovered) { throw 'Native counts do not reconcile.' }
    $verified
}

function Limit-VerificationText([string]$Text, [int]$Limit) {
    if ($Text.Length -gt $Limit) { return $Text.Substring(0, $Limit) }
    $Text
}

function Add-VerificationDiagnostics($Result, $Items, $Omitted = 0) {
    foreach ($item in $Items) {
        if ($Result.diagnostics.Count -ge 5) { $Result.omittedDiagnostics++; continue }
        $diagnostic = [ordered]@{ message = Limit-VerificationText $item.message 240 }
        if ($item.name) { $diagnostic.name = Limit-VerificationText $item.name 160 }
        if ($item.path) { $diagnostic.path = Limit-VerificationText $item.path 512 }
        if (Test-VerificationCount $item.line) { $diagnostic.line = $item.line }
        $Result.diagnostics += $diagnostic
    }
    if (Test-VerificationCount $Omitted) { $Result.omittedDiagnostics += $Omitted }
}

function Set-VerificationCrossLanguageResult($Result, $Raw) {
    $counts = Get-VerificationCounts $Raw.counts
    $reason = $null
    if ($Raw.success -isnot [bool] -or $Raw.executionError -or $Result.nativeExitCode -notin 0, 1) {
        $reason = 'Runner execution or discovery error.'
    }
    elseif ($Raw.missingFiles.Count) {
        if ($Result.nativeExitCode -eq 0) { $Result.outcome = 'blocked' }
        $reason = 'Selected Node file missing native test summary.'
    }
    else {
        $Result.counts = $counts
        if ($counts.notRun) { $reason = 'Tests did not complete.' }
        elseif ($counts.failed -and $Result.nativeExitCode -eq 1 -and !$Raw.success) { $Result.outcome = 'failed' }
        elseif ($counts.failed -or $Result.nativeExitCode -ne 0 -or !$Raw.success) {
            $Result.counts = $null
            $reason = 'Runner status does not reconcile.'
        }
        elseif (!$counts.passed) { $Result.outcome = 'blocked'; $reason = 'No passing tests executed.' }
        else { $Result.outcome = 'passed' }
    }
    if ($reason) { Add-VerificationDiagnostics $Result @(@{ message = $reason }) }
    if ($Result.outcome -ne 'passed') { Add-VerificationDiagnostics $Result $Raw.failures $Raw.omittedDiagnostics }
}
