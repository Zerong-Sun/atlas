extends RefCounted

## Standalone, printable pages. The file carries only the displayed history.
## Escape even local names: the author can come from an imported save.
static func render(desk) -> String:
	var book: Dictionary = desk.book
	var title: String = desk.head.text.xml_escape()
	var out := PackedStringArray()
	out.append('<!doctype html><html lang="'+I18n.lang()+'"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>'+title+'</title>')
	out.append("""<style>
	body{max-width:780px;margin:3em auto;padding:0 6vw 4em;background:#f9f4e7;color:#342c24;font:17px/1.85 Georgia,"Songti SC",serif}
	h1,h2{color:#234556;font-weight:600;line-height:1.45}h1{font-size:clamp(30px,6vw,52px);margin:.3em 0}h2{margin-top:1.6em;border-bottom:1px solid #b49c74;padding-bottom:.25em}
	b,small{color:#8b3821}article{padding:1em 0;border-bottom:1px dotted #baa98a;break-inside:avoid}p{margin:.25em 0}aside{border-left:2px solid #bf9b61;margin:.6em 0 0;padding-left:1em;color:#5e5140}
	svg{width:100%;display:block;margin:1em auto;background:#efe5cc}header{border-top:3px double #977342;padding-top:.8em}small{font-size:14px}
	@media print{body{background:white;font-size:12pt;margin:0;padding:0}h2{break-after:avoid}svg{height:130px}}
	</style><body><header>""")
	out.append("<small>"+desk._stats().xml_escape()+"</small><h1>"+title+"</h1>")
	if not book.finished.is_empty():
		out.append("<b>"+(desk._t("seal") % I18n.t(book.finished.back())).xml_escape()+"</b>")
	out.append("</header>")
	var map := preload("res://game/ui/route_sketch.gd").new()
	map.configure(desk.main.db,book.stops)
	var points := map.project(Vector2(760,186))
	map.free()
	if not points.is_empty():
		var coords := PackedStringArray()
		var dots := PackedStringArray()
		for p in points:
			coords.append("%.1f,%.1f" % [p.x,p.y])
			dots.append('<circle cx="%.1f" cy="%.1f" r="5" fill="#204954"/>' % [p.x,p.y])
		out.append('<svg viewBox="0 0 760 186"><polyline points="'+" ".join(coords)+'" stroke="#8e4727" stroke-width="3" fill="none"/>'+"".join(dots)+'</svg>')
	out.append("<p>"+desk._itinerary().xml_escape()+"</p>")
	for line in desk.leg_lines():
		out.append("<small>"+line.xml_escape()+"</small><br>")
	out.append("<h2>"+desk._t("tab.1")+"</h2>")
	if book.people.is_empty(): out.append("<p>"+desk._t("alone")+"</p>")
	for id in book.people:
		out.append("<p><b>"+desk._person(id).xml_escape()+"</b> · "+desk._city(book.people[id]).xml_escape()+"</p>")
	out.append("<h2>"+desk._t("traces")+"</h2>")
	if book.choices.is_empty(): out.append("<p>"+desk._t("empty")+"</p>")
	for item in book.choices:
		out.append("<article><small>"+desk._entry_title(item).xml_escape()+"</small><p>"+desk._entry_text(item).xml_escape()+"</p>")
		var result: String = desk._excerpt(item)
		if not result.is_empty(): out.append("<aside>"+result.xml_escape()+"</aside>")
		out.append("</article>")
	out.append("<h2>"+desk._t("tab.3")+"</h2>")
	if book.regrets.is_empty(): out.append("<p>"+desk._t("clear")+"</p>")
	for item in book.regrets:
		out.append("<p>"+desk._entry_title(item).xml_escape()+" · "+desk._entry_text(item).xml_escape()+"</p>")
	if not book.open.is_empty():
		out.append("<h2>"+desk._t("unfinished")+"</h2>")
		for note in book.open: out.append("<p>"+desk._unwritten(note).xml_escape()+"</p>")
	out.append("</body></html>")
	return "\n".join(out)


## Finish writing beside the target before replacing an existing volume.
static func write_copy(path: String, text: String) -> bool:
	if not path.to_lower().ends_with(".html"): return false
	var dest := ProjectSettings.globalize_path(path)
	var temp := dest + ".%d.%d.tmp" % [OS.get_process_id(),Time.get_ticks_usec()]
	var file := FileAccess.open(temp,FileAccess.WRITE)
	if file == null: return false
	var written := file.store_string(text)
	file.flush()
	written = written and file.get_error() == OK
	file.close()
	if written and DirAccess.rename_absolute(temp,dest) == OK:
		return true
	DirAccess.remove_absolute(temp)
	return false
