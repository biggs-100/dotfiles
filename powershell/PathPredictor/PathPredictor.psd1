@{
    ModuleVersion        = '0.2.0'
    GUID                 = 'a3d1c8f2-5b67-4e90-9c2a-8d4f1e6b3c57'
    Author               = 'bfish'
    Description          = 'PSReadLine predictor that suggests sub-directory names for a bare path prefix.'
    PowerShellVersion    = '7.2'
    CompatiblePSEditions = @('Core')
    NestedModules        = @('PathPredictor.dll')
    FunctionsToExport    = @()
    CmdletsToExport      = @()
    VariablesToExport    = @()
    AliasesToExport      = @()
    PrivateData          = @{ PSData = @{ Tags = @('Prediction', 'PSReadLine', 'Path') } }
}
