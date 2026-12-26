package ru.donntu.schedule;

import android.appwidget.AppWidgetManager;
import android.appwidget.AppWidgetProvider;
import android.content.Context;
import android.view.View;
import android.widget.RemoteViews;
import ru.donntu.schedule.flutter_lab.R;

public final class ExamWidgetProvider extends AppWidgetProvider {
    @Override
    public void onUpdate(Context context, AppWidgetManager manager, int[] ids) {
        for (int id : ids) render(context, manager, id);
    }

    @Override
    public void onEnabled(Context context) {
        super.onEnabled(context);
        ScheduleRuntime.refresh(context);
    }

    static void render(Context context, AppWidgetManager manager, int id) {
        long now = System.currentTimeMillis();
        StudySnapshot.Exam exam = StudyWidgets.read(context).next(now);
        RemoteViews views = new RemoteViews(context.getPackageName(), R.layout.exam_widget);
        views.setOnClickPendingIntent(R.id.exam_root, StudyWidgets.open(context, 21, exam == null ? "session" : "next-exam"));
        if (exam == null) {
            StudyWidgets.text(views, R.id.exam_days, "Экзаменов нет");
            StudyWidgets.text(views, R.id.exam_subject, "");
            StudyWidgets.text(views, R.id.exam_details, "");
            views.setViewVisibility(R.id.exam_ready, View.GONE);
        } else {
            StudyWidgets.text(views, R.id.exam_days, StudySnapshot.daysLeft(now, exam.start));
            StudyWidgets.text(views, R.id.exam_subject, exam.subject);
            StudyWidgets.text(views, R.id.exam_details, exam.details(now));
            StudyWidgets.text(views, R.id.exam_ready, exam.ready < 0 ? "" : "Готовность " + exam.ready + " %");
        }
        manager.updateAppWidget(id, views);
    }
}
