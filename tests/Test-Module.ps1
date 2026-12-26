#Requires -Version 7.4
param([string]$Manifest = "$PSScriptRoot/../DastaExcelInspector/DastaExcelInspector.psd1")
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$module = Test-ModuleManifest -Path $Manifest
if ($module.Version -ne '0.1.0' -or $module.ExportedFunctions.Count -ne 1) { throw 'Manifest mismatch' }
Import-Module -Name $Manifest -Force
$python = (Get-Command python -CommandType Application | Select-Object -First 1).Source
$base = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$null = [IO.Directory]::CreateDirectory($base)
$dir = Join-Path $base 'Prüfung [01] & Team'
$null = [IO.Directory]::CreateDirectory("$dir/sub")
$null = [IO.Directory]::CreateDirectory("$base/empty")
$script:passed = 0
function Assert-Result($Row, $State, $Count, $Reason = '') {
    if (@($Row).Count -ne 1 -or $Row.Status -cne $State -or $Row.Reason -cne $Reason -or
        $Row.FindingCount -ne $Count -or ($Row.PSObject.Properties.Name -join ',') -cne 'File,Status,FindingCount,Reason') {
        throw "Expected $State $Count $Reason. Got $($Row | ConvertTo-Json -Compress)"
    }
    $script:passed++
}
try {
    $book = "$dir/Währung [01] & Demo.XLSX"
    [IO.File]::Copy("$PSScriptRoot/../examples/example.xlsx", $book)
    [IO.File]::Copy("$PSScriptRoot/../examples/values.xlsx","$dir/.hidden.xlsx")
    [IO.File]::Copy("$PSScriptRoot/../examples/values.xlsx","$dir/sub/plain.xlsx")
    [IO.File]::WriteAllText("$dir/broken.xlsx",'Private test data')
    [IO.File]::WriteAllText("$dir/skip.csv",'ignored')
    Push-Location -LiteralPath $dir
    try {
        Assert-Result (Test-DastaExcelExport 'Env:broken.xlsx') Incomplete $null Path
        Assert-Result (Test-DastaExcelExport 'function:.hidden.xlsx') Incomplete $null Path
        Assert-Result (Test-DastaExcelExport './.hidden.xlsx') NoFindings 0
    } finally { Pop-Location }
    $hash = (Get-FileHash -LiteralPath $book).Hash
    $rows = @(Test-DastaExcelExport -Path $dir -PythonPath $python)
    if ($rows.Count -ne 3) { throw 'Unexpected selection' }
    Assert-Result ($rows | Where-Object Status -eq Findings) Findings 4
    Assert-Result ($rows | Where-Object Status -eq NoFindings) NoFindings 0
    Assert-Result ($rows | Where-Object Status -eq Incomplete) Incomplete $null Workbook
    if (@(Test-DastaExcelExport $dir -Recurse).Count -ne 4) { throw 'Recursion' }
    Assert-Result (Test-DastaExcelExport $book) Findings 4
    Assert-Result (Test-DastaExcelExport "$base/empty") Incomplete $null Empty
    Assert-Result (Test-DastaExcelExport "$dir/missing.xlsx") Incomplete $null Path
    Assert-Result (Test-DastaExcelExport "$dir/skip.csv") Incomplete $null Extension
    Assert-Result (Test-DastaExcelExport $book -PythonPath "$base/absent") Incomplete $null Inspector
    Assert-Result (Test-DastaExcelExport "$dir/broken.xlsx") Incomplete $null Workbook
    $file = [IO.File]::Create("$dir/oversize.xlsx")
    try { $file.SetLength(10485761) } finally { $file.Dispose() }
    Assert-Result (Test-DastaExcelExport "$dir/oversize.xlsx") Incomplete $null Workbook
    if (-not $IsWindows) {
        $null = [IO.File]::CreateSymbolicLink("$dir/alias.xlsx",$book)
        $null = [IO.Directory]::CreateSymbolicLink("$dir/sub/loop",$dir)
        Assert-Result (Test-DastaExcelExport "$dir/alias.xlsx") Incomplete $null Link
        Assert-Result (Test-DastaExcelExport "$dir/sub/loop/.hidden.xlsx") Incomplete $null Link
        $links = @(Test-DastaExcelExport $dir -Recurse | Where-Object Reason -eq Link)
        if ($links.Count -ne 2) { throw 'Link traversal' }
    }
    if ($hash -ne (Get-FileHash -LiteralPath $book).Hash) { throw 'Input modified' }
    Write-Output "PASS $script:passed result checks, selection, recursion and input integrity. PowerShell $($PSVersionTable.PSVersion)"
} finally {
    [IO.Directory]::Delete($base,$true)
}
