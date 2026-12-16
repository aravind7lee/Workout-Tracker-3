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
import android.graphics.drawable.Icon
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
            update.putInt("total", (snapshot["total"] as? Number)?.toInt() ?: 0)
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
        val total = prefs.getInt("total", 0)
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context, CHANNEL)
            else @Suppress("DEPRECATION") Notification.Builder(context)
        builder.setSmallIcon(R.drawable.ic_stat_grindx)
            .setContentTitle(prefs.getString("exercise", null) ?: "Workout in progress")
            .setContentText(listOfNotNull(
                if (set > 0 && total >= set) "Set $set of $total" else if (set > 0) "Set $set" else null,
                if (resting) "Rest remaining" else if (prefs.getBoolean("paused", false)) "Paused" else "Workout in progress"
            ).joinToString(" · "))
            .setContentIntent(open).setOngoing(true).setOnlyAlertOnce(true)
            .setVisibility(Notification.VISIBILITY_PUBLIC).setShowWhen(resting)
        if (resting && Build.VERSION.SDK_INT >= 24) {
            builder.setWhen(deadline).setUsesChronometer(true).setChronometerCountDown(true)
        }
        if (resting) {
            builder.addAction(action(context, ACTION_SKIP, "Skip rest", 1))
        } else if (set > 0 && !prefs.getBoolean("paused", false)) {
            builder.addAction(action(context, ACTION_DONE, "Done set", 2))
        }
        manager.notify(ID, builder.build())
    }

    const val ACTION_SKIP = "skip"
    const val ACTION_DONE = "done"
    private const val QUEUE = "queued_actions"

    private fun action(context: Context, name: String, title: String, code: Int): Notification.Action {
        val intent = PendingIntent.getBroadcast(context, ID + code,
            Intent(context, WorkoutActionReceiver::class.java).putExtra("action", name),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        return Notification.Action.Builder(
            Icon.createWithResource(context, R.drawable.ic_stat_grindx), title, intent).build()
    }

    /** Applies a lock-screen tap: show the result at once, then tell the app. */
    fun handleAction(context: Context, name: String) {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        if (!prefs.getBoolean("active", false)) return
        if (name == ACTION_SKIP) prefs.edit().putLong("deadline", 0).apply()
        refresh(context)
        if (!MainActivity.sendWorkoutAction(name)) {
            // The app is not running: it applies this when it opens.
            val queue = prefs.getString(QUEUE, "") ?: ""
            prefs.edit().putString(QUEUE, if (queue.isEmpty()) name else "$queue,$name").apply()
        }
    }

    fun takeQueuedActions(context: Context): List<String> {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val queue = prefs.getString(QUEUE, "") ?: ""
        prefs.edit().remove(QUEUE).apply()
        return queue.split(',').filter { it == ACTION_SKIP || it == ACTION_DONE }
    }
}

class WorkoutActionReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val name = intent.getStringExtra("action") ?: return
        WorkoutNotification.handleAction(context, name)
    }
}

class WorkoutCountdownReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        WorkoutNotification.refresh(context)
    }
}
