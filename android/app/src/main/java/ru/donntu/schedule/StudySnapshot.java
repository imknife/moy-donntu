package ru.donntu.schedule;

import java.time.LocalDate;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import org.json.JSONArray;
import org.json.JSONException;
import org.json.JSONObject;

public final class StudySnapshot {
    private static final int LIMIT = 40;
    public final List<Exam> exams = new ArrayList<>();
    public final List<Deadline> deadlines = new ArrayList<>();

    public static StudySnapshot parse(String raw) {
        StudySnapshot out = new StudySnapshot();
        try {
            JSONObject data = new JSONObject(raw);
            JSONArray exams = data.optJSONArray("exams");
            for (int i = 0; exams != null && i < Math.min(LIMIT, exams.length()); i++) out.exams.add(new Exam(exams.getJSONObject(i)));
            JSONArray deadlines = data.optJSONArray("deadlines");
            for (int i = 0; deadlines != null && i < Math.min(LIMIT, deadlines.length()); i++) out.deadlines.add(new Deadline(deadlines.getJSONObject(i)));
        } catch (JSONException | RuntimeException broken) {
            return new StudySnapshot();
        }
        return out;
    }

    public Exam next(long now) {
        for (Exam exam : exams) if (exam.end > now) return exam;
        return null;
    }

    public static String daysLeft(long now, long at) {
        long days = ChronoUnit.DAYS.between(ScheduleSnapshot.dateOf(now), ScheduleSnapshot.dateOf(at));
        if (days <= 0) return "Сегодня";
        if (days == 1) return "Завтра";
        return days + " " + plural(days, "день", "дня", "дней");
    }

    public static String plural(long count, String one, String few, String many) {
        long tens = count % 100, units = count % 10;
        if (tens >= 11 && tens <= 14) return many;
        if (units == 1) return one;
        return units >= 2 && units <= 4 ? few : many;
    }

    public static final class Exam {
        public final long start, end;
        public final String subject, kind, rooms;
        public final int ready;

        Exam(JSONObject j) throws JSONException {
            String date = j.getString("date");
            start = ScheduleSnapshot.instant(date, j.getInt("start"));
            end = ScheduleSnapshot.instant(date, j.getInt("end"));
            subject = j.getString("subject");
            kind = j.optString("kind", "");
            rooms = j.optString("rooms", "");
            ready = j.optInt("ready", -1);
        }

        public String details(long now) {
            String when = ScheduleSnapshot.sameDay(now, start) ? ScheduleSnapshot.time(start) : ScheduleSnapshot.dayLabel(now, start) + ", " + ScheduleSnapshot.time(start);
            return kind + " · " + when + (rooms.isEmpty() ? "" : " · ауд. " + rooms);
        }
    }

    public static final class Deadline {
        public final String title, subject;
        public final long due;
        public final boolean timed;

        Deadline(JSONObject j) throws JSONException {
            title = j.getString("title");
            subject = j.optString("subject", "");
            timed = j.optInt("minute", -1) >= 0;
            LocalDate.parse(j.getString("due"));
            due = ScheduleSnapshot.instant(j.getString("due"), timed ? j.getInt("minute") : 1439);
        }

        public String details(long now) {
            String when = due < now ? "Просрочено" : ScheduleSnapshot.dayLabel(now, due) + (timed ? ", " + ScheduleSnapshot.time(due) : "");
            return subject.isEmpty() ? when : when + " · " + subject;
        }
    }
}
