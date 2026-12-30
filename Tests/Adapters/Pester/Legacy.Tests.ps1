Describe 'Legacy Pester installation contract' {
    It 'preserves existing acceptance scenarios through the original module' {
        & (Join-Path $PSScriptRoot '../../Test-PesterVerification.ps1') 6>$null
    }
}
