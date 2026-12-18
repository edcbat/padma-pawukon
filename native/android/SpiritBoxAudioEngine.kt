package id.padmaproject.padma_pawukon

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioDeviceInfo
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import java.io.ByteArrayOutputStream
import java.io.File
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.PI
import kotlin.math.max
import kotlin.math.min
import kotlin.random.Random

/**
 * Offline sample-bank sweep engine.
 *
 * Reads local WAV/OGG assets, selects short random fragments, applies a small
 * CPU DSP chain, and streams mono PCM to AudioTrack on a dedicated worker.
 * It does not access FM tuner hardware or the network.
 */
class SpiritBoxAudioEngine(private val context: Context) {
    companion object {
        private const val SAMPLE_RATE = 44100
        private const val BANK_ASSET_DIR = "flutter_assets/assets/audio_bank"
        private const val MIN_FRAGMENT_MS = 50
        private const val MAX_FRAGMENT_MS = 350
    }

    private data class AudioClip(val name: String, val samples: ShortArray)

    private val stateLock = Any()
    private val running = AtomicBoolean(false)
    private val random = Random(System.nanoTime())

    @Volatile private var worker: Thread? = null
    @Volatile private var track: AudioTrack? = null
    @Volatile private var outputMode: String = "speaker"
    @Volatile private var noiseMode: String = "off"
    @Volatile private var volume: Float = 0.35f
    @Volatile private var reverseEnabled: Boolean = true
    @Volatile private var pitchEnabled: Boolean = true
    @Volatile private var reverbEnabled: Boolean = true

    private var bank: List<AudioClip> = emptyList()

    fun start(): Map<String, Any> = synchronized(stateLock) {
        if (running.get()) return mapOf("running" to true, "clipCount" to bank.size)
        bank = loadAudioBank()
        if (bank.isEmpty()) {
            throw IllegalStateException(
                "Bank audio lokal kosong. Tambahkan file WAV atau OGG ke assets/audio_bank."
            )
        }

        val minBuffer = AudioTrack.getMinBufferSize(
            SAMPLE_RATE,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuffer <= 0) {
            throw IllegalStateException("Perangkat tidak mendukung output PCM mono 44,1 kHz.")
        }

        val output = AudioTrack.Builder()
            .setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                    .build()
            )
            .setAudioFormat(
                AudioFormat.Builder()
                    .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                    .setSampleRate(SAMPLE_RATE)
                    .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                    .build()
            )
            .setTransferMode(AudioTrack.MODE_STREAM)
            .setBufferSizeInBytes(max(minBuffer * 2, 16384))
            .build()

        if (output.state != AudioTrack.STATE_INITIALIZED) {
            output.release()
            throw IllegalStateException("AudioTrack gagal diinisialisasi.")
        }

        track = output
        val routed = applyOutputRoute(output)
        if (!routed) {
            track = null
            output.release()
            throw IllegalStateException(
                if (outputMode == "wired") {
                    "Headphone kabel tidak terdeteksi. Sambungkan headphone atau pilih speaker."
                } else {
                    "Speaker bawaan tidak tersedia."
                }
            )
        }
        output.setVolume(volume)
        output.play()
        running.set(true)

        val thread = Thread({ sweepLoop(output) }, "PADMA-SpiritBox-Audio")
        worker = thread
        thread.start()

        mapOf(
            "running" to true,
            "clipCount" to bank.size,
            "sampleRate" to SAMPLE_RATE,
            "outputMode" to outputMode,
            "routedDevice" to routedDeviceName(output)
        )
    }

    fun stop() = synchronized(stateLock) {
        if (!running.getAndSet(false) && track == null) {
            return mapOf("running" to false)
        }
        val output = track
        try { output?.pause() } catch (_: Exception) {}
        try { output?.flush() } catch (_: Exception) {}
        try { output?.stop() } catch (_: Exception) {}

        val oldWorker = worker
        if (oldWorker != null && oldWorker !== Thread.currentThread()) {
            oldWorker.join(2000)
        }
        try { output?.release() } catch (_: Exception) {}
        track = null
        worker = null
        mapOf("running" to false)
    }

    fun setOutput(mode: String): Map<String, Any> {
        require(mode == "speaker" || mode == "wired") {
            "Output harus speaker atau wired."
        }
        outputMode = mode
        val output = track
        if (output != null) {
            val found = applyOutputRoute(output)
            if (!found) {
                return mapOf<String, Any>(
                    "success" to false,
                    "outputMode" to mode,
                    "message" to if (mode == "wired") {
                        "Headphone kabel belum terdeteksi; pilih speaker atau sambungkan headphone."
                    } else {
                        "Speaker perangkat tidak tersedia."
                    },
                    "routedDevice" to routedDeviceName(output)
                )
            }
        }
        return mapOf<String, Any>(
            "success" to true,
            "outputMode" to mode,
            "routedDevice" to (output?.let { routedDeviceName(it) } ?: "system-default")
        )
    }

    fun setVolume(value: Double): Map<String, Any> {
        volume = value.coerceIn(0.0, 1.0).toFloat()
        track?.setVolume(volume)
        return mapOf("volume" to volume.toDouble())
    }

    fun setNoise(mode: String): Map<String, Any> {
        require(mode in setOf("off", "white", "pink")) {
            "Noise harus off, white, atau pink."
        }
        noiseMode = mode
        return mapOf("noiseMode" to mode)
    }

    fun setEffects(reverse: Boolean, pitch: Boolean, reverb: Boolean) {
        reverseEnabled = reverse
        pitchEnabled = pitch
        reverbEnabled = reverb
    }

    fun status(): Map<String, Any> = mapOf(
        "running" to running.get(),
        "clipCount" to bank.size,
        "outputMode" to outputMode,
        "noiseMode" to noiseMode,
        "volume" to volume.toDouble(),
        "routedDevice" to (track?.let { routedDeviceName(it) } ?: "system-default")
    )

    private fun loadAudioBank(): List<AudioClip> {
        val names = context.assets.list(BANK_ASSET_DIR)
            ?.filter { it.endsWith(".wav", true) || it.endsWith(".ogg", true) }
            ?.sorted()
            ?: emptyList()
        val clips = ArrayList<AudioClip>()
        for (name in names) {
            val assetPath = "$BANK_ASSET_DIR/$name"
            try {
                val samples = if (name.endsWith(".wav", true)) {
                    decodeWav(context.assets.open(assetPath).use { it.readBytes() })
                } else {
                    decodeOgg(assetPath, name)
                }
                if (samples.size > SAMPLE_RATE / 5) {
                    clips.add(AudioClip(name, samples))
                }
            } catch (error: Exception) {
                android.util.Log.e("PADMA_SPIRIT", "Skip audio asset $name", error)
            }
        }
        return clips
    }

    private fun decodeWav(bytes: ByteArray): ShortArray {
        require(bytes.size >= 44) { "WAV terlalu pendek." }
        val buffer = ByteBuffer.wrap(bytes).order(ByteOrder.LITTLE_ENDIAN)
        require(String(bytes, 0, 4, Charsets.US_ASCII) == "RIFF" &&
            String(bytes, 8, 4, Charsets.US_ASCII) == "WAVE") {
            "Header WAV tidak valid."
        }

        var format = -1
        var channels = 0
        var sampleRate = 0
        var bitsPerSample = 0
        var dataOffset = -1
        var dataLength = 0
        var cursor = 12

        while (cursor + 8 <= bytes.size) {
            val chunkId = String(bytes, cursor, 4, Charsets.US_ASCII)
            val chunkSize = buffer.getInt(cursor + 4).coerceAtLeast(0)
            val payload = cursor + 8
            if (payload + chunkSize > bytes.size) break
            when (chunkId) {
                "fmt " -> {
                    if (chunkSize >= 16) {
                        format = buffer.getShort(payload).toInt() and 0xffff
                        channels = buffer.getShort(payload + 2).toInt() and 0xffff
                        sampleRate = buffer.getInt(payload + 4)
                        bitsPerSample = buffer.getShort(payload + 14).toInt() and 0xffff
                    }
                }
                "data" -> {
                    dataOffset = payload
                    dataLength = chunkSize
                }
            }
            cursor = payload + chunkSize + (chunkSize and 1)
        }

        require(format == 1 && channels in 1..2 && bitsPerSample == 16) {
            "WAV harus PCM 16-bit mono/stereo."
        }
        require(dataOffset >= 0 && dataLength >= 2 && sampleRate > 0) {
            "Chunk data atau sample rate WAV tidak valid."
        }

        val frameCount = dataLength / (2 * channels)
        val mono = ShortArray(frameCount)
        var offset = dataOffset
        for (i in 0 until frameCount) {
            var sum = 0
            repeat(channels) {
                sum += buffer.getShort(offset).toInt()
                offset += 2
            }
            mono[i] = (sum / channels).coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
        }
        return resample(mono, sampleRate)
    }

    private fun decodeOgg(assetPath: String, fileName: String): ShortArray {
        val temp = File.createTempFile("padma-audio-bank-", ".ogg", context.cacheDir)
        try {
            context.assets.open(assetPath).use { input ->
                temp.outputStream().use { output -> input.copyTo(output) }
            }
            val extractor = MediaExtractor()
            var codec: MediaCodec? = null
            try {
                extractor.setDataSource(temp.absolutePath)
                var audioTrackIndex = -1
                var inputFormat: MediaFormat? = null
                for (i in 0 until extractor.trackCount) {
                    val candidate = extractor.getTrackFormat(i)
                    val mime = candidate.getString(MediaFormat.KEY_MIME) ?: continue
                    if (mime.startsWith("audio/")) {
                        audioTrackIndex = i
                        inputFormat = candidate
                        break
                    }
                }
                require(audioTrackIndex >= 0 && inputFormat != null) {
                    "OGG tidak memiliki track audio: $fileName"
                }
                val selectedFormat = inputFormat
                    ?: throw IllegalArgumentException("OGG audio format is null.")

                extractor.selectTrack(audioTrackIndex)
                val mime = selectedFormat.getString(MediaFormat.KEY_MIME)
                    ?: throw IllegalArgumentException("MIME OGG tidak diketahui.")
                codec = MediaCodec.createDecoderByType(mime)
                codec.configure(selectedFormat, null, null, 0)
                codec.start()

                val outputBytes = ByteArrayOutputStream()
                val info = MediaCodec.BufferInfo()
                var inputDone = false
                var outputDone = false
                var outputRate = selectedFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                var outputChannels = selectedFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                var pcmEncoding = AudioFormat.ENCODING_PCM_16BIT
                var idleLoops = 0

                while (!outputDone && idleLoops < 5000) {
                    var madeProgress = false
                    if (!inputDone) {
                        val inputIndex = codec.dequeueInputBuffer(10000)
                        if (inputIndex >= 0) {
                            val inputBuffer = codec.getInputBuffer(inputIndex)
                                ?: throw IllegalStateException("OGG decoder input buffer null.")
                            inputBuffer.clear()
                            val size = extractor.readSampleData(inputBuffer, 0)
                            if (size < 0) {
                                codec.queueInputBuffer(
                                    inputIndex, 0, 0, 0L, MediaCodec.BUFFER_FLAG_END_OF_STREAM
                                )
                                inputDone = true
                            } else {
                                codec.queueInputBuffer(
                                    inputIndex, 0, size, extractor.sampleTime, 0
                                )
                                extractor.advance()
                            }
                            madeProgress = true
                        }
                    }

                    val outputIndex = codec.dequeueOutputBuffer(info, 10000)
                    when {
                        outputIndex >= 0 -> {
                            val outputBuffer = codec.getOutputBuffer(outputIndex)
                            if (outputBuffer != null && info.size > 0) {
                                val copy = outputBuffer.duplicate()
                                copy.position(info.offset)
                                copy.limit(info.offset + info.size)
                                val data = ByteArray(copy.remaining())
                                copy.get(data)
                                outputBytes.write(data)
                            }
                            outputDone = (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM) != 0
                            codec.releaseOutputBuffer(outputIndex, false)
                            madeProgress = true
                        }
                        outputIndex == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                            val outputFormat = codec.outputFormat
                            outputRate = outputFormat.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                            outputChannels = outputFormat.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                            if (outputFormat.containsKey(MediaFormat.KEY_PCM_ENCODING)) {
                                pcmEncoding = outputFormat.getInteger(MediaFormat.KEY_PCM_ENCODING)
                            }
                            madeProgress = true
                        }
                        outputIndex == MediaCodec.INFO_TRY_AGAIN_LATER -> Unit
                    }
                    idleLoops = if (madeProgress) 0 else idleLoops + 1
                }

                require(outputDone) { "OGG decoder timeout untuk $fileName." }
                val decodedBytes = outputBytes.toByteArray()
                val decoded = if (pcmEncoding == AudioFormat.ENCODING_PCM_FLOAT) {
                    val floatBuffer = ByteBuffer.wrap(decodedBytes).order(ByteOrder.LITTLE_ENDIAN).asFloatBuffer()
                    val mono = ShortArray(floatBuffer.remaining() / outputChannels)
                    for (i in mono.indices) {
                        var sum = 0.0
                        repeat(outputChannels) { sum += floatBuffer.get().toDouble() }
                        mono[i] = (sum / outputChannels * 32767.0).toInt()
                            .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                    }
                    mono
                } else {
                    require(pcmEncoding == AudioFormat.ENCODING_PCM_16BIT) {
                        "OGG decoder returned unsupported PCM encoding $pcmEncoding."
                    }
                    val pcm = ByteBuffer.wrap(decodedBytes).order(ByteOrder.LITTLE_ENDIAN)
                    val frames = decodedBytes.size / (2 * outputChannels)
                    ShortArray(frames) {
                        var sum = 0
                        repeat(outputChannels) { sum += pcm.short.toInt() }
                        (sum / outputChannels).coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                    }
                }
                return resample(decoded, outputRate)
            } finally {
                try { codec?.stop() } catch (_: Exception) {}
                try { codec?.release() } catch (_: Exception) {}
                extractor.release()
            }
        } finally {
            temp.delete()
        }
    }

    private fun resample(input: ShortArray, sourceRate: Int): ShortArray {
        if (sourceRate == SAMPLE_RATE || input.isEmpty()) return input
        val outputSize = (input.size.toLong() * SAMPLE_RATE / sourceRate).toInt().coerceAtLeast(1)
        val output = ShortArray(outputSize)
        for (i in output.indices) {
            val position = i.toDouble() * sourceRate / SAMPLE_RATE
            val left = position.toInt().coerceIn(0, input.lastIndex)
            val right = (left + 1).coerceAtMost(input.lastIndex)
            val fraction = position - left
            output[i] = (input[left] * (1.0 - fraction) + input[right] * fraction)
                .toInt().coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
        }
        return output
    }

    private fun sweepLoop(output: AudioTrack) {
        var pink0 = 0.0
        var pink1 = 0.0
        var pink2 = 0.0
        var pink3 = 0.0
        var delay = FloatArray(SAMPLE_RATE / 12)
        var delayIndex = 0
        var previousInput = 0.0
        var highPass = 0.0
        var lowPass = 0.0

        while (running.get()) {
            try {
                val clip = bank.random(random)
                val fragmentMs = random.nextInt(MIN_FRAGMENT_MS, MAX_FRAGMENT_MS + 1)
                val sampleCount = (SAMPLE_RATE * fragmentMs / 1000).coerceAtLeast(1)
                    .coerceAtMost(clip.samples.size)
                val start = if (clip.samples.size > sampleCount) {
                    random.nextInt(0, clip.samples.size - sampleCount + 1)
                } else 0
                val source = clip.samples.copyOfRange(start, start + sampleCount)

                val fragment = if (reverseEnabled && random.nextInt(100) < 20) {
                    source.reversedArray()
                } else source

                val pitched = if (pitchEnabled && random.nextInt(100) < 30) {
                    applyPitchVariation(fragment, random.nextDouble(0.92, 1.08))
                } else fragment

                val pcm = ShortArray(pitched.size)
                val fadeSamples = (SAMPLE_RATE * 0.010).toInt().coerceAtLeast(1)
                val dt = 1.0 / SAMPLE_RATE
                val highPassAlpha = 1.0 / (1.0 + 2.0 * PI * 280.0 * dt)
                val lowPassAlpha = 1.0 / (1.0 + 1.0 / (2.0 * PI * 3600.0 * dt))

                for (i in pitched.indices) {
                    val input = pitched[i] / 32768.0
                    highPass = highPassAlpha * (highPass + input - previousInput)
                    previousInput = input
                    lowPass += lowPassAlpha * (highPass - lowPass)
                    var sample = lowPass

                    if (reverbEnabled) {
                        val delayed = delay[delayIndex]
                        delay[delayIndex] = (sample + delayed * 0.20).toFloat()
                        delayIndex = (delayIndex + 1) % delay.size
                        sample += delayed * 0.18
                    }

                    val envelope = min(
                        1.0,
                        min((i + 1).toDouble() / fadeSamples,
                            (pitched.size - i).toDouble() / fadeSamples)
                    ).coerceAtLeast(0.0)

                    val noise = when (noiseMode) {
                        "white" -> random.nextDouble(-1.0, 1.0) * 0.07
                        "pink" -> {
                            val white = random.nextDouble(-1.0, 1.0)
                            pink0 = 0.99886 * pink0 + white * 0.0555179
                            pink1 = 0.99332 * pink1 + white * 0.0750759
                            pink2 = 0.96900 * pink2 + white * 0.1538520
                            pink3 = 0.86650 * pink3 + white * 0.3104856
                            ((pink0 + pink1 + pink2 + pink3 + white * 0.5362) * 0.11)
                                .coerceIn(-0.25, 0.25)
                        }
                        else -> 0.0
                    }

                    sample = (sample + noise) * envelope * volume
                    pcm[i] = (sample * 32767.0).toInt()
                        .coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
                }

                var offset = 0
                while (running.get() && offset < pcm.size) {
                    val written = output.write(
                        pcm, offset, pcm.size - offset, AudioTrack.WRITE_BLOCKING
                    )
                    if (written <= 0) {
                        throw IllegalStateException("AudioTrack.write returned $written")
                    }
                    offset += written
                }

                val silenceMs = random.nextLong(50L, 351L)
                if (running.get()) Thread.sleep(silenceMs)
            } catch (error: InterruptedException) {
                Thread.currentThread().interrupt()
                break
            } catch (error: Exception) {
                android.util.Log.e("PADMA_SPIRIT", "Sweep failed", error)
                if (running.get()) {
                    try { Thread.sleep(100L) } catch (_: InterruptedException) { break }
                }
            }
        }
    }

    private fun applyPitchVariation(input: ShortArray, factor: Double): ShortArray {
        if (input.size < 2) return input
        // Resample around the source midpoint. This is a simple pitch/speed
        // effect, not a duration-preserving time-stretch algorithm.
        val outputSize = (input.size / factor).toInt().coerceIn(1, input.size * 2)
        val output = ShortArray(outputSize)
        for (i in output.indices) {
            val position = (i * factor).coerceIn(0.0, input.lastIndex.toDouble())
            val left = position.toInt()
            val right = (left + 1).coerceAtMost(input.lastIndex)
            val fraction = position - left
            output[i] = (input[left] * (1.0 - fraction) + input[right] * fraction)
                .toInt().coerceIn(Short.MIN_VALUE.toInt(), Short.MAX_VALUE.toInt()).toShort()
        }
        return output
    }

    private fun applyOutputRoute(output: AudioTrack): Boolean {
        val manager = context.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val devices = manager.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        val desired = if (outputMode == "wired") {
            devices.firstOrNull {
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                    it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES
            }
        } else {
            devices.firstOrNull { it.type == AudioDeviceInfo.TYPE_BUILTIN_SPEAKER }
        } ?: return false

        return output.setPreferredDevice(desired)
    }

    private fun routedDeviceName(output: AudioTrack): String {
        val route = output.routedDevice
        return when (route?.type) {
            AudioDeviceInfo.TYPE_BUILTIN_SPEAKER -> "speaker"
            AudioDeviceInfo.TYPE_WIRED_HEADSET,
            AudioDeviceInfo.TYPE_WIRED_HEADPHONES -> "wired"
            else -> route?.productName?.toString() ?: "system-default"
        }
    }
}
