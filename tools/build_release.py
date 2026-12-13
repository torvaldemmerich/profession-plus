r"""Build the release zip players download: dist/ProfessionPlus-<version>.zip.

Usage: python -I tools/build_release.py
The zip holds one folder, ProfessionPlus/, so players extract it straight into Interface\AddOns.
The version comes from ProfessionPlus/ProfessionPlus.toc and must match ns.version in Core.lua.
"""
import re
import sys
import zipfile
from pathlib import Path

root = Path(__file__).resolve().parent.parent
addon = root / "ProfessionPlus"
toc = (addon / "ProfessionPlus.toc").read_text(encoding="utf-8")
version = re.search(r"^## Version:\s*(\S+)", toc, re.M).group(1)
core = (addon / "Core.lua").read_text(encoding="utf-8")
if f'ns.version = "{version}"' not in core:
    sys.exit(f"Core.lua's ns.version does not match the .toc version {version}")

dist = root / "dist"
dist.mkdir(exist_ok=True)
out = dist / f"ProfessionPlus-{version}.zip"
files = sorted(p for p in addon.rglob("*") if p.is_file())
with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for path in files:
        z.write(path, "ProfessionPlus/" + path.relative_to(addon).as_posix())
print(f"{out} ({len(files)} files, {out.stat().st_size // 1024} KB)")
