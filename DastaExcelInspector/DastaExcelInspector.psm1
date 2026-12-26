# SPDX-License-Identifier: Apache-2.0
Set-StrictMode -Version Latest

function Get-InspectionResult {
    param([string]$File, [string]$Reason, [Nullable[int]]$Count)
    $state = if ($Reason) { 'Incomplete' } elseif ($Count -gt 0) { 'Findings' } else { 'NoFindings' }
    [pscustomobject][ordered]@{
        File         = $File
        Status       = $state
        FindingCount = $Count
        Reason       = $Reason
    }
}

function Invoke-WorkbookCheck {
    param([string]$File, [string]$PythonPath)
    # Isolate imports from the workbook directory and user site. The child
    # returns only a count, never locations, workbook data or diagnostics.
    $program = @'
import sys, os, stat
from importlib.metadata import version
if sys.version_info < (3,10) or version("dasta-excel-inspector") != "0.1.0":
    sys.exit(3)
from dasta_excel_inspector import inspect_xlsx, UnsupportedWorkbook
path = sys.argv[1]
try:
    if not stat.S_ISREG(os.lstat(path).st_mode):
        sys.exit(2)
    report = inspect_xlsx(path)
except (OSError, UnsupportedWorkbook):
    sys.exit(2)
if not isinstance(report["findings"], list) or report["sheets"] < 1:
    sys.exit(4)
print(len(report["findings"]))
'@
    $process = [System.Diagnostics.Process]::new()
    try {
        $start = $process.StartInfo
        $start.FileName = $PythonPath
        $start.UseShellExecute = $false
        $start.CreateNoWindow = $true
        $start.RedirectStandardOutput = $true
        $start.RedirectStandardError = $true
        foreach ($arg in @('-I','-B','-c',$program,$File)) { $start.ArgumentList.Add($arg) }
        $null = $process.Start()
        $stdout = $process.StandardOutput.ReadToEndAsync()
        $stderr = $process.StandardError.ReadToEndAsync()
        if (-not $process.WaitForExit(30000)) {
            $process.Kill($true)
            return Get-InspectionResult $File 'Timeout'
        }
        $null = $stderr.GetAwaiter().GetResult()
        $value = $stdout.GetAwaiter().GetResult().Trim()
        if ($process.ExitCode -eq 2) { return Get-InspectionResult $File 'Workbook' }
        if ($process.ExitCode -ne 0 -or $value -notmatch '^[0-9]+$') {
            return Get-InspectionResult $File 'Inspector'
        }
        Get-InspectionResult -File $File -Reason '' -Count ([int]$value)
    } catch {
        Get-InspectionResult $File 'Inspector'
    } finally {
        $process.Dispose()
    }
}

function Test-DastaExcelExport {
<#
.SYNOPSIS
Checks a local XLSX file or folder for hidden sheets, columns, rows and cell notes.
.DESCRIPTION
Requires PowerShell 7.4+ and Python 3.10+ with dasta-excel-inspector==0.1.0
installed in a virtual environment. No Excel installation is needed.
Returns one object per workbook with File, Status, FindingCount and Reason.
Findings means at least one match. NoFindings covers only the four checks.
Incomplete means manual review is required. A missing input, an empty
selection or a skipped directory can produce a path-level Incomplete result.
Paths may be sensitive. This check never authorizes release of a workbook.
.PARAMETER Path
Literal filesystem path to one .xlsx file or a directory. Includes hidden files.
Use a trusted local folder. Reparse points are not followed.
.PARAMETER PythonPath
Python executable path or command name. Defaults to python. Use a virtual
environment interpreter because isolated mode ignores user site packages.
.PARAMETER Recurse
Include subdirectories. Directory links are reported as Incomplete.
.EXAMPLE
Test-DastaExcelExport -Path './exports' -PythonPath './.venv/Scripts/python.exe'
.EXAMPLE
Test-DastaExcelExport -Path './exports' -Recurse | Where-Object Status -ne NoFindings
.OUTPUTS
System.Management.Automation.PSCustomObject
.LINK
https://www.dasta-gmbh.de/en/insights/excel-inspector/#powershell
#>
    [CmdletBinding()]
    [OutputType([pscustomobject])]
    param(
        [Parameter(Mandatory, Position=0)][ValidateNotNullOrEmpty()][string]$Path,
        [ValidateNotNullOrEmpty()][string]$PythonPath = 'python',
        [switch]$Recurse
    )
    try {
        $provider = $drive = $null
        $full = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
            $Path, [ref]$provider, [ref]$drive)
        if ($provider.Name -ne 'FileSystem') { throw 'Filesystem required' }
        $root = Get-Item -LiteralPath $full -Force -ErrorAction Stop
        if ($root -isnot [System.IO.FileSystemInfo]) { throw 'Filesystem required' }
        $parent = if ($root.PSIsContainer) { $root.Parent } else { $root.Directory }
        while ($parent) {
            if ($parent.Attributes -band [IO.FileAttributes]::ReparsePoint) {
                return Get-InspectionResult $full 'Link'
            }
            $parent = $parent.Parent
        }
    } catch {
        return Get-InspectionResult $Path 'Path'
    }
    try {
        if ([IO.Path]::IsPathRooted($PythonPath) -or $PythonPath -match '[/\\]') {
            $exe = (Get-Item -LiteralPath $PythonPath -ErrorAction Stop).FullName
        } else {
            if ([Management.Automation.WildcardPattern]::ContainsWildcardCharacters($PythonPath)) { throw 'Literal executable required' }
            $exe = (Get-Command -Name $PythonPath -CommandType Application -ErrorAction Stop | Select-Object -First 1).Source
        }
    } catch {
        $exe = $null
    }
    $queue = [Collections.Generic.Queue[IO.FileSystemInfo]]::new()
    $queue.Enqueue($root)
    $reported = $false
    while ($queue.Count) {
        $item = $queue.Dequeue()
        $name = $item.FullName
        if ($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {
            $reported = $true
            Get-InspectionResult $name 'Link'
        } elseif ($item.PSIsContainer) {
            try {
                $children = Get-ChildItem -LiteralPath $name -Force -ErrorAction Stop
                foreach ($entry in $children) {
                    if ($entry.PSIsContainer) {
                        if ($Recurse) { $queue.Enqueue($entry) }
                    } elseif ($entry.Extension -eq '.xlsx') {
                        $queue.Enqueue($entry)
                    }
                }
            } catch {
                $reported = $true
                Get-InspectionResult $name 'Path'
            }
        } else {
            $reported = $true
            if ($item.Extension -ne '.xlsx') { Get-InspectionResult $name 'Extension' }
            elseif (-not $exe) { Get-InspectionResult $name 'Inspector' }
            else { Invoke-WorkbookCheck $name $exe }
        }
    }
    if (-not $reported) { Get-InspectionResult $full 'Empty' }
}
Export-ModuleMember -Function Test-DastaExcelExport
