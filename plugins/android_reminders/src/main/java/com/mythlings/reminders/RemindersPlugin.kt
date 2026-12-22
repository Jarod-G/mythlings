package com.mythlings.reminders

import android.Manifest
import android.app.AlarmManager
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.util.Log
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.SignalInfo
import org.godotengine.godot.plugin.UsedByGodot

/**
 * Local notifications of the game (#749): no server, no push service. Used from GDScript through
 * `core/net/reminder_plugin.gd`. Alarms are inexact (no exact-alarm permission) and lost when the
 * phone restarts, until the game is opened and left again.
 */
class RemindersPlugin(godot: Godot) : GodotPlugin(godot) {

	override fun getPluginName() = "MythlingsReminders"

	override fun getPluginSignals(): Set<SignalInfo> =
		setOf(SignalInfo("permission_result", Boolean::class.javaObjectType))

	@UsedByGodot
	fun hasPermission(): Boolean {
		val activity = activity ?: return false
		val manager = activity.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
		return manager.areNotificationsEnabled()
	}

	/** Asks the system's permission (Android 13+); answers with `permission_result`. */
	@UsedByGodot
	fun requestPermission() {
		val activity = activity ?: return
		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
			emitSignal("permission_result", hasPermission())
			return
		}
		activity.runOnUiThread {
			activity.requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), REQUEST)
		}
	}

	override fun onMainRequestPermissionsResult(
		requestCode: Int,
		permissions: Array<out String>?,
		grantResults: IntArray?
	) {
		if (requestCode != REQUEST) return
		val granted = grantResults?.firstOrNull() == PackageManager.PERMISSION_GRANTED
		emitSignal("permission_result", granted)
	}

	/** Shows the notification around `atMillis`; `id` from 1 to [MAX_ID]. */
	@UsedByGodot
	fun schedule(id: Int, atMillis: Long, title: String, text: String, screen: String): Boolean {
		val context = activity?.applicationContext ?: return false
		if (id < 1 || id > MAX_ID) return false
		return try {
			val intent = Intent(context, ReminderReceiver::class.java)
				.putExtra(ReminderReceiver.ID, id)
				.putExtra(ReminderReceiver.TITLE, title)
				.putExtra(ReminderReceiver.TEXT, text)
				.putExtra(ReminderReceiver.SCREEN, screen)
			alarms(context).setAndAllowWhileIdle(
				AlarmManager.RTC_WAKEUP, atMillis, pending(context, id, intent)
			)
			true
		} catch (error: Exception) {
			Log.w("MythlingsReminders", error)
			false
		}
	}

	/** Cancels the planned alarms and clears the notifications shown. */
	@UsedByGodot
	fun cancelAll() {
		val context = activity?.applicationContext ?: return
		for (id in 1..MAX_ID) {
			alarms(context).cancel(pending(context, id, Intent(context, ReminderReceiver::class.java)))
		}
		(context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager).cancelAll()
	}

	/** The screen of the reminder tapped since the last call, "" for none. */
	@UsedByGodot
	fun takeScreen(): String {
		val context = activity?.applicationContext ?: return ""
		val store = context.getSharedPreferences(ReminderTapActivity.STORE, Context.MODE_PRIVATE)
		val screen = store.getString(ReminderReceiver.SCREEN, "") ?: ""
		store.edit().remove(ReminderReceiver.SCREEN).apply()
		return screen
	}

	private fun alarms(context: Context) =
		context.getSystemService(Context.ALARM_SERVICE) as AlarmManager

	private fun pending(context: Context, id: Int, intent: Intent) = PendingIntent.getBroadcast(
		context, id, intent, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
	)

	private companion object {
		const val REQUEST = 749
		const val MAX_ID = 8
	}
}
