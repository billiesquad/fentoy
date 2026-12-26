"""Mechanical rebrand of the Ventoy source tree -> fentoy.

Replaces, in every text file and every file/directory name:
  ventoy  -> fentoy   (case-mapped: Ventoy->Fentoy, VENTOY->FENTOY)
  vtoy    -> fentoy   (Vtoy->Fentoy, VTOY->FENTOY)
  vt_...  -> fentoy_...
  VT_...  -> FENTOY_...

Upstream URLs (github.com/ventoy/..., ventoy.net, ...) are left untouched so that
the build can still download the toolchain and so attribution links stay valid.
Binary files are not touched here (they are rebuilt by the build, or handled
separately).
"""
import codecs
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
EXCLUDE_DIRS = {".git", "fentoy-brand", "__pycache__"}

PROTECT = re.compile(
    r"(?:https?://|www\.)[^\s\"'<>)\]}]+"
    r"|(?:www\.)?ventoy\.net[^\s\"'<>)\]}]*"
    r"|(?:codeload\.)?github\.com/ventoy[^\s\"'<>)\]}]*"
    r"|[\w.+-]+@ventoy\.net"
)
TOKEN = re.compile(r"v(?:en)?toy", re.I)
VT_LOW = re.compile(r"(?<![A-Za-z0-9_])vt_")
VT_UP = re.compile(r"(?<![A-Za-z0-9_])VT_")


def map_token(m):
    s = m.group(0)
    rep = "fentoy"
    if s.isupper():
        return rep.upper()
    if s[0].isupper():
        return rep.capitalize()
    return rep


def transform(text, stats):
    spans = [m.span() for m in PROTECT.finditer(text)]
    if spans:
        # merge protected spans
        spans.sort()
        merged = []
        for a, b in spans:
            if merged and a <= merged[-1][1]:
                merged[-1] = (merged[-1][0], max(merged[-1][1], b))
            else:
                merged.append((a, b))
        spans = merged

    def inside(pos):
        for a, b in spans:
            if a <= pos < b:
                return True
            if a > pos:
                break
        return False

    out = []
    last = 0
    for m in TOKEN.finditer(text):
        if inside(m.start()):
            continue
        out.append(text[last:m.start()])
        out.append(map_token(m))
        stats["tokens"] += 1
        last = m.end()
    out.append(text[last:])
    text = "".join(out)

    text, n1 = VT_LOW.subn("fentoy_", text)
    text, n2 = VT_UP.subn("FENTOY_", text)
    stats["vt"] += n1 + n2
    return text


def decode_bytes(data):
    if data.startswith(codecs.BOM_UTF8):
        return "utf-8-sig", data.decode("utf-8-sig")
    if data.startswith(b"\xff\xfe"):
        return "utf-16-le-bom", data[2:].decode("utf-16-le")
    if data.startswith(b"\xfe\xff"):
        return "utf-16-be-bom", data[2:].decode("utf-16-be")
    if b"\x00" in data[:8192]:
        return None, None
    try:
        return "utf-8", data.decode("utf-8")
    except UnicodeDecodeError:
        return "latin-1", data.decode("latin-1")


def encode_bytes(enc, text):
    if enc == "utf-8-sig":
        return codecs.BOM_UTF8 + text.encode("utf-8")
    if enc == "utf-16-le-bom":
        return b"\xff\xfe" + text.encode("utf-16-le")
    if enc == "utf-16-be-bom":
        return b"\xfe\xff" + text.encode("utf-16-be")
    return text.encode(enc)


def new_name(name):
    n = TOKEN.sub(map_token, name)
    n = re.sub(r"(?<![A-Za-z0-9_])vt_", "fentoy_", n)
    n = re.sub(r"(?<![A-Za-z0-9_])VT_", "FENTOY_", n)
    return n


def main():
    stats = {"tokens": 0, "vt": 0, "files_changed": 0, "skipped_bin_hits": 0, "renamed": 0, "collisions": []}
    files_changed = []
    bin_with_hits = []
    for dp, dn, fn in os.walk(ROOT):
        dn[:] = [d for d in dn if d not in EXCLUDE_DIRS]
        for f in fn:
            p = os.path.join(dp, f)
            rel = os.path.relpath(p, ROOT)
            if os.path.islink(p):
                continue
            try:
                data = open(p, "rb").read()
            except Exception as e:
                print("read fail", rel, e)
                continue
            if re.search(rb"ventoy|vtoy", data, re.I) is None and b"vt_" not in data and b"VT_" not in data:
                continue
            enc, text = decode_bytes(data)
            if enc is None:
                bin_with_hits.append(rel)
                continue
            before = stats["tokens"] + stats["vt"]
            new_text = transform(text, stats)
            if (stats["tokens"] + stats["vt"]) != before and new_text != text:
                open(p, "wb").write(encode_bytes(enc, new_text))
                stats["files_changed"] += 1
                files_changed.append(rel)

    # rename paths, deepest first
    all_paths = []
    for dp, dn, fn in os.walk(ROOT):
        dn[:] = [d for d in dn if d not in EXCLUDE_DIRS]
        for d in dn:
            all_paths.append(os.path.join(dp, d))
        for f in fn:
            all_paths.append(os.path.join(dp, f))
    all_paths.sort(key=lambda p: p.count(os.sep), reverse=True)
    for p in all_paths:
        base = os.path.basename(p)
        nb = new_name(base)
        if nb != base:
            target = os.path.join(os.path.dirname(p), nb)
            if os.path.exists(target):
                stats["collisions"].append((os.path.relpath(p, ROOT), os.path.relpath(target, ROOT)))
                continue
            os.rename(p, target)
            stats["renamed"] += 1

    print("tokens replaced:", stats["tokens"], "vt_/VT_ replaced:", stats["vt"])
    print("text files changed:", stats["files_changed"])
    print("paths renamed:", stats["renamed"])
    print("collisions:", len(stats["collisions"]))
    for c in stats["collisions"]:
        print("  COLLISION", c)
    print("binary files with hits (not modified):", len(bin_with_hits))
    with open(os.path.join(ROOT, "fentoy-brand", "rename_report.txt"), "w", encoding="utf-8") as fh:
        fh.write("FILES CHANGED\n" + "\n".join(files_changed) + "\n\nBINARIES WITH HITS\n" + "\n".join(bin_with_hits) + "\n")


if __name__ == "__main__":
    main()
