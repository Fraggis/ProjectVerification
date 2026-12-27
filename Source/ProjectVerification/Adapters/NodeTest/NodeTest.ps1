function New-NodeVerificationCommand($Root, $Selection, $RunDirectory, $ResultPath) {
    $runtime = Get-VerificationRuntime @('node') @('--version') $Root $RunDirectory '^v(\d+\.\d+\.\d+)(?:[-+][\w.-]+)?$' '24.0'
    $reporter = [uri]::new((Join-Path $PSScriptRoot 'NodeReporter.cjs')).AbsoluteUri
    @{
        Executable = $runtime.executable
        Arguments = @('--test', '--test-concurrency=1', '--test-reporter=spec',
            '--test-reporter-destination=stdout', "--test-reporter=$reporter",
            '--test-reporter-destination=stderr', '--') + $Selection.Files
        Environment = @{
            PROJECT_VERIFICATION_RESULT = $ResultPath
            PROJECT_VERIFICATION_NODE_FILES = ConvertTo-Json -InputObject $Selection.Files -Compress
        }
        Version = $runtime.version
    }
}

function Set-NodeVerificationResult($Result, $Raw) {
    if ($Raw.missingFiles -isnot [array] -or $Raw.failures -isnot [array]) {
        throw 'Invalid Node summary evidence.'
    }
    $Result.details.missingFileCount = $Raw.missingFiles.Count
    Set-VerificationCrossLanguageResult $Result $Raw
}
