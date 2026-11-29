package com.naman9245.aurafit

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.widget.RemoteViews
import java.time.LocalDate
import kotlin.math.abs

/**
 * The home-screen widget: calories and protein left today, with +250 ml
 * and Log food. The app sends it the day's numbers whenever they change;
 * the buttons open the app, which does the logging, so the diary is only
 * ever written in one place.
 */
class TodayWidget : AppWidgetProvider() {
    override fun onUpdate(context: Context, manager: AppWidgetManager, ids: IntArray) {
        val views = views(context)
        ids.forEach { manager.updateAppWidget(it, views) }
    }

    companion object {
        const val ACTION_WATER = "com.naman9245.aurafit.ADD_WATER"
        const val ACTION_LOG = "com.naman9245.aurafit.LOG_FOOD"
        private const val PREFS = "aura_today_widget"

        /** Keeps the day's numbers, or forgets them with no plan, and redraws. */
        fun save(context: Context, values: Map<*, *>?) {
            val edit = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit()
            if (values == null) {
                edit.clear()
            } else {
                edit.putBoolean("set", true)
                edit.putString("day", values["day"] as? String ?: "")
                for (key in listOf("kcalTarget", "kcalEaten", "proteinTarget", "proteinEaten")) {
                    edit.putInt(key, (values[key] as? Number)?.toInt() ?: 0)
                }
            }
            edit.apply()
            refresh(context)
        }

        private fun refresh(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val ids = manager.getAppWidgetIds(ComponentName(context, TodayWidget::class.java))
            if (ids.isEmpty()) return
            val views = views(context)
            ids.forEach { manager.updateAppWidget(it, views) }
        }

        private fun views(context: Context): RemoteViews {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            val views = RemoteViews(context.packageName, R.layout.today_widget)
            if (!prefs.getBoolean("set", false)) {
                views.setTextViewText(R.id.widget_kcal, "AURA")
                views.setTextViewText(R.id.widget_kcal_label, "")
                views.setTextViewText(R.id.widget_protein, "Open the app to set up your plan")
            } else {
                // Numbers from an earlier day: nothing's eaten yet today.
                val today = prefs.getString("day", "") == LocalDate.now().toString()
                val kcalLeft = prefs.getInt("kcalTarget", 0) - (if (today) prefs.getInt("kcalEaten", 0) else 0)
                val proteinLeft = prefs.getInt("proteinTarget", 0) -
                    (if (today) prefs.getInt("proteinEaten", 0) else 0)
                views.setTextViewText(R.id.widget_kcal, grouped(abs(kcalLeft)))
                views.setTextViewText(R.id.widget_kcal_label, if (kcalLeft >= 0) "kcal left" else "kcal over")
                views.setTextViewText(
                    R.id.widget_protein,
                    if (proteinLeft <= 0) "Protein target reached" else "$proteinLeft g protein to go",
                )
            }
            views.setOnClickPendingIntent(R.id.widget_root, open(context, Intent.ACTION_MAIN, 0))
            views.setOnClickPendingIntent(R.id.widget_water, open(context, ACTION_WATER, 1))
            views.setOnClickPendingIntent(R.id.widget_log, open(context, ACTION_LOG, 2))
            return views
        }

        /** 1,240 kcal, as the app writes it. */
        private fun grouped(n: Int): String {
            val digits = n.toString()
            return if (digits.length <= 3) digits else "${digits.dropLast(3)},${digits.takeLast(3)}"
        }

        private fun open(context: Context, action: String, code: Int): PendingIntent {
            val intent = Intent(context, MainActivity::class.java).apply {
                this.action = action
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            }
            return PendingIntent.getActivity(
                context,
                code,
                intent,
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
            )
        }
    }
}
