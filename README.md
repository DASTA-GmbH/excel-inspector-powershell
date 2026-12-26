# DastaExcelInspector

[Deutsch](README.de.md) · [Illustrated guide](https://www.dasta-gmbh.de/en/insights/excel-inspector/#powershell)

Before sending a batch of price lists, check which workbooks need review. The command inspects local XLSX files for hidden sheets, hidden column ranges, hidden rows and cell notes. No Excel installation is needed. It reports paths and counts without cell values or note text. Local paths may themselves be sensitive.

## Try it in an empty working directory

Use PowerShell 7.4 or newer and Python 3.10 or newer. Extract the installation ZIP and open PowerShell in its root. The following commands create a virtual environment and download two pinned packages from PyPI. Use a trusted machine and follow your organisation's rules for downloaded code.

```powershell
if ($IsWindows) {
    python -m venv .venv
    $py = (Resolve-Path ./.venv/Scripts/python.exe).Path
} else {
    python3 -m venv .venv
    $py = (Resolve-Path ./.venv/bin/python).Path
}
& $py -m pip install --require-hashes -r ./requirements.txt
Import-Module ./DastaExcelInspector/DastaExcelInspector.psd1
Test-DastaExcelExport -Path ./examples -PythonPath $py
```

With a Gallery installation, use `Import-Module DastaExcelInspector -RequiredVersion 0.1.0` instead of importing the local manifest. The Gallery package contains only the module and licence. Get the examples and requirements file from the same GitHub release. The Python dependency is required for both installation methods.

| Workbook | Status | FindingCount |
|---|---|---|
| example.xlsx | Findings | 4 |
| values.xlsx | NoFindings | 0 |
| A text file renamed to broken.xlsx | Incomplete | null |

The first sample has a hidden column, a hidden row, a note and a very hidden sheet. For a third result, create a new plain text file with an XLSX extension in a disposable copy. NoFindings covers only the four checks. This tool cannot authorize sharing, inspect all metadata, or remove information.

## Using the results

```powershell
$rows = @(Test-DastaExcelExport -Path ./exports -Recurse -PythonPath $py)
$rows | Where-Object Status -ne 'NoFindings'
```

The path is literal. A directory includes hidden XLSX files at the top level. Use -Recurse for nested directories. Other extensions are skipped in folders. An explicit file with a different extension yields Extension. Incomplete can also mean Path (missing or unreadable), Empty (no selected files), Link (skipped file or directory link), Inspector (check Python, the environment and package version), Timeout (30 seconds per file) or Workbook (unreadable, unsupported, corrupt or above the 10 MiB input limit). Directory errors may add results alongside the files. Use local, trusted, stationary inputs. Network mounts may transfer data independently. A separate isolated Python process runs per workbook. Python's user site is ignored. Large batches take proportionally longer.

[Report a problem](https://github.com/DASTA-GmbH/excel-inspector-powershell/issues) with version numbers and a synthetic example. Keep real customer files and paths private. [Apache-2.0](LICENSE).
