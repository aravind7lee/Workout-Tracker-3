package www.arav.grindx

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioManager
import android.media.MediaPlayer
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager

internal object RestVoiceSchedule {
    private const val REQUEST = 1941453212
    private const val STORAGE = "grindx_rest_voice"

    fun current(context: Context): Long =
        context.getSharedPreferences(STORAGE, Context.MODE_PRIVATE).getLong("deadline", 0)

    private fun token(context: Context, deadline: Long): PendingIntent =
        PendingIntent.getBroadcast(context, REQUEST,
            Intent(context, RestVoiceReceiver::class.java)
                .setData(Uri.parse("grindx://rest/$deadline"))
                .putExtra("deadline", deadline),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    fun replace(context: Context, deadline: Long): Boolean {
        val alarm = context.getSystemService(AlarmManager::class.java)
        val previous = current(context)
        if (previous != 0L) alarm.cancel(token(context, previous))
        val storage = context.getSharedPreferences(STORAGE, Context.MODE_PRIVATE)
        storage.edit().remove("deadline").apply()
        context.stopService(Intent(context, RestVoiceService::class.java))
        val now = System.currentTimeMillis()
        if (deadline <= now || (Build.VERSION.SDK_INT >= 31 && !alarm.canScheduleExactAlarms())) {
            return false
        }
        storage.edit().putLong("deadline", deadline).apply()
        return try {
            alarm.setExactAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,
                maxOf(now + 150, deadline - 10_000), token(context, deadline))
            true
        } catch (_: SecurityException) {
            storage.edit().remove("deadline").apply()
            false
        }
    }
}

class RestVoiceReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val deadline = intent.getLongExtra("deadline", 0)
        if (deadline == 0L || RestVoiceSchedule.current(context) != deadline ||
            deadline < System.currentTimeMillis() - 1_500) return
        val service = Intent(context, RestVoiceService::class.java).putExtra("deadline", deadline)
        try {
            if (Build.VERSION.SDK_INT >= 26) context.startForegroundService(service)
            else context.startService(service)
        } catch (_: IllegalStateException) {
            // The scheduled completion notification still delivers with vibration.
        } catch (_: SecurityException) {
            // The exact-alarm or foreground permission was revoked after scheduling.
        }
    }
}

class RestVoiceService : Service() {
    private val handler = Handler(Looper.getMainLooper())
    private var player: MediaPlayer? = null
    private var lock: PowerManager.WakeLock? = null
    private var focus: AudioFocusRequest? = null
    private val legacyFocus = AudioManager.OnAudioFocusChangeListener {}
    private var legacyFocusHeld = false
    private val attributes = AudioAttributes.Builder()
        .setUsage(AudioAttributes.USAGE_ASSISTANCE_NAVIGATION_GUIDANCE)
        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH).build()

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val deadline = intent?.getLongExtra("deadline", 0) ?: 0
        val channel = "grindx_rest_playback"
        if (Build.VERSION.SDK_INT >= 26) {
            getSystemService(NotificationManager::class.java).createNotificationChannel(
                NotificationChannel(channel, "Rest voice playback", NotificationManager.IMPORTANCE_LOW)
            )
        }
        val notification = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(this, channel)
            else @Suppress("DEPRECATION") Notification.Builder(this)
        startForeground(1941453213, notification.setContentTitle("Workout rest cue")
            .setSmallIcon(R.drawable.ic_stat_grindx).setShowWhen(false).setOnlyAlertOnce(true).build())
        if (deadline == 0L || RestVoiceSchedule.current(this) != deadline) {
            stopSelf(startId)
            return START_NOT_STICKY
        }
        handler.removeCallbacksAndMessages(null)
        lock?.let { if (it.isHeld) it.release() }
        val remaining = (deadline - System.currentTimeMillis()).coerceIn(0, 10_000)
        lock = getSystemService(PowerManager::class.java)
            .newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "grindx:restVoice")
            .apply { acquire(remaining + 3_000) }
        if (remaining in 8_000..10_000) play(R.raw.rest_countdown_voice)
        handler.postDelayed({
            if (RestVoiceSchedule.current(this) == deadline) play(R.raw.rest_complete_voice)
            handler.postDelayed({ stopSelf(startId) }, 1_700)
        }, remaining)
        return START_NOT_STICKY
    }

    @Suppress("DEPRECATION")
    private fun play(resource: Int) {
        releaseAudio()
        val audio = getSystemService(AudioManager::class.java)
        val granted = if (Build.VERSION.SDK_INT >= 26) {
            val request = AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK)
                .setAudioAttributes(attributes).build()
            if (audio.requestAudioFocus(request) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED) {
                focus = request
                true
            } else false
        } else {
            legacyFocusHeld = audio.requestAudioFocus(legacyFocus, AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN_TRANSIENT_MAY_DUCK) == AudioManager.AUDIOFOCUS_REQUEST_GRANTED
            legacyFocusHeld
        }
        if (!granted) return
        try {
            player = MediaPlayer.create(this, resource, attributes, android.media.AudioManager.AUDIO_SESSION_ID_GENERATE)
            player?.setOnCompletionListener { releaseAudio() }
            player?.setOnErrorListener { _, _, _ -> releaseAudio(); true }
            player?.start()
            if (player == null) releaseAudio()
        } catch (_: IllegalStateException) {
            releaseAudio()
        }
    }

    @Suppress("DEPRECATION")
    private fun releaseAudio() {
        player?.release()
        player = null
        val audio = getSystemService(AudioManager::class.java)
        if (Build.VERSION.SDK_INT >= 26) focus?.let(audio::abandonAudioFocusRequest)
        focus = null
        if (legacyFocusHeld) audio.abandonAudioFocus(legacyFocus)
        legacyFocusHeld = false
    }

    override fun onDestroy() {
        handler.removeCallbacksAndMessages(null)
        releaseAudio()
        lock?.let { if (it.isHeld) it.release() }
        lock = null
        super.onDestroy()
    }
}
