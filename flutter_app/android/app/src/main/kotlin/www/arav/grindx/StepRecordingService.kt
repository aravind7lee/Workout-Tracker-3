package www.arav.grindx

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import android.os.Build
import android.os.IBinder
import android.os.SystemClock
import io.flutter.plugin.common.EventChannel

class StepRecordingService : Service(), SensorEventListener {
    private lateinit var sensors: SensorManager
    private var previousTotal: Int? = null
    private var previousEvent = 0L
    private var startedAt = 0L

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        startedAt = SystemClock.elapsedRealtimeNanos()
        previousTotal = null
        previousEvent = 0L
        sensors = getSystemService(SensorManager::class.java)
        val sensor = sensors.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR, true)
            ?: sensors.getDefaultSensor(Sensor.TYPE_STEP_COUNTER, true)
            ?: sensors.getDefaultSensor(Sensor.TYPE_STEP_COUNTER)
            ?: sensors.getDefaultSensor(Sensor.TYPE_STEP_DETECTOR)
        try {
            val notification = recordingNotification()
            if (Build.VERSION.SDK_INT >= 34) {
                startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_HEALTH)
            } else {
                startForeground(NOTIFICATION_ID, notification)
            }
            sensors.unregisterListener(this)
            if (sensor == null || !sensors.registerListener(this, sensor, SensorManager.SENSOR_DELAY_NORMAL)) {
                sink?.error("unsupported", "No compatible step sensor is available.", null)
                stopSelf()
            }
        } catch (_: SecurityException) {
            sink?.error("permission", "Physical activity access is required.", null)
            stopSelf()
        }
        return START_NOT_STICKY
    }

    override fun onSensorChanged(event: SensorEvent) {
        if (event.timestamp < startedAt || event.timestamp <= previousEvent) return
        previousEvent = event.timestamp
        val count = if (event.sensor.type == Sensor.TYPE_STEP_DETECTOR) {
            1
        } else {
            val current = event.values[0].toInt()
            val previous = previousTotal
            previousTotal = current
            if (previous == null) 0 else (current - previous).coerceAtLeast(0)
        }
        val ageMs = (SystemClock.elapsedRealtimeNanos() - event.timestamp) / 1_000_000
        sink?.success(mapOf(
            "count" to count,
            "timestampMs" to System.currentTimeMillis() - ageMs.coerceAtLeast(0),
            "sampleExact" to (event.sensor.type == Sensor.TYPE_STEP_DETECTOR)
        ))
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) = Unit

    override fun onDestroy() {
        if (::sensors.isInitialized) sensors.unregisterListener(this)
        super.onDestroy()
    }

    private fun recordingNotification(): Notification {
        val launch = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )
        val builder = if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(CHANNEL_ID, "Step recording", NotificationManager.IMPORTANCE_LOW)
            )
            Notification.Builder(this, CHANNEL_ID)
        } else {
            @Suppress("DEPRECATION")
            Notification.Builder(this)
        }
        return builder
            .setSmallIcon(R.drawable.ic_stat_grindx)
            .setContentTitle("GrindX is recording steps")
            .setContentText("Open GrindX to pause or finish.")
            .setContentIntent(launch)
            .setOngoing(true)
            .setShowWhen(false)
            .build()
    }

    companion object {
        private const val CHANNEL_ID = "grindx_step_recording"
        private const val NOTIFICATION_ID = 17021
        private var sink: EventChannel.EventSink? = null

        fun streamHandler(context: Context) = object : EventChannel.StreamHandler {
            private val intent = Intent(context, StepRecordingService::class.java)

            override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
                sink = events
                try {
                    if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(intent)
                    else context.startService(intent)
                } catch (_: IllegalStateException) {
                    sink = null
                    events.error("service_unavailable", "Open GrindX to start step recording.", null)
                } catch (_: SecurityException) {
                    sink = null
                    events.error("permission", "Physical activity access is required.", null)
                }
            }

            override fun onCancel(arguments: Any?) {
                sink = null
                context.stopService(intent)
            }
        }
    }
}
