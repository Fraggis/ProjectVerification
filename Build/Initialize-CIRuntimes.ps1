<#
.SYNOPSIS
Expands the pinned Windows CI runtimes into a fresh, runner-owned directory.
Does not install applications or modify the user or system module paths.
#>
[CmdletBinding()]
param([Parameter(Mandatory)] [string]$Destination)

$ErrorActionPreference = 'Stop'
$directory = (New-Item -ItemType Directory -Path $Destination).FullName
$dependencies = @(
    @{
        Name = 'PowerShell.zip'
        Uri = 'https://github.com/PowerShell/PowerShell/releases/download/v7.7.1/PowerShell-7.7.1-win-x64.zip'
        Hash = '8f4c3878c8da9a5a599c23294fd585ab3c4269a4ec140cf18b7904cdca132a48'
        Target = 'PowerShell'
    }
    @{
        Name = 'Pester.zip'
        Uri = 'https://cdn.powershellgallery.com/packages/pester.6.2.0.nupkg'
        Hash = 'e6ac7418d4f12500269aaca58ae56cf1caafbbf1afa2cec334e289d1cf50a239'
        Target = 'Modules/Pester/6.2.0'
    }
)
foreach ($dependency in $dependencies) {
    $archive = Join-Path $directory $dependency.Name
    Invoke-WebRequest -Uri $dependency.Uri -OutFile $archive -TimeoutSec 120
    if ((Get-FileHash -LiteralPath $archive -Algorithm SHA256).Hash -ine $dependency.Hash) {
        throw "CI dependency checksum mismatch: $($dependency.Name)"
    }
    Expand-Archive -LiteralPath $archive -DestinationPath (Join-Path $directory $dependency.Target)
    Remove-Item -LiteralPath $archive
}
[pscustomobject]@{
    PowerShell = Join-Path $directory 'PowerShell/pwsh.exe'
    Modules = Join-Path $directory 'Modules'
}
