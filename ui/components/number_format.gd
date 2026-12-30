class_name NumberFormat
extends RefCounted
## Rounded numbers for the screen (GDD §8: "12.4k"). Small values stay exact. Display only.

## From this value on, numbers are shortened.
const SHORT_FROM := 10000
const UNITS: Array[String] = ["k", "M", "B"]


## A share as a percentage figure, one decimal at most, French comma: 0.095 -> "9,5".
static func percent(share: float) -> String:
	return ("%.1f" % (share * 100.0)).trim_suffix(".0").replace(".", ",")


static func compact(value: int) -> String:
	if absi(value) < SHORT_FROM:
		return str(value)
	var scaled := float(value)
	var unit := ""
	for next: String in UNITS:
		scaled /= 1000.0
		unit = next
		# Rounded first, so that 999 960 reads "1M" and not "1000k".
		if absf(snappedf(scaled, 0.1)) < 1000.0:
			break
	var text := "%.1f" % scaled
	return text.trim_suffix(".0") + unit
