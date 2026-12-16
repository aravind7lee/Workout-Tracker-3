package www.arav.grindx

import android.app.NotificationManager
import android.content.Intent
import android.media.AudioManager
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.AtomicFile
import java.io.File
import java.io.IOException
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.EventChannel
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    companion object {
        private var workoutChannel: MethodChannel? = null

        /** Tells a running app that the water widget logged a glass. */
        fun sendWidgetWater() {
            val channel = workoutChannel ?: return
            Handler(Looper.getMainLooper()).post { channel.invokeMethod("widgetWater", null) }
        }

        /** True when a running app received the lock-screen action. */
        fun sendWorkoutAction(name: String): Boolean {
            val channel = workoutChannel ?: return false
            Handler(Looper.getMainLooper()).post { channel.invokeMethod("workoutAction", name) }
            return true
        }
    }

    override fun onDestroy() {
        workoutChannel = null
        super.onDestroy()
    }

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
        val workout = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "grindx/workout")
        workoutChannel = workout
        workout.setMethodCallHandler { call, result ->
                when (call.method) {
                    "takeWorkoutActions" -> result.success(WorkoutNotification.takeQueuedActions(this))
                    "homeWidgets" -> {
                        HomeWidgets.save(this, call.arguments as? Map<*, *> ?: emptyMap<String, Any>())
                        result.success(null)
                    }
                    "takeWidgetWater" -> result.success(HomeWidgets.takePendingWater(this))
                    "notificationsAllowed" -> result.success(
                        getSystemService(NotificationManager::class.java)?.areNotificationsEnabled() != false)
                    "openNotificationSettings" -> {
                        startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                            .putExtra(Settings.EXTRA_APP_PACKAGE, packageName))
                        result.success(null)
                    }
                    "workoutSoundsAudible" -> {
                        val audio = getSystemService(AudioManager::class.java)
                        result.success(audio?.ringerMode == AudioManager.RINGER_MODE_NORMAL)
                    }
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
                            HomeWidgets.OPEN_STEPS -> "steps"
                            HomeWidgets.OPEN_NUTRITION -> "nutrition"
                            HomeWidgets.LOG_WATER -> "water"
                            HomeWidgets.SCAN_FOOD -> "scan"
                            HomeWidgets.START_RUN -> "run"
                            else -> null
                        }
                        if (action != null) intent.action = Intent.ACTION_MAIN
                        result.success(action)
                    }
                    else -> result.notImplemented()
                }
            }
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "grindx/gym_location")
            .setMethodCallHandler { call, result ->
                val key = call.argument<String>("key")
                if (key == null || !key.matches(Regex("[0-9a-f]{64}"))) {
                    result.error("gym_location", "Invalid storage key", null)
                    return@setMethodCallHandler
                }
                val storage = AtomicFile(File(noBackupFilesDir, "gym-location-$key"))
                try {
                    when (call.method) {
                        "read" -> result.success(
                            if (storage.baseFile.exists()) storage.readFully().toString(Charsets.UTF_8)
                            else null
                        )
                        "write" -> {
                            val location = call.argument<String>("location")
                            if (location == null || location.length > 128) {
                                result.error("gym_location", "Invalid location", null)
                                return@setMethodCallHandler
                            }
                            val stream = storage.startWrite()
                            try {
                                stream.write(location.toByteArray(Charsets.UTF_8))
                                storage.finishWrite(stream)
                            } catch (error: IOException) {
                                storage.failWrite(stream)
                                throw error
                            }
                            result.success(null)
                        }
                        "remove" -> {
                            storage.delete()
                            if (storage.baseFile.exists()) {
                                throw IOException("Could not remove gym location")
                            }
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (_: IOException) {
                    result.error("gym_location", "Gym location storage is unavailable", null)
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
