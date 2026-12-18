package id.padmaproject.padma_pawukon

import android.Manifest
import android.content.pm.PackageManager
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.io.RandomAccessFile

class MainActivity : FlutterActivity() {
    companion object {
        private const val EVP_CHANNEL = "id.padmaproject.padma_pawukon/evp"
        private const val SAMPLE_RATE = 44100
    }

    @Volatile private var recording = false
    @Volatile private var dataBytes = 0L
    @Volatile private var recordingFailure: String? = null

    private var audioRecord: AudioRecord? = null
    private var recordingThread: Thread? = null
    private var wavFile: RandomAccessFile? = null
    private var wavPath: String? = null
    private val spiritBox by lazy { SpiritBoxAudioEngine(this) }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            EVP_CHANNEL
        ).setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "startMicrophoneRecording" -> {
                        val path = call.argument<String>("path")
                        if (path.isNullOrBlank()) {
                            result.error("INVALID_PATH", "Recording path is missing.", null)
                        } else {
                            result.success(startMicrophoneRecording(path))
                        }
                    }
                    "stopMicrophoneRecording" -> result.success(stopMicrophoneRecording())
                    "startSpiritBox" -> result.success(spiritBox.start())
                    "stopSpiritBox" -> result.success(spiritBox.stop())
                    "setSpiritBoxOutput" -> {
                        val mode = call.argument<String>("mode") ?: "speaker"
                        result.success(spiritBox.setOutput(mode))
                    }
                    "setSpiritBoxVolume" -> {
                        val value = call.argument<Number>("volume")?.toDouble() ?: 0.35
                        result.success(spiritBox.setVolume(value))
                    }
                    "setSpiritBoxNoise" -> {
                        val mode = call.argument<String>("mode") ?: "off"
                        result.success(spiritBox.setNoise(mode))
                    }
                    "setSpiritBoxEffects" -> {
                        spiritBox.setEffects(
                            reverse = call.argument<Boolean>("reverse") ?: true,
                            pitch = call.argument<Boolean>("pitch") ?: true,
                            reverb = call.argument<Boolean>("reverb") ?: true
                        )
                        result.success(mapOf("success" to true))
                    }
                    "getSpiritBoxStatus" -> result.success(spiritBox.status())
                    else -> result.notImplemented()
                }
            } catch (error: Exception) {
                result.error("EVP_NATIVE_ERROR", error.message ?: error.javaClass.simpleName, null)
            }
        }
    }

    @Synchronized
    @Throws(Exception::class)
    private fun startMicrophoneRecording(path: String): String {
        if (recording || audioRecord != null) {
            throw IllegalStateException("A PADMA microphone recording is already active.")
        }
        if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
            throw SecurityException("Android microphone permission has not been granted.")
        }

        val destination = File(path)
        val parent = destination.parentFile
        if (parent != null && !parent.exists() && !parent.mkdirs()) {
            throw IOException("Could not create the recording directory.")
        }
        val minBuffer = AudioRecord.getMinBufferSize(
            SAMPLE_RATE, AudioFormat.CHANNEL_IN_MONO, AudioFormat.ENCODING_PCM_16BIT
        )
        if (minBuffer <= 0) {
            throw IllegalStateException("The device does not support 44.1 kHz mono PCM recording.")
        }

        val bufferSize = maxOf(minBuffer * 2, 8192)
        val recorder = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
            bufferSize
        )
        if (recorder.state != AudioRecord.STATE_INITIALIZED) {
            recorder.release()
            throw IllegalStateException("Android could not initialize the microphone recorder.")
        }

        val output = RandomAccessFile(destination, "rw")
        try {
            output.setLength(0)
            writeWavHeader(output, 0L)
            recorder.startRecording()
            if (recorder.recordingState != AudioRecord.RECORDSTATE_RECORDING) {
                throw IllegalStateException("Android microphone did not enter recording state.")
            }

            audioRecord = recorder
            wavFile = output
            wavPath = destination.absolutePath
            dataBytes = 0L
            recordingFailure = null
            recording = true

            val worker = Thread({
                val buffer = ByteArray(bufferSize)
                try {
                    while (recording) {
                        val count = recorder.read(buffer, 0, buffer.size, AudioRecord.READ_BLOCKING)
                        if (count > 0) {
                            output.write(buffer, 0, count)
                            dataBytes += count.toLong()
                        } else if (count < 0) {
                            recordingFailure = "AudioRecord.read returned $count"
                            recording = false
                        }
                    }
                } catch (error: Exception) {
                    recordingFailure = error.message ?: error.javaClass.simpleName
                    recording = false
                }
            }, "PADMA-EVP-AudioRecord")
            recordingThread = worker
            worker.start()
            return destination.absolutePath
        } catch (error: Exception) {
            recording = false
            try { recorder.stop() } catch (_: Exception) {}
            recorder.release()
            try { output.close() } catch (_: Exception) {}
            audioRecord = null
            wavFile = null
            recordingThread = null
            wavPath = null
            throw error
        }
    }

    @Synchronized
    @Throws(Exception::class)
    private fun stopMicrophoneRecording(): String? {
        val recorder = audioRecord ?: return wavPath
        recording = false
        try { recorder.stop() } catch (_: Exception) {}

        val worker = recordingThread
        worker?.join(5000)
        if (worker?.isAlive == true) {
            recorder.release()
            worker.join(1000)
        } else {
            recorder.release()
        }

        val output = wavFile
        val completedPath = wavPath
        if (output != null) {
            try {
                writeWavHeader(output, dataBytes)
                output.fd.sync()
            } finally {
                output.close()
            }
        }

        audioRecord = null
        recordingThread = null
        wavFile = null
        wavPath = null

        if (worker?.isAlive == true) {
            throw IllegalStateException("Microphone capture did not stop cleanly.")
        }
        if (dataBytes == 0L) {
            throw IllegalStateException(
                recordingFailure ?: "No audio samples were received from the microphone."
            )
        }
        return completedPath
    }

    private fun writeWavHeader(file: RandomAccessFile, pcmBytes: Long) {
        if (pcmBytes > Int.MAX_VALUE - 36L) {
            throw IOException("Recording exceeds the supported WAV file size.")
        }
        val dataLength = pcmBytes.toInt()
        file.seek(0)
        file.writeBytes("RIFF")
        writeIntLittleEndian(file, dataLength + 36)
        file.writeBytes("WAVE")
        file.writeBytes("fmt ")
        writeIntLittleEndian(file, 16)
        writeShortLittleEndian(file, 1)
        writeShortLittleEndian(file, 1)
        writeIntLittleEndian(file, SAMPLE_RATE)
        writeIntLittleEndian(file, SAMPLE_RATE * 2)
        writeShortLittleEndian(file, 2)
        writeShortLittleEndian(file, 16)
        file.writeBytes("data")
        writeIntLittleEndian(file, dataLength)
        file.seek(44L + pcmBytes)
    }

    private fun writeIntLittleEndian(file: RandomAccessFile, value: Int) {
        file.write(value and 0xff)
        file.write((value ushr 8) and 0xff)
        file.write((value ushr 16) and 0xff)
        file.write((value ushr 24) and 0xff)
    }

    private fun writeShortLittleEndian(file: RandomAccessFile, value: Int) {
        file.write(value and 0xff)
        file.write((value ushr 8) and 0xff)
    }

    override fun onDestroy() {
        try { spiritBox.stop() } catch (_: Exception) {}
        try { stopMicrophoneRecording() } catch (_: Exception) {}
        super.onDestroy()
    }
}
