extends GutTest
## Big announcer text mixes two brush fonts (docs/specs/controls-and-display.md#text).


func test_digits_and_bang_use_marker() -> void:
	for c in ["3", "2", "1", "!"]:
		assert_eq(BrushText.font_for(c), BrushText.marker(), c)


func test_letters_use_ink_when_present() -> void:
	var expected := BrushText.ink() if InkFont.present() else BrushText.marker()
	for c in ["F", "a", " ", "."]:
		assert_eq(BrushText.font_for(c), expected, c)


func test_size_fits_the_text_and_pivot_is_centred() -> void:
	var text := BrushText.new()
	add_child_autofree(text)
	text.font_size = 64
	text.text = "FIGHT!"
	assert_gt(text.size.x, 64.0)
	assert_gt(text.size.y, 32.0)
	assert_eq(text.pivot_offset, text.size / 2.0)
	var wider := text.size.x
	text.text = "1"
	assert_lt(text.size.x, wider)


func test_center_on_puts_the_middle_there() -> void:
	var text := BrushText.new()
	add_child_autofree(text)
	text.text = "GAME!"
	text.center_on(Vector2(240, 135))
	assert_almost_eq(text.position + text.size / 2.0, Vector2(240, 135), Vector2.ONE * 0.01)
