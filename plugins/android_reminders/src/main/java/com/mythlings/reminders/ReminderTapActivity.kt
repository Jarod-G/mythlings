package com.mythlings.reminders

import android.app.Activity
import android.content.Context
import android.os.Bundle

/**
 * Keeps the screen of the tapped reminder for [RemindersPlugin.takeScreen], then brings the game
 * forward. An activity, not the receiver: Android 12 forbids starting one from a receiver.
 */
class ReminderTapActivity : Activity() {

	override fun onCreate(savedInstanceState: Bundle?) {
		super.onCreate(savedInstanceState)
		getSharedPreferences(STORE, Context.MODE_PRIVATE).edit()
			.putString(ReminderReceiver.SCREEN, intent.getStringExtra(ReminderReceiver.SCREEN))
			.apply()
		packageManager.getLaunchIntentForPackage(packageName)?.let { startActivity(it) }
		finish()
	}

	companion object {
		const val STORE = "mythlings_reminders"
	}
}
