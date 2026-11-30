package com.mythlings.installer

import androidx.core.content.FileProvider

/** Its own class, so that its manifest entry never merges with another FileProvider. */
class InstallerFileProvider : FileProvider()
