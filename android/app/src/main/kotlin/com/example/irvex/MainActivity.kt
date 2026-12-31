package com.example.irvex

import com.example.irvex.ir.IrMethodChannel
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {

    private var irChannel: MethodChannel? = null
    private var irHandler: IrMethodChannel? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val handler = IrMethodChannel(applicationContext)
        irHandler = handler
        irChannel = MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            IR_CHANNEL,
        ).also { channel ->
            channel.setMethodCallHandler(handler)
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        irChannel?.setMethodCallHandler(null)
        irChannel = null
        irHandler?.dispose()
        irHandler = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    private companion object {
        const val IR_CHANNEL = "dev.irvex/ir"
    }
}
