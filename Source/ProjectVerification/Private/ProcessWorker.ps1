# The controller attaches this waiting launcher to a job on Windows. On
# POSIX the launcher becomes a process-group leader before any test starts.
param([Parameter(Mandatory)] [string]$RequestPath)

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'Process.ps1')
if (!$IsWindows) {
    Add-Type -Path (Join-Path $PSScriptRoot 'VerificationProcessScope.cs')
    [ProjectVerification.VerificationProcessGroup]::Start()
}
[Console]::WriteLine("ready:$PID")
[Console]::Out.Flush()
if ([Console]::ReadLine() -cne 'run') { exit 2 }

$command = Get-Content -LiteralPath $RequestPath -Raw | ConvertFrom-Json -AsHashtable
$start = New-VerificationProcessStartInfo $command $command.WorkingDirectory
$process = [Diagnostics.Process]::Start($start)
try {
    $process.WaitForExit()
    exit $process.ExitCode
}
finally { $process.Dispose() }
