function Measure-ProjectVerificationHistory {
    <#
    .SYNOPSIS
    Summarizes ProjectVerification history by author-assigned Pester case ID.
    .PARAMETER HistoryDirectory
    The project-owned directory used to collect attempts.
    .PARAMETER AttributionPath
    Optional project-owned JSON annotations for observed failed cases.
    .PARAMETER SinceUtc
    Include only attempts starting at or after this timestamp.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)] [string]$HistoryDirectory,
        [string]$AttributionPath,
        [DateTimeOffset]$SinceUtc = [DateTimeOffset]::MinValue
    )

    $ErrorActionPreference = 'Stop'
    $byId = @{}
    $attributions = @{}
    if ($AttributionPath) {
        $document = Read-VerificationJson $AttributionPath 4MB
        if ($document.schemaVersion -ne 1 -or $document.failures -isnot [array]) {
            throw 'Expected schemaVersion 1 and a failures array in attribution JSON.'
        }
        foreach ($failure in $document.failures) {
            if ($failure.runId -cnotmatch '^[a-f0-9]{32}\z' -or
                $failure.testId -cnotmatch '^[a-z0-9][a-z0-9._-]{0,79}\z' -or
                $failure.category -cnotin 'product-defect', 'test-concurrency', 'test-reliability', 'infrastructure' -or
                [string]::IsNullOrWhiteSpace($failure.evidence) -or
                ($failure.category -ceq 'product-defect' -and [string]::IsNullOrWhiteSpace($failure.defectId))) {
                throw 'Invalid failure attribution; a product defect requires a stable defectId.'
            }
            $key = "$($failure.runId)/$($failure.testId)"
            if ($attributions.ContainsKey($key)) { throw "Duplicate failure attribution: $key." }
            $attributions.Add($key, $failure)
        }
    }

    $attempts = 0
    $missingTelemetry = 0
    $unidentifiedCases = 0
    $unidentifiedFailures = 0
    $observedAttributions = 0
    foreach ($file in Get-ChildItem -LiteralPath $HistoryDirectory -File -Filter '*.json') {
        if ($file.BaseName -cnotmatch '^[a-f0-9]{32}\z') { continue }
        $run = Read-VerificationJson $file.FullName 40MB
        if ($run.schemaVersion -ne 1 -or $run.runId -cne $file.BaseName) {
            throw "Unexpected history record: $($file.Name)."
        }
        $started = [DateTimeOffset]$run.startedUtc
        if ($started -lt $SinceUtc) { continue }
        $attempts++
        if ($null -eq $run.telemetry) { $missingTelemetry++; continue }
        if ($run.telemetry.cases -isnot [array] -or $run.telemetry.cases.Count -ne $run.telemetry.discovered) {
            throw "Case counts do not reconcile in $($file.Name)."
        }
        $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        foreach ($case in $run.telemetry.cases) {
            if (!$case.testId) {
                $unidentifiedCases++
                if ($case.outcome -ceq 'Failed') { $unidentifiedFailures++ }
                continue
            }
            $id = $case.testId
            if ($id -cnotmatch '^[a-z0-9][a-z0-9._-]{0,79}\z' -or !$seen.Add($id)) {
                throw "Invalid or duplicate case ID in $($file.Name)."
            }
            if (!$byId.ContainsKey($id)) {
                $byId[$id] = [ordered]@{
                    testId = $id; selected = 0; executions = 0; timedExecutions = 0; durationSeconds = 0.0
                    failures = 0; defectDetections = 0; reliabilityFailures = 0; concurrencyFailures = 0
                    infrastructureFailures = 0; unclassifiedFailures = 0
                    defectIds = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
                }
            }
            $row = $byId[$id]
            if ($case.selected) { $row.selected++ }
            if ($case.executed) {
                $row.executions++
                if ($null -ne $case.userSeconds -and $null -ne $case.frameworkSeconds) {
                    $row.timedExecutions++
                    $row.durationSeconds += [double]$case.userSeconds + [double]$case.frameworkSeconds
                }
            }
            if ($case.outcome -cne 'Failed') { continue }
            $row.failures++
            $attribution = $attributions["$($run.runId)/$id"]
            # A shared setup failure can be reported against a case that
            # never executed. It is not a detection by that case.
            if ($attribution.category -ceq 'product-defect' -and !$case.executed) {
                $attribution = $null
            }
            if ($attribution) { $observedAttributions++ }
            switch -CaseSensitive ($attribution.category) {
                'product-defect' {
                    $row.defectDetections++
                    $null = $row.defectIds.Add($attribution.defectId)
                }
                'test-concurrency' { $row.reliabilityFailures++; $row.concurrencyFailures++ }
                'test-reliability' { $row.reliabilityFailures++ }
                'infrastructure' { $row.infrastructureFailures++ }
                default { $row.unclassifiedFailures++ }
            }
        }
    }

    [pscustomobject]@{
        schemaVersion = 1
        sinceUtc = $SinceUtc
        attempts = $attempts
        attemptsWithoutTelemetry = $missingTelemetry
        unidentifiedCases = $unidentifiedCases
        unidentifiedFailures = $unidentifiedFailures
        unappliedAttributions = $attributions.Count - $observedAttributions
        tests = @(foreach ($id in ($byId.Keys | Sort-Object)) {
            $row = $byId[$id]
            $row.distinctDefects = $row.defectIds.Count
            $row.Remove('defectIds')
            $row.meanDurationSeconds = if ($row.timedExecutions) { $row.durationSeconds / $row.timedExecutions }
            [pscustomobject]$row
        })
    }
}
