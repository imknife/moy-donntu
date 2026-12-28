package ru.donntu.schedule.flutter_lab

import android.content.ClipData
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.AlarmClock
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import androidx.core.app.ActivityCompat
import androidx.core.content.FileProvider
import androidx.core.content.IntentCompat
import androidx.core.content.pm.PackageInfoCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject
import ru.donntu.schedule.AceWatch
import ru.donntu.schedule.ScheduleRuntime
import ru.donntu.schedule.ScheduleWidgetProvider
import ru.donntu.schedule.StudyWidgets
import java.io.ByteArrayOutputStream

private const val SHARED_LIMIT = 12 * 1024 * 1024
private const val PHOTO_REQUEST = 7002

class MainActivity : FlutterActivity() {
    private var photoResult: MethodChannel.Result? = null
    private var photoFile: java.io.File? = null

    override fun getInitialRoute(): String? = "/"

    private fun takePhoto(result: MethodChannel.Result) {
        photoResult?.success(null)
        photoResult = null
        try {
            val dir = java.io.File(cacheDir, "photos").apply { mkdirs() }
            val file = java.io.File(dir, "${System.currentTimeMillis()}.jpg")
            val target = FileProvider.getUriForFile(this, "$packageName.updates", file)
            val camera = Intent(MediaStore.ACTION_IMAGE_CAPTURE).putExtra(MediaStore.EXTRA_OUTPUT, target).addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION or Intent.FLAG_GRANT_READ_URI_PERMISSION)
            camera.clipData = ClipData.newRawUri("", target)
            @Suppress("DEPRECATION")
            startActivityForResult(camera, PHOTO_REQUEST)
            photoResult = result
            photoFile = file
        } catch (error: Exception) {
            result.error("camera", error.message, null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != PHOTO_REQUEST) {
            @Suppress("DEPRECATION")
            super.onActivityResult(requestCode, resultCode, data)
            return
        }
        val file = photoFile
        val ready = resultCode == RESULT_OK && file != null && file.length() > 0
        if (!ready) file?.delete()
        photoResult?.success(if (ready) file?.path else null)
        photoResult = null
        photoFile = null
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
    }

    private fun takePage(): String {
        val current = intent ?: return ""
        if (current.action == Intent.ACTION_SEND && current.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0) return "import"
        if (current.action != StudyWidgets.ACTION || current.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY != 0) return ""
        val page = current.getStringExtra(StudyWidgets.EXTRA) ?: ""
        current.removeExtra(StudyWidgets.EXTRA)
        return page
    }

    private fun takeSharedIntent(): Intent? {
        val current = intent ?: return null
        if (current.action != Intent.ACTION_SEND) return null
        setIntent(Intent(this, MainActivity::class.java))
        return current
    }

    private fun readShared(current: Intent?): Map<String, Any?>? {
        if (current == null) return null
        val stream = IntentCompat.getParcelableExtra(current, Intent.EXTRA_STREAM, Uri::class.java)
            ?: return current.getStringExtra(Intent.EXTRA_TEXT)?.let { mapOf("text" to it.take(SHARED_LIMIT)) }
        if (stream.scheme != "content" || stream.authority.orEmpty().startsWith(packageName)) return null
        val name = contentResolver.query(stream, arrayOf(OpenableColumns.DISPLAY_NAME), null, null, null)?.use { if (it.moveToFirst()) it.getString(0) else null } ?: "file.txt"
        val bytes = contentResolver.openInputStream(stream)?.use { input ->
            val out = ByteArrayOutputStream()
            val buffer = ByteArray(65536)
            while (out.size() <= SHARED_LIMIT) {
                val read = input.read(buffer)
                if (read < 0) break
                out.write(buffer, 0, read)
            }
            out.toByteArray()
        } ?: return null
        return mapOf("name" to name, "bytes" to bytes)
    }

    private fun setAlarm(minute: Int, title: String): Boolean = try {
        startActivity(Intent(AlarmClock.ACTION_SET_ALARM).putExtra(AlarmClock.EXTRA_HOUR, minute / 60).putExtra(AlarmClock.EXTRA_MINUTES, minute % 60).putExtra(AlarmClock.EXTRA_MESSAGE, title).putExtra(AlarmClock.EXTRA_SKIP_UI, false))
        true
    } catch (_: Exception) {
        false
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "ru.donntu.schedule/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "takePhoto" -> takePhoto(result)
                "takeShared" -> {
                    val shared = takeSharedIntent()
                    inBackground(result) { readShared(shared) }
                }
                "replaceManual" -> inBackground(result) {
                    val data = JSONObject(call.arguments as String)
                    ScheduleRuntime.replaceManual(applicationContext, data.getJSONArray("cancel"), data.getJSONArray("notes"))
                }
                "watchAce" -> inBackground(result) { AceWatch.save(applicationContext, call.arguments as String) }
                else -> try {
                    result.success(handle(call))
                } catch (error: Exception) {
                    result.error("native", error.message, null)
                }
            }
        }
    }

    private fun inBackground(result: MethodChannel.Result, work: () -> Any?) {
        Thread {
            val outcome = runCatching(work)
            runOnUiThread {
                outcome.fold({ result.success(it) }, { result.error("native", it.message, null) })
            }
        }.start()
    }

    private fun handle(call: MethodCall): Any? {
        val context: Context = applicationContext
        return when (call.method) {
            "openCalendar" -> openCalendar(context, call.arguments as String)
            "sync" -> {
                val raw = call.arguments as String
                require(raw.length <= 2_000_000) { "Слишком большой снимок" }
                ScheduleRuntime.save(context, raw)
                ScheduleRuntime.refresh(context)
                ScheduleWidgetProvider.refresh(context)
                StudyWidgets.refresh(context)
                true
            }
            "refresh" -> {
                val exact = ScheduleRuntime.refresh(context)
                ScheduleWidgetProvider.refresh(context)
                StudyWidgets.refresh(context)
                exact
            }
            "resume" -> {
                ScheduleRuntime.resume(context)
                ScheduleRuntime.refresh(context)
                true
            }
            "status" -> ScheduleRuntime.status(context).toString()
            "requestNotifications" -> {
                if (Build.VERSION.SDK_INT >= 33) ActivityCompat.requestPermissions(this, arrayOf(android.Manifest.permission.POST_NOTIFICATIONS), 7001)
                true
            }
            "scheduleManual" -> {
                val args = call.arguments as Map<*, *>
                ScheduleRuntime.scheduleManual(context, (args["id"] as Number).toInt(), (args["at"] as Number).toLong(), args["title"] as String, args["body"] as String, args["page"] as? String ?: "")
            }
            "cancelManual" -> {
                ScheduleRuntime.cancelManual(context, (call.arguments as Number).toInt())
                true
            }
            "openSettings" -> openSettings(context, call.arguments as String)
            "takePage" -> takePage()
            "setAlarm" -> {
                val args = call.arguments as Map<*, *>
                setAlarm((args["minute"] as Number).toInt(), args["title"] as String)
            }
            "buildNumber" -> PackageInfoCompat.getLongVersionCode(context.packageManager.getPackageInfo(context.packageName, 0))
            "installUpdate" -> {
                val args = call.arguments as Map<*, *>
                installUpdate(context, args["path"] as String, args["sha256"] as String)
            }
            else -> throw IllegalArgumentException("Неизвестный вызов")
        }
    }

    private fun installUpdate(context: Context, path: String, sha256: String): String {
        val allowed = java.io.File(context.cacheDir, "updates").canonicalFile
        val file = java.io.File(path).canonicalFile
        require(file.path.startsWith(allowed.path + java.io.File.separator)) { "Недопустимый путь" }
        val digest = java.security.MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(65536)
            while (true) {
                val read = input.read(buffer)
                if (read < 0) break
                digest.update(buffer, 0, read)
            }
        }
        val actual = digest.digest().joinToString("") { "%02x".format(it) }
        if (!actual.equals(sha256, ignoreCase = true)) return "hash"
        if (Build.VERSION.SDK_INT >= 26 && !context.packageManager.canRequestPackageInstalls()) {
            startActivity(Intent(Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES, Uri.parse("package:" + context.packageName)).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            return "permission"
        }
        val uri = FileProvider.getUriForFile(context, context.packageName + ".updates", file)
        val intent = Intent(Intent.ACTION_VIEW).setDataAndType(uri, "application/vnd.android.package-archive").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        startActivity(intent)
        return "started"
    }

    private fun openCalendar(context: Context, path: String): Boolean {
        val file = java.io.File(path).canonicalFile
        val allowed = java.io.File(context.cacheDir, "share_plus").canonicalFile
        require(file.path.startsWith(allowed.path + java.io.File.separator)) { "Недопустимый путь" }
        val uri = FileProvider.getUriForFile(context, context.packageName + ".flutter.share_provider", file)
        val intent = Intent(Intent.ACTION_VIEW).setDataAndType(uri, "text/calendar").addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun openSettings(context: Context, target: String): Boolean {
        val pkg = Uri.parse("package:" + context.packageName)
        val candidates = when (target) {
            "exactAlarms" -> listOf(Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, pkg))
            "notifications" -> listOf(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName))
            "promoted" -> listOf(
                Intent("android.settings.MANAGE_APP_PROMOTED_NOTIFICATIONS").putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName),
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg),
            )
            "autostart" -> listOf(
                Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.BgStartUpManagerActivity")),
                Intent().setComponent(ComponentName("com.iqoo.secure", "com.iqoo.secure.ui.phoneoptimize.BgStartUpManager")),
                Intent().setComponent(ComponentName("com.vivo.permissionmanager", "com.vivo.permissionmanager.activity.PurviewTabActivity")),
                Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg),
            )
            else -> listOf(Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, pkg))
        }
        for (intent in candidates) {
            try {
                startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
                return true
            } catch (_: Exception) {
            }
        }
        return false
    }
}
