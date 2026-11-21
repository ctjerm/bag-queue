"""Builds the zip players install a self-contained addon from. From the repo root:
    python tools/package_addon.py <AddonFolder>, such as LiveMap
"""
import re
import sys
import zipfile
from pathlib import Path

REPO_FOLDER = Path(__file__).resolve().parents[1]
DIST_FOLDER = REPO_FOLDER / "dist"
# Players get what the game loads and their guide; tests, store-page art and this script stay here.
LEFT_OUT = {"tools", "publish", "__pycache__"}


def addon_version(toc_text: str) -> str:
    match = re.search(r"^## Version:\s*(\S+)\s*$", toc_text, re.MULTILINE)
    if not match:
        raise ValueError(f"expected a '## Version: <number>' line in the .toc, got:\n{toc_text}")
    return match.group(1)


# The zip holds one folder named like the addon, so players drag that folder into AddOns.
def package(addon_folder: Path, dist_folder: Path) -> Path:
    toc = (addon_folder / f"{addon_folder.name}.toc").read_text(encoding="utf-8")
    dist_folder.mkdir(parents=True, exist_ok=True)
    zip_path = dist_folder / f"{addon_folder.name}-{addon_version(toc)}.zip"
    with zipfile.ZipFile(zip_path, "w", zipfile.ZIP_DEFLATED) as archive:
        for path in sorted(addon_folder.rglob("*")):
            relative = path.relative_to(addon_folder)
            if path.is_file() and relative.parts[0] not in LEFT_OUT:
                archive.write(path, f"{addon_folder.name}/{relative.as_posix()}")
    return zip_path


if __name__ == "__main__":
    if len(sys.argv) != 2:
        raise SystemExit(f"usage: python tools/package_addon.py <AddonFolder>, such as LiveMap; got {sys.argv[1:]}")
    print(f"Wrote {package(REPO_FOLDER / sys.argv[1], DIST_FOLDER)}")
