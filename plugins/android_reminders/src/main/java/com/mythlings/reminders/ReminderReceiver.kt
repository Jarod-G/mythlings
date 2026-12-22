package com.mythlings.reminders

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Build

/** Posts the notification of an alarm set by [RemindersPlugin]. */
class ReminderReceiver : BroadcastReceiver() {

	override fun onReceive(context: Context, intent: Intent) {
		val manager = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
		val id = intent.getIntExtra(ID, 0)
		val tap = Intent(context, ReminderTapActivity::class.java)
			.putExtra(SCREEN, intent.getStringExtra(SCREEN))
			.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
		val open = PendingIntent.getActivity(
			context, id, tap, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
		)
		val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
			manager.createNotificationChannel(
				NotificationChannel(CHANNEL, "Rappels", NotificationManager.IMPORTANCE_DEFAULT)
			)
			Notification.Builder(context, CHANNEL)
		} else {
			@Suppress("DEPRECATION")
			Notification.Builder(context)
		}
		val notification = builder
			.setSmallIcon(context.applicationInfo.icon)
			.setContentTitle(intent.getStringExtra(TITLE))
			.setContentText(intent.getStringExtra(TEXT))
			.setContentIntent(open)
			.setAutoCancel(true)
			.build()
		manager.notify(id, notification)
	}

	companion object {
		const val ID = "id"
		const val TITLE = "title"
		const val TEXT = "text"
		const val SCREEN = "screen"
		private const val CHANNEL = "reminders"
	}
}
