extends Control
class_name MapView
signal county_clicked(id: String)

var selected_county: String = "c1"
var zoom: float = 1.0
var pan := Vector2.ZERO
var dragging := false
var last_mouse := Vector2.ZERO
var map_font: Font

func _ready() -> void:
	map_font = load("res://fonts/NotoSansJP-Subset.ttf")

func _draw() -> void:
	var bounds := Rect2(Vector2(24, 26), size - Vector2(48, 52))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#293133"), true)
	# Subtle parchment cartography grid and river strokes.
	for i in range(1, 9):
		var x := bounds.position.x + bounds.size.x * i / 9.0
		draw_line(Vector2(x, bounds.position.y), Vector2(x, bounds.end.y), Color(0.78, 0.72, 0.56, 0.035), 1.0)
	for i in range(1, 6):
		var y := bounds.position.y + bounds.size.y * i / 6.0
		draw_line(Vector2(bounds.position.x, y), Vector2(bounds.end.x, y), Color(0.78, 0.72, 0.56, 0.035), 1.0)
	var pts_by_id := {}
	for id in GameState.counties:
		var c: Dictionary = GameState.counties[id]
		var pts := _points(c.points, bounds)
		pts_by_id[id] = pts
		var holder: Dictionary = GameState.people.get(str(c.holder), {})
		var house: Dictionary = GameState.houses.get(str(holder.get("house", "")), {})
		var fill := Color(str(house.get("color", "#777777")))
		if id == selected_county: fill = fill.lightened(0.22)
		draw_colored_polygon(pts, fill.darkened(0.40))
		var inset: Array[Vector2] = []
		var center := _centroid(pts)
		for point in pts: inset.append(center.lerp(point, 0.96))
		draw_colored_polygon(inset, fill)
		for i in range(pts.size()): draw_line(pts[i], pts[(i + 1) % pts.size()], Color("#d2c7a5") if id == selected_county else Color("#a89976"), 2.0 if id == selected_county else 1.4, true)
	for id in GameState.counties:
		var c: Dictionary = GameState.counties[id]
		var pts: Array = pts_by_id[id]
		var center := _centroid(pts)
		draw_string(map_font, center + Vector2(-62, -3), str(c.name), HORIZONTAL_ALIGNMENT_CENTER, 124, 13, Color("#f0e8d2"))
		draw_string(map_font, center + Vector2(-62, 14), "· %s" % str(c.site), HORIZONTAL_ALIGNMENT_CENTER, 124, 9, Color("#d3c7aa"))
		if str(GameState.houses.get(str(GameState.people.get(str(c.holder), {}).get("house", "")), {}).get("head", "")) == str(c.holder):
			draw_circle(center + Vector2(0, 27), 4, Color("#f1d487"))
	var realm_name := str(GameState.realms.get(GameState.current_realm_id, {}).get("name", "王冠の地"))
	draw_string(map_font, Vector2(34, 49), realm_name, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#e5c982"))
	draw_string(map_font, Vector2(size.x - 132, size.y - 24), "北 ↑  ·  %d領地" % GameState.counties.size(), HORIZONTAL_ALIGNMENT_RIGHT, 116, 11, Color("#bcb49f"))

func _points(relative: Array, bounds: Rect2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in relative: out.append(bounds.position + (p * bounds.size - Vector2(0.5, 0.5) * bounds.size) * zoom + bounds.size * 0.5 + pan)
	return out

func _centroid(points: Array) -> Vector2:
	var total := Vector2.ZERO
	for p in points: total += p
	return total / maxf(1.0, points.size())

func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			if event.pressed:
				dragging = true
				last_mouse = event.position
			else:
				dragging = false
				if last_mouse.distance_to(event.position) < 5.0:
					var bounds := Rect2(Vector2(24, 26), size - Vector2(48, 52))
					for id in GameState.counties:
						var c: Dictionary = GameState.counties[id]
						if Geometry2D.is_point_in_polygon(event.position, _points(c.points, bounds)):
							county_clicked.emit(id)
							accept_event()
							return
		elif event.button_index == MOUSE_BUTTON_WHEEL_UP and event.pressed:
			zoom = minf(zoom + 0.08, 1.35)
			queue_redraw()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN and event.pressed:
			zoom = maxf(zoom - 0.08, 0.78)
			queue_redraw()
	elif event is InputEventMouseMotion and dragging:
		pan += event.position - last_mouse; last_mouse = event.position; queue_redraw()
