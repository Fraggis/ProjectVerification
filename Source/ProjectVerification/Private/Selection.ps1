$script:verificationFrameworks = @('Pester', 'PythonUnittest', 'NodeTest', 'Mocha')
$script:nodeTestName = '\.test\.(?:js|cjs|mjs)$'

function Resolve-VerificationFramework($Root, $Requested, $Files, $Discovery) {
    if ($null -ne $Requested) {
        $name = $script:verificationFrameworks -eq $Requested
        if (!$name) { throw 'Specify Pester, PythonUnittest, NodeTest, or Mocha using -Framework.' }
        return @{ name = $name[0]; method = 'explicit' }
    }

    $configuration = Join-Path $Root '.project-verification.json'
    if (Test-Path -LiteralPath $configuration) {
        try { $data = Read-VerificationJson $configuration }
        catch { throw 'Invalid .project-verification.json; repair it or supply -Framework.' }
        if ($data.Count -ne 1 -or $data.framework -isnot [string] -or
            $data.framework -notin $script:verificationFrameworks) {
            throw 'Invalid .project-verification.json; supply one supported framework or use -Framework.'
        }
        return @{ name = ($script:verificationFrameworks -eq $data.framework)[0]; method = 'configuration' }
    }
    if ($Discovery) { return @{ name = 'PythonUnittest'; method = 'inferred' } }

    $pesterCount = @($Files -like '*.Tests.ps1').Count
    $nodeCount = @($Files -match $script:nodeTestName).Count
    $nativeNode = $false
    if ($nodeCount) {
        $package = Join-Path $Root 'package.json'
        if (Test-Path -LiteralPath $package -PathType Leaf) {
            try {
                $scripts = (Read-VerificationJson $package).scripts
                $nativeNode = $scripts -is [System.Collections.IDictionary] -and
                    $scripts.test -is [string] -and $scripts.test -ceq 'node --test'
            }
            catch { $nativeNode = $false }
        }
    }
    if ($pesterCount -and $nativeNode) { throw 'Conflicting Pester and Node evidence; select one framework and use -Framework.' }
    if ($pesterCount -eq $Files.Count) { return @{ name = 'Pester'; method = 'inferred' } }
    if ($nativeNode -and $nodeCount -eq $Files.Count) { return @{ name = 'NodeTest'; method = 'inferred' } }
    if ($pesterCount -or $nativeNode) { throw 'Ambiguous test selection; select one framework and use -Framework.' }
    throw 'No unambiguous framework evidence; specify -Framework for the selected tests.'
}

function Get-VerificationSelection($Root, $TestPath, $DiscoverPath) {
    if ([bool]$TestPath.Count -eq [bool]$DiscoverPath) {
        throw 'Supply either literal -TestPath files or one -DiscoverPath directory.'
    }
    $files = [Collections.Generic.List[string]]::new()
    $comparer = if ($IsWindows) { [StringComparer]::OrdinalIgnoreCase } else { [StringComparer]::Ordinal }
    $seen = [Collections.Generic.HashSet[string]]::new($comparer)
    foreach ($path in $TestPath) {
        $item = Get-Item -LiteralPath ([IO.Path]::GetFullPath($path, $Root))
        if ($item -isnot [IO.FileInfo] -or !$seen.Add($item.FullName)) {
            throw 'TestPath must contain unique existing filesystem files.'
        }
        $files.Add($item.FullName)
    }
    $directory = if ($DiscoverPath) {
        $item = Get-Item -LiteralPath ([IO.Path]::GetFullPath($DiscoverPath, $Root))
        if ($item -isnot [IO.DirectoryInfo]) { throw 'DiscoverPath must be an existing filesystem directory.' }
        $item.FullName
    }
    @{ Files = $files.ToArray(); Directory = $directory }
}
