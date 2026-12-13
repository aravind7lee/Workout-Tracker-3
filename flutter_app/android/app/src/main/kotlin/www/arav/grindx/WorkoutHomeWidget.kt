package www.arav.grindx

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.util.Calendar

class WorkoutHomeWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val weekday = (Calendar.getInstance().get(Calendar.DAY_OF_WEEK) + 5) % 7 + 1
        val name = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
            .getString(weekday.toString(), null)
        val launch = PendingIntent.getActivity(context, 61,
            Intent(context, MainActivity::class.java).setAction(START)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        for (id in ids) {
            val views = RemoteViews(context.packageName, R.layout.workout_home_widget)
            views.setTextViewText(R.id.today_workout, name ?: "No workout scheduled")
            views.setOnClickPendingIntent(R.id.widget_start_workout, launch)
            manager.updateAppWidget(id, views)
        }
    }

    companion object {
        const val START = "www.arav.grindx.START_WORKOUT"
        private const val STORE = "grindx_workout_widget"

        fun setSchedule(context: Context, schedule: Map<*, *>) {
            val editor = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit().clear()
            for ((day, title) in schedule) {
                if (day is String && title is String) editor.putString(day, title)
            }
            editor.apply()
            val manager = AppWidgetManager.getInstance(context)
            WorkoutHomeWidget().onUpdate(context, manager,
                manager.getAppWidgetIds(ComponentName(context, WorkoutHomeWidget::class.java)))
        }
    }
}
