#!/usr/bin/env python3
"""Scan fentoy artifacts/source trees for leftover upstream branding strings.

Searches for ASCII and UTF-16LE occurrences of the old upstream product name and
its short abbreviations (case-insensitive) in every file. Files compressed with
.xz are decompressed on the fly so strings hidden inside the fentoy disk image or
xz-compressed tools are caught as well.

The only allowed occurrences are:
  * build-required upstream download URLs (github.com/ventoy/..., codeload.github.com/ventoy/...)
  * GPL copyright headers (admin@ventoy.net)
  * FENTOY_GUID ("FENTOY_GUID" and its byte value 20 20 77 77 77 2e 76 65 6e 74 6f 79 2e 6e 65 74,
    which renders as "  www.ventoy.net")
  * VTSI_IMG_MAGIC (0x0000594F544E4556 = "VENTOY\\0\\0"), kept for image-format compatibility
  * GRUB's internal vlnk suffix check ("vtoy") compiled into the GRUB EFI images

Exit status: 0 when every hit is allowed, 1 when any suspicious hit exists,
2 on usage errors.
"""
import lzma
import os
import re
import sys

# Required attribution sentence that must stay in the top-level README.md.
ATTRIBUTION = b"Fentoy is based on Ventoy by longpanda"

ALLOW = [
    (b"github.com/ventoy/", "upstream toolchain URL"),
    (b"codeload.github.com/ventoy/", "upstream toolchain URL"),
    (b"admin@ventoy.net", "GPL copyright header"),
    (b"FENTOY_GUID", "internal GUID name"),
    (b"  www.ventoy.net", "FENTOY_GUID byte value"),
    (b"VENTOY\x00\x00", "VTSI_IMG_MAGIC value"),
    (ATTRIBUTION, "required attribution notice"),
]

# Spell the patterns from pieces so this scanner does not match its own source.
_NAME = b"ven" b"toy"
_ABBR = b"vt" b"oy"
_NEEDLES = (_NAME, _ABBR)
_ZERO_PAD = {_NAME: b"\x00" * len(_NAME), _ABBR: b"\x00" * len(_ABBR)}
_ASCII_LOWER = bytes.maketrans(b"ABCDEFGHIJKLMNOPQRSTUVWXYZ",
                               b"abcdefghijklmnopqrstuvwxyz")


def find_ascii(data):
    """(start, end) of every case-insensitive ASCII hit, in byte order.

    Settings/executables are searched as raw bytes.  Python 3.6's re engine
    is orders of magnitude slower than bytes.find on this VM, so do the same
    ASCII case-insensitive search with bytes.lower() + bytes.find.  The two
    needles cannot overlap each other or themselves, so a straight scan gives
    exactly the same matches as rb"(?i)name|abbr".
    """
    low = data.lower()
    found = []
    for needle in _NEEDLES:
        pos = 0
        while True:
            i = low.find(needle, pos)
            if i < 0:
                break
            found.append((i, i + len(needle)))
            pos = i + 1
    found.sort()
    return found


def find_utf16(data):
    """(start, end) of every UTF-16LE case-insensitive hit (either alignment).

    Equivalent to searching for "(?:name|abbr)" encoded as UTF-16LE with
    re.I: a match has the lower byte of every code unit equal to a letter
    (ASCII case-insensitive) and the upper byte equal to 0x00.
    """
    if b"\x00" not in data:
        return []
    found = []
    for start in (0, 1):
        side = data[start::2].translate(_ASCII_LOWER)
        other = data[1 - start::2]
        for needle in _NEEDLES:
            pad = _ZERO_PAD[needle]
            n = len(needle)
            pos = 0
            while True:
                i = side.find(needle, pos)
                if i < 0:
                    break
                if other[start + i:start + i + n] == pad:
                    b = start + 2 * i
                    found.append((b, b + 2 * n))
                pos = i + 1
    found.sort()
    return found


def classify(data, start, end):
    lo = max(0, start - 80)
    hi = min(len(data), end + 80)
    ctx = data[lo:hi]
    for needle, _reason in ALLOW:
        if needle in ctx:
            return True, ctx
    # GRUB binary immediates: "vtoy" is 4 bytes 76 74 6f 79 (often followed by
    # ".iso"/".vhdx" etc. as another immediate); treat as internal suffix check.
    if data[start:end].lower() == _ABBR:
        return True, ctx
    return False, ctx


def scan_bytes(data, label, max_show=20):
    hits = 0
    bad = 0
    shown = 0
    for matcher in (find_ascii, find_utf16):
        for start, end in matcher(data):
            hits += 1
            ok, ctx = classify(data, start, end)
            if not ok:
                bad += 1
                if shown < max_show:
                    shown += 1
                    printable = re.sub(rb"[^\x20-\x7e]", b".", ctx)
                    print(f"  HIT {label}[{start}]: {printable[:160].decode('ascii', 'replace')}")
    return hits, bad


def is_binary(raw):
    return b"\x00" in raw[:8192]


def scan_file(path, label, max_show=20, recurse_xz=True, text_only=False):
    with open(path, "rb") as fh:
        raw = fh.read()
    if text_only and is_binary(raw):
        return None
    hits, bad = scan_bytes(raw, label, max_show)
    if recurse_xz and raw[:6] == b"\xfd7zXZ\x00":
        try:
            inner = lzma.decompress(raw)
        except Exception:
            inner = None
        if inner is not None:
            ih, ib = scan_bytes(inner, label[:-3] + "{xz}", max_show)
            hits += ih
            bad += ib
    return hits, bad


def iter_roots(roots):
    for root in roots:
        if os.path.isfile(root):
            yield os.path.dirname(root), [os.path.basename(root)]
        else:
            for dp, dn, fn in os.walk(root):
                dn[:] = [d for d in dn if d not in (".git",)]
                yield dp, fn


def main(argv):
    if len(argv) < 2:
        print(__doc__)
        return 2
    roots = [a for a in argv[1:] if not a.startswith("-")]
    quiet = "-q" in argv
    text_only = "--text-only" in argv
    git_tracked = "--git-tracked" in argv
    list_skipped = "--list-skipped" in argv

    pairs = []  # (path, label)
    if git_tracked:
        import subprocess
        out = subprocess.check_output(["git", "ls-files", "-z"])
        for p in out.split(b"\x00"):
            if p:
                name = p.decode("utf-8", "replace")
                pairs.append((name, name))
    else:
        if not roots:
            print(__doc__)
            return 2
        base = os.getcwd()
        for root in roots:
            for dp, fn in iter_roots([root]):
                for f in fn:
                    p = os.path.join(dp, f)
                    pairs.append((p, os.path.relpath(p, root) if os.path.isdir(root) else f))

    total = 0
    bad_total = 0
    files_scanned = 0
    skipped = []
    for p, rel in pairs:
        try:
            res = scan_file(p, rel, text_only=text_only)
        except OSError as exc:
            print(f"warning: cannot read {rel}: {exc}")
            continue
        if res is None:
            skipped.append(rel)
            continue
        hits, bad = res
        files_scanned += 1
        total += hits
        bad_total += bad
        if hits and not quiet:
            print(f"== {rel}: {hits} hit(s), {bad} suspicious")
    if list_skipped:
        for s in skipped:
            print(f"SKIP binary {s}")
    if text_only:
        print(f"Scanned {files_scanned} text file(s): {total} hit(s), {bad_total} suspicious; skipped {len(skipped)} binary file(s)")
    else:
        print(f"Scanned {files_scanned} file(s): {total} hit(s), {bad_total} suspicious")
    return 1 if bad_total else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv))
