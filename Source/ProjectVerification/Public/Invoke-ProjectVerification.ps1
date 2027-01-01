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
    Pester, PythonUnittest, NodeTest, or Mocha. If omitted, use project configuration
    or unambiguous evidence from the selection and project metadata.
    .PARAMETER TestPath
    Literal Pester, NodeTest, or Mocha files, absolute or relative to ProjectRoot.
    .PARAMETER DiscoverPath
    Literal unittest discovery directory, absolute or relative to ProjectRoot.
    .PARAMETER TimeoutSeconds
    Test process deadline in seconds (1 through 3600, default 120).
    .PARAMETER MochaLauncher
    Literal Node launcher script for an opted-in hosted Mocha runner. Required for Mocha.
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
        [string]$MochaLauncher
    )

    $ErrorActionPreference = 'Stop'
    $clock = [Diagnostics.Stopwatch]::StartNew()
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

        if (($result.framework -eq 'PythonUnittest') -ne [bool]$selection.Directory) {
            throw 'PythonUnittest requires -DiscoverPath; Pester, NodeTest and Mocha require -TestPath.'
        }
        if ($result.framework -eq 'Pester' -and @($selection.Files -notlike '*.Tests.ps1').Count) {
            throw 'Pester requires files named *.Tests.ps1.'
        }
        if ($result.framework -eq 'NodeTest' -and @($selection.Files -match '[*?\[\]{}!()]').Count) {
            throw 'NodeTest requires literal paths without glob metacharacters.'
        }

        if ($result.framework -eq 'Mocha') {
            if (!$MochaLauncher) { throw 'Mocha requires -MochaLauncher.' }
            $launcher = Get-Item -LiteralPath ([IO.Path]::GetFullPath($MochaLauncher, $root.FullName))
            if ($launcher -isnot [IO.FileInfo]) { throw 'MochaLauncher must be an existing filesystem file.' }
        }
        elseif ($PSBoundParameters.ContainsKey('MochaLauncher')) { throw 'MochaLauncher is only supported with Mocha.' }

        $run = New-VerificationRunDirectory $root.FullName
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
            'Mocha' { New-MochaVerificationCommand $root.FullName $selection $run $result.resultPath $launcher.FullName }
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
                'Mocha' { Set-MochaVerificationResult $result $raw $selection }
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
    $global:LASTEXITCODE = $result.exitCode
    $result | ConvertTo-Json -Depth 10 -Compress
}
