#Requires -Version 7.7.1
[CmdletBinding()]
param([Parameter(Mandatory)] [string]$WorkerRequest)

# Native Pester execution derived from the legacy worker; the public unified
# launcher owns path selection, process lifetime and result validation.
$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
. (Join-Path $PSScriptRoot '../../Private/Result.ps1')
$timer = [Diagnostics.Stopwatch]::StartNew()
$summary = [ordered]@{
    outcome = 'blocked'
    exitCode = 3
    counts = [ordered]@{ discovered = 0; passed = 0; failed = 0; skipped = 0; notRun = 0 }
    durationSeconds = 0
    versions = [ordered]@{ powerShell = $PSVersionTable.PSVersion.ToString(); pester = $null }
    logPath = $null
    files = @()
    failures = @()
    executionErrors = @()
    omittedDiagnostics = 0
}

function Get-VerificationDiagnostic {
    param($Item, $Record, [switch]$TestFailure)

    $scriptBlock = $Item.ScriptBlock
    $extent = $scriptBlock.Ast.Extent
    $invocation = $Record.InvocationInfo
    $identity = $Item.ExpandedPath
    if (-not $identity) { $identity = $Item.Name }
    if (-not $identity) { $identity = [string]$Item.Item }
    $path = $invocation.ScriptName
    $line = $invocation.ScriptLineNumber
    # Assertion errors can originate inside Pester's Should implementation.
    # Use the test definition for navigation; the stack retains the call site.
    if (($TestFailure -or -not $path) -and $extent.File) {
        $path = $extent.File
        $line = $extent.StartLineNumber
    }
    if ($Record.ScriptStackTrace) {
        Write-Information -MessageData ("Diagnostic stack for ${identity}:`n" + $Record.ScriptStackTrace) -InformationAction Continue
    }
    [ordered]@{
        name = Limit-VerificationText $identity 160
        path = Limit-VerificationText $path 512
        line = $line
        message = Limit-VerificationText $Record.Exception.Message 240
    }
}

$request = Get-Content -LiteralPath $WorkerRequest -Raw | ConvertFrom-Json
$summary.logPath = $request.logPath
$summary.files = @(foreach ($path in $request.testPaths) {
    [ordered]@{ path = $path; discovered = $null }
})
try {
    if ($PSVersionTable.PSVersion -lt [version]'7.7.1') {
        throw 'PowerShell 7.7.1 or later is required.'
    }
    Import-Module Pester -RequiredVersion 6.2.0
    $summary.versions.pester = (Get-Module Pester).Version.ToString()
    $summary.outcome = 'execution-error'
    $summary.exitCode = 2

    Set-Location -LiteralPath (Split-Path -Parent $WorkerRequest)
    $configuration = New-PesterConfiguration
    # A fresh configuration keeps Pester's default sequential mode and
    # leaves exit handling to the launcher, even when discovery fails.
    $configuration.Run.Path = @($request.testPaths | ForEach-Object {
        [WildcardPattern]::Escape($_)
    })
    $configuration.Run.PassThru = $true
    $configuration.Run.Parallel = $false
    $configuration.Output.Verbosity = 'Detailed'
    $configuration.Output.RenderMode = 'Plaintext'
    $result = Invoke-Pester -Configuration $configuration

    if ($request.telemetryPath) {
        try {
            $cases = @(foreach ($test in $result.Tests) {
                $executed = $test.Executed -and $test.Result -notin 'Skipped', 'NotRun'
                [ordered]@{
                    path = $test.ScriptBlock.File
                    line = $test.StartLine
                    name = $test.ExpandedPath
                    nativeName = $test.Path -join '.'
                    outcome = $test.Result
                    selected = $test.ShouldRun
                    nativeExecuted = $test.Executed
                    executed = $executed
                    userSeconds = if ($executed) { $test.UserDuration.TotalSeconds }
                    frameworkSeconds = if ($executed) { $test.FrameworkDuration.TotalSeconds }
                    failureAttribution = if ($test.Result -eq 'Failed') { 'unclassified' }
                }
            })
            @{
                executionMode = 'serial'
                workerCount = 1
                discovered = $result.TotalCount
                selected = @($cases | Where-Object selected).Count
                executed = @($cases | Where-Object executed).Count
                cases = $cases
            } | ConvertTo-Json -Depth 5 -Compress |
                Set-Content -LiteralPath $request.telemetryPath -Encoding utf8
        }
        catch {
            # Telemetry is optional; do not replace the original verification result.
            Write-Information "Pester telemetry unavailable: $($_.Exception.Message)" -InformationAction Continue
        }
    }

    $summary.counts = [ordered]@{
        discovered = $result.TotalCount
        passed = $result.PassedCount
        failed = $result.FailedCount
        skipped = $result.SkippedCount
        notRun = $result.NotRunCount
    }
    $containersByPath = [Collections.Generic.Dictionary[string, object]]::new(
        [StringComparer]::Ordinal
    )
    foreach ($container in $result.Containers) {
        $containerPath = if ($container.Item -is [IO.FileInfo]) { $container.Item.FullName } else { [string]$container.Item }
        if (!$containersByPath.TryAdd($containerPath, $container)) {
            throw 'Pester returned duplicate container evidence.'
        }
    }
    foreach ($file in $summary.files) {
        if ($containersByPath.ContainsKey($file.path)) {
            $file.discovered = $containersByPath[$file.path].TotalCount
            $null = $containersByPath.Remove($file.path)
        }
    }
    if ($containersByPath.Count) { throw 'Pester returned unexpected container evidence.' }
    $summary.failures = @(foreach ($test in $result.Failed) {
        foreach ($record in $test.ErrorRecord) {
            Get-VerificationDiagnostic -Item $test -Record $record -TestFailure
        }
    })
    $summary.executionErrors = @(foreach ($item in @($result.FailedContainers) + @($result.FailedBlocks)) {
        foreach ($record in $item.ErrorRecord) {
            Get-VerificationDiagnostic -Item $item -Record $record
        }
    })
    $missingFiles = @($summary.files | Where-Object { $null -eq $_.discovered })
    $emptyFiles = @($summary.files | Where-Object { $_.discovered -eq 0 })
    foreach ($file in $missingFiles) {
        $summary.executionErrors += @{ path = $file.path; message = 'Pester did not return a result for the selected file.' }
    }
    foreach ($file in $emptyFiles) {
        $summary.executionErrors += @{ path = $file.path; message = 'No tests discovered in the selected file.' }
    }
    if ($result.FailedContainersCount -gt 0 -or $result.FailedBlocksCount -gt 0 -or $missingFiles.Count) {
        $summary.outcome = 'execution-error'
        $summary.exitCode = 2
    }
    elseif ($result.FailedCount -gt 0) {
        $summary.outcome = 'failed'
        $summary.exitCode = 1
    }
    elseif ($emptyFiles.Count -or ($result.PassedCount -eq 0 -and $result.NotRunCount -eq 0)) {
        $summary.outcome = 'blocked'
        $summary.exitCode = 3
        if (-not $emptyFiles.Count) {
            $summary.executionErrors = @(@{ message = 'No tests executed.' })
        }
    }
    elseif ($result.Result -eq 'Passed' -and $result.NotRunCount -eq 0 -and $result.PassedCount -gt 0) {
        $summary.outcome = 'passed'
        $summary.exitCode = 0
    }
    else {
        $summary.executionErrors = @(@{ message = "Pester did not complete successfully: $($result.Result)." })
    }
}
catch {
    $summary.executionErrors = @(Get-VerificationDiagnostic -Record $_)
    Write-Output ($_ | Out-String)
}
$summary.durationSeconds = $timer.Elapsed.TotalSeconds
foreach ($key in 'failures', 'executionErrors') {
    $summary.omittedDiagnostics += [Math]::Max(0, $summary[$key].Count - 5)
    $summary[$key] = @($summary[$key] | Select-Object -First 5)
}
$summary | ConvertTo-Json -Depth 8 -Compress | Set-Content -LiteralPath $request.resultPath -Encoding utf8
exit $summary.exitCode
