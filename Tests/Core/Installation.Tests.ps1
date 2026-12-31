Describe 'Installed unified module' {
    It 'imports by name outside the checkout and executes a Pester consumer' {
        $moduleRoot = Join-Path $TestDrive 'modules'
        $versionRoot = Join-Path $moduleRoot 'ProjectVerification/0.1.0'
        $null = New-Item -ItemType Directory -Path $versionRoot
        Copy-Item -Path (Join-Path $PSScriptRoot '../../Source/ProjectVerification/*') -Destination $versionRoot -Recurse
        $consumer = Join-Path $TestDrive 'consumer with spaces'
        $null = New-Item -ItemType Directory -Path $consumer
        Set-Content -LiteralPath (Join-Path $consumer 'Sample.Tests.ps1') -Value "Describe 'consumer' { It 'passes' { 1 | Should -Be 1 } }"

        $prior = $env:PSModulePath
        $binary = if ($IsWindows) { 'pwsh.exe' } else { 'pwsh' }
        try {
            $env:PSModulePath = $moduleRoot + [IO.Path]::PathSeparator + $prior
            $raw = & (Join-Path $PSHOME $binary) -NoProfile -NonInteractive -CommandWithArgs '
                Set-Location -LiteralPath $args[0]
                Import-Module ProjectVerification -RequiredVersion 0.1.0 -ErrorAction Stop
                $module = Get-Module ProjectVerification
                if ($module.ModuleBase -ne $args[1] -or $module.ExportedFunctions.Count -ne 2 -or
                    !$module.ExportedFunctions.ContainsKey("Measure-ProjectVerificationHistory")) { exit 19 }
                Invoke-ProjectVerification -ProjectRoot $PWD.Path -TestPath ./Sample.Tests.ps1
                exit $LASTEXITCODE
            ' $consumer $versionRoot
            $code = $LASTEXITCODE
        }
        finally { $env:PSModulePath = $prior }

        $code | Should -Be 0
        $result = $raw | ConvertFrom-Json
        $result.outcome | Should -Be 'passed'
        $result.resolution | Should -Be 'inferred'
        $result.counts.passed | Should -Be 1
    }
}
