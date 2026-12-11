extends RefCounted

static func paginate_message(
	message: String,
	label: Label,
	available_height: float,
	width: float
) -> PackedStringArray:
	var font := label.get_theme_font(&"font")
	var font_size := label.get_theme_font_size(&"font_size")
	var line_height := font.get_height(font_size) + label.get_theme_constant(&"line_spacing")
	var lines_per_page := maxi(1, floori(available_height / line_height))
	var lines := wrap_lines(message, font, font_size, width)
	var pages := PackedStringArray()
	for start in range(0, lines.size(), lines_per_page):
		pages.append("\n".join(lines.slice(start, start + lines_per_page)))
	for page_index in range(pages.size() - 1):
		var page_lines := pages[page_index].split("\n")
		var marker_index := page_lines.size() - 1
		while marker_index >= 0 and page_lines[marker_index].strip_edges().is_empty():
			marker_index -= 1
		if marker_index >= 0 and page_lines[marker_index].strip_edges().to_upper() == "TIP":
			page_lines.remove_at(marker_index)
			while not page_lines.is_empty() and page_lines[page_lines.size() - 1].strip_edges().is_empty():
				page_lines.remove_at(page_lines.size() - 1)
			pages[page_index] = "\n".join(page_lines)
			pages[page_index + 1] = "TIP\n" + pages[page_index + 1]
	return pages


static func wrap_lines(message: String, font: Font, font_size: int, width: float) -> PackedStringArray:
	var lines := PackedStringArray()
	for paragraph in message.split("\n"):
		if paragraph.is_empty():
			lines.append("")
			continue
		var wrapped := TextParagraph.new()
		wrapped.width = width
		wrapped.break_flags = TextServer.BREAK_MANDATORY | TextServer.BREAK_WORD_BOUND | TextServer.BREAK_ADAPTIVE
		wrapped.add_string(paragraph, font, font_size)
		for i in wrapped.get_line_count():
			var span := wrapped.get_line_range(i)
			lines.append(paragraph.substr(span.x, span.y - span.x).strip_edges(false, true))
	return lines
