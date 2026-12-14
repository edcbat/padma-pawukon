from pathlib import Path
import re
import cairosvg

ROOT = Path(__file__).resolve().parents[1]
SVG = ROOT / "assets" / "branding" / "gunungan.svg"
PNG = ROOT / "assets" / "generated" / "gunungan_app_icon.png"
GRADLE = ROOT / "android" / "app" / "build.gradle"
MANIFEST = ROOT / "android" / "app" / "src" / "main" / "AndroidManifest.xml"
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

adaptive = ROOT / "android" / "app" / "src" / "main" / "res" / "mipmap-anydpi-v26" / "ic_launcher.xml"
if adaptive.exists():
    adaptive.unlink()

if MANIFEST.exists():
    raw = MANIFEST.read_text(encoding="utf-8")
    raw = raw.replace('android:label="padma_pawukon"', 'android:label="PADMA PAWUKON"')
    if 'android.permission.CAMERA' not in raw:
        raw = re.sub(
            r'(<manifest[^>]*>)',
            r'\\1\\n    <uses-permission android:name="android.permission.CAMERA" />',
            raw,
            count=1,
        )
    if 'android.hardware.camera.any' not in raw:
        raw = raw.replace(
            '<uses-permission android:name="android.permission.CAMERA" />',
            '<uses-permission android:name="android.permission.CAMERA" />\\n'
            '    <uses-feature android:name="android.hardware.camera.any" android:required="false" />',
        )
    MANIFEST.write_text(raw, encoding="utf-8")

if GRADLE.exists():
    gradle = GRADLE.read_text(encoding="utf-8")
    # ML Kit pose detection requires Android API 23+, and the selected compatible
    # ML Kit Flutter plugins compile against Android SDK 35 and Java 11.
    gradle, compile_count = re.subn(
        r'(?m)^(\\s*compileSdk(?:Version)?\\s+).+$',
        r'\\g<1>35',
        gradle,
        count=1,
    )
    gradle, min_count = re.subn(
        r'(?m)^(\\s*minSdk(?:Version)?\\s+).+$',
        r'\\g<1>23',
        gradle,
        count=1,
    )
    if compile_count != 1 or min_count != 1:
        raise SystemExit("Could not safely set Android compileSdk 35 and minSdk 23.")

    gradle = gradle.replace(
        "JavaVersion.VERSION_1_8", "JavaVersion.VERSION_11"
    )
    gradle = gradle.replace("jvmTarget = '1.8'", "jvmTarget = '11'")
    gradle = gradle.replace('jvmTarget = "1.8"', 'jvmTarget = "11"')

    if "DebugProbesKt.bin" not in gradle:
        android_open = re.search(r"(?m)^android\\s*\\{\\s*$", gradle)
        if not android_open:
            raise SystemExit("Could not find Android Gradle block to exclude debug-only resource.")
        exclusion = '''android {
    packagingOptions {
        resources {
            excludes += ["DebugProbesKt.bin"]
        }
    }
'''
        gradle = gradle[:android_open.start()] + exclusion + gradle[android_open.end():]
    GRADLE.write_text(gradle, encoding="utf-8")
