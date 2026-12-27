#Requires -Version 7.7.1
<#
.SYNOPSIS
Runs the explicit CI suite using the frozen, reviewed bootstrap wrapper.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = Split-Path -Parent $PSScriptRoot
$pin = '0538f453668678529bba597e742a222514f0f57a'
$wrapperFiles = @('PowerShellVerification.psd1', 'PowerShellVerification.psm1', 'PesterWorker.ps1')
& git -C $root diff --quiet $pin -- @wrapperFiles
if ($LASTEXITCODE -ne 0) { throw 'The bootstrap wrapper did not match its reviewed revision.' }
Import-Module (Join-Path $root 'PowerShellVerification.psd1') -Force -ErrorAction Stop

$tests = @(
    'Tests/Core/Selection.Tests.ps1'
    'Tests/Core/Process.Tests.ps1'
    'Tests/Core/Installation.Tests.ps1'
    'Tests/Core/Package.Tests.ps1'
    'Tests/Adapters/Pester/Pester.Tests.ps1'
    'Tests/Adapters/Pester/Legacy.Tests.ps1'
    'Tests/Adapters/NodeTest/NodeTest.Tests.ps1'
    'Tests/Adapters/PythonUnittest/PythonUnittest.Tests.ps1'
)
$raw = Invoke-PesterVerification -ProjectRoot $root -TestPath $tests
$code = $LASTEXITCODE
try {
    $result = $raw | ConvertFrom-Json -AsHashtable
    if ($result.exitCode -ne $code) { throw 'Wrapper result does not match its exit code.' }
    if ($code -eq 0 -and ($result.outcome -cne 'passed' -or $result.counts.passed -lt 1 -or
        $result.counts.passed -ne $result.counts.discovered -or $result.counts.failed -ne 0 -or
        $result.counts.skipped -ne 0 -or $result.counts.notRun -ne 0)) {
        throw 'CI requires all selected tests to execute and pass.'
    }
}
catch {
    $diagnostic = $_.Exception.Message
    @{ outcome = 'execution-error'; exitCode = 2; counts = $null; diagnostic = $diagnostic } | ConvertTo-Json -Compress
    exit 2
}
$raw
exit $code
