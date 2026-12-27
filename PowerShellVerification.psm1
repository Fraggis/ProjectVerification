function Invoke-PesterVerification {
    <#
    .SYNOPSIS
    Runs selected Pester files in an isolated sequential process.
    .PARAMETER ProjectRoot
    Consuming project root; temporary diagnostics must be outside this directory.
    .PARAMETER TestPath
    Literal paths to individual test files, absolute or relative to ProjectRoot.
    .OUTPUTS
    System.String. Compact JSON; detailed output is retained at logPath.
    .DESCRIPTION
    The native process exit code is available in $LASTEXITCODE: 0 passed, 1 failed,
    2 execution error, 3 blocked. Unexpected nonzero worker exits are preserved.
    .EXAMPLE
    Invoke-PesterVerification -ProjectRoot (Get-Location).Path -TestPath './Tests/Example.Tests.ps1'
    #>
    [CmdletBinding()]
    [OutputType([string])]
    param(
        [Parameter(Mandatory)] [string]$ProjectRoot,
        [string[]]$TestPath = @()
    )
    $executableName = if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' }
    $executable = Join-Path $PSHOME $executableName
    & $executable -NoLogo -NoProfile -NonInteractive -CommandWithArgs '
        & $args[0] -ProjectRoot $args[1] -TestPath @($args | Select-Object -Skip 2)
        exit $LASTEXITCODE
    ' (Join-Path $PSScriptRoot 'PesterWorker.ps1') $ProjectRoot @TestPath
    $global:LASTEXITCODE = $LASTEXITCODE
}
Export-ModuleMember -Function Invoke-PesterVerification
