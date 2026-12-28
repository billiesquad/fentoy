"""Generate Fentoy's optional Raye edition theme from the shared UI primitives."""
from pathlib import Path
import brand

out = Path(__file__).parent / "raye"
base = out.parents[1] / "INSTALL/grub/themes/fentoy"
colors = {
    "#c9ffe3": "#d2ceff", "#86efac": "#c3b4ff", "#afe1c4": "#c4b8ff",
    "#d1fae5": "#ebe7ff", "#04120c": "#080712", "#ecfdf5": "#f8f6ff",
    "#03140c": "#ffffff", "#a3e635": "#bcb2ff",
}
theme = (base / "theme.txt").read_text(encoding="utf-8")
for old, new in colors.items():
    theme = theme.replace(old, new)
theme = theme.replace("green rebrand", "Raye edition").replace(
    "Fentoy's top OS pick for any PC    rayelinux.com", "Raye Linux edition     rayelinux.com")
theme = theme.replace("""+ hbox{
    left = 5%
    top = 78%""", """+ image {
    left = 5%
    top = 76%
    width = 40
    height = 40
    file = "raye-mark.png"
}

+ hbox{
    left = 13%
    top = 78%""")
(out / "theme.txt").write_bytes(theme.encode())

# Native GRUB 9-slice controls use the same geometry in both editions.
def control(name, size, radius, fill, border=None):
    tile = brand.rounded_rect_rgba(3 * size, 3 * size, radius, fill, border, 1)
    for direction, image in brand.slice_pixmap(tile, size).items():
        image.save(out / f"{name}_{direction}.png")

control("menu", 17, 14, (16, 15, 24, 246), (96, 88, 140, 230))
control("select", 6, 6, (105, 54, 222, 255))
control("slider", 8, 4, (172, 146, 252, 240))
control("terminal_box", 10, 9, (11, 10, 17, 252), (139, 112, 221, 240))

text, _ = brand.wordmark(33, font_name="segoeuib.ttf",
                        segments=[("fentoy", [(0, (255, 255, 255)), (1, (229, 222, 255))])])
leaf = brand.fern_logo(54, stops=[(0, (188, 160, 255)), (1, (92, 63, 241))])
logo = brand.Image.new("RGBA", (60 + text.width, 56))
logo.alpha_composite(leaf, (0, 0))
logo.alpha_composite(text, (60, (56 - text.height) // 2))
logo.save(out / "wordmark.png", optimize=True)
