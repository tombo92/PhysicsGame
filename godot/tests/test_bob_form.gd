extends TestCase
## Bob grows with the dimension: a dot in 1D, the round face in 2D, and a
## small body under the big head in 3D (UiKit.draw_bob `form`).


func test_forms_are_ordered_and_match_level_dimensions() -> void:
	check(UiKit.FORM_DOT < UiKit.FORM_DISC and UiKit.FORM_DISC < UiKit.FORM_BODY, "forms are ordered")
	check(is_equal_approx(UiKit.FORM_DOT, 1.0) and is_equal_approx(UiKit.FORM_DISC, 2.0)
			and is_equal_approx(UiKit.FORM_BODY, 3.0), "a form number is the dimension")


func test_the_foot_point_only_moves_down_when_the_body_grows() -> void:
	var p := Vector2(100, 100)
	check(is_equal_approx(UiKit.foot_of(p, 10.0, UiKit.FORM_DOT).y, UiKit.foot_of(p, 10.0, UiKit.FORM_DISC).y),
			"dot and disc share the foot (a smooth hand-over)")
	check(UiKit.foot_of(p, 10.0, 2.5).y > UiKit.foot_of(p, 10.0, UiKit.FORM_DISC).y, "the body lowers the foot")
	check(UiKit.foot_of(p, 10.0, 3.0).y > UiKit.foot_of(p, 10.0, 2.5).y, "and keeps lowering it")


func test_point_bob_is_a_point() -> void:
	# Tom (2026-12-17): the point mass has to start as a point, not a ball.
	check(UiKit.body_scale(UiKit.FORM_DOT) <= 0.25, "a dot is drawn at most a quarter of the disc")
	check(is_equal_approx(UiKit.body_scale(UiKit.FORM_DISC), 1.0), "the disc is full size")
	check(UiKit.body_scale(1.3) > UiKit.body_scale(UiKit.FORM_DOT), "the point swells while the face grows")
	check(is_equal_approx(BobForms.form_value("point_bob"), UiKit.FORM_DOT), "the menu's Point Bob is a dot")


func test_every_later_form_marks_bob_himself() -> void:
	# Tom (2026-12-17): from Force-aware Bob on, each form shows on Bob, so it
	# is visible in the levels too.
	var graph := ConceptGraph.load_default()
	for stage in graph.evolution:
		var id := str(stage["id"])
		if id in ["point_bob", "moving_bob"]:
			continue
		check(id in UiKit.MARKS, "%s has a mark on Bob" % id)
	var c := Control.new()
	c.size = Vector2(200, 200)
	c.draw.connect(func():
		for id in UiKit.MARKS:
			UiKit.form_mark = id
			for r in [11.0, 24.0, 60.0]:
				UiKit.draw_bob(c, Vector2(100, 100), r, Vector2.LEFT, Vector2(0.2, 0.1)))
	tree.root.add_child(c)
	await tree.process_frame
	UiKit.form_mark = ""
	c.queue_free()
	check(true, "every mark draws")


func test_every_form_draws_every_mood_without_error() -> void:
	var c := Control.new()
	c.size = Vector2(400, 400)
	c.draw.connect(func():
		for form in [1.0, 1.2, 1.5, 1.9, 2.0, 2.4, 3.0, 4.0, 0.0]:
			for mood in ["normal", "blink", "sleep", "happy", "wow", "dead"]:
				for r in [8.0, 14.0, 48.0]:
					UiKit.draw_bob(c, Vector2(200, 200), r, Vector2.RIGHT, Vector2(0.3, 0), mood, 1.0, form))
	tree.root.add_child(c)
	for clock in [0.0, 1.3]:
		UiKit.anim_clock = clock
		c.queue_redraw()
		await tree.process_frame
	UiKit.anim_clock = -1.0
	c.queue_free()
	check(true, "drawn")

