"""Build the SIGNAL Rainmeter package and its manual-install ZIP.

The installer format wraps a ZIP plus a 16-byte trailer containing the
original ZIP length, a flag byte and the RMSKIN signature.
No network, dependencies or installed Rainmeter files are required to build.
"""
from pathlib import Path
from zipfile import ZipFile, ZipInfo, ZIP_DEFLATED
import argparse
import hashlib
import re
import struct

ROOT = Path(__file__).resolve().parent
SKIN = ROOT / "SIGNAL"
DIST = ROOT / "dist"


def read_version(path):
    match = re.search(r"^Version=(\d+\.\d+\.\d+)\s*$", path.read_text(encoding="utf-8-sig"), re.MULTILINE)
    if not match:
        raise ValueError(f"Missing semantic version in {path}")
    return match.group(1)


VERSION = read_version(SKIN / "SIGNAL.ini")
if read_version(SKIN / "Settings" / "Settings.ini") != VERSION:
    raise ValueError("Main skin and settings versions differ")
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


def write_entry(zip_file, name, content):
    """Use fixed timestamps and normalized permissions for repeatable builds."""
    info = ZipInfo(name, date_time=(1980, 1, 1, 0, 0, 0))
    info.create_system = 3
    info.external_attr = 0o100644 << 16
    zip_file.writestr(info, content, compress_type=ZIP_DEFLATED, compresslevel=9)


def archive(target: Path, installer: bool) -> None:
    paths = [p for p in source_files() if p.is_file()]
    prefix = "Skins/" if installer else ""
    expected = {prefix + p.relative_to(ROOT).as_posix(): p.read_bytes() for p in paths}
    expected[prefix + "SIGNAL/LICENSE.txt"] = (ROOT / "LICENSE").read_bytes()
    if installer:
        expected["RMSKIN.ini"] = MANIFEST
    with ZipFile(target, "w", compression=ZIP_DEFLATED, compresslevel=9) as z:
        for name, content in sorted(expected.items()):
            write_entry(z, name, content)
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
        assert set(z.namelist()) == set(expected)
        for name, content in expected.items():
            assert z.read(name) == content, name
    print(f"Built and checked {target} ({target.stat().st_size:,} bytes)")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path, default=DIST)
    parser.add_argument("--print-version", action="store_true")
    args = parser.parse_args()
    if args.print_version:
        print(VERSION)
    else:
        args.output.mkdir(parents=True, exist_ok=True)
        paths = [args.output / f"SIGNAL-{VERSION}.zip", args.output / f"SIGNAL-{VERSION}.rmskin"]
        archive(paths[0], False)
        archive(paths[1], True)
        checksums = "".join(f"{hashlib.sha256(path.read_bytes()).hexdigest()}  {path.name}\n" for path in paths)
        (args.output / "SHA256SUMS.txt").write_text(checksums, encoding="ascii", newline="\n")
