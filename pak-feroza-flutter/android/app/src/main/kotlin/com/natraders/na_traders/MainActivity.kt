package com.natraders.na_traders

import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioTrack
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.math.sin

class MainActivity : FlutterActivity() {
    private val channel = "na_traders/beep"

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channel).setMethodCallHandler { call, result ->
            if (call.method == "beep") {
                playBeep()
                result.success(null)
            } else {
                result.notImplemented()
            }
        }
    }

    /** Steady ~2050 Hz sine beep, 0.22 s — same as the HTML app's scanner beep.
     * USAGE_MEDIA (not NOTIFICATION): the beep follows the media volume
     * and sounds even when the phone is on silent/vibrate, where a
     * notification-usage sound is muted. Amplitude 0.9 so it is clearly
     * audible as a scanner beep. Same freq/duration/fade, no bass. */
    private fun playBeep() {
        Thread {
            try {
                val sampleRate = 44100
                val durationMs = 220
                val freq = 2050.0
                val count = sampleRate * durationMs / 1000
                val samples = ShortArray(count)
                for (i in 0 until count) {
                    val t = i.toDouble() / sampleRate
                    // Short fade-in/out to avoid clicks.
                    val env = minOf(1.0, i / 500.0, (count - i) / 500.0).coerceAtLeast(0.0)
                    samples[i] = (sin(2.0 * Math.PI * freq * t) * 0.9 * Short.MAX_VALUE * env).toInt().toShort()
                }
                val track = AudioTrack.Builder()
                    .setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_MEDIA)
                            .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                            .build()
                    )
                    .setAudioFormat(
                        AudioFormat.Builder()
                            .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                            .setSampleRate(sampleRate)
                            .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                            .build()
                    )
                    .setBufferSizeInBytes(samples.size * 2)
                    .setTransferMode(AudioTrack.MODE_STATIC)
                    .build()
                track.write(samples, 0, samples.size)
                track.play()
                Thread.sleep(durationMs.toLong() + 30)
                track.stop()
                track.release()
            } catch (_: Exception) {
                // Beep must never crash the app.
            }
        }.start()
    }
}
