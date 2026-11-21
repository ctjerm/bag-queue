"""Tests building Bag Queue's CurseForge zip. From the repo root: python BagQueue/tools/test_package.py"""
import re
import sys
import tempfile
import unittest
import zipfile
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[2] / "tools"))
from package_addon import addon_version, package

ADDON_FOLDER = Path(__file__).resolve().parents[1]
TOC = (ADDON_FOLDER / "BagQueue.toc").read_text(encoding="utf-8")


class PackageTests(unittest.TestCase):
    def setUp(self):
        # Inside tools/, which the zip leaves out, and on this drive rather than C:.
        self.dist = tempfile.TemporaryDirectory(dir=Path(__file__).parent)
        self.zip_path = package(ADDON_FOLDER, Path(self.dist.name))
        with zipfile.ZipFile(self.zip_path) as archive:
            self.names = set(archive.namelist())

    def tearDown(self):
        self.dist.cleanup()

    def test_the_zip_is_named_after_the_version(self):
        self.assertEqual(self.zip_path.name, f"BagQueue-{addon_version(TOC)}.zip")

    def test_the_zip_holds_one_bagqueue_folder_with_its_documents(self):
        self.assertTrue(all(name.startswith("BagQueue/") for name in self.names))
        self.assertTrue({"BagQueue/BagQueue.toc", "BagQueue/README.md", "BagQueue/LICENSE.txt"} <= self.names)

    def test_the_zip_holds_exactly_the_files_the_toc_loads(self):
        loaded = {"BagQueue/" + file for file in re.findall(r"^([^#\s].*\.lua)\s*$", TOC, re.MULTILINE)}
        shipped = {name for name in self.names if name.endswith(".lua")}
        self.assertEqual(shipped, loaded)

    def test_tests_and_tools_stay_out(self):
        self.assertFalse([name for name in self.names if name.startswith("BagQueue/tools/")])

    def test_the_toc_carries_the_addon_list_fields(self):
        for field in ("Title", "Notes", "Author", "Version", "Category", "IconTexture", "X-License"):
            self.assertRegex(TOC, rf"(?m)^## {field}: \S")


if __name__ == "__main__":
    result = unittest.main(exit=False, verbosity=1).result
    if result.wasSuccessful():
        print("ALL PASSED")
    else:
        sys.exit(1)
