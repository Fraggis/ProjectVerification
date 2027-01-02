function New-MochaVerificationCommand($Root, $Selection, $RunDirectory, $ResultPath, $Launcher) {
    $runtime = Get-VerificationRuntime @('node') @('--version') $Root $RunDirectory '^v(\d+\.\d+\.\d+)(?:[-+][\w.-]+)?$' '24.0'
    @{
        Executable = $runtime.executable
        Arguments = @('--', $Launcher)
        Environment = @{
            PROJECT_VERIFICATION_RESULT = $ResultPath
            PROJECT_VERIFICATION_MOCHA_FILES = ConvertTo-Json -InputObject $Selection.Files -Compress
            PROJECT_VERIFICATION_MOCHA_REPORTER = Join-Path $PSScriptRoot 'MochaReporter.cjs'
        }
        Version = $runtime.version
    }
}

function Set-MochaVerificationResult($Result, $Raw, $Selection) {
    if ($Raw.files -isnot [array] -or $Raw.failures -isnot [array] -or
        $Raw.success -isnot [bool] -or $Raw.executionError -isnot [bool] -or !(Test-VerificationCount $Raw.omittedDiagnostics)) {
        throw 'Invalid Mocha summary evidence.'
    }

    $comparer = if ($IsWindows) { [StringComparer]::OrdinalIgnoreCase } else { [StringComparer]::Ordinal }
    $files = [Collections.Generic.HashSet[string]]::new($Selection.Files, $comparer)
    foreach ($file in $Raw.files) {
        if ($file -isnot [string] -or !$files.Remove($file)) {
            throw 'Mocha reported an unexpected or duplicate test file.'
        }
    }

    if ($files.Count -gt 0) {
        $counts = Get-VerificationCounts $Raw.counts
        if (!$Raw.executionError -and $Result.nativeExitCode -eq 0 -and $Raw.success -and !$counts.discovered) {
            $Result.outcome = 'blocked'
            $Result.counts = $counts
        }
        Add-VerificationDiagnostics $Result @(@{ message = 'Mocha did not discover tests in every selected file.' })
        return
    }

    Set-VerificationCrossLanguageResult $Result $Raw
}
