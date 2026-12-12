from pathlib import Path
import cairosvg

ROOT = Path(__file__).resolve().parents[1]
SVG = ROOT / "assets" / "branding" / "gunungan.svg"
PNG = ROOT / "assets" / "generated" / "gunungan_app_icon.png"
PNG.parent.mkdir(parents=True, exist_ok=True)

def render(path: Path, size: int) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    cairosvg.svg2png(url=str(SVG), write_to=str(path), output_width=size, output_height=size)

render(PNG, 512)
for density, size in {
    "mipmap-mdpi": 48,
    "mipmap-hdpi": 72,
    "mipmap-xhdpi": 96,
    "mipmap-xxhdpi": 144,
    "mipmap-xxxhdpi": 192,
}.items():
    render(ROOT / "android" / "app" / "src" / "main" / "res" / density / "ic_launcher.png", size)

# Use the generated density-specific PNGs as the launcher artwork on all supported Android versions.
adaptive = ROOT / "android" / "app" / "src" / "main" / "res" / "mipmap-anydpi-v26" / "ic_launcher.xml"
if adaptive.exists():
    adaptive.unlink()

manifest = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
if manifest.exists():
    raw = manifest.read_text(encoding="utf-8")
    raw = raw.replace('android:label="padma_pawukon"', 'android:label="PADMA PAWUKON"')
    manifest.write_text(raw, encoding="utf-8")
