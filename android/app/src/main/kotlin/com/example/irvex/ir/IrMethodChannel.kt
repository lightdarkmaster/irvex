package com.example.irvex.ir

import android.content.Context
import android.hardware.ConsumerIrManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

/**
 * Exposes the platform [ConsumerIrManager] over a MethodChannel.
 *
 * Channel contract:
 *  - `hasIrEmitter` -> Boolean
 *  - `getCarrierFrequencies` -> List<Map<String, Int>> with `min` and `max` in Hz
 *  - `transmit({frequency: Int, pattern: List<Int>})` -> null
 *
 * Errors use `result.error(code, message, details)` with codes
 * NO_IR_EMITTER, UNSUPPORTED_FREQUENCY, INVALID_ARGUMENTS,
 * PERMISSION_DENIED, TRANSMIT_FAILED and IR_UNAVAILABLE.
 */
class IrMethodChannel(context: Context) : MethodChannel.MethodCallHandler {

    private val consumerIr: ConsumerIrManager? =
        context.applicationContext.getSystemService(Context.CONSUMER_IR_SERVICE) as? ConsumerIrManager

    private val mainHandler = Handler(Looper.getMainLooper())

    // ConsumerIrManager.transmit() blocks for the full pattern duration.
    // A single serial worker keeps the platform/UI thread responsive while
    // preserving strict command order and identical pattern timing.
    private val transmitExecutor = Executors.newSingleThreadExecutor { runnable ->
        Thread(runnable, "irvex-ir-transmit").apply { isDaemon = true }
    }

    @Volatile
    private var disposed = false

    fun dispose() {
        disposed = true
        transmitExecutor.shutdownNow()
        mainHandler.removeCallbacksAndMessages(null)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "hasIrEmitter" -> result.success(hasIrEmitter())
            "getCarrierFrequencies" -> handleGetCarrierFrequencies(result)
            "transmit" -> handleTransmit(call, result)
            else -> result.notImplemented()
        }
    }

    private fun hasIrEmitter(): Boolean {
        val ir = consumerIr ?: return false
        return try {
            ir.hasIrEmitter()
        } catch (_: RuntimeException) {
            false
        }
    }

    private fun handleGetCarrierFrequencies(result: MethodChannel.Result) {
        if (!hasIrEmitter()) {
            result.success(emptyList<Map<String, Int>>())
            return
        }

        val ir = consumerIr
        if (ir == null) {
            result.success(emptyList<Map<String, Int>>())
            return
        }

        try {
            result.success(ir.carrierFrequencies.orEmpty().map { it.toMap() })
        } catch (error: RuntimeException) {
            result.error(
                "IR_UNAVAILABLE",
                "Could not read the IR emitter's carrier frequency ranges.",
                null,
            )
        }
    }

    private fun handleTransmit(call: MethodCall, result: MethodChannel.Result) {
        val frequency = parseFrequency(call.argument<Any>("frequency"))
        if (frequency == null) {
            result.error(
                "INVALID_ARGUMENTS",
                "Carrier frequency must be a positive 32-bit integer in Hz.",
                null,
            )
            return
        }

        val pattern = parsePattern(call.argument<Any>("pattern"))
        if (pattern == null) {
            result.error(
                "INVALID_ARGUMENTS",
                "Timing pattern must contain an even, non-zero number of positive microsecond durations.",
                null,
            )
            return
        }

        try {
            transmitExecutor.execute {
                if (disposed) {
                    postError(
                        result,
                        "IR_UNAVAILABLE",
                        "The IR bridge is no longer available.",
                        null,
                    )
                    return@execute
                }
                performTransmit(frequency, pattern, result)
            }
        } catch (_: RejectedExecutionException) {
            result.error(
                "IR_UNAVAILABLE",
                "The IR bridge is no longer available.",
                null,
            )
        }
    }

    private fun performTransmit(
        frequency: Int,
        pattern: IntArray,
        result: MethodChannel.Result,
    ) {
        val ir = consumerIr
        if (ir == null || !hasIrEmitter()) {
            postError(
                result,
                "NO_IR_EMITTER",
                "This phone has no IR emitter reported by Android.",
                null,
            )
            return
        }

        // Read ranges defensively: if the driver cannot report them, let
        // ConsumerIrManager.transmit validate the frequency instead.
        val ranges: List<ConsumerIrManager.CarrierFrequencyRange> = try {
            ir.carrierFrequencies.orEmpty().toList()
        } catch (_: RuntimeException) {
            emptyList()
        }

        if (ranges.isNotEmpty() && ranges.none { frequency in it.minFrequency..it.maxFrequency }) {
            postError(
                result,
                "UNSUPPORTED_FREQUENCY",
                "This phone's IR emitter does not support ${frequency} Hz. " +
                    "Supported ranges: ${describeRanges(ranges)}.",
                mapOf(
                    "frequency" to frequency,
                    "ranges" to ranges.map { it.toMap() },
                ),
            )
            return
        }

        try {
            ir.transmit(frequency, pattern)
            postSuccess(result)
        } catch (error: IllegalArgumentException) {
            // Some vendor implementations do not publish ranges and reject
            // the frequency here instead.
            postError(
                result,
                "UNSUPPORTED_FREQUENCY",
                "The IR emitter rejected ${frequency} Hz: ${error.message ?: "carrier frequency not supported"}.",
                mapOf(
                    "frequency" to frequency,
                    "ranges" to ranges.map { it.toMap() },
                ),
            )
        } catch (error: SecurityException) {
            postError(
                result,
                "PERMISSION_DENIED",
                "Android denied permission to transmit infrared signals.",
                null,
            )
        } catch (error: RuntimeException) {
            postError(
                result,
                "TRANSMIT_FAILED",
                "The IR emitter failed while transmitting: ${error.message ?: "unknown driver error"}.",
                null,
            )
        }
    }

    private fun postSuccess(result: MethodChannel.Result) {
        mainHandler.post {
            if (!disposed) {
                runCatching { result.success(null) }
            }
        }
    }

    private fun postError(
        result: MethodChannel.Result,
        code: String,
        message: String,
        details: Any?,
    ) {
        mainHandler.post {
            if (!disposed) {
                runCatching { result.error(code, message, details) }
            }
        }
    }

    private fun parseFrequency(raw: Any?): Int? {
        if (raw !is Int && raw !is Long) return null
        val value = (raw as Number).toLong()
        if (value <= 0L || value > Int.MAX_VALUE.toLong()) return null
        return value.toInt()
    }

    private fun parsePattern(raw: Any?): IntArray? {
        if (raw !is List<*>) return null
        if (raw.isEmpty() || raw.size % 2 != 0) return null

        val pattern = IntArray(raw.size)
        for (index in raw.indices) {
            val item = raw[index]
            if (item !is Int && item !is Long) return null
            val value = (item as Number).toLong()
            if (value <= 0L || value > Int.MAX_VALUE.toLong()) return null
            pattern[index] = value.toInt()
        }
        return pattern
    }

    private fun ConsumerIrManager.CarrierFrequencyRange.toMap(): Map<String, Int> =
        mapOf("min" to minFrequency, "max" to maxFrequency)

    private fun describeRanges(ranges: List<ConsumerIrManager.CarrierFrequencyRange>): String =
        ranges.joinToString(separator = ", ") { "${it.minFrequency}-${it.maxFrequency} Hz" }
}
