class_name Wegsuche
extends RefCounted
## Wegsuche für Monster auf einem Raster aus 16er-Feldern. Es gibt zwei Raster:
## eins für Läufer (Wasser, Kisten und Krüge sind im Weg) und eins für Flieger.
## Höhlen füllen es aus ihrer Textkarte, das Dorf aus dem, was dort fest steht.

const TILE := 16.0
const SIDES: Array[Vector2i] = [Vector2i.UP, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.LEFT]

var _walk := AStarGrid2D.new()
var _fly := AStarGrid2D.new()


func _init(region: Rect2i) -> void:
	for grid: AStarGrid2D in [_walk, _fly]:
		grid.region = region
		grid.cell_size = Vector2(TILE, TILE)
		grid.offset = Vector2(TILE / 2.0, TILE / 2.0 + 3.0)
		grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		grid.update()


static func cell_at(point: Vector2) -> Vector2i:
	return Vector2i(((point + Vector2(0, -3)) / TILE).floor())


func set_solid(cell: Vector2i, for_walkers: bool, for_flyers: bool) -> void:
	if _walk.is_in_boundsv(cell):
		_walk.set_point_solid(cell, for_walkers)
		_fly.set_point_solid(cell, for_flyers)


func is_free(cell: Vector2i, flying := false) -> bool:
	var grid := _fly if flying else _walk
	return grid.is_in_boundsv(cell) and not grid.is_point_solid(cell)


## Der nächste Punkt auf dem Weg von `from` nach `to`.
func route(from: Vector2, to: Vector2, flying: bool) -> Vector2:
	var grid := _fly if flying else _walk
	var start := cell_at(from)
	var goal := cell_at(to)
	if start == goal or not grid.is_in_boundsv(start) or not grid.is_in_boundsv(goal):
		return to
	if _line_free(grid, from, to):
		return to
	if grid.is_point_solid(start):
		return _step_free(grid, from, to)
	var path := grid.get_point_path(start, goal, true)
	return path[1] if path.size() > 1 else to


## Wer dicht an einer Kiste steht, steht schon auf ihrem gesperrten Feld.
## Dann geht es zuerst auf das nächste freie Feld daneben.
func _step_free(grid: AStarGrid2D, from: Vector2, to: Vector2) -> Vector2:
	var best := to
	var best_distance := INF
	for side in SIDES:
		var cell := cell_at(from) + side
		if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
			continue
		var point := grid.get_point_position(cell)
		if point.distance_to(from) < best_distance:
			best_distance = point.distance_to(from)
			best = point
	return best


## Passt ein Monster auf der geraden Linie überall durch?
func _line_free(grid: AStarGrid2D, from: Vector2, to: Vector2) -> bool:
	var steps := ceili(from.distance_to(to) / 6.0)
	for i in steps + 1:
		var at := from.lerp(to, float(i) / steps)
		for corner: Vector2 in [Vector2(-6, -7), Vector2(6, -7), Vector2(-6, 0), Vector2(6, 0)]:
			var cell := Vector2i(((at + corner) / TILE).floor())
			if not grid.is_in_boundsv(cell) or grid.is_point_solid(cell):
				return false
	return true
