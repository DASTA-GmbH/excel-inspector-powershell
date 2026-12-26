@{
    RootModule = 'DastaExcelInspector.psm1'
    ModuleVersion = '0.1.0'
    GUID = '7db71fd0-9161-40cb-bcad-f3e658c46faa'
    Author = 'DASTA GmbH'
    CompanyName = 'DASTA GmbH'
    Copyright = 'Copyright 2026 DASTA GmbH. Apache-2.0.'
    Description = 'Check local XLSX exports for hidden sheets, columns, rows and cell notes. Returns per-file counts and incomplete checks. Requires Python 3.10+ and dasta-excel-inspector 0.1.0.'
    PowerShellVersion = '7.4'
    CompatiblePSEditions = @('Core')
    FunctionsToExport = @('Test-DastaExcelExport')
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()
    PrivateData = @{
        PSData = @{
            Tags = @('Excel','XLSX','ERP','Reporting','Windows','Linux','PSEdition_Core')
            ProjectUri = 'https://www.dasta-gmbh.de/en/insights/excel-inspector/#powershell'
            LicenseUri = 'https://github.com/DASTA-GmbH/excel-inspector-powershell/blob/v0.1.0/LICENSE'
            ReleaseNotes = 'Initial release. Run Get-Help Test-DastaExcelExport -Full for requirements, examples and limitations.'
        }
    }
}
