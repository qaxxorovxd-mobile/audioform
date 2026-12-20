package uz.audioform.audioform

import android.media.AudioFormat
import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedOutputStream
import java.io.FileOutputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import kotlin.math.PI
import kotlin.math.cos
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "audioform/decoder")
            .setMethodCallHandler { call, result ->
                if (call.method != "decode") {
                    result.notImplemented()
                    return@setMethodCallHandler
                }
                val input = call.argument<String>("input")!!
                val output = call.argument<String>("output")!!
                Thread {
                    try {
                        val n = AudioToPcm.decode(input, output)
                        main.post { result.success(n) }
                    } catch (e: Throwable) {
                        main.post { result.error("decode", e.message ?: e.toString(), null) }
                    }
                }.apply { priority = Thread.NORM_PRIORITY - 1 }.start()
            }
    }
}

/** Decodes any audio track (audio or video container) to 16 kHz mono float32 LE. */
object AudioToPcm {
    private const val TARGET = 16000

    fun decode(input: String, output: String): Int {
        val extractor = MediaExtractor()
        extractor.setDataSource(input)
        var track = -1
        var format: MediaFormat? = null
        for (i in 0 until extractor.trackCount) {
            val f = extractor.getTrackFormat(i)
            val mime = f.getString(MediaFormat.KEY_MIME) ?: continue
            if (mime.startsWith("audio/")) {
                track = i; format = f; break
            }
        }
        if (track < 0 || format == null) {
            extractor.release()
            throw IllegalStateException("no-audio-track")
        }
        extractor.selectTrack(track)
        val mime = format.getString(MediaFormat.KEY_MIME)!!
        val codec = MediaCodec.createDecoderByType(mime)
        codec.configure(format, null, null, 0)
        codec.start()

        var srcRate = format.getInteger(MediaFormat.KEY_SAMPLE_RATE)
        var channels = format.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
        var floatPcm = false
        var resampler = Resampler(srcRate)

        val out = BufferedOutputStream(FileOutputStream(output), 1 shl 16)
        val bb = ByteBuffer.allocate(4).order(ByteOrder.LITTLE_ENDIAN)
        var written = 0
        val emit: (Float) -> Unit = { v ->
            bb.clear(); bb.putFloat(v); out.write(bb.array(), 0, 4); written++
        }

        val info = MediaCodec.BufferInfo()
        var inputDone = false
        var outputDone = false
        try {
            while (!outputDone) {
                if (!inputDone) {
                    val inIdx = codec.dequeueInputBuffer(10_000)
                    if (inIdx >= 0) {
                        val buf = codec.getInputBuffer(inIdx)!!
                        val size = extractor.readSampleData(buf, 0)
                        if (size < 0) {
                            codec.queueInputBuffer(inIdx, 0, 0, 0, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
                            inputDone = true
                        } else {
                            codec.queueInputBuffer(inIdx, 0, size, extractor.sampleTime, 0)
                            extractor.advance()
                        }
                    }
                }
                val outIdx = codec.dequeueOutputBuffer(info, 10_000)
                when {
                    outIdx == MediaCodec.INFO_OUTPUT_FORMAT_CHANGED -> {
                        val f = codec.outputFormat
                        srcRate = f.getInteger(MediaFormat.KEY_SAMPLE_RATE)
                        channels = f.getInteger(MediaFormat.KEY_CHANNEL_COUNT)
                        floatPcm = f.containsKey(MediaFormat.KEY_PCM_ENCODING) &&
                            f.getInteger(MediaFormat.KEY_PCM_ENCODING) == AudioFormat.ENCODING_PCM_FLOAT
                        resampler = Resampler(srcRate)
                    }
                    outIdx >= 0 -> {
                        val buf = codec.getOutputBuffer(outIdx)!!
                        buf.position(info.offset)
                        buf.limit(info.offset + info.size)
                        val data = buf.slice().order(ByteOrder.nativeOrder())
                        if (floatPcm) {
                            val fb = data.asFloatBuffer()
                            val frames = fb.remaining() / channels
                            for (i in 0 until frames) {
                                var acc = 0f
                                for (c in 0 until channels) acc += fb.get()
                                resampler.push(acc / channels, emit)
                            }
                        } else {
                            val sb = data.asShortBuffer()
                            val frames = sb.remaining() / channels
                            for (i in 0 until frames) {
                                var acc = 0f
                                for (c in 0 until channels) acc += sb.get() / 32768f
                                resampler.push(acc / channels, emit)
                            }
                        }
                        codec.releaseOutputBuffer(outIdx, false)
                        if (info.flags and MediaCodec.BUFFER_FLAG_END_OF_STREAM != 0) outputDone = true
                    }
                }
            }
        } finally {
            out.flush()
            out.close()
            try { codec.stop() } catch (_: Throwable) {}
            codec.release()
            extractor.release()
        }
        return written
    }

    /** 4th-order low-pass (two RBJ biquads) followed by linear interpolation. */
    private class Resampler(private val src: Int) {
        private val step = src.toDouble() / TARGET
        private var pos = 0.0
        private var idx = 0L
        private var prev = 0f
        private val lp1 = if (src > TARGET) Biquad(src, 7200.0) else null
        private val lp2 = if (src > TARGET) Biquad(src, 7200.0) else null

        fun push(raw: Float, emit: (Float) -> Unit) {
            var x = raw
            if (lp1 != null) x = lp2!!.run(lp1.run(x))
            if (src == TARGET) { emit(x); return }
            while (pos <= idx) {
                val f = (pos - (idx - 1)).toFloat()
                emit(prev + (x - prev) * f)
                pos += step
            }
            prev = x
            idx++
        }
    }

    private class Biquad(rate: Int, cutoff: Double) {
        private val b0: Double; private val b1: Double; private val b2: Double
        private val a1: Double; private val a2: Double
        private var x1 = 0.0; private var x2 = 0.0; private var y1 = 0.0; private var y2 = 0.0

        init {
            val w = 2 * PI * cutoff / rate
            val alpha = sin(w) / (2 * 0.7071)
            val cw = cos(w)
            val a0 = 1 + alpha
            b0 = (1 - cw) / 2 / a0
            b1 = (1 - cw) / a0
            b2 = (1 - cw) / 2 / a0
            a1 = -2 * cw / a0
            a2 = (1 - alpha) / a0
        }

        fun run(x: Float): Float {
            val y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2
            x2 = x1; x1 = x.toDouble(); y2 = y1; y1 = y
            return y.toFloat()
        }
    }

}
