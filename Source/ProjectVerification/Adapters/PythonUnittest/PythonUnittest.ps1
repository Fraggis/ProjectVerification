function New-PythonVerificationCommand($Root, $Selection, $RunDirectory, $ResultPath) {
    $probe = 'import sys; print(".".join(map(str, sys.version_info[:3]))); print(sys.executable)'
    $runtime = Get-VerificationRuntime @('python3', 'python') @('-I', '-X', 'utf8', '-c', $probe) $Root $RunDirectory `
        '^(\d+\.\d+\.\d+)$' '3.11' -ReportsExecutable
    @{
        Executable = $runtime.executable
        Arguments = @((Join-Path $PSScriptRoot 'PythonUnittest.py'), $Selection.Directory, $ResultPath)
        Version = $runtime.version
    }
}

function Set-PythonVerificationResult($Result, $Raw) {
    if ($Raw.executionError -isnot [bool] -or $Raw.failures -isnot [array]) {
        throw 'Invalid unittest result evidence.'
    }
    Set-VerificationCrossLanguageResult $Result $Raw
}
