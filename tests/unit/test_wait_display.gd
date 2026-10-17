extends GutTest
## Waits shown on the screens (breaker lockout, warm-up, pulses, the recloser) are in real time:
## the mission clock runs clock.scale times faster (Allan, 14/10: a "5:00" lockout lasted 2:30).


func after_each() -> void:
	Sim.sim = null


func test_a_lockout_is_shown_in_the_time_the_player_waits() -> void:
	Sim.new_game("m02")
	assert_eq(Sim.sim.clock.scale, 2.4, "chapter 2's clock runs 2.4x faster (Allan, 17/10: tightened the pacing)")
	assert_eq(PowerConsole.mmss(300.0), "2:05")
	assert_almost_eq(PowerConsole.real(60.0), 25.0, 0.001)


func test_a_warmup_row_counts_real_seconds() -> void:
	Sim.new_game("m01")
	var p := Sim.sim.power
	p.set_switch("sg_n2", true)
	var box := VBoxContainer.new()
	add_child_autofree(box)
	var rows := LoadRows.new(box, ["sg_n2"])
	rows.refresh(p)
	var left := p.warmup_left("sg_n2")
	assert_gt(left, 0.0)
	var real_s := ceili(left / Sim.sim.clock.scale)
	assert_string_contains(rows.button("sg_n2").text, tr("power.warming") % real_s, "the row shows the real seconds left")
