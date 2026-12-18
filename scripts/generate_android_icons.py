from pathlib import Path
import re
import cairosvg

ROOT = Path(__file__).resolve().parents[1]
SVG = ROOT / "assets" / "branding" / "gunungan.svg"
PNG = ROOT / "assets" / "generated" / "gunungan_app_icon.png"
GRADLE_CANDIDATES = [
    ROOT / "android" / "app" / "build.gradle",
    ROOT / "android" / "app" / "build.gradle.kts",
]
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

    for permission in (
        "android.permission.CAMERA",
        "android.permission.RECORD_AUDIO",
        "android.permission.INTERNET",
    ):
        if permission not in raw:
            raw = re.sub(
                r'(<manifest[^>]*>)',
                r'\1\n    <uses-permission android:name="' + permission + '" />',
                raw,
                count=1,
            )

    if "android.hardware.camera.any" not in raw:
        raw = raw.replace(
            '<uses-permission android:name="android.permission.CAMERA" />',
            '<uses-permission android:name="android.permission.CAMERA" />\n'
            '    <uses-feature android:name="android.hardware.camera.any" android:required="false" />',
        )

    if "<queries>" not in raw:
        raw = raw.replace(
            "<application",
            '    <queries>\n'
            '        <package android:name="com.sec.android.app.fm" />\n'
            '        <package android:name="com.sec.android.app.fmradio" />\n'
            '    </queries>\n    <application',
            1,
        )

    MANIFEST.write_text(raw, encoding="utf-8")

# Open the stock Samsung Radio app only; this does not scan or control FM.
main_activity_candidates = list(
    (ROOT / "android" / "app" / "src" / "main" / "kotlin").rglob("MainActivity.kt")
)
if main_activity_candidates:
    main_activity = main_activity_candidates[0]
    original = main_activity.read_text(encoding="utf-8")
    match = re.search(r"(?m)^package\s+([A-Za-z0-9_.]+)", original)
    package_name = match.group(1) if match else "id.padmaproject.padma_pawukon"
else:
    package_name = "id.padmaproject.padma_pawukon"
    main_activity = (
        ROOT / "android" / "app" / "src" / "main" / "kotlin"
        / Path(*package_name.split("."))
        / "MainActivity.kt"
    )
    main_activity.parent.mkdir(parents=True, exist_ok=True)

main_activity.write_text(
    f"""package {package_name}

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Process
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.RandomAccessFile

class MainActivity : FlutterActivity() {{
    private val channelName = "id.padmaproject.padma_pawukon/evp"
    private val radioPackages = listOf(
        "com.sec.android.app.fm",
        "com.sec.android.app.fmradio"
    )
    private val audioLock = Object()
    private val microphoneRequestCode = 7314

    @Volatile private var microphoneRecording = false
    private var audioRecord: AudioRecord? = null
    private var recordingThread: Thread? = null
    private var outputPath: String? = null
    private var pendingMicrophoneResult: MethodChannel.Result? = null
    private var pendingMicrophonePath: String? = null

    private fun radioIntent(): Intent? {{
        for (radioPackage in radioPackages) {{
            val intent = packageManager.getLaunchIntentForPackage(radioPackage)
            if (intent != null) return intent
        }}
        return null
    }}

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {{
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler {{ call, result ->
                when (call.method) {{
                    "isSamsungRadioInstalled" -> result.success(radioIntent() != null)
                    "openSamsungRadio" -> {{
                        val intent = radioIntent()
                        if (intent == null) {{
                            result.success(false)
                        }} else {{
                            try {{
                                startActivity(intent)
                                result.success(true)
                            }} catch (error: Exception) {{
                                result.error("RADIO_LAUNCH_FAILED", error.message, null)
                            }}
                        }}
                    }}
                    "startMicrophoneRecording" -> {{
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {{
                            result.error("INVALID_PATH", "A destination path is required.", null)
                        }} else if (pendingMicrophoneResult != null) {{
                            result.error("PERMISSION_PENDING", "A microphone permission request is already pending.", null)
                        }} else if (ContextCompat.checkSelfPermission(
                                this, Manifest.permission.RECORD_AUDIO
                            ) == PackageManager.PERMISSION_GRANTED) {{
                            try {{
                                result.success(startWavRecording(path))
                            }} catch (error: Exception) {{
                                result.error("RECORDING_START_FAILED", error.message, null)
                            }}
                        }} else {{
                            pendingMicrophoneResult = result
                            pendingMicrophonePath = path
                            ActivityCompat.requestPermissions(
                                this,
                                arrayOf(Manifest.permission.RECORD_AUDIO),
                                microphoneRequestCode
                            )
                        }}
                    }}
                    "stopMicrophoneRecording" -> {{
                        try {{
                            result.success(stopWavRecording())
                        }} catch (error: Exception) {{
                            result.error("RECORDING_STOP_FAILED", error.message, null)
                        }}
                    }}
                    else -> result.notImplemented()
                }}
            }}
    }}

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {{
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != microphoneRequestCode) return

        val pendingResult = pendingMicrophoneResult
        val path = pendingMicrophonePath
        pendingMicrophoneResult = null
        pendingMicrophonePath = null

        if (pendingResult != null && path != null) {{
            val granted = grantResults.isNotEmpty() &&
                grantResults[0] == PackageManager.PERMISSION_GRANTED
            if (!granted) {{
                pendingResult.success(null)
            }} else {{
                try {{
                    pendingResult.success(startWavRecording(path))
                }} catch (error: Exception) {{
                    pendingResult.error("RECORDING_START_FAILED", error.message, null)
                }}
            }}
        }}
    }}

    private fun startWavRecording(path: String): String {{
        synchronized(audioLock) {{
            if (microphoneRecording) {{
                throw IllegalStateException("Microphone recording is already active.")
            }}

            val sampleRate = 44100
            val minimumBuffer = AudioRecord.getMinBufferSize(
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            if (minimumBuffer <= 0) {{
                throw IllegalStateException("The device does not support 44.1 kHz PCM microphone input.")
            }}
            val bufferSize = maxOf(minimumBuffer * 2, 8192)
            val recorder = AudioRecord(
                MediaRecorder.AudioSource.MIC,
                sampleRate,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                bufferSize
            )
            if (recorder.state != AudioRecord.STATE_INITIALIZED) {{
                recorder.release()
                throw IllegalStateException("Android could not initialize the microphone.")
            }}

            val output = RandomAccessFile(File(path), "rw")
            output.setLength(0)
            writeWavHeader(output, 0L, sampleRate)
            try {{
                recorder.startRecording()
                if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {{
                    throw IllegalStateException("Android microphone did not enter recording state.")
                }}
            }} catch (error: Exception) {{
                try {{ recorder.release() }} catch (_: Exception) {{}}
                try {{ output.close() }} catch (_: Exception) {{}}
                throw error
            }}

            outputPath = path
            audioRecord = recorder
            microphoneRecording = true
            recordingThread = Thread({{
                Process.setThreadPriority(Process.THREAD_PRIORITY_AUDIO)
                val buffer = ByteArray(bufferSize)
                var audioLength = 0L
                try {{
                    while (microphoneRecording) {{
                        val read = recorder.read(buffer, 0, buffer.size)
                        if (read > 0) {{
                            output.write(buffer, 0, read)
                            audioLength += read
                        }} else if (read == AudioRecord.ERROR_BAD_VALUE ||
                            read == AudioRecord.ERROR_INVALID_OPERATION ||
                            read == AudioRecord.ERROR_DEAD_OBJECT
                        ) {{
                            break
                        }}
                    }}
                }} catch (error: Exception) {{
                    android.util.Log.e("PADMA_EVP", "Microphone capture stopped.", error)
                }} finally {{
                    try {{
                        if (recorder.recordingState == AudioRecord.RECORDSTATE_RECORDING) {{
                            recorder.stop()
                        }}
                    }} catch (_: Exception) {{}}
                    try {{ recorder.release() }} catch (_: Exception) {{}}
                    try {{
                        output.seek(0)
                        writeWavHeader(output, audioLength, sampleRate)
                        output.close()
                    }} catch (error: Exception) {{
                        android.util.Log.e("PADMA_EVP", "Could not finalize WAV header.", error)
                    }}
                    synchronized(audioLock) {{
                        if (audioRecord === recorder) audioRecord = null
                        recordingThread = null
                        microphoneRecording = false
                    }}
                }}
            }}, "PADMA-EVP-Microphone")
            recordingThread?.start()
            return path
        }}
    }}

    private fun stopWavRecording(): String? {{
        val path: String?
        val recorder: AudioRecord?
        val thread: Thread?
        synchronized(audioLock) {{
            path = outputPath
            if (!microphoneRecording) return path
            microphoneRecording = false
            recorder = audioRecord
            thread = recordingThread
        }}
        try {{
            if (recorder?.recordingState == AudioRecord.RECORDSTATE_RECORDING) {{
                recorder.stop()
            }}
        }} catch (_: Exception) {{}}
        thread?.join(5000)
        return path
    }}

    private fun writeWavHeader(
        output: RandomAccessFile,
        audioLength: Long,
        sampleRate: Int
    ) {{
        val channels = 1
        val bitsPerSample = 16
        val byteRate = sampleRate * channels * bitsPerSample / 8
        output.writeBytes("RIFF")
        writeIntLittleEndian(output, (36L + audioLength).toInt())
        output.writeBytes("WAVE")
        output.writeBytes("fmt ")
        writeIntLittleEndian(output, 16)
        writeShortLittleEndian(output, 1)
        writeShortLittleEndian(output, channels)
        writeIntLittleEndian(output, sampleRate)
        writeIntLittleEndian(output, byteRate)
        writeShortLittleEndian(output, channels * bitsPerSample / 8)
        writeShortLittleEndian(output, bitsPerSample)
        output.writeBytes("data")
        writeIntLittleEndian(output, audioLength.toInt())
    }}

    private fun writeIntLittleEndian(output: RandomAccessFile, value: Int) {{
        output.write(value and 0xff)
        output.write((value shr 8) and 0xff)
        output.write((value shr 16) and 0xff)
        output.write((value shr 24) and 0xff)
    }}

    private fun writeShortLittleEndian(output: RandomAccessFile, value: Int) {{
        output.write(value and 0xff)
        output.write((value shr 8) and 0xff)
    }}

    override fun onDestroy() {{
        try {{ stopWavRecording() }} catch (_: Exception) {{}}
        super.onDestroy()
    }}
}}
""",
    encoding="utf-8",
)

gradle_path = next((path for path in GRADLE_CANDIDATES if path.exists()), None)
if gradle_path is not None:
    gradle = gradle_path.read_text(encoding="utf-8")
    is_kotlin_dsl = gradle_path.name.endswith(".kts")

    # Keep SDK levels aligned with the LiteRT configuration script.
    if is_kotlin_dsl:
        gradle, compile_count = re.subn(
            r"(?m)^(\s*compileSdk\s*=\s*).+$",
            r"\g<1>36",
            gradle,
            count=1,
        )
        gradle, min_count = re.subn(
            r"(?m)^(\s*minSdk\s*=\s*).+$",
            r"\g<1>26",
            gradle,
            count=1,
        )
    else:
        gradle, compile_count = re.subn(
            r"(?m)^(\s*compileSdk(?:Version)?\s+).+$",
            r"\g<1>36",
            gradle,
            count=1,
        )
        gradle, min_count = re.subn(
            r"(?m)^(\s*minSdk(?:Version)?\s+).+$",
            r"\g<1>26",
            gradle,
            count=1,
        )
    if compile_count != 1 or min_count != 1:
        raise SystemExit("Could not safely set Android compileSdk 36 and minSdk 26.")

    # This build targets the user's ARM64 Samsung device. Filter transitive
    # native libraries too; --target-platform alone does not trim every AAR.
    if "abiFilters" not in gradle:
        if is_kotlin_dsl:
            gradle, abi_count = re.subn(
                r'(?m)^(\s*applicationId\s*=\s*["\'][^"\']+["\']\s*)$',
                r'\1\n        ndk { abiFilters += "arm64-v8a" }',
                gradle,
                count=1,
            )
        else:
            gradle, abi_count = re.subn(
                r'(?m)^(\s*applicationId\s+["\'][^"\']+["\']\s*)$',
                r'\1\n        ndk { abiFilters "arm64-v8a" }',
                gradle,
                count=1,
            )
        if abi_count != 1:
            raise SystemExit("Could not restrict Android native libraries to ARM64.")

    gradle = gradle.replace("jvmTarget = '1.8'", "jvmTarget = '17'")
    gradle = gradle.replace('jvmTarget = "1.8"', 'jvmTarget = "17"')

    if "DebugProbesKt.bin" not in gradle:
        android_open = re.search(r"(?m)^android\s*\{\s*$", gradle)
        if not android_open:
            raise SystemExit("Could not find Android Gradle block to exclude debug-only resource.")
        if is_kotlin_dsl:
            exclusion = '''android {
    packaging {
        resources {
            excludes += "DebugProbesKt.bin"
        }
    }
'''
        else:
            exclusion = '''android {
    packagingOptions {
        resources {
            excludes += ["DebugProbesKt.bin"]
        }
    }
'''
        gradle = gradle[:android_open.start()] + exclusion + gradle[android_open.end():]
    gradle_path.write_text(gradle, encoding="utf-8")
,
                r'\\1\\n        ndk { abiFilters += "arm64-v8a" }',
                gradle,
                count=1,
            )
        else:
            gradle, abi_count = re.subn(
                r'(?m)^(\\s*applicationId\\s+["\'][^"\']+["\']\\s*)
        "JavaVersion.VERSION_1_8", "JavaVersion.VERSION_17"
    )
    gradle = gradle.replace("jvmTarget = '1.8'", "jvmTarget = '17'")
    gradle = gradle.replace('jvmTarget = "1.8"', 'jvmTarget = "17"')

    if "DebugProbesKt.bin" not in gradle:
        android_open = re.search(r"(?m)^android\s*\{\s*$", gradle)
        if not android_open:
            raise SystemExit("Could not find Android Gradle block to exclude debug-only resource.")
        if is_kotlin_dsl:
            exclusion = '''android {
    packaging {
        resources {
            excludes += "DebugProbesKt.bin"
        }
    }
'''
        else:
            exclusion = '''android {
    packagingOptions {
        resources {
            excludes += ["DebugProbesKt.bin"]
        }
    }
'''
        gradle = gradle[:android_open.start()] + exclusion + gradle[android_open.end():]
    gradle_path.write_text(gradle, encoding="utf-8")
,
                r'\\1\\n        ndk { abiFilters "arm64-v8a" }',
                gradle,
                count=1,
            )
        if abi_count != 1:
            raise SystemExit("Could not restrict Android native libraries to ARM64.")

    gradle = gradle.replace(
        "JavaVersion.VERSION_1_8", "JavaVersion.VERSION_17"
    )
    gradle = gradle.replace("jvmTarget = '1.8'", "jvmTarget = '17'")
    gradle = gradle.replace('jvmTarget = "1.8"', 'jvmTarget = "17"')

    if "DebugProbesKt.bin" not in gradle:
        android_open = re.search(r"(?m)^android\s*\{\s*$", gradle)
        if not android_open:
            raise SystemExit("Could not find Android Gradle block to exclude debug-only resource.")
        if is_kotlin_dsl:
            exclusion = '''android {
    packaging {
        resources {
            excludes += "DebugProbesKt.bin"
        }
    }
'''
        else:
            exclusion = '''android {
    packagingOptions {
        resources {
            excludes += ["DebugProbesKt.bin"]
        }
    }
'''
        gradle = gradle[:android_open.start()] + exclusion + gradle[android_open.end():]
    gradle_path.write_text(gradle, encoding="utf-8")
