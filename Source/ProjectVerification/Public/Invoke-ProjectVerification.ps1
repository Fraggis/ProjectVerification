function Invoke-ProjectVerification {
    <#
    .SYNOPSIS
    Runs a literal selection in an isolated native test adapter.
    .DESCRIPTION
    Returns one JSON string and sets LASTEXITCODE without exiting the caller.
    Run project-specific build prerequisites before invoking this command.
    .PARAMETER ProjectRoot
    Existing filesystem directory against which selection is resolved.
    .PARAMETER Framework
    Pester, PythonUnittest, or NodeTest. If omitted, use project configuration
    or unambiguous evidence from the selection and project metadata.
    .PARAMETER TestPath
    Literal Pester or Node files, absolute or relative to ProjectRoot.
    .PARAMETER DiscoverPath
    Literal unittest discovery directory, absolute or relative to ProjectRoot.
    .PARAMETER TimeoutSeconds
    Test process deadline in seconds (1 through 3600, default 120).
    .PARAMETER Serial
    Explicitly request a single Pester worker.
    .PARAMETER TestId
    Run one case identified by its pv-id tag in a single literal Pester test file.
    .PARAMETER SourceRevision
    Optional caller-verified source revision to record with a history attempt.
    .PARAMETER HistoryDirectory
    Existing absolute directory outside the checkout for opt-in Pester history.
    Use the same project-owned directory across worktrees.
    .EXAMPLE
    Invoke-ProjectVerification -ProjectRoot $PWD.Path -Framework Pester -TestPath './Tests/Example.Tests.ps1'
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string]$ProjectRoot,
        [string]$Framework,
        [string[]]$TestPath = @(),
        [string]$DiscoverPath,
        [int]$TimeoutSeconds = 120,
        [switch]$Serial,
        [string]$HistoryDirectory,
        [ValidatePattern('^[a-z0-9][a-z0-9._-]{0,79}\z', Options = 'None')] [string]$TestId,
        [ValidatePattern('^[a-f0-9]{40}\z', Options = 'None')] [string]$SourceRevision
    )

    $ErrorActionPreference = 'Stop'
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $startedUtc = [DateTimeOffset]::UtcNow
    $history = $null
    $result = [ordered]@{
        schemaVersion = 1
        framework = $null
        resolution = $null
        outcome = 'blocked'
        exitCode = 3
        nativeExitCode = $null
        timedOut = $false
        counts = $null
        durationSeconds = 0
        logPath = $null
        stderrLogPath = $null
        resultPath = $null
        diagnostics = @()
        omittedDiagnostics = 0
        details = [ordered]@{}
    }

    try {
        if ($TimeoutSeconds -lt 1 -or $TimeoutSeconds -gt 3600) { throw 'TimeoutSeconds must be between 1 and 3600.' }
        $root = Get-Item -LiteralPath $ProjectRoot
        if ($root -isnot [IO.DirectoryInfo]) { throw 'ProjectRoot must be an existing filesystem directory.' }
        $selection = Get-VerificationSelection $root.FullName $TestPath $DiscoverPath
        $requested = if ($PSBoundParameters.ContainsKey('Framework')) { $Framework }
        $resolved = Resolve-VerificationFramework $root.FullName $requested $selection.Files $selection.Directory
        $result.framework = $resolved.name
        $result.resolution = $resolved.method

        if ($TestId) {
            if ($resolved.name -ne 'Pester' -or $selection.Files.Count -ne 1) {
                throw 'TestId requires exactly one literal Pester test file.'
            }
            $selection.TestId = $TestId
        }

        if (($Serial -or $PSBoundParameters.ContainsKey('HistoryDirectory')) -and $result.framework -ne 'Pester') {
            throw 'Serial mode and execution history are currently supported only for Pester.'
        }
        if ($PSBoundParameters.ContainsKey('HistoryDirectory')) {
            if (![IO.Path]::IsPathFullyQualified($HistoryDirectory)) {
                throw 'HistoryDirectory must be an absolute path outside the checkout.'
            }
            $directory = Get-Item -LiteralPath $HistoryDirectory
            $relative = [IO.Path]::GetRelativePath($root.FullName, $directory.FullName)
            if ($directory -isnot [IO.DirectoryInfo] -or
                (![IO.Path]::IsPathRooted($relative) -and $relative -ne '..' -and
                    !$relative.StartsWith('..' + [IO.Path]::DirectorySeparatorChar))) {
                throw 'HistoryDirectory must be an existing directory outside the checkout.'
            }
            for ($parent = $directory; $parent; $parent = $parent.Parent) {
                if (($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) -or
                    (Test-Path -LiteralPath (Join-Path $parent.FullName '.git'))) {
                    throw 'HistoryDirectory cannot be inside a Git worktree or use a reparse point.'
                }
            }
            $history = $directory.FullName
        }

        if (($result.framework -eq 'PythonUnittest') -ne [bool]$selection.Directory) {
            throw 'PythonUnittest requires -DiscoverPath; Pester and NodeTest require -TestPath.'
        }
        if ($result.framework -eq 'Pester' -and @($selection.Files -notlike '*.Tests.ps1').Count) {
            throw 'Pester requires files named *.Tests.ps1.'
        }
        if ($result.framework -eq 'NodeTest' -and @($selection.Files -match '[*?\[\]{}!()]').Count) {
            throw 'NodeTest requires literal paths without glob metacharacters.'
        }

        $run = New-VerificationRunDirectory $root.FullName
        if ($history -or $Serial) {
            $selection.TelemetryPath = Join-Path $run 'pester-telemetry.json'
        }
        $result.resultPath = Join-Path $run 'result.json'
        $result.logPath = Join-Path $run 'stdout.log'
        $result.stderrLogPath = Join-Path $run 'stderr.log'
        $workingDirectory = $root.FullName
        $command = switch ($result.framework) {
            'Pester' {
                $workingDirectory = $run
                New-PesterVerificationCommand $selection $run $result
            }
            'NodeTest' { New-NodeVerificationCommand $root.FullName $selection $run $result.resultPath }
            'PythonUnittest' { New-PythonVerificationCommand $root.FullName $selection $run $result.resultPath }
        }
        $result.details.runtimeVersion = $command.Version
        $result.outcome = 'execution-error'
        $process = Invoke-VerificationProcess $command $workingDirectory $result.logPath $result.stderrLogPath $TimeoutSeconds -OwnProcessTree
        $result.nativeExitCode = $process.exitCode
        $result.timedOut = $process.timedOut
        if ($process.timedOut) {
            Add-VerificationDiagnostics $result @(@{ message = 'Verification timed out.' })
            if ($process.cleanupError) { Add-VerificationDiagnostics $result @(@{ message = $process.cleanupError }) }
        }
        elseif ($process.executionError) {
            Add-VerificationDiagnostics $result @(@{ message = $process.executionError })
        }
        else {
            if (!(Test-Path -LiteralPath $result.resultPath -PathType Leaf)) {
                throw 'The worker exited without a structured result.'
            }
            $raw = Read-VerificationJson $result.resultPath 4MB
            switch ($result.framework) {
                'Pester' { Set-PesterVerificationResult $result $raw $selection }
                'NodeTest' { Set-NodeVerificationResult $result $raw }
                'PythonUnittest' { Set-PythonVerificationResult $result $raw }
            }
        }
    }
    catch {
        Add-VerificationDiagnostics $result @(@{ message = $_.Exception.Message })
        if ($result.logPath -and ![IO.File]::Exists($result.logPath)) { $result.logPath = $null }
        if ($result.stderrLogPath -and ![IO.File]::Exists($result.stderrLogPath)) { $result.stderrLogPath = $null }
    }

    $result.durationSeconds = [Math]::Round($clock.Elapsed.TotalSeconds, 3)
    $result.exitCode = switch ($result.outcome) {
        'passed' { 0 }
        'failed' { 1 }
        'execution-error' { 2 }
        'blocked' { 3 }
    }
    if ($selection.TelemetryPath) {
        $telemetry = $null
        try {
            if ($selection.TelemetryPath -and [IO.File]::Exists($selection.TelemetryPath)) {
                $telemetry = Read-VerificationJson $selection.TelemetryPath 32MB
                if ($telemetry.cases -isnot [array] -or $telemetry.cases.Count -ne $telemetry.discovered) {
                    throw 'Pester case telemetry does not reconcile with the discovery count.'
                }
            }
        }
        catch {
            $telemetry = $null
            $result.details.telemetryError = Limit-VerificationText $_.Exception.Message 240
        }
        try {
            $result.details.requestedExecutionMode = 'serial'
            if ($telemetry) {
                $result.details.executionMode = $telemetry.executionMode
                $result.details.workerCount = $telemetry.workerCount
                $result.details.telemetryPath = $selection.TelemetryPath
            }
            if ($history) {
                $id = [guid]::NewGuid().ToString('N')
                $pending = Join-Path $history "$id.tmp"
                $destination = Join-Path $history "$id.json"
                $entry = @{
                    schemaVersion = 1
                    runId = $id
                    startedUtc = $startedUtc
                    sourceRevision = if ($SourceRevision) { $SourceRevision }
                    projectRoot = $root.FullName
                    selectedFiles = $selection.Files
                    selectedTestId = $selection.TestId
                    verification = $result
                    telemetry = $telemetry
                }
                $entry | ConvertTo-Json -Depth 12 -Compress |
                    Set-Content -LiteralPath $pending -Encoding utf8
                [IO.File]::Move($pending, $destination)
                $result.details.historyPath = $destination
            }
        }
        catch {
            $result.details.historyError = Limit-VerificationText $_.Exception.Message 240
        }
    }
    $global:LASTEXITCODE = $result.exitCode
    $result | ConvertTo-Json -Depth 10 -Compress
}
