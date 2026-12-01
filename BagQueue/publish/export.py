"""Copies Bag Queue's committed files into bag-queue/, the folder of its public repository.

From the repo root: python BagQueue/publish/export.py

bag-queue/ has its own git history, which this repo ignores. Edits belong here; commit the result in bag-queue/.
"""
import shutil
import subprocess
from pathlib import Path

REPO_FOLDER = Path(__file__).resolve().parents[2]
PUBLIC_FOLDER = REPO_FOLDER / "bag-queue"
# The addon with its tests, and the zip builder those tests import, at the same paths so they run unchanged there.
PUBLISHED_PATHS = ("BagQueue", "tools/package_addon.py")
# GitHub shows these from the repository's root.
ROOT_COPIES = {"BagQueue/README.md": "README.md", "BagQueue/LICENSE.txt": "LICENSE"}

if __name__ == "__main__":
    PUBLIC_FOLDER.mkdir(exist_ok=True)
    for entry in PUBLIC_FOLDER.iterdir():
        if entry.name != ".git":
            shutil.rmtree(entry) if entry.is_dir() else entry.unlink()
    archive = subprocess.run(["git", "-c", "core.autocrlf=false", "archive", "--format=tar", "HEAD", "--",
                              *PUBLISHED_PATHS], cwd=REPO_FOLDER, capture_output=True, check=True).stdout
    subprocess.run(["tar", "-x", "-f", "-"], cwd=PUBLIC_FOLDER, input=archive, check=True)
    for source, target in ROOT_COPIES.items():
        if source == "BagQueue/README.md":
            text = (PUBLIC_FOLDER / source).read_text(encoding="utf-8")
            (PUBLIC_FOLDER / target).write_text(text.replace("](publish/", "](BagQueue/publish/"), encoding="utf-8")
        else:
            shutil.copyfile(PUBLIC_FOLDER / source, PUBLIC_FOLDER / target)
    (PUBLIC_FOLDER / ".gitignore").write_bytes(b"dist/\n__pycache__/\n")
    print(f"Wrote {PUBLIC_FOLDER}. Commit the files there.")
