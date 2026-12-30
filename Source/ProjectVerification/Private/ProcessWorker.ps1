# The controller attaches this waiting launcher to a job on Windows. On
# POSIX the launcher becomes a process-group leader before any test starts.
param([Parameter(Mandatory)] [string]$RequestPath)

$ErrorActionPreference = 'Stop'
Add-Type -Path (Join-Path $PSScriptRoot 'VerificationProcessScope.cs')
if (!$IsWindows) {
    [ProjectVerification.VerificationProcessGroup]::Start()
}
[Console]::WriteLine("ready:$PID")
[Console]::Out.Flush()
$gate = [Console]::ReadLine()
if ($IsWindows -and $gate -cnotmatch '^run:([1-9][0-9]*)$') { exit 2 }
if (!$IsWindows -and $gate -cne 'run') { exit 2 }

$command = Get-Content -LiteralPath $RequestPath -Raw | ConvertFrom-Json -AsHashtable
if ($IsWindows) {
    $job = [ProjectVerification.VerificationJob]::Receive([long]$Matches[1])
    try {
        foreach ($key in $command.Environment.Keys) {
            [Environment]::SetEnvironmentVariable($key, $command.Environment[$key])
        }
        $code = [ProjectVerification.VerificationWindowsProcess]::Run(
            $job, $command.Executable, [string[]]$command.Arguments, $command.WorkingDirectory
        )
    }
    finally { $job.Dispose() }
}
else {
    . (Join-Path $PSScriptRoot 'Process.ps1')
    $start = New-VerificationProcessStartInfo $command $command.WorkingDirectory
    $process = [Diagnostics.Process]::Start($start)
    try {
        $process.WaitForExit()
        $code = $process.ExitCode
    }
    finally { $process.Dispose() }
}
$pending = $command.NativeExitPath + '.pending'
[IO.File]::WriteAllText($pending, $code.ToString([Globalization.CultureInfo]::InvariantCulture))
[IO.File]::Move($pending, $command.NativeExitPath)
exit $code
