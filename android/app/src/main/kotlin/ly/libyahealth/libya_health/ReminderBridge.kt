package ly.libyahealth.libya_health

import android.Manifest
import android.app.*
import android.content.*
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel
import org.json.JSONObject

class ReminderBridge(private val activity: Activity, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "ly.libyahealth/reminders")
    private var permissionResult: MethodChannel.Result? = null
    init {
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "permission" -> {
                        if (ReminderStore.allowed(activity)) result.success(true)
                        else if (Build.VERSION.SDK_INT >= 33 && activity.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) {
                            if (permissionResult != null) result.error("busy", "Permission request pending", null)
                            else { permissionResult = result; activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 7201) }
                        } else result.success(false)
                    }
                    "settings" -> { activity.startActivity(Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, activity.packageName)); result.success(null) }
                    "schedule" -> {
                        val data = JSONObject(call.arguments as Map<*, *>)
                        if (!ReminderStore.allowed(activity)) result.success("permission_denied")
                        else if (data.optLong("arrival") <= System.currentTimeMillis()) result.success("past")
                        else { ReminderStore.schedule(activity, data); result.success("scheduled") }
                    }
                    "cancel" -> { val a = call.arguments as Map<*, *>; ReminderStore.cancel(activity, "${a["userId"]}:${a["id"]}"); result.success(null) }
                    "clear" -> { ReminderStore.clear(activity); result.success(null) }
                    "list" -> result.success(ReminderStore.keys(activity))
                    "launchTab" -> { val tab = activity.intent.getIntExtra("open_tab", -1); activity.intent.removeExtra("open_tab"); result.success(if (tab >= 0) tab else null) }
                    else -> result.notImplemented()
                }
            } catch (error: Exception) { result.error("reminder_failed", "Unable to update reminders", null) }
        }
    }
    fun permissionResult(code: Int): Boolean {
        if (code != 7201) return false
        permissionResult?.success(ReminderStore.allowed(activity)); permissionResult = null; return true
    }
    fun opened() { channel.invokeMethod("openAppointments", null) }
}

object ReminderStore {
    private const val CHANNEL = "appointment_reminders"
    private fun prefs(context: Context) = context.getSharedPreferences("appointment_reminders", Context.MODE_PRIVATE)
    fun keys(context: Context): List<String> = prefs(context).all.keys.toList()
    fun allowed(context: Context): Boolean {
        if (Build.VERSION.SDK_INT >= 33 && context.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return false
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        return manager.areNotificationsEnabled() && (Build.VERSION.SDK_INT < 26 || manager.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)
    }
    private fun operation(context: Context, key: String): PendingIntent {
        val intent = Intent(context, ReminderReceiver::class.java).setAction("ly.libyahealth.REMIND").setData(Uri.parse("libyahealth://reminder/$key"))
        return PendingIntent.getBroadcast(context, key.hashCode(), intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    }
    fun schedule(context: Context, data: JSONObject) {
        val key = "${data.getInt("userId")}:${data.getInt("id")}"
        val arrival = data.getLong("arrival")
        if (arrival <= System.currentTimeMillis()) { cancel(context, key); return }
        check(prefs(context).edit().putString(key, data.toString()).commit())
        val alarm = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        val target = maxOf(System.currentTimeMillis() + 5000, arrival - 30 * 60 * 1000)
        // Deliberately inexact: no restricted exact-alarm permission required.
        alarm.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, target, operation(context, key))
    }
    fun cancel(context: Context, key: String) {
        (context.getSystemService(Context.ALARM_SERVICE) as AlarmManager).cancel(operation(context,key))
        (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancel(key,key.hashCode())
        prefs(context).edit().remove(key).apply()
    }
    fun clear(context: Context) { keys(context).forEach { cancel(context,it) }; (context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancelAll() }
    fun restore(context: Context) {
        keys(context).forEach { key ->
            try { schedule(context, JSONObject(prefs(context).getString(key,null)!!)) }
            catch (error: Exception) { cancel(context,key) }
        }
    }
    fun fire(context: Context, key: String) {
        val raw = prefs(context).getString(key,null) ?: return
        prefs(context).edit().remove(key).commit()
        val data = JSONObject(raw)
        if (!allowed(context) || data.getLong("arrival") <= System.currentTimeMillis()) return
        val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26) manager.createNotificationChannel(NotificationChannel(CHANNEL,"تذكير طلبات المواعيد",NotificationManager.IMPORTANCE_DEFAULT))
        val launch = Intent(context, MainActivity::class.java).putExtra("open_tab",3).addFlags(Intent.FLAG_ACTIVITY_CLEAR_TOP or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        val content = PendingIntent.getActivity(context,key.hashCode(),launch,PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
        val body = "${data.getString("doctor")} • ${data.getString("facility")} — تواصل مع المرفق لتأكيد الحضور."
        val builder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context,CHANNEL) else Notification.Builder(context)
        val publicBuilder = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(context,CHANNEL) else Notification.Builder(context)
        val publicVersion = publicBuilder.setSmallIcon(R.drawable.health_mark).setContentTitle("تذكير بوقت الحضور المقترح").setContentText("افتح Libya Health لمراجعة طلبك").build()
        val notification = builder.setSmallIcon(R.drawable.health_mark).setContentTitle("اقترب وقت الحضور المقترح")
            .setContentText(body).setStyle(Notification.BigTextStyle().bigText(body)).setContentIntent(content)
            .setAutoCancel(true).setVisibility(Notification.VISIBILITY_PRIVATE).setPublicVersion(publicVersion).build()
        manager.notify(key,key.hashCode(),notification)
    }
}
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        try {
            if (intent.action == "ly.libyahealth.REMIND") ReminderStore.fire(context, intent.data?.lastPathSegment ?: return)
            else ReminderStore.restore(context)
        } catch (error: Exception) { /* Missing/expired reminders must not crash boot or the app. */ }
    }
}
