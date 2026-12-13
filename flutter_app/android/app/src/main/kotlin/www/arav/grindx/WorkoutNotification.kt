package www.arav.grindx

import android.Manifest
import android.app.Activity
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build

internal object WorkoutNotification {
    private const val CHANNEL = "grindx_live_workout"
    private const val ID = 1941453210
    private const val PERMISSION = 8321
    private const val STORE = "grindx_lock_screen"
    const val RESUME = "www.arav.grindx.RESUME_WORKOUT"
    private var permissionAsked = false

    fun update(activity: Activity, snapshot: Map<*, *>?) {
        val prefs = activity.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val update = prefs.edit().clear()
        if (snapshot != null) {
            update.putString("exercise", snapshot["exercise"] as? String)
            update.putInt("set", (snapshot["set"] as? Number)?.toInt() ?: 0)
            update.putBoolean("paused", snapshot["paused"] == true)
            update.putLong("deadline", (snapshot["deadline"] as? Number)?.toLong() ?: 0)
            update.putBoolean("active", true)
        }
        update.apply()
        val alarms = activity.getSystemService(AlarmManager::class.java)
        val expiry = PendingIntent.getBroadcast(activity, ID,
            Intent(activity, WorkoutCountdownReceiver::class.java),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        alarms.cancel(expiry)
        if (snapshot != null && Build.VERSION.SDK_INT >= 33 && !permissionAsked &&
            activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
            permissionAsked = true
            activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), PERMISSION)
        }
        refresh(activity)
        val deadline = prefs.getLong("deadline", 0)
        if (deadline > System.currentTimeMillis()) {
            alarms.set(AlarmManager.RTC_WAKEUP, deadline, expiry)
        }
    }

    fun refresh(context: Context) {
        val manager = context.getSystemService(NotificationManager::class.java)
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("active", false)) {
            manager.cancel(ID)
            return
        }
        if (Build.VERSION.SDK_INT >= 33 &&
            context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
        if (Build.VERSION.SDK_INT >= 26) {
            manager.createNotificationChannel(NotificationChannel(CHANNEL, "Live workout", NotificationManager.IMPORTANCE_LOW))
        }
        val open = PendingIntent.getActivity(context, ID,
            Intent(context, MainActivity::class.java).setAction(RESUME)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val deadline = prefs.getLong("deadline", 0)
        val resting = deadline > System.currentTimeMillis() && Build.VERSION.SDK_INT >= 24
        val set = prefs.getInt("set", 0)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else @Suppress("DEPRECATION") Notification.Builder(context)
        builder.setSmallIcon(R.drawable.ic_stat_grindx)
            .setContentTitle(prefs.getString("exercise", null) ?: "Workout in progress")
            .setContentText(listOfNotNull(
                if (set > 0) "Set $set" else null,
                if (resting) "Rest remaining" else if (prefs.getBoolean("paused", false)) "Paused" else "Workout in progress"
            ).joinToString(" · "))
            .setContentIntent(open).setOngoing(true).setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC).setShowWhen(resting)
        if (resting && Build.VERSION.SDK_INT >= 24) {
            builder.setWhen(deadline).setUsesChronometer(true).setChronometerCountDown(true)
        }
        manager.notify(ID, builder.build())
    }
}

class WorkoutCountdownReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        WorkoutNotification.refresh(context)
    }
}
