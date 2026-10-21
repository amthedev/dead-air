class_name Demo
extends RefCounted
## The free first night (Allan, 20/10): the same game exported with the "demo" feature (the "Demo …"
## presets). No licence and no login; night 1 only — guide Hellem to the station until the Echo — and
## at its end, the way to the whole week: the store page.

const STORE_URL := "https://allanmt-dev.itch.io/dead-air"
const NIGHT := "m01"


static func on() -> bool:
	return OS.has_feature("demo")
