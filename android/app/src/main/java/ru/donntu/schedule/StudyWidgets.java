package ru.donntu.schedule;

import android.app.PendingIntent;
import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.ComponentName;
import android.content.Context;
import android.content.Intent;
import android.view.View;
import android.widget.RemoteViews;
import ru.donntu.schedule.flutter_lab.MainActivity;
import ru.donntu.schedule.flutter_lab.R;

public final class StudyWidgets {
    public static final String ACTION = "ru.donntu.schedule.OPEN";
    public static final String EXTRA = "open";

    private StudyWidgets() {}

    interface Renderer {
        void render(Context context, AppWidgetManager manager, int id);
    }

    static StudySnapshot read(Context context) {
        return StudySnapshot.parse(context.getSharedPreferences("DonntuSchedule", Context.MODE_PRIVATE).getString("ds_widget", ""));
    }

    static PendingIntent open(Context context, int request, String page) {
        Intent intent = new Intent(context, MainActivity.class).setAction(ACTION).putExtra(EXTRA, page).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK | Intent.FLAG_ACTIVITY_SINGLE_TOP | Intent.FLAG_ACTIVITY_CLEAR_TOP);
        return PendingIntent.getActivity(context, request, intent, PendingIntent.FLAG_UPDATE_CURRENT | PendingIntent.FLAG_IMMUTABLE);
    }

    public static void refresh(Context context) {
        refresh(context, ExamWidgetProvider.class, ExamWidgetProvider::render);
        refresh(context, DeadlineWidgetProvider.class, DeadlineWidgetProvider::render);
    }

    private static void refresh(Context context, Class<? extends AppWidgetProvider> provider, Renderer renderer) {
        AppWidgetManager manager = AppWidgetManager.getInstance(context);
        for (int id : manager.getAppWidgetIds(new ComponentName(context, provider))) renderer.render(context, manager, id);
    }

    static void text(RemoteViews views, int id, String value) {
        views.setTextViewText(id, value);
        views.setViewVisibility(id, value.isEmpty() ? View.GONE : View.VISIBLE);
    }
}
