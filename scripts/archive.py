"""Verify module files and build a reproducible installation ZIP."""
from pathlib import Path
import sys
import hashlib
from zipfile import ZipFile, ZipInfo
from xml.etree import ElementTree

root = Path(__file__).resolve().parents[1]
out = root / "out"
module = "DastaExcelInspector"
version = sys.argv[1]
sources = ["DastaExcelInspector.psd1", "DastaExcelInspector.psm1", "LICENSE"]
pkg = out / f"{module}.{version}.nupkg"
bundle = out / f"{module}-{version}.zip"


def check(ok, message):
    if not ok:
        raise SystemExit(message)


with ZipFile(pkg) as archive:
    spec = module + ".nuspec"
    names = archive.namelist()
    check(len(names) == len(set(names)) == 7, "Unexpected file count")
    for item in names:
        check(item in sources + [spec, "_rels/.rels", "[Content_Types].xml"] or
              (item.startswith("package/services/metadata/core-properties/") and
               item.endswith(".psmdcp") and ".." not in item), "Unexpected file")
    for name in sources:
        check(archive.read(name) == (root / module / name).read_bytes(), name)
    meta = ElementTree.fromstring(archive.read(spec)).find("{*}metadata")
    for key, value in {
        "id": module, "version": version, "authors": "DASTA GmbH",
        "projectUrl": "https://www.dasta-gmbh.de/en/insights/excel-inspector/#powershell",
        "licenseUrl": f"https://github.com/DASTA-GmbH/excel-inspector-powershell/blob/v{version}/LICENSE",
    }.items():
        check(meta.findtext("{*}" + key) == value, key)

files = [f"{module}/{name}" for name in sources] + [
    "examples/example.xlsx", "examples/values.xlsx", "README.md",
    "README.de.md", "requirements.txt", "LICENSE"]
with ZipFile(bundle, "x") as archive:
    for name in sorted(files):
        entry = ZipInfo(name, (2026, 12, 26, 0, 0, 0))
        entry.create_system = 3
        entry.external_attr = 0o100644 << 16
        archive.writestr(entry, (root / name).read_bytes())
with ZipFile(bundle) as archive:
    for name in files:
        check(archive.read(name) == (root / name).read_bytes(), name)
with (out / "SHA256SUMS").open("w", encoding="ascii", newline="\n") as sums:
    for file in (bundle, pkg):
        print(hashlib.sha256(file.read_bytes()).hexdigest(), file.name, sep="  ", file=sums)
