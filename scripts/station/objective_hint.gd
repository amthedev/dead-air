class_name ObjectiveHint
extends CanvasLayer
## Optional help (Settings → "Show current objective", off by default): one quiet line in the
## corner with what the mission is waiting for. The game is meant to explain itself through the
## station (the radio's call lamp, the frequency card, the shift notes, Mara herself) and the
## station manual; this line is only for players who ask for it.
## Rules come from data/hints/<mission>.json, first matching condition wins.

var _rules: Array = []
var _line: Label


func _ready() -> void:
	layer = 4
	var path := "res://data/hints/%s.json" % Sim.sim.mission_id
	if FileAccess.file_exists(path):
		var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
		_rules = data.get("objectives", [])
	_line = Label.new()
	_line.position = Vector2(30, 28)
	_line.custom_minimum_size = Vector2(620, 0)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.add_theme_font_override("font", UiTheme.sans())
	_line.add_theme_font_size_override("font_size", 20)
	_line.add_theme_color_override("font_color", Color(0.86, 0.87, 0.82, 0.85))
	_line.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.85))
	_line.add_theme_constant_override("outline_size", 6)
	_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_line.visible = false
	add_child(_line)


func _process(_delta: float) -> void:
	var show: bool = bool(Settings.get_value("game/objective")) and Sim.sim != null and not Sim.sim.ended \
		and not _rules.is_empty()
	_line.visible = show
	if show:
		_line.text = current()


## The line for the mission's present state ("" when no rule matches).
func current() -> String:
	for rule in _rules:
		if Condition.evaluate((rule as Dictionary).get("when", {}), Sim.sim):
			return "▸ " + InputHints.format(tr(str(rule["text"])))
	return ""
