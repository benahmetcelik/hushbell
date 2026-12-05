package com.benahmetcelik.hushbell

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.widget.RemoteViews
import es.antonborri.home_widget.HomeWidgetProvider

class NextAlarmWidget : HomeWidgetProvider() {
    override fun onUpdate(context: Context, appWidgetManager: AppWidgetManager, appWidgetIds: IntArray, widgetData: SharedPreferences) {
        for (id in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.next_alarm_widget)
            views.setTextViewText(R.id.hb_line1, widgetData.getString("hb_line1", "—"))
            views.setTextViewText(R.id.hb_more, widgetData.getString("hb_more", ""))
            appWidgetManager.updateAppWidget(id, views)
        }
    }
}
