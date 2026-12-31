@{
    RootModule = 'ProjectVerification.psm1'
    ModuleVersion = '0.1.0'
    GUID = '5f4019c6-d2ea-496c-afa1-06e82cddf4e3'
    PowerShellVersion = '7.7.1'
    CompatiblePSEditions = @('Core')
    Description = 'Runs explicitly selected native tests and emits compact verification evidence.'
    FileList = @(
        'ProjectVerification.psd1'
        'ProjectVerification.psm1'
        'Public/Invoke-ProjectVerification.ps1'
        'Public/Measure-ProjectVerificationHistory.ps1'
        'Private/Process.ps1'
        'Private/ProcessWorker.ps1'
        'Private/Result.ps1'
        'Private/Selection.ps1'
        'Private/VerificationProcessScope.cs'
        'Adapters/NodeTest/NodeReporter.cjs'
        'Adapters/NodeTest/NodeTest.ps1'
        'Adapters/Pester/Pester.ps1'
        'Adapters/Pester/PesterWorker.ps1'
        'Adapters/PythonUnittest/PythonUnittest.ps1'
        'Adapters/PythonUnittest/PythonUnittest.py'
    )
    FunctionsToExport = @('Invoke-ProjectVerification', 'Measure-ProjectVerificationHistory')
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()
}
