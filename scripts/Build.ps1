#Requires -Version 7.4
[CmdletBinding()]
param([string]$Version = '0.1.0')
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest
$root = Split-Path $PSScriptRoot
$module = "$root/DastaExcelInspector"
$meta = Test-ModuleManifest -Path "$module/DastaExcelInspector.psd1"
if ($meta.Version.ToString() -cne $Version) { throw 'Unexpected module version' }
$issues = @(Invoke-ScriptAnalyzer -Path $module -Recurse -Severity Warning,Error)
if ($issues.Count) { $issues | Format-List; throw 'Module analysis failed' }
$out = "$root/out"
$null = [IO.Directory]::CreateDirectory($out)
if ((Get-ChildItem -LiteralPath $out -Force | Measure-Object).Count) { throw 'Use an empty out directory' }
Compress-PSResource -Path $module -DestinationPath $out
$pkg = "$out/DastaExcelInspector.$Version.nupkg"
& python -I "$PSScriptRoot/archive.py" $Version
if ($LASTEXITCODE) { throw 'Archive validation failed' }
# Exercise a real local repository. No gallery account or API key is used.
$tmp = Join-Path ([IO.Path]::GetTempPath()) ([guid]::NewGuid().ToString())
$repoName = 'Local' + [guid]::NewGuid().ToString('N')
$null = [IO.Directory]::CreateDirectory("$tmp/feed")
$null = [IO.Directory]::CreateDirectory("$tmp/installed")
try {
    Register-PSResourceRepository -Name $repoName -Uri "$tmp/feed" -Trusted
    try {
        Publish-PSResource -NupkgPath $pkg -Repository $repoName
        Save-PSResource -Name DastaExcelInspector -Version $Version -Repository $repoName -Path "$tmp/installed" -Quiet
        & "$root/tests/Test-Module.ps1" -Manifest "$tmp/installed/DastaExcelInspector/$Version/DastaExcelInspector.psd1"
    } finally { Unregister-PSResourceRepository -Name $repoName }
} finally { [IO.Directory]::Delete($tmp,$true) }
Get-FileHash -LiteralPath $pkg -Algorithm SHA256
