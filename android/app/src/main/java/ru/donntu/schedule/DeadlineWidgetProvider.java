package ru.donntu.schedule;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.os.Bundle;
import android.view.View;
import android.widget.RemoteViews;
import java.util.List;
import ru.donntu.schedule.flutter_lab.R;

public final class DeadlineWidgetProvider extends AppWidgetProvider {
    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        for (int id : ids) render(context, manager, id);
    }

    @Override
    public void onAppWidgetOptionsChanged(Context context, AppWidgetManager manager, int id, Bundle options) {
        render(context, manager, id);
    }

    @Override
    public void onEnabled(Context context) {
        super.onEnabled(context);
        ScheduleRuntime.refresh(context);
    }

    private static int rowsFor(AppWidgetManager manager, int id) {
        int height = manager.getAppWidgetOptions(id).getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_HEIGHT, 160);
        return Math.max(1, Math.min(8, (height - 56) / 48));
    }

    static void render(Context context, AppWidgetManager manager, int id) {
        long now = System.currentTimeMillis();
        List<StudySnapshot.Deadline> all = StudyWidgets.read(context).deadlines;
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.deadline_widget);
        views.setOnClickPendingIntent(R.id.deadline_root, StudyWidgets.open(context, 22, "deadlines"));
        views.setOnClickPendingIntent(R.id.deadline_add, StudyWidgets.open(context, 23, "deadlines?new=1"));
        views.setViewVisibility(R.id.deadline_empty, all.isEmpty() ? View.VISIBLE : View.GONE);
        views.removeAllViews(R.id.deadline_list);
        for (StudySnapshot.Deadline item : all.subList(0, Math.min(rowsFor(manager, id), all.size()))) {
            RemoteViews row = new RemoteViews(context.getPackageName(), R.layout.deadline_widget_row);
            StudyWidgets.text(row, R.id.deadline_title, item.title);
            StudyWidgets.text(row, R.id.deadline_details, item.details(now));
            views.addView(R.id.deadline_list, row);
        }
        manager.updateAppWidget(id, views);
    }
}
