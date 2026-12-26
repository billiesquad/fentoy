"""Apply generated brand assets (out/<edition>/) to a fentoy/fent source tree.

Usage: python apply_brand.py [fentoy|fent] [repo_root]
Default repo_root is the parent directory of fentoy-brand/.
"""
import glob
import os
import shutil
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(HERE)


def cp(src, dst):
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    shutil.copyfile(src, dst)
    print("  ->", os.path.relpath(dst, ROOT))


def first(pattern):
    hits = glob.glob(pattern)
    return hits[0] if hits else None


def main():
    edition = sys.argv[1] if len(sys.argv) > 1 else "fentoy"
    root = os.path.abspath(sys.argv[2]) if len(sys.argv) > 2 else ROOT
    out = os.path.join(HERE, "out", edition)
    if not os.path.isdir(out):
        sys.exit(f"missing {out}; run brand.py build {edition} first")

    # --- boot themes ---
    theme_dst = os.path.join(root, "INSTALL", "grub", "themes", edition)
    cp(os.path.join(out, "background.png"), os.path.join(theme_dst, "background.png"))
    for f in sorted(os.listdir(os.path.join(out, "theme"))):
        cp(os.path.join(out, "theme", f), os.path.join(theme_dst, f))

    plugin_theme = os.path.join(root, "INSTALL", "plugin", edition, "theme")
    if os.path.isdir(plugin_theme):
        cp(os.path.join(out, "background.png"), os.path.join(plugin_theme, "background.png"))
        for f in sorted(os.listdir(os.path.join(out, "theme"))):
            if f.endswith(".png"):
                cp(os.path.join(out, "theme", f), os.path.join(plugin_theme, f))
        # keep legacy slider_n / slider_s files in sync (not emitted by new theme)
        for nm, src in (("slider_n.png", "slider_n.png"), ("slider_s.png", "slider_s.png")):
            old = os.path.join(plugin_theme, nm)
            if os.path.exists(old):
                cp(os.path.join(out, "theme", src), old)

    # --- LiveCD GUI background ---
    live_dir = first(os.path.join(root, "LiveCDGUI", "*", "background.png"))
    if live_dir:
        d = os.path.dirname(live_dir)
        cp(os.path.join(out, "background.png"), os.path.join(d, "background.png"))
        cp(os.path.join(out, "background.png"), os.path.join(d, "wallpaper.png"))

    # --- raster logo set ---
    icons = os.path.join(out, "icons")
    for f in sorted(os.listdir(icons)):
        if f.startswith("logo_"):
            cp(os.path.join(icons, f), os.path.join(root, "ICON", f))

    # --- web UIs ---
    for p in glob.glob(os.path.join(root, "LinuxGUI", "WebUI", "static", "img", "*Logo.png")):
        cp(os.path.join(out, "FentoyLogo.png"), p)
    for p in glob.glob(os.path.join(root, "Plugson", "www", "static", "img", "*Logo.png")):
        cp(os.path.join(out, "FentoyLogo.png"), p)
    p = os.path.join(root, "Plugson", "www", "static", "img", "logo_32.png")
    if os.path.exists(p):
        cp(os.path.join(icons, "logo_32.png"), p)

    # --- ico files ---
    ico = os.path.join(out, "app.ico")
    targets = [
        os.path.join(root, "LinuxGUI", "WebUI", "favicon.ico"),
        os.path.join(root, "Plugson", "www", "favicon.ico"),
    ]
    targets += glob.glob(os.path.join(root, "Plugson", "vs", "*", "*", "Res", "plugson.ico"))
    targets += glob.glob(os.path.join(root, "Vlnk", "vs", "*", "*", "Res", "vlnk.ico"))
    targets += glob.glob(os.path.join(root, "*2Disk", "*2Disk", "Res", "*.ico"))
    for t in targets:
        base = os.path.basename(t).lower()
        if base in ("fentoy.ico", "fent.ico") or base in ("plugson.ico", "vlnk.ico"):
            cp(ico, t)
        elif t.endswith("favicon.ico"):
            cp(ico, t)

    # --- GTK/Qt embedded window icon ---
    for p in glob.glob(os.path.join(root, "LinuxGUI", "*", "GTK", "window_icon_data.c")):
        cp(os.path.join(out, "window_icon_data.c"), p)

    print("applied", edition, "brand assets to", root)


if __name__ == "__main__":
    main()
