extends TestCase
## Story chapters: every level belongs to exactly one, every intro beat
## names a scene that StoryIntro can draw.


func test_chapters_are_valid() -> void:
	var catalog := ChapterCatalog.load_default()
	check(catalog.chapters.size() >= 2, "chapters loaded: %d" % catalog.chapters.size())
	var ids := PackedStringArray()
	for l in LevelCatalog.load_all():
		ids.append(l.id)
	var errors := catalog.validate(ids, PackedStringArray(StoryIntro.SCENES))
	check(errors.is_empty(), "; ".join(errors))


func test_every_level_has_a_chapter() -> void:
	var catalog := ChapterCatalog.load_default()
	for l in LevelCatalog.load_all():
		check(not catalog.chapter_for(l.id).is_empty(), "%s belongs to a chapter" % l.id)


func test_chapter_opens_on_its_first_level() -> void:
	var catalog := ChapterCatalog.load_default()
	check(catalog.opens_chapter("mech_01"), "mech_01 opens chapter 1")
	check(catalog.opens_chapter("mech_05"), "mech_05 opens chapter 2")
	check(catalog.opens_chapter("mech_09"), "mech_09 opens chapter 3")
	check(catalog.opens_chapter("field_01"), "field_01 opens chapter 4")
	check(not catalog.opens_chapter("mech_02"), "mech_02 does not")
