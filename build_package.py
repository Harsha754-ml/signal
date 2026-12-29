"""Build the SIGNAL Rainmeter package and its manual-install ZIP.

The installer format wraps a ZIP plus a 16-byte trailer containing the
original ZIP length, a flag byte and the RMSKIN signature.
No network, dependencies or installed Rainmeter files are required to build.
"""
from pathlib import Path
from zipfile import ZipFile, ZIP_DEFLATED
import struct

ROOT = Path(__file__).resolve().parent
SKIN = ROOT / "SIGNAL"
DIST = ROOT / "dist"
VERSION = "1.0.3"
MANIFEST = "\r\n".join([
    "[rmskin]", "Name=SIGNAL", "Author=Harsh", f"Version={VERSION}",
    "MinimumRainmeter=4.5.0", "MinimumWindows=10.0",
    "LoadType=Skin", r"Load=SIGNAL\SIGNAL.ini", "MergeSkins=1",
    r"VariableFiles=SIGNAL\@Resources\Config\Settings.ini", "",
]).encode("utf-16")


def source_files():
    """Do not distribute actual cached news, personal saved items or temp files."""
    yield SKIN / "SIGNAL.ini"
    yield SKIN / "Settings" / "Settings.ini"
    for directory in ("Scripts", "Config"):
        yield from sorted((SKIN / "@Resources" / directory).glob("*"))
    yield SKIN / "@Resources" / "Cache" / "README.txt"


def archive(target: Path, installer: bool) -> None:
    paths = [p for p in source_files() if p.is_file()]
    with ZipFile(target, "w", compression=ZIP_DEFLATED, compresslevel=9) as z:
        if installer:
            z.writestr("RMSKIN.ini", MANIFEST)
        for file in paths:
            name = file.relative_to(ROOT).as_posix()
            z.write(file, ("Skins/" if installer else "") + name)
    if installer:
        length = target.stat().st_size
        with target.open("ab") as output:
            output.write(struct.pack("<QB7s", length, 0, b"RMSKIN\0"))
        with target.open("rb") as input_file:
            input_file.seek(-16, 2)
            assert struct.unpack("<QB7s", input_file.read()) == (length, 0, b"RMSKIN\0")
    with ZipFile(target) as z:
        assert z.testzip() is None
        main = ("Skins/" if installer else "") + "SIGNAL/SIGNAL.ini"
        assert main in z.namelist()
        assert not any(x.endswith("watchlist.json") for x in z.namelist())
    print(f"Built and checked {target.relative_to(ROOT)} ({target.stat().st_size:,} bytes)")


if __name__ == "__main__":
    DIST.mkdir(exist_ok=True)
    archive(DIST / f"SIGNAL-{VERSION}.zip", False)
    archive(DIST / f"SIGNAL-{VERSION}.rmskin", True)
