package uz.geoagro.mobile

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.os.Bundle
import android.view.View
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetPlugin
import es.antonborri.home_widget.HomeWidgetProvider
import org.json.JSONArray
import java.text.SimpleDateFormat
import java.util.Calendar
import java.util.Locale

/**
 * Виджет «мои плантации» на домашнем экране. Данные кладёт приложение
 * (lib/src/core/services/home_widget_service.dart), сам виджет в сеть не ходит.
 * Тап открывает приложение с Uri geoagro://widget/<экран>, куда вести —
 * решает HomeWidgetService.routeFor.
 */
class GeoAgroWidget : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (id in appWidgetIds) {
            appWidgetManager.updateAppWidget(
                id, views(context, appWidgetManager.getAppWidgetOptions(id), widgetData))
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle,
    ) {
        appWidgetManager.updateAppWidget(
            appWidgetId, views(context, newOptions, HomeWidgetPlugin.getData(context)))
    }

    private fun views(context: Context, options: Bundle, data: SharedPreferences): RemoteViews {
        // Ширина в портрете (min), высота в портрете (max), dp.
        val width = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH)
        val height = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MAX_HEIGHT)
        val layout = when {
            width in 1 until 250 -> R.layout.widget_small
            height in 1 until 280 -> R.layout.widget_wide
            else -> R.layout.widget_large
        }
        val v = RemoteViews(context.packageName, layout)
        v.setOnClickPendingIntent(android.R.id.background, open(context, "home"))
        v.setOnClickPendingIntent(R.id.map_button, open(context, "map"))
        // Низкая ячейка: кнопка не влезает под числа.
        v.setViewVisibility(R.id.footer, if (height in 1 until 170) View.GONE else View.VISIBLE)

        if (!data.getBoolean("signed_in", false)) {
            v.setViewVisibility(R.id.content, View.GONE)
            v.setViewVisibility(R.id.footer, View.GONE)
            v.setViewVisibility(R.id.message, View.VISIBLE)
            // Ключа нет — приложение ещё ни разу не загрузило данные.
            v.setTextViewText(
                R.id.message, if (data.contains("signed_in")) "Ilovaga kiring" else "Ilovani oçing")
            v.setTextViewText(R.id.updated, "")
            return v
        }

        val rejected = data.getInt("rejected", 0)
        val pending = data.getInt("pending", 0)
        val approved = data.getInt("approved", 0)
        val queued = data.getInt("queued", 0)
        v.setTextViewText(R.id.updated, updatedLabel(data.getLong("updated_at", 0)))
        v.setTextViewText(R.id.rejected_count, "$rejected")
        v.setOnClickPendingIntent(R.id.rejected, open(context, "rejected"))

        if (layout == R.layout.widget_small) {
            v.setTextViewText(R.id.pending_line, "$pending körib çiqilmoqda")
            return v
        }

        v.setTextViewText(R.id.pending_count, "$pending")
        v.setTextViewText(R.id.approved_count, "$approved")
        v.setOnClickPendingIntent(R.id.pending_row, open(context, "pending"))
        v.setOnClickPendingIntent(R.id.approved_row, open(context, "approved"))
        v.setTextViewText(R.id.queued, if (queued > 0) "$queued ta yozuv navbatda" else "")
        if (layout == R.layout.widget_large) large(context, v, height, data, rejected, pending, approved)
        return v
    }

    private fun large(
        context: Context,
        v: RemoteViews,
        height: Int,
        data: SharedPreferences,
        rejected: Int,
        pending: Int,
        approved: Int,
    ) {
        val total = rejected + pending + approved
        v.setViewVisibility(R.id.bar, if (total > 0) View.VISIBLE else View.GONE)
        if (total > 0) {
            // Ненулевая доля видна хотя бы полоской в 2%.
            fun share(n: Int) = if (n > 0) maxOf(n * 1000 / total, 20) else 0
            val bad = share(rejected)
            v.setProgressBar(R.id.bar, 1000, bad, false)
            v.setInt(R.id.bar, "setSecondaryProgress", minOf(bad + share(pending), 1000))
        }

        val rows = runCatching { JSONArray(data.getString("rows", "[]")) }.getOrElse { JSONArray() }
        // Над строками ~240dp: шапка, числа, полоса, заголовок, кнопка.
        val fit = ((height - 240) / 48).coerceIn(1, 3)
        val ids = listOf(
            Triple(R.id.row1, R.id.row1_title, R.id.row1_meta),
            Triple(R.id.row2, R.id.row2_title, R.id.row2_meta),
            Triple(R.id.row3, R.id.row3_title, R.id.row3_meta),
        )
        ids.forEachIndexed { i, (row, title, meta) ->
            val item = if (i < fit) rows.optJSONObject(i) else null
            v.setViewVisibility(row, if (item == null) View.GONE else View.VISIBLE)
            if (item != null) {
                v.setTextViewText(title, item.optString("title"))
                v.setTextViewText(meta, item.optString("meta"))
                v.setOnClickPendingIntent(row, open(context, "plantation?id=${item.optInt("id")}"))
            }
        }
        v.setViewVisibility(R.id.rows_empty, if (rows.length() == 0) View.VISIBLE else View.GONE)
    }

    /**
     * Когда загружены числа: «14:05» сегодня, «keça 14:05» вчера, «15.12»
     * раньше — чтобы вчерашние данные не выглядели сегодняшними.
     * Перерисовка раз в 30 мин (updatePeriodMillis) меняет подпись сама.
     */
    private fun updatedLabel(at: Long): String {
        if (at <= 0) return ""
        val then = Calendar.getInstance().apply { timeInMillis = at }
        val days = startOfDay(Calendar.getInstance()).daysTo(startOfDay(then.clone() as Calendar))
        val time = SimpleDateFormat("HH:mm", Locale.ROOT).format(then.time)
        return when (days) {
            0 -> time
            1 -> "keça $time"
            else -> SimpleDateFormat("dd.MM", Locale.ROOT).format(then.time)
        }
    }

    private fun startOfDay(c: Calendar) = c.apply {
        set(Calendar.HOUR_OF_DAY, 0); set(Calendar.MINUTE, 0)
        set(Calendar.SECOND, 0); set(Calendar.MILLISECOND, 0)
    }

    // Округление гасит час перевода часов.
    private fun Calendar.daysTo(earlier: Calendar) =
        Math.round((timeInMillis - earlier.timeInMillis) / 86_400_000.0).toInt()

    private fun open(context: Context, path: String) =
        HomeWidgetLaunchIntent.getActivity(
            context, MainActivity::class.java, Uri.parse("geoagro://widget/$path"))
}
