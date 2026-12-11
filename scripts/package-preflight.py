import argparse
from collections import Counter
import hashlib
import io
import os
from pathlib import Path, PurePosixPath
import re
import stat
import struct
import subprocess
import tempfile
import zipfile
import zlib

TOC = "HoldThePull_Camelot.toc"
ADDON = "HoldThePull"


def source_path(name):
    if name == "LICENSE":
        return name
    return f"{ADDON}/{name}"
CLEAN_ENV = {
    "PATH": os.environ.get("PATH", os.defpath),
    "LC_ALL": "C",
    "GIT_CONFIG_NOSYSTEM": "1",
    "GIT_CONFIG_GLOBAL": os.devnull,
}


def git(*args, cwd=None):
    return subprocess.check_output(("git", *args), cwd=cwd, env=CLEAN_ENV)


def workflow_packager_pin(repo, commit):
    try:
        import yaml
    except ModuleNotFoundError as error:
        raise ValueError("Install PyYAML for this Python interpreter (Debian/Ubuntu package: python3-yaml).") from error

    workflow = git("cat-file", "blob", f"{commit}:.github/workflows/release.yml", cwd=repo)
    pins = []
    try:
        jobs = yaml.safe_load(workflow)["jobs"]
        for job in ("package", "publish-curseforge"):
            refs = []
            for step in jobs[job]["steps"]:
                action, _, ref = step.get("uses", "").partition("@")
                if action.lower() == "bigwigsmods/packager":
                    refs.append(ref.lower())
            if len(refs) != 1 or not re.fullmatch(r"[0-9a-f]{40}", refs[0]):
                raise ValueError(f"Expected one BigWigs Packager step pinned to a full commit SHA in {job}")
            pins.append(refs[0])
    except (yaml.YAMLError, KeyError, TypeError, AttributeError) as error:
        raise ValueError(f"Invalid release workflow in {commit}: {error}") from error
    if pins[0] != pins[1]:
        raise ValueError(f"BigWigs Packager pins differ: package uses {pins[0]}, publish-curseforge uses {pins[1]}")
    return pins[0]


def read_package_member(stream, info, limit):
    # The pinned packager uses zip -X. Neither header needs alternate names or extra fields.
    stream.seek(info.header_offset)
    header = stream.read(30)
    if len(header) != 30 or header[:4] != b"PK\x03\x04":
        raise ValueError("Invalid ZIP local header")
    name_length, extra_length = struct.unpack_from("<HH", header, 26)
    if (extra_length or info.extra or info.orig_filename != info.filename
            or stream.read(name_length) != info.filename.encode("ascii")):
        raise ValueError(f"Unexpected ZIP name or metadata for {info.orig_filename!r}")
    flags, method = struct.unpack_from("<HH", header, 6)
    crc, compressed, size = struct.unpack_from("<III", header, 14)
    if (flags != info.flag_bits or flags & ~0x806 or method != info.compress_type
            or (crc, compressed, size) != (info.CRC, info.compress_size, info.file_size)):
        raise ValueError(f"Inconsistent ZIP headers for {info.filename!r}")
    if size > limit:
        raise ValueError(f"ZIP entry exceeds the source size for {info.filename!r}")
    data = stream.read(compressed)
    if len(data) != compressed:
        raise ValueError(f"Truncated ZIP entry {info.filename!r}")
    if method == zipfile.ZIP_DEFLATED:
        decoder = zlib.decompressobj(-zlib.MAX_WBITS)
        data = decoder.decompress(data, limit + 1)
        if not decoder.eof or decoder.unused_data or decoder.unconsumed_tail:
            raise ValueError(f"Invalid or oversized ZIP stream for {info.filename!r}")
    elif method != zipfile.ZIP_STORED:
        raise ValueError(f"Unexpected ZIP compression for {info.filename!r}")
    if len(data) != size or zlib.crc32(data) != crc:
        raise ValueError(f"Incorrect ZIP length or CRC for {info.filename!r}")
    return data


def verify_zip(archive, source, commit, version):
    source_toc = git("cat-file", "blob", f"{commit}:{source_path(TOC)}", cwd=source).replace(b"\r\n", b"\n")
    load_entries = []
    for line in source_toc.decode("utf-8").splitlines():
        entry = line.strip().replace("\\", "/")
        if not entry or entry.startswith("#"):
            continue
        path = PurePosixPath(entry)
        if (
            path.is_absolute()
            or ".." in path.parts
            or path.as_posix() != entry
            or path.suffix not in (".lua", ".xml")
        ):
            raise ValueError(f"Invalid TOC load entry {entry!r}")
        load_entries.append(entry)
    if not load_entries:
        raise ValueError("Source TOC has no load entries")

    payload_files = ["LICENSE", "Libs/LICENSE.txt", "Libs/NOTICES.txt", "Media/icon.tga"]
    if b'"compartment-icon"' in git("cat-file", "blob", f"{commit}:{source_path('Minimap.lua')}", cwd=source):
        payload_files.append("Media/compartment-icon.tga")
    payload_files.extend(load_entries)
    shipped_files = (TOC, *payload_files)
    if len(set(shipped_files)) != len(shipped_files):
        raise ValueError("Duplicate paths in the expected ZIP manifest")
    expected_manifest = Counter(("HoldThePull/", "HoldThePull/Libs/", "HoldThePull/Media/"))
    expected_manifest.update(f"HoldThePull/{name}" for name in shipped_files)

    originals = {name: git("cat-file", "blob", f"{commit}:{source_path(name)}", cwd=source)
                 for name in payload_files}
    originals[TOC] = source_toc.replace(b"@project-version@", version.encode("utf-8"))
    max_sizes = {f"{ADDON}/{name}": len(data) + data.count(b"\n") for name, data in originals.items()}
    # Allow the source with CRLF, plus room for local and central headers.
    size_limit = sum(max_sizes.values()) + 1024 * len(expected_manifest)
    with archive.open("rb") as source_zip:
        raw = source_zip.read(size_limit + 1)
    if len(raw) > size_limit:
        raise ValueError("ZIP exceeds the size budget for this source revision")

    with io.BytesIO(raw) as stream, zipfile.ZipFile(stream) as package:
        actual_manifest = Counter(info.orig_filename for info in package.infolist())
        if actual_manifest != expected_manifest:
            missing = sorted((expected_manifest - actual_manifest).elements())
            unexpected = sorted((actual_manifest - expected_manifest).elements())
            raise ValueError(f"ZIP manifest mismatch. Missing {missing!r}. Unexpected {unexpected!r}.")

        contents = {}
        next_offset = 0
        for info in sorted(package.infolist(), key=lambda member: member.header_offset):
            if info.header_offset != next_offset:
                raise ValueError("Unexpected data between ZIP entries")
            file_type = stat.S_IFDIR if info.is_dir() else stat.S_IFREG
            if stat.S_IFMT(info.external_attr >> 16) not in (0, file_type):
                raise ValueError(f"Unexpected ZIP entry type for {info.filename!r}")
            contents[info.filename] = read_package_member(stream, info, max_sizes.get(info.filename, 0))
            next_offset = stream.tell()
        if next_offset != package.start_dir:
            raise ValueError("Unexpected data before the ZIP directory")
        toc = contents[f"HoldThePull/{TOC}"].replace(b"\r\n", b"\n")
        version_bytes = version.encode("utf-8")
        if toc != source_toc.replace(b"@project-version@", version_bytes):
            raise ValueError("Packaged TOC differs from the source TOC after version substitution")
        if b"## Version: @project-version@" not in source_toc:
            fixed_version = re.search(rb"^## Version: (\d+\.\d+\.\d+)$", source_toc, re.M)
            if not fixed_version:
                raise ValueError("Expected a numeric version in the source TOC")
            version_bytes = fixed_version[1]
            commit_build = re.fullmatch(r"[0-9a-f]{7,40}", version) and commit.startswith(version)
            if not commit_build and version.removeprefix("v").encode() != version_bytes:
                raise ValueError(f"TOC version does not match {version}")
        for field, value in ((b"Author", b"javiergusart"), (b"Version", version_bytes)):
            fields = re.findall(rb"^[ \t]*##[ \t]*" + field + rb"[ \t]*:.*$", toc, re.I | re.M)
            if fields != [b"## " + field + b": " + value]:
                raise ValueError(f"Unexpected TOC {field.decode('ascii')} field")

        for name in payload_files:
            original = originals[name]
            shipped = contents[f"HoldThePull/{name}"]
            # The packager writes CRLF in these text formats.
            if Path(name).suffix in (".lua", ".xml", ".txt"):
                original = original.replace(b"\r\n", b"\n")
                shipped = shipped.replace(b"\r\n", b"\n")
            if shipped != original:
                raise ValueError(f"Packaged file differs from the source blob for {name!r}")

    print(f"Verified {len(shipped_files)} files under HoldThePull/ with {len(load_entries)} TOC load entries")
    print(f"TOC version {version_bytes.decode()}, author javiergusart")
    print(f"Source commit {commit}")


def build_zip(commit, output, tag):
    repo = Path(os.fsdecode(git("rev-parse", "--show-toplevel").rstrip(b"\n"))).resolve()
    if git("ls-tree", "--name-only", commit, "--", ".env", cwd=repo):
        raise ValueError("The selected commit contains .env")

    output = output.parent.resolve(strict=True) / output.name
    if repo in output.parents:
        raise ValueError("Output path must be outside the checkout")
    if os.path.lexists(output):
        raise FileExistsError(f"Output already exists at {output}")

    packager_pin = workflow_packager_pin(repo, commit)
    with tempfile.TemporaryDirectory(prefix=".hold-the-pull-preflight-", dir=output.parent) as temp:
        temp = Path(temp)
        source = temp / "source"
        git("init", "--quiet", "--template=", source)
        refspec = f"refs/tags/{tag}:refs/tags/{tag}" if tag else commit
        git("fetch", "--quiet", "--depth=1", "--no-tags", repo, refspec, cwd=source)
        git("checkout", "--quiet", "--detach", commit, cwd=source)
        version = tag or git("rev-parse", "--short=7", "HEAD", cwd=source).decode("ascii").strip()

        packager = temp / "release.sh"
        url = f"https://raw.githubusercontent.com/BigWigsMods/packager/{packager_pin}/release.sh"
        subprocess.run(
            ("curl", "-q", "-fsSL", "--proto", "=https", "-o", packager, url),
            env=CLEAN_ENV,
            check=True,
        )
        release = temp / "release"
        subprocess.run(
            ("bash", packager, "-d", "-g", "forever", "-r", release),
            cwd=source,
            env=CLEAN_ENV,
            check=True,
        )

        archives = list(release.glob("*.zip"))
        if len(archives) != 1:
            raise ValueError(f"Expected exactly one ZIP, found {len(archives)}")
        archive = archives[0]
        verify_zip(archive, source, commit, version)
        digest = hashlib.sha256(archive.read_bytes()).hexdigest()
        os.link(archive, output)

    print(f"ZIP SHA-256 {digest}")
    print(f"ZIP {output}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description="Build or verify a Hold the Pull ZIP with uploads off.")
    parser.add_argument("source", help="source Git commit SHA or stable tag (vMAJOR.MINOR.PATCH)")
    parser.add_argument("archive", type=Path, help="path to the .zip file to create or verify")
    parser.add_argument("--verify-version", metavar="VERSION", help="verify an existing ZIP against this TOC version")
    args = parser.parse_args()
    tag = args.source if re.fullmatch(r"v[0-9]+\.[0-9]+\.[0-9]+", args.source) else None
    if (not tag and not re.fullmatch(r"[0-9a-f]{7,40}", args.source)) or args.archive.suffix != ".zip":
        parser.error("pass a Git commit SHA or stable tag and a .zip path")
    try:
        ref = f"refs/tags/{tag}" if tag else args.source
        commit = git("rev-parse", "--verify", f"{ref}^{{commit}}").decode("ascii").strip()
        if args.verify_version is None:
            build_zip(commit, args.archive, tag)
        else:
            verify_zip(args.archive, Path.cwd(), commit, args.verify_version)
    except (OSError, ValueError, subprocess.SubprocessError, zipfile.BadZipFile, zlib.error) as error:
        parser.exit(1, f"Preflight failed. {error}\n")
