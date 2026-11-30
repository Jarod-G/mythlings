## What an export gets, apart from the editor classes so that it can be tested.

const TEST_BUILD_FEATURE := "test_build"
## From res://addons/.
const LIBRARY := "mythlings_installer/bin/installer.aar"
const DEPENDENCY := "androidx.core:core:1.13.1"


static func libraries(features: PackedStringArray) -> PackedStringArray:
	return PackedStringArray([LIBRARY]) if TEST_BUILD_FEATURE in features else PackedStringArray()


static func dependencies(features: PackedStringArray) -> PackedStringArray:
	return PackedStringArray([DEPENDENCY]) if TEST_BUILD_FEATURE in features \
			else PackedStringArray()
