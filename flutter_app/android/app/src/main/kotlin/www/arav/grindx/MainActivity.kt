package www.arav.grindx

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        WorkoutNotification.refresh(this)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "grindx/workout")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "liveWorkout" -> {
                        WorkoutNotification.update(this, call.arguments as? Map<*, *>)
                        result.success(null)
                    }
                    "restVoice" -> result.success(RestVoiceSchedule.replace(
                        this, (call.arguments as? Number)?.toLong() ?: 0
                    ))
                    "workoutWidget" -> {
                        WorkoutHomeWidget.setSchedule(this, call.arguments as? Map<*, *> ?: emptyMap<String, String>())
                        result.success(null)
                    }
                    "takeWorkoutLaunch" -> {
                        val action = when (intent.action) {
                            WorkoutHomeWidget.START -> "start"
                            WorkoutNotification.RESUME -> "resume"
                            else -> null
                        }
                        if (action != null) intent.action = Intent.ACTION_MAIN
                        result.success(action)
                    }
                    else -> result.notImplemented()
                }
            }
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
