#Requires -Version 7.7.1
<#
.SYNOPSIS
Runs the explicit CI suite with a separately reviewed, immutable module.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$PSNativeCommandUseErrorActionPreference = $false
$root = Split-Path -Parent $PSScriptRoot
$pin = 'e741b3b8a20dedf30cf71868c902c25ef4312939'
$modulePath = 'Source/ProjectVerification'
$tests = @(
    'Tests/Core/Selection.Tests.ps1'
    'Tests/Core/Process.Tests.ps1'
    'Tests/Core/Installation.Tests.ps1'
    'Tests/Core/Package.Tests.ps1'
    'Tests/Adapters/Pester/Pester.Tests.ps1'
    'Tests/Adapters/Pester/PesterTelemetry.Tests.ps1'
    'Tests/Adapters/NodeTest/NodeTest.Tests.ps1'
    'Tests/Adapters/PythonUnittest/PythonUnittest.Tests.ps1'
)

$temp = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath([IO.Path]::GetTempPath()))
$scratch = $null
$code = 2
try {
    $entries = @(& git -C $root ls-tree -r --full-tree $pin -- $modulePath)
    if ($LASTEXITCODE -ne 0 -or $entries.Count -eq 0) { throw 'The reviewed bootstrap tree is unavailable.' }

    $scratch = (New-Item -ItemType Directory -Path (Join-Path $temp "pv-bootstrap-$([guid]::NewGuid().ToString('N'))")).FullName
    $archive = Join-Path $scratch 'source.zip'
    $snapshot = Join-Path $scratch 'snapshot'
    & git -C $root -c core.autocrlf=false archive --format=zip "--output=$archive" $pin -- $modulePath
    if ($LASTEXITCODE -ne 0) { throw 'Could not archive the reviewed bootstrap.' }
    Expand-Archive -LiteralPath $archive -DestinationPath $snapshot

    $files = @(Get-ChildItem -LiteralPath $snapshot -Force -Recurse)
    if (@($files | Where-Object { !$_.PSIsContainer }).Count -ne $entries.Count -or
        @($files | Where-Object { $_.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint) }).Count) {
        throw 'Bootstrap archive contains a link, missing file, or unexpected file.'
    }
    foreach ($entry in $entries) {
        if ($entry -cnotmatch '^100644 blob ([0-9a-f]{40})\t(Source/ProjectVerification/[A-Za-z0-9_.-]+(?:/[A-Za-z0-9_.-]+)*)$') {
            throw 'Bootstrap tree contains an unsupported entry.'
        }
        $expectedBlob = $Matches[1]
        $file = Join-Path $snapshot $Matches[2]
        $blob = & git -C $root hash-object --no-filters -- $file
        if ($LASTEXITCODE -ne 0 -or $blob -cne $expectedBlob) {
            throw 'Bootstrap archive does not match the reviewed Git blobs.'
        }
    }

    $manifest = Join-Path $snapshot "$modulePath/ProjectVerification.psd1"
    $module = Import-Module -Name $manifest -PassThru -ErrorAction Stop
    if ($module.ModuleBase -cne (Split-Path -Parent $manifest) -or $module.Version -ne [version]'0.1.0' -or
        !$module.ExportedCommands.ContainsKey('Invoke-ProjectVerification')) {
        throw 'The verified bootstrap module was not loaded.'
    }

    $selection = @{ ProjectRoot = $root; Framework = 'Pester'; TestPath = $tests; TimeoutSeconds = 300 }
    $raw = & $module.ExportedCommands['Invoke-ProjectVerification'] @selection
    $code = $LASTEXITCODE
    if ($raw -isnot [string]) { throw 'The bootstrap did not return exactly one JSON result.' }
    $result = ConvertFrom-Json -InputObject $raw -AsHashtable -NoEnumerate
    if ($result -isnot [Collections.IDictionary] -or $result.schemaVersion -isnot [long] -or
        $result.schemaVersion -ne 1 -or $result.framework -cne 'Pester' -or
        $result.exitCode -isnot [long] -or $result.exitCode -ne $code) {
        throw 'Invalid Pester result or result exit code did not match.'
    }
    if ($code -eq 0) {
        $counts = $result.counts
        if ($result.outcome -cne 'passed' -or $result.nativeExitCode -isnot [long] -or $result.nativeExitCode -ne 0 -or
            $result.timedOut -isnot [bool] -or $result.timedOut -or
            $counts -isnot [Collections.IDictionary] -or $counts.discovered -isnot [long] -or
            $counts.discovered -lt 1 -or $counts.passed -isnot [long] -or $counts.passed -ne $counts.discovered -or
            $counts.failed -isnot [long] -or $counts.failed -ne 0 -or
            $counts.skipped -isnot [long] -or $counts.skipped -ne 0 -or
            $counts.notRun -isnot [long] -or $counts.notRun -ne 0) {
            throw 'CI requires all selected tests to execute and pass.'
        }
    }
    $raw
}
catch {
    $code = 2
    @{ outcome = 'execution-error'; exitCode = 2; counts = $null; diagnostic = $_.Exception.Message } |
        ConvertTo-Json -Compress
}
finally {
    if ($scratch -and (Resolve-Path -LiteralPath $scratch).ProviderPath -ceq $scratch -and
        (Split-Path -Parent $scratch) -ceq $temp) {
        Remove-Item -LiteralPath $scratch -Recurse -Force
    }
}
exit $code
