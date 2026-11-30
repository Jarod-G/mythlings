// The Mythlings installer plugin (E9-11). Versions match Godot's Android build template
// (platform/android/java/app/config.gradle of the Godot tag). See ../README.md.
pluginManagement {
	repositories {
		google()
		mavenCentral()
		gradlePluginPortal()
	}
	plugins {
		id("com.android.library") version "8.6.1"
		id("org.jetbrains.kotlin.android") version "2.1.21"
	}
}

dependencyResolutionManagement {
	repositories {
		google()
		mavenCentral()
	}
}

rootProject.name = "installer"
