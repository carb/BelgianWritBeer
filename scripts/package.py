"""Build an installable ZIP and its CurseForge upload metadata."""
import argparse
import json
from pathlib import Path, PurePosixPath
import re
from zipfile import ZIP_DEFLATED, ZipFile

ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "BelgianWritBeer"
MANIFEST = ADDON / "BelgianWritBeer.toc"


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("tag", help="vMAJOR.MINOR.PATCH, with an optional -alpha.N or -beta.N")
    parser.add_argument("output", type=Path)
    parser.add_argument("--changelog")
    args = parser.parse_args()

    number = r"(?:0|[1-9][0-9]*)"
    tag = re.fullmatch(rf"v({number}\.{number}\.{number}(?:-(alpha|beta)\.{number})?)", args.tag)
    if not tag:
        parser.error("use a tag such as v0.1.0 or v0.1.0-beta.1")
    version, channel = tag.groups()

    manifest = MANIFEST.read_text(encoding="utf-8")
    interface = re.search(r"(?m)^## Interface: ([0-9]+)$", manifest)
    if not interface:
        parser.error("the TOC must contain a single Interface number")
    major, suffix = divmod(int(interface[1]), 10000)
    minor, patch = divmod(suffix, 100)
    game_version = f"{major}.{minor}.{patch}"

    manifest, count = re.subn(r"(?m)^## Version: [^\n]+$", f"## Version: {version}", manifest)
    if count != 1:
        parser.error("the TOC must contain one Version field")

    files = set()
    for line in manifest.splitlines():
        entry = line.strip().replace("\\", "/")
        if not entry or entry.startswith("#"):
            continue
        path = PurePosixPath(entry)
        source = ADDON / path
        if path.is_absolute() or ".." in path.parts or not source.is_file() or not source.resolve().is_relative_to(ADDON):
            parser.error(f"invalid TOC file: {entry}")
        files.add(path)

    args.output.mkdir(parents=True, exist_ok=True)
    archive = args.output / f"{ADDON.name}-{version}.zip"
    with ZipFile(archive, "w", compression=ZIP_DEFLATED) as package:
        package.writestr(f"{ADDON.name}/{MANIFEST.name}", manifest)
        for path in sorted(files):
            package.write(ADDON / path, f"{ADDON.name}/{path}")
        package.write(ROOT / "LICENSE", f"{ADDON.name}/LICENSE")

    metadata = {
        "displayName": f"{ADDON.name} {version}",
        "changelog": args.changelog or f"{ADDON.name} {version}",
        "gameVersionNames": [game_version],
        "releaseType": channel or "release",
    }
    (args.output / "curseforge.json").write_text(json.dumps(metadata), encoding="utf-8")
    print(archive)


if __name__ == "__main__":
    main()
