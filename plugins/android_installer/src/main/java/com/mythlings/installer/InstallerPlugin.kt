package com.mythlings.installer

import android.content.Intent
import android.net.Uri
import android.os.Build
import android.provider.Settings
import android.util.Log
import androidx.core.content.FileProvider
import org.godotengine.godot.Godot
import org.godotengine.godot.plugin.GodotPlugin
import org.godotengine.godot.plugin.UsedByGodot
import java.io.File

/**
 * Hands a downloaded APK to the Android package installer (E9-11, test builds only). Used from
 * GDScript through `core/net/apk_installer.gd`. Every call answers false instead of throwing.
 */
class InstallerPlugin(godot: Godot) : GodotPlugin(godot) {

	override fun getPluginName() = "MythlingsInstaller"

	/** The player allowed "install unknown apps" for the game (always so before Android 8). */
	@UsedByGodot
	fun canInstall(): Boolean {
		val activity = activity ?: return false
		return Build.VERSION.SDK_INT < Build.VERSION_CODES.O ||
			activity.packageManager.canRequestPackageInstalls()
	}

	/** Opens the system screen of that permission, for the game. */
	@UsedByGodot
	fun openInstallSettings(): Boolean {
		val activity = activity ?: return false
		if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return false
		return attempt {
			activity.startActivity(
				Intent(
					Settings.ACTION_MANAGE_UNKNOWN_APP_SOURCES,
					Uri.parse("package:${activity.packageName}")
				)
			)
		}
	}

	/** Opens the system installer on the APK at `path`, inside the cache's `updates` folder. */
	@UsedByGodot
	fun install(path: String): Boolean {
		val activity = activity ?: return false
		return attempt {
			val uri = FileProvider.getUriForFile(
				activity, "${activity.packageName}.installer", File(path)
			)
			val intent = Intent(Intent.ACTION_VIEW)
				.setDataAndType(uri, "application/vnd.android.package-archive")
				.addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION or Intent.FLAG_ACTIVITY_NEW_TASK)
			activity.startActivity(intent)
		}
	}

	private fun attempt(action: () -> Unit): Boolean = try {
		action()
		true
	} catch (error: Exception) {
		Log.w("MythlingsInstaller", error)
		false
	}
}
