package www.arav.grindx

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.text.NumberFormat
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale

/** Steps, Water and Calories widgets, fed by the app with today's numbers. */
internal object HomeWidgets {
    private const val STORE = "grindx_home_widgets"
    const val OPEN_STEPS = "www.arav.grindx.OPEN_STEPS"
    const val OPEN_NUTRITION = "www.arav.grindx.OPEN_NUTRITION"
    const val LOG_WATER = "www.arav.grindx.LOG_WATER"
    const val SCAN_FOOD = "www.arav.grindx.SCAN_FOOD"
    const val START_RUN = "www.arav.grindx.START_RUN"
    const val WATER_STEP = 250

    private fun today(): String = SimpleDateFormat("yyyy-MM-dd", Locale.US).format(Date())
    private fun format(value: Int): String = NumberFormat.getIntegerInstance().format(value)

    /** Saves the app's numbers and redraws every widget. */
    fun save(context: Context, data: Map<*, *>) {
        val editor = context.getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
        editor.putString("date", data["date"] as? String ?: today())
        for (key in listOf("steps", "stepGoal", "water", "waterGoal", "calories", "calorieGoal")) {
            editor.putInt(key, (data[key] as? Number)?.toInt() ?: 0)
        }
        editor.apply()
        refreshAll(context)
    }

    /** "+250 ml" on the widget: counted here until the app opens. */
    fun addWater(context: Context) {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val pending = prefs.getInt("pendingWater", 0)
        prefs.edit().putInt("pendingWater", (pending + WATER_STEP).coerceAtMost(12000)).apply()
        refreshAll(context)
    }

    /** Water logged on the widget that the app has not added yet. */
    fun takePendingWater(context: Context): Int {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        val pending = prefs.getInt("pendingWater", 0)
        prefs.edit().remove("pendingWater").apply()
        return pending
    }

    fun refreshAll(context: Context) {
        val manager = AppWidgetManager.getInstance(context)
        for (provider in listOf(StepsWidget::class.java, WaterWidget::class.java, CaloriesWidget::class.java)) {
            val ids = manager.getAppWidgetIds(ComponentName(context, provider))
            if (ids.isNotEmpty()) render(context, manager, ids, provider)
        }
    }

    private fun open(context: Context, action: String, code: Int): PendingIntent =
        PendingIntent.getActivity(context, code,
            Intent(context, MainActivity::class.java).setAction(action)
                .addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP),
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    private fun progress(value: Int, goal: Int): Int =
        if (goal <= 0) 0 else (value * 1000L / goal).toInt().coerceIn(0, 1000)

    fun render(context: Context, manager: AppWidgetManager, ids: IntArray, provider: Class<*>) {
        val prefs = context.getSharedPreferences(STORE, Context.MODE_PRIVATE)
        // Yesterday's numbers are not shown as today's.
        val current = prefs.getString("date", null) == today()
        fun value(key: String) = if (current) prefs.getInt(key, 0) else 0
        val views = when (provider) {
            StepsWidget::class.java -> {
                val steps = value("steps")
                val goal = prefs.getInt("stepGoal", 8000).takeIf { it > 0 } ?: 8000
                RemoteViews(context.packageName, R.layout.widget_steps).apply {
                    setTextViewText(R.id.steps_value, format(steps))
                    setTextViewText(R.id.steps_goal, "of ${format(goal)}")
                    setProgressBar(R.id.steps_ring, 1000, progress(steps, goal), false)
                    setContentDescription(R.id.widget_root, "Steps ${format(steps)} of ${format(goal)}")
                    setOnClickPendingIntent(R.id.widget_root, open(context, OPEN_STEPS, 71))
                }
            }
            WaterWidget::class.java -> {
                val water = value("water") + prefs.getInt("pendingWater", 0)
                val goal = prefs.getInt("waterGoal", 3000).takeIf { it > 0 } ?: 3000
                val add = PendingIntent.getBroadcast(context, 72,
                    Intent(context, WaterWidgetReceiver::class.java),
                    PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
                RemoteViews(context.packageName, R.layout.widget_water).apply {
                    setTextViewText(R.id.water_value, "${format(water)} / ${format(goal)} ml")
                    setProgressBar(R.id.water_bar, 1000, progress(water, goal), false)
                    setContentDescription(R.id.widget_root, "Water ${format(water)} of ${format(goal)} millilitres")
                    setOnClickPendingIntent(R.id.widget_root, open(context, OPEN_NUTRITION, 73))
                    setOnClickPendingIntent(R.id.water_add, add)
                }
            }
            else -> {
                val calories = value("calories")
                val goal = prefs.getInt("calorieGoal", 2000).takeIf { it > 0 } ?: 2000
                val left = goal - calories
                RemoteViews(context.packageName, R.layout.widget_calories).apply {
                    setTextViewText(R.id.calories_value, "${format(calories)} / ${format(goal)} kcal")
                    setProgressBar(R.id.calories_bar, 1000, progress(calories, goal), false)
                    setTextViewText(R.id.calories_left,
                        if (left >= 0) "${format(left)} kcal left" else "${format(-left)} kcal over")
                    setContentDescription(R.id.widget_root, "Calories ${format(calories)} of ${format(goal)}")
                    setOnClickPendingIntent(R.id.widget_root, open(context, OPEN_NUTRITION, 74))
                }
            }
        }
        for (id in ids) manager.updateAppWidget(id, views)
    }
}

class StepsWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        HomeWidgets.render(context, manager, ids, StepsWidget::class.java)
}

class WaterWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        HomeWidgets.render(context, manager, ids, WaterWidget::class.java)
}

class CaloriesWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) =
        HomeWidgets.render(context, manager, ids, CaloriesWidget::class.java)
}

class WaterWidgetReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        HomeWidgets.addWater(context)
        // A running app adds it straight away; otherwise on the next open.
        MainActivity.sendWidgetWater()
    }
}
