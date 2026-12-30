BeforeAll {
    $manifest = Join-Path $PSScriptRoot '../../Source/ProjectVerification/ProjectVerification.psd1'
    $verificationModule = Import-Module $manifest -Force -PassThru
}

Describe 'Native exit evidence' {
    It 'does not report a supervisor failure as the native exit' {
        $root = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
        $null = New-Item -ItemType Directory -Path $root
        $result = & $verificationModule {
            param($Root)
            $command = @{ Executable = Join-Path $Root 'missing-executable'; Arguments = @() }
            Invoke-VerificationProcess $command $Root (Join-Path $Root 'out.log') (Join-Path $Root 'err.log') 10 -OwnProcessTree
        } $root
        $result.timedOut | Should -BeFalse
        $result.exitCode | Should -BeNullOrEmpty
        $result.executionError | Should -Match 'without a reconciled native exit receipt'
    }
}
