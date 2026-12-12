package www.arav.grindx

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        EventChannel(flutterEngine.dartExecutor.binaryMessenger, "grindx/step_events")
            .setStreamHandler(StepRecordingService.streamHandler(applicationContext))
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "grindx/device_clock")
            .setMethodCallHandler { call, result ->
                if (call.method == "timeZone") {
                    result.success(TimeZone.getDefault().id)
                } else {
                    result.notImplemented()
                }
            }
    }
}
