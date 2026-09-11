package dev.fasoldoctor.fd_platform

import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.StatFs
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

// All of Fasol Doctor's Android code behind one channel (phase-1b decision P1b-3).
// GeneratedPluginRegistrant registers it in every engine, WorkManager's included.
class FdPlatformPlugin : FlutterPlugin, MethodChannel.MethodCallHandler {
    private lateinit var channel: MethodChannel
    private lateinit var context: Context
    private lateinit var speech: Speech

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        speech = Speech(context)
        channel = MethodChannel(binding.binaryMessenger, CHANNEL)
        channel.setMethodCallHandler(this)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        channel.setMethodCallHandler(null)
        speech.shutdown()
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "filesDir" -> result.success(context.filesDir.absolutePath)
                "freeBytes" -> result.success(StatFs(context.filesDir.absolutePath).availableBytes)
                "devicePublicKey" -> result.success(DeviceKeys.publicKeyDer())
                "deviceSign" -> result.success(DeviceKeys.sign(call.argument<ByteArray>("message")!!))
                "readSecret" -> result.success(Secrets.read(context, secretName(call)))
                "writeSecret" -> {
                    Secrets.write(context, secretName(call), call.argument<ByteArray>("bytes")!!)
                    result.success(null)
                }
                "deleteSecret" -> {
                    Secrets.delete(context, secretName(call))
                    result.success(null)
                }
                "dial" -> {
                    val number = call.argument<String>("number")!!
                    require(number.matches(Regex("[0-9+]{3,15}"))) { "not a phone number" }
                    context.startActivity(
                        Intent(Intent.ACTION_DIAL, Uri.parse("tel:$number"))
                            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
                    )
                    result.success(null)
                }
                "speak" -> speech.speak(
                    call.argument<String>("text")!!,
                    call.argument<String>("language")!!,
                    result,
                )
                "stopSpeaking" -> {
                    speech.stop()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            result.error("fd_platform", e.message ?: e.javaClass.simpleName, null)
        }
    }

    private fun secretName(call: MethodCall): String {
        val name = call.argument<String>("name")!!
        require(name.matches(Regex("[a-z_]{1,32}"))) { "bad secret name" }
        return name
    }

    companion object {
        const val CHANNEL = "dev.fasoldoctor/fd_platform"
    }
}
