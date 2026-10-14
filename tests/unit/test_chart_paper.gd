extends GutTest
## The bridge sensors' strip chart (SensorPanel.ChartPaper): each pen's printer stamps its reading when
## the kind of reading changes or every 20 s, not every time the needle wobbles (playthrough 13/10: a
## stamp every frame smeared two thick bars of ink across the paper and out into the bezel), and never
## prints over a stamp still on its line.


func _paper() -> SensorPanel.ChartPaper:
	var paper := SensorPanel.ChartPaper.new()
	paper.size = Vector2(SensorPanel.PAPER_RES)
	add_child_autofree(paper)
	return paper


func _run(paper: SensorPanel.ChartPaper, seconds: float, vs_note: String, sg_note: String) -> void:
	for i in int(round(seconds * 60.0)):
		paper.feed(1.0 / 60.0, 4.1, vs_note, 12.0, sg_note, true)


## Stamps on one line that share paper (each spans its width back from the moment it marks).
func _overlaps(paper: SensorPanel.ChartPaper) -> int:
	var hits := 0
	var list: Array = paper._stamps
	for a in list.size():
		for b in range(a + 1, list.size()):
			var p: Array = list[a]
			var q: Array = list[b]
			if not is_equal_approx(float(p[1]), float(q[1])):
				continue
			var p_end := -float(p[0])
			var q_end := -float(q[0])
			if p_end > q_end - float(q[4]) and q_end > p_end - float(p[4]):
				hits += 1
	return hits


func test_a_wobbling_number_is_stamped_once() -> void:
	var paper := _paper()
	for i in 600:   # 10 s at 60 fps, the number changing every frame
		paper.feed(1.0 / 60.0, 4.1, "%.1f mm/s OVER LIMIT" % (4.0 + 0.1 * (i % 3)), 12.0, "%d%% normal" % (11 + i % 3), true)
	assert_eq(paper._stamps.size(), 2, "one stamp per band in ten seconds")


func test_only_the_pen_whose_reading_changed_stamps_and_each_restamps() -> void:
	var paper := _paper()
	for i in 300:
		paper.feed(1.0 / 60.0, 4.1, "4.1 mm/s OVER LIMIT", 0.0, "warming %d:%02d" % [3, 59 - i / 60], true)
	assert_eq(paper._stamps.size(), 2, "the countdown is one kind of reading")
	_run(paper, 5.0, "noise", "warming 3:50")
	assert_eq(paper._stamps.size(), 3, "the pump's noise is a new kind for the red pen only")
	_run(paper, 21.0, "noise", "warming 3:50")
	assert_eq(paper._stamps.size(), 5, "each pen stamps its reading again after 20 s")


func test_quick_changes_wait_for_a_clear_line() -> void:
	var paper := _paper()
	_run(paper, 3.0, "4.1 mm/s OVER LIMIT", "")
	_run(paper, 3.0, "noise - tunnel pump running", "")
	_run(paper, 2.0, "4.2 mm/s OVER LIMIT", "")
	assert_eq(paper._stamps.size(), 2, "both lines still busy: the third reading waits")
	_run(paper, 8.0, "4.2 mm/s OVER LIMIT", "")
	assert_eq(paper._stamps.size(), 3, "then it is printed")
	assert_eq(_overlaps(paper), 0, "no stamp over another")
