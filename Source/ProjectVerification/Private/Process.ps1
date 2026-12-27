function New-VerificationRunDirectory($Root) {
    $temp = [IO.Path]::GetFullPath([IO.Path]::GetTempPath())
    $relative = [IO.Path]::GetRelativePath($Root, $temp)
    if (![IO.Path]::IsPathRooted($relative) -and $relative -ne '..' -and
        !$relative.StartsWith('..' + [IO.Path]::DirectorySeparatorChar, [StringComparison]::Ordinal)) {
        throw 'The system temporary directory must be outside ProjectRoot.'
    }
    [IO.Directory]::CreateTempSubdirectory('project-verification-').FullName
}

function New-VerificationProcessStartInfo($Command, $WorkingDirectory) {
    $start = [Diagnostics.ProcessStartInfo]::new($Command.Executable)
    $start.WorkingDirectory = $WorkingDirectory
    $start.UseShellExecute = $false
    $start.CreateNoWindow = $true
    foreach ($arg in $Command.Arguments) { $start.ArgumentList.Add($arg) }
    foreach ($key in $Command.Environment.Keys) { $start.Environment[$key] = $Command.Environment[$key] }
    $start
}

function Stop-VerificationProcess($Process, $Job, [int]$GroupLeader) {
    if ($Job) { $Job.Terminate() }
    elseif ($GroupLeader) { [ProjectVerification.VerificationProcessGroup]::Terminate($GroupLeader) }
    elseif (!$Process.HasExited) { $Process.Kill($true) }
}

function Read-VerificationNativeExit($Path) {
    if (![IO.File]::Exists($Path) -or [IO.FileInfo]::new($Path).Length -gt 12) { return }
    $code = 0
    if ([int]::TryParse([IO.File]::ReadAllText($Path), [Globalization.NumberStyles]::AllowLeadingSign,
        [Globalization.CultureInfo]::InvariantCulture, [ref]$code)) { $code }
}

function Invoke-VerificationProcess($Command, $WorkingDirectory, $LogPath, $StderrPath, [int]$TimeoutSeconds,
    [switch]$OwnProcessTree) {
    if ($OwnProcessTree) {
        if (!('ProjectVerification.VerificationProcessGroup' -as [type])) {
            Add-Type -Path (Join-Path $PSScriptRoot 'VerificationProcessScope.cs')
        }
        $request = Join-Path (Split-Path -Parent $LogPath) 'command.json'
        $nativeExitPath = Join-Path (Split-Path -Parent $LogPath) 'native-exit.txt'
        $Command.WorkingDirectory = $WorkingDirectory
        $Command.NativeExitPath = $nativeExitPath
        $Command | ConvertTo-Json -Depth 4 -Compress | Set-Content -LiteralPath $request -Encoding utf8
        $binary = if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' }
        $Command = @{
            Executable = Join-Path $PSHOME $binary
            Arguments = @('-NoLogo', '-NoProfile', '-NonInteractive', '-File',
                (Join-Path $PSScriptRoot 'ProcessWorker.ps1'), '-RequestPath', $request)
        }
    }

    $process = [Diagnostics.Process]::new()
    $process.StartInfo = New-VerificationProcessStartInfo $Command $WorkingDirectory
    $process.StartInfo.RedirectStandardOutput = $true
    $process.StartInfo.RedirectStandardError = $true
    $process.StartInfo.RedirectStandardInput = [bool]$OwnProcessTree
    $logs = [Collections.Generic.List[IO.FileStream]]::new()
    $job = $null
    $gate = 'run'
    $groupLeader = 0
    $started = $false
    $done = $false
    try {
        foreach ($path in $LogPath, $StderrPath) { $logs.Add([IO.File]::Open($path, 'CreateNew', 'Write', 'Read')) }
        $started = $process.Start()
        if (!$started) { throw 'The adapter process could not start.' }
        $stderr = $process.StandardError.BaseStream.CopyToAsync($logs[1])
        if ($OwnProcessTree) {
            $ready = $process.StandardOutput.ReadLineAsync()
            if (!$ready.Wait(15000) -or $ready.Result -notmatch '^ready:([1-9][0-9]*)$') {
                throw 'The verification process supervisor did not become ready.'
            }
            $supervisorId = [int]$Matches[1]
            if ($IsWindows) {
                # The ready line is emitted by the waiting script, not by an
                # application activation shim that can have a different PID.
                $supervisor = [Diagnostics.Process]::GetProcessById($supervisorId)
                try {
                    $job = [ProjectVerification.VerificationJob]::Attach($supervisor.SafeHandle)
                    $gate = 'run:' + $job.ShareWith($supervisor.SafeHandle)
                }
                finally { $supervisor.Dispose() }
            }
            else { $groupLeader = $supervisorId }
        }
        $stdout = $process.StandardOutput.BaseStream.CopyToAsync($logs[0])
        $drain = [Threading.Tasks.Task]::WhenAll([Threading.Tasks.Task[]]@($stdout, $stderr))
        $deadline = [Diagnostics.Stopwatch]::StartNew()
        if ($OwnProcessTree) {
            $process.StandardInput.WriteLine($gate)
            $process.StandardInput.Close()
        }
        $remaining = [Math]::Max(0, $TimeoutSeconds * 1000 - $deadline.ElapsedMilliseconds)
        $finished = $process.WaitForExit([int]$remaining)
        $remaining = [Math]::Max(0, $TimeoutSeconds * 1000 - $deadline.ElapsedMilliseconds)
        if ($finished -and $drain.Wait([int]$remaining)) {
            $done = $true
            if ($OwnProcessTree) {
                $nativeExit = Read-VerificationNativeExit $nativeExitPath
                if ($null -eq $nativeExit -or $nativeExit -ne $process.ExitCode) {
                    return @{ exitCode = $null; timedOut = $false
                        executionError = 'The supervisor exited without a reconciled native exit receipt.' }
                }
                return @{ exitCode = $nativeExit; timedOut = $false }
            }
            return @{ exitCode = $process.ExitCode; timedOut = $false }
        }
        $timeoutResult = @{ exitCode = $null; timedOut = $true }
        try {
            Stop-VerificationProcess $process $job $groupLeader
            if (!$process.WaitForExit(2000) -or !$drain.Wait(2000)) {
                $timeoutResult.cleanupError = 'Process teardown did not settle within the cleanup deadline.'
            }
        }
        catch { $timeoutResult.cleanupError = $_.Exception.Message }
        # A terminated supervisor's exit is not the native test process exit.
        if ($OwnProcessTree) { $timeoutResult.exitCode = Read-VerificationNativeExit $nativeExitPath }
        elseif ($process.HasExited) { $timeoutResult.exitCode = $process.ExitCode }
        $done = $true
        return $timeoutResult
    }
    finally {
        try {
            if ($started -and !$done) { Stop-VerificationProcess $process $job $groupLeader }
        }
        finally {
            if ($job) { $job.Dispose() }
            $process.Dispose()
            foreach ($stream in $logs) { $stream.Dispose() }
        }
    }
}

function Get-VerificationRuntime($Names, $Arguments, $Root, $RunDirectory, $VersionPattern,
    [version]$MinimumVersion, [switch]$ReportsExecutable) {
    foreach ($name in $Names) {
        $application = Get-Command $name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (!$application) { continue }
        $log = Join-Path $RunDirectory ('runtime-' + $name + '.log')
        try {
            $probe = Invoke-VerificationProcess @{ Executable = $application.Source; Arguments = $Arguments } $Root $log "$log.stderr" 5
            if ($probe.exitCode -eq 0 -and !$probe.timedOut -and (Get-Item -LiteralPath $log).Length -le 8192) {
                $lines = [IO.File]::ReadAllLines($log, [Text.Encoding]::UTF8)
                if ($lines.Count -lt 1 -or $lines[0] -notmatch $VersionPattern -or [version]$Matches[1] -lt $MinimumVersion) {
                    continue
                }
                $version = $Matches[1]
                $executable = $application.Source
                if ($ReportsExecutable) {
                    # Launch the interpreter that answered the probe, not the
                    # Windows execution alias that may run it outside our tree.
                    if ($lines.Count -ne 2 -or ![IO.Path]::IsPathFullyQualified($lines[1]) -or
                        ![IO.File]::Exists($lines[1])) { continue }
                    $executable = $lines[1]
                }
                return @{ executable = $executable; version = $version }
            }
        }
        catch { Add-Content -LiteralPath "$log.stderr" -Value $_.Exception.Message }
    }
    throw "Required runtime is unavailable or unsupported: $($Names -join ', ')."
}
