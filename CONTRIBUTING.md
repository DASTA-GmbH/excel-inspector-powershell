# Testing and releasing

Use fictional inputs only. Read the installation steps in README.md first. Run the following in a fresh checkout with PowerShell 7.4+, PSResourceGet 1.1.1 or later and an active Python virtual environment. The build expects an empty or absent out/ directory.

```powershell
python -m pip install --only-binary=:all: --require-hashes -r requirements.txt
Install-PSResource PSScriptAnalyzer -Version 1.25.0 -Repository PSGallery -TrustRepository -Scope CurrentUser
Import-Module PSScriptAnalyzer -RequiredVersion 1.25.0
./tests/Test-Module.ps1
./scripts/Build.ps1
python -m unittest discover -s tests -p 'test_*.py' -v
```

Build.ps1 compresses the module, checks the package contents and project links, publishes to a temporary local directory and tests the restored module. The temporary repository registration is removed on exit. The ZIP also includes examples, two guides and pinned Python requirements. Its bytes are reproducible. PSResourceGet timestamps and internal package metadata can vary. The Gallery upload uses the exact NuGet package tested in its own run.

## Initial release

1. Restrict the GitHub environment `powershell-gallery` to the main branch. Keep the release variable unset by default. Pull requests, pushes and manual check runs only test and package.
2. Run the PowerShell Gallery workflow on main in check mode. Inspect the results from Windows and Linux. Download the artifact. Attach the unwrapped DastaExcelInspector-0.1.0.zip to the GitHub release v0.1.0 at that tested commit. Publish the English and German instructions with the PowerShell section.
3. Store the package-scoped Gallery key as an environment secret named PSGALLERY_API_KEY. Set the repository variable PSGALLERY_RELEASE_SHA to the approved 40-character commit. For one publication, dispatch a fresh workflow on main with mode publish, version 0.1.0 and confirmation `DastaExcelInspector 0.1.0`.
4. The publication gate checks the branch, tag, released ZIP, documentation, package availability, destination and artifact checksum. Remove the release variable after the run, including failed or cancelled runs. Revoke the initial key after use. Inspect the Gallery version and download before considering any retry. The workflow never retries an upload.
5. This version deliberately checks that no package with this name exists. For later versions, update the version, release notes, project links, examples and tests, then replace the first-publication availability check with an ownership check for the existing package and a duplicate check for the proposed version. Use a narrower update-only key.
