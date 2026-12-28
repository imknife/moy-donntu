package ru.donntu.schedule;

import android.app.Notification;
import android.app.NotificationChannel;
import android.app.NotificationManager;
import android.content.Context;
import android.content.SharedPreferences;
import android.os.Build;
import android.security.keystore.KeyGenParameterSpec;
import android.security.keystore.KeyProperties;
import android.util.Base64;
import android.util.Log;
import androidx.core.app.NotificationCompat;
import androidx.core.app.NotificationManagerCompat;
import org.json.JSONArray;
import org.json.JSONObject;
import ru.donntu.schedule.flutter_lab.R;
import java.io.BufferedReader;
import java.io.InputStreamReader;
import java.net.HttpURLConnection;
import java.net.URL;
import java.nio.charset.StandardCharsets;
import java.security.KeyStore;
import javax.crypto.Cipher;
import javax.crypto.KeyGenerator;
import javax.crypto.SecretKey;
import javax.crypto.spec.GCMParameterSpec;

public final class AceWatch {
    private static final String CHANNEL = "grades";
    private static final String STORE = "DonntuAce";
    private static final String KEY = "donntu_ace_watch";
    private static final int NOTICE = 3600;
    private static final long PAUSE = 2 * 3_600_000L;

    private AceWatch() { }

    public static synchronized boolean save(Context context, String raw) {
        SharedPreferences store = context.getSharedPreferences(STORE, Context.MODE_PRIVATE);
        if (raw == null || raw.isEmpty()) {
            store.edit().clear().commit();
            return true;
        }
        try {
            store.edit().putString("data", seal(raw)).putLong("checked", System.currentTimeMillis()).commit();
            return true;
        } catch (Exception error) {
            Log.w("DonntuSchedule", "Не удалось сохранить проверку оценок", error);
            store.edit().clear().commit();
            return false;
        }
    }

    public static synchronized void check(Context context) {
        SharedPreferences store = context.getSharedPreferences(STORE, Context.MODE_PRIVATE);
        String sealed = store.getString("data", "");
        long now = System.currentTimeMillis();
        long checked = store.getLong("checked", 0);
        if (sealed.isEmpty() || !ScheduleRuntime.mayNotify(context) || (now >= checked && now - checked < PAUSE)) return;
        store.edit().putLong("checked", now).commit();
        try {
            JSONObject data = new JSONObject(open(sealed));
            JSONObject answer = fetch(data.getString("url"), data.getString("token"));
            if (answer == null) {
                store.edit().clear().commit();
                return;
            }
            JSONObject book = answer.optInt("state") == 1 ? answer.optJSONObject("data") : null;
            JSONArray rows = book == null ? null : book.optJSONArray("zachBook");
            if (rows == null) return;
            JSONObject known = data.optJSONObject("marks");
            if (known == null) known = new JSONObject();
            int sem = book.optInt("currentSem");
            StringBuilder news = new StringBuilder();
            int count = 0;
            for (int i = 0; i < rows.length(); i++) {
                JSONObject row = rows.getJSONObject(i);
                String mark = row.isNull("mark") ? "" : row.optString("mark").trim();
                if (mark.isEmpty() || (sem > 0 && row.optInt("sem") != sem)) continue;
                String key = row.optInt("sem") + "|" + row.optString("controlForm") + "|" + row.optString("dis");
                if (mark.equals(known.optString(key))) continue;
                known.put(key, mark);
                if (count++ > 0) news.append('\n');
                news.append(row.optString("dis")).append(": ").append(mark);
            }
            if (count == 0) return;
            data.put("marks", known);
            store.edit().putString("data", seal(data.toString())).commit();
            notice(context, count == 1 ? "Новая запись в зачётке" : "Новые записи в зачётке: " + count, news.toString());
        } catch (Exception error) {
            Log.w("DonntuSchedule", "Проверка зачётки не удалась: " + error.getClass().getSimpleName());
        }
    }

    private static JSONObject fetch(String address, String token) throws Exception {
        if (!address.startsWith("https://")) throw new IllegalArgumentException();
        HttpURLConnection connection = (HttpURLConnection) new URL(address).openConnection();
        connection.setConnectTimeout(8000);
        connection.setReadTimeout(12000);
        connection.setInstanceFollowRedirects(false);
        connection.setRequestProperty("Accept", "application/json");
        connection.setRequestProperty("Authorization", "Bearer " + token);
        try {
            int status = connection.getResponseCode();
            if (status == 401 || status == 403) return null;
            if (status != 200) throw new IllegalStateException();
            try (BufferedReader reader = new BufferedReader(new InputStreamReader(connection.getInputStream(), StandardCharsets.UTF_8))) {
                StringBuilder out = new StringBuilder();
                String line;
                while ((line = reader.readLine()) != null) out.append(line);
                return new JSONObject(out.toString());
            }
        } finally {
            connection.disconnect();
        }
    }

    private static SecretKey key() throws Exception {
        KeyStore keys = KeyStore.getInstance("AndroidKeyStore");
        keys.load(null);
        SecretKey saved = (SecretKey) keys.getKey(KEY, null);
        if (saved != null) return saved;
        KeyGenerator generator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore");
        generator.init(new KeyGenParameterSpec.Builder(KEY, KeyProperties.PURPOSE_ENCRYPT | KeyProperties.PURPOSE_DECRYPT)
            .setBlockModes(KeyProperties.BLOCK_MODE_GCM)
            .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
            .build());
        return generator.generateKey();
    }

    private static String seal(String text) throws Exception {
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.ENCRYPT_MODE, key());
        byte[] body = cipher.doFinal(text.getBytes(StandardCharsets.UTF_8));
        return Base64.encodeToString(cipher.getIV(), Base64.NO_WRAP) + ":" + Base64.encodeToString(body, Base64.NO_WRAP);
    }

    private static String open(String sealed) throws Exception {
        String[] parts = sealed.split(":");
        Cipher cipher = Cipher.getInstance("AES/GCM/NoPadding");
        cipher.init(Cipher.DECRYPT_MODE, key(), new GCMParameterSpec(128, Base64.decode(parts[0], Base64.NO_WRAP)));
        return new String(cipher.doFinal(Base64.decode(parts[1], Base64.NO_WRAP)), StandardCharsets.UTF_8);
    }

    private static void notice(Context context, String title, String body) {
        NotificationManager manager = (NotificationManager) context.getSystemService(Context.NOTIFICATION_SERVICE);
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(new NotificationChannel(CHANNEL, "Оценки в зачётке", NotificationManager.IMPORTANCE_HIGH));
        Notification built = new NotificationCompat.Builder(context, CHANNEL)
            .setSmallIcon(R.drawable.ic_stat_donntu)
            .setContentTitle(title)
            .setContentText(body)
            .setStyle(new NotificationCompat.BigTextStyle().bigText(body))
            .setContentIntent(StudyWidgets.open(context, NOTICE, "results"))
            .setAutoCancel(true)
            .setVisibility(NotificationCompat.VISIBILITY_PRIVATE)
            .setPriority(NotificationCompat.PRIORITY_HIGH)
            .build();
        NotificationManagerCompat.from(context).notify(NOTICE, built);
    }
}
