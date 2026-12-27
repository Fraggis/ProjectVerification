#Requires -Version 7.7.1
<#
.SYNOPSIS
Builds a versioned module ZIP and reports its SHA-256 without publishing it.
.PARAMETER OutputDirectory
An existing filesystem directory. An existing package is not replaced.
#>
[CmdletBinding(SupportsShouldProcess)]
param([Parameter(Mandatory)] [string]$OutputDirectory)

$ErrorActionPreference = 'Stop'
function Get-PackageFile($Root, $RelativePath) {
    $current = $Root
    foreach ($segment in $RelativePath.Split('/')) {
        $current = Join-Path $current $segment
        $item = Get-Item -LiteralPath $current -Force
        if ($item.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)) {
            throw "Package source must not contain a link or reparse point: $RelativePath"
        }
    }
    if ($item -isnot [IO.FileInfo]) { throw "Package entry must be a regular file: $RelativePath" }
    $item.FullName
}

$output = Get-Item -LiteralPath $OutputDirectory
if ($output -isnot [IO.DirectoryInfo]) { throw 'OutputDirectory must be an existing filesystem directory.' }
$root = Split-Path -Parent $PSScriptRoot
$source = 'Source/ProjectVerification'
$manifest = Import-PowerShellDataFile -LiteralPath (Get-PackageFile $root "$source/ProjectVerification.psd1")
$version = [version]$manifest.ModuleVersion
$name = "ProjectVerification-$version.zip"
$destination = Join-Path $output.FullName $name
if (Test-Path -LiteralPath $destination) { throw "Package already exists: $name" }

$files = [Collections.Generic.Dictionary[string,string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($path in $manifest.FileList) {
    if ($path -cnotmatch '^[A-Za-z0-9_-]+(?:/[A-Za-z0-9_-]+)*/[A-Za-z0-9_.-]+$|^[A-Za-z0-9_-]+\.[A-Za-z0-9]+$') {
        throw "Invalid package path: $path"
    }
    $files.Add($path, (Get-PackageFile $root "$source/$path"))
}
$files.Add('LICENSE', (Get-PackageFile $root 'LICENSE'))
$paths = [string[]]$files.Keys
[Array]::Sort($paths, [StringComparer]::Ordinal)
if (!$PSCmdlet.ShouldProcess($destination, 'Build module ZIP')) { return }
$timestamp = [DateTimeOffset]::new(2000, 1, 1, 0, 0, 0, [TimeSpan]::Zero)
$temporary = Join-Path $output.FullName ('.projectverification-' + [guid]::NewGuid().ToString('N') + '.tmp')
$created = $false
try {
    $stream = [IO.File]::Open($temporary, 'CreateNew', 'Write', 'None')
    $created = $true
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream, [IO.Compression.ZipArchiveMode]::Create, $true)
        try {
            foreach ($path in $paths) {
                $entry = $zip.CreateEntry("ProjectVerification/$version/$path", 'Optimal')
                $entry.LastWriteTime = $timestamp
                $entry.ExternalAttributes = 0
                $file = [IO.File]::OpenRead($files[$path])
                try {
                    $entryStream = $entry.Open()
                    try { $file.CopyTo($entryStream) }
                    finally { $entryStream.Dispose() }
                }
                finally { $file.Dispose() }
            }
        }
        finally { $zip.Dispose() }
    }
    finally { $stream.Dispose() }
    $digest = (Get-FileHash -LiteralPath $temporary -Algorithm SHA256).Hash.ToLowerInvariant()
    [IO.File]::Move($temporary, $destination)
}
finally {
    if ($created -and [IO.File]::Exists($temporary)) { [IO.File]::Delete($temporary) }
}

[pscustomobject]@{ Path = $destination; Version = $version.ToString(); Sha256 = $digest; FileCount = $paths.Count }
