package com.naman9245.aurafit

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.SharedPreferences
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Paint
import android.graphics.Rect
import android.graphics.Typeface
import android.view.View
import android.widget.RemoteViews
import java.time.LocalDate
import java.time.format.DateTimeParseException
import java.time.temporal.ChronoUnit
import kotlin.math.abs

/**
 * The home-screen widget: calories and protein left today beside Josh or
 * Jeet, with +250 ml and Log food. The app sends it the day's numbers whenever they change;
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
                edit.putString("who", values["who"] as? String ?: "josh")
                edit.putString("kcalTargets", (values["kcalTargets"] as? List<*>).orEmpty().joinToString(","))
                for (key in listOf("kcalEaten", "proteinTarget", "proteinEaten")) {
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
            views.setImageViewResource(
                R.id.widget_buddy,
                if (prefs.getString("who", "") == "jeet") R.drawable.buddy_jeet else R.drawable.buddy_josh,
            )
            if (!prefs.getBoolean("set", false)) {
                number(context, views, "AURA")
                views.setTextViewText(R.id.widget_kcal_label, "")
                views.setTextViewText(R.id.widget_protein, "Open the app to set up your plan")
            } else {
                // Numbers from an earlier day: nothing's eaten yet today.
                val now = LocalDate.now()
                val today = prefs.getString("day", "") == now.toString()
                val kcalLeft = kcalTarget(prefs, now) - (if (today) prefs.getInt("kcalEaten", 0) else 0)
                val proteinLeft = prefs.getInt("proteinTarget", 0) -
                    (if (today) prefs.getInt("proteinEaten", 0) else 0)
                number(context, views, grouped(abs(kcalLeft)))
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

        /**
         * The calories for [now], which weekend flex can make different from
         * the day before's. The app sends them for the two weeks from its day
         * on; after those, the second week comes round again.
         */
        private fun kcalTarget(prefs: SharedPreferences, now: LocalDate): Int {
            val targets = prefs.getString("kcalTargets", "").orEmpty().split(",").mapNotNull(String::toIntOrNull)
            // Kept by a version of the app that sent one for every day.
            if (targets.size < 14) return targets.firstOrNull() ?: prefs.getInt("kcalTarget", 0)
            val days = try {
                ChronoUnit.DAYS.between(LocalDate.parse(prefs.getString("day", "").orEmpty()), now).toInt()
            } catch (_: DateTimeParseException) {
                0
            }
            return targets[if (days < 14) days.coerceAtLeast(0) else 7 + days % 7]
        }

        /**
         * Puts [words] on the widget in the app's own tall letters, drawn as a
         * picture: a widget can only write in the phone's fonts. If the font
         * can't be read, the phone's own does.
         */
        private fun number(context: Context, views: RemoteViews, words: String) {
            val picture = try {
                drawn(context, words)
            } catch (_: RuntimeException) {
                null
            }
            views.setTextViewText(R.id.widget_kcal, words)
            if (picture == null) {
                views.setViewVisibility(R.id.widget_kcal, View.VISIBLE)
                views.setViewVisibility(R.id.widget_kcal_picture, View.GONE)
                return
            }
            views.setImageViewBitmap(R.id.widget_kcal_picture, picture)
            views.setContentDescription(R.id.widget_kcal_picture, words)
            views.setViewVisibility(R.id.widget_kcal_picture, View.VISIBLE)
            views.setViewVisibility(R.id.widget_kcal, View.GONE)
        }

        private fun drawn(context: Context, words: String): Bitmap {
            val height = (38 * context.resources.displayMetrics.density).toInt()
            val paint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                typeface = Typeface.createFromAsset(
                    context.assets,
                    "flutter_assets/assets/fonts/AnybodyTall.ttf",
                )
                color = context.getColor(R.color.aura_volt)
                textSize = 100f
            }
            // As big as makes a digit fill the height; a comma may hang lower.
            val digit = Rect()
            paint.getTextBounds("8", 0, 1, digit)
            paint.textSize = 100f * height * 0.86f / digit.height()
            val width = paint.measureText(words).toInt() + 2
            val bitmap = Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888)
            Canvas(bitmap).drawText(words, 1f, height * 0.87f, paint)
            return bitmap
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
