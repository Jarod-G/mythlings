extends GutTest
## E1-4: type chart (two triangles, Light/Mist) and multipliers read from data.

const ELEMENTS := ["flame", "tide", "sylve", "rock", "storm", "frost", "light", "mist"]
const BALANCE := "res://tests/fixtures/monsters/balance.csv"

## Expected relation of every attacker (row) against every defender (column), same order as
## ELEMENTS. A = advantage, D = disadvantage, . = neutral.
const EXPECTED := [
	#  fl ti sy ro st fr li mi
	". D A . . . . .",  # flame:  > sylve, < tide
	"A . D . . . . .",  # tide:   > flame, < sylve
	"D A . . . . . .",  # sylve:  > tide, < flame
	". . . . A D . .",  # rock:   > storm, < frost
	". . . D . A . .",  # storm:  > frost, < rock
	". . . A D . . .",  # frost:  > rock, < storm
	". . . . . . . A",  # light:  > mist (#10: mutual, +25 % each way)
	". . . . . . A .",  # mist:   > light (#10: mutual, +25 % each way)
]

var loader: DataLoader
var chart: TypeChart


func before_each() -> void:
	loader = DataLoader.new()
	chart = TypeChart.new(loader, loader.parse_file(BALANCE, DataLoader.SCHEMAS["balance"]))


func test_full_8x8_chart() -> void:
	var names := {"A": "advantage", "D": "disadvantage", ".": "neutral"}
	for a in ELEMENTS.size():
		var row: PackedStringArray = EXPECTED[a].split(" ")
		for d in ELEMENTS.size():
			assert_eq(chart.relation(ELEMENTS[a], ELEMENTS[d]), names[row[d]],
					"%s attacking %s" % [ELEMENTS[a], ELEMENTS[d]])


func test_multipliers_come_from_data() -> void:
	assert_eq(loader.errors, PackedStringArray())
	assert_almost_eq(chart.multiplier("flame", "sylve"), 1.25, 0.0001)
	assert_almost_eq(chart.multiplier("flame", "tide"), 0.8, 0.0001)
	assert_almost_eq(chart.multiplier("flame", "rock"), 1.0, 0.0001)
	assert_almost_eq(chart.multiplier("light", "mist"), 1.25, 0.0001)


func test_unknown_element_is_neutral() -> void:
	assert_eq(chart.relation("plasma", "flame"), "neutral")
	assert_almost_eq(chart.multiplier("flame", "plasma"), 1.0, 0.0001)


func test_missing_multiplier_is_an_error() -> void:
	var other := DataLoader.new()
	TypeChart.new(other, {})
	assert_eq(other.errors.size(), 2, "errors: %s" % [other.errors])


func test_the_data_folder_has_the_multipliers() -> void:
	var real := DataLoader.new()
	TypeChart.new(real, real.load_table("balance"))
	assert_eq(real.errors, PackedStringArray())
