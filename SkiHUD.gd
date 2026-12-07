extends Control

const INK := Color("#f4faf8")
const MUTED := Color("#b2c7c8")
const AQUA := Color("#8ee5dc")
const GLASS := Color("#102b35ef")
var game
var profile := PackedVector2Array()
var top_elevation := 0.0
var finish_elevation := 0.0
var plate := StyleBoxFlat.new()

func _ready() -> void:
	plate.bg_color = GLASS
	plate.set_corner_radius_all(9)

func prepare_profile() -> void:
	profile.clear()
	var length: float = game.LENGTH[game.course]
	finish_elevation = game.height_at(game.center(length),length)
	top_elevation = game.height_at(game.center(0),0)-finish_elevation
	for i in range(81):
		var fraction := i/80.0
		var distance := fraction*length
		var altitude: float = game.height_at(game.center(distance),distance)-finish_elevation
		profile.append(Vector2(fraction,1-altitude/top_elevation))
	queue_redraw()

func caption(at: Vector2, value: String, font_size: int, tint: Color = INK) -> void:
	draw_string(ThemeDB.fallback_font,at,value,HORIZONTAL_ALIGNMENT_LEFT,-1,font_size,tint)

func _draw() -> void:
	if not game or profile.is_empty():
		return
	var length: float = game.LENGTH[game.course]
	var fraction := clampf(game.pos.y/length,0,1)
	var margin := 20.0
	draw_style_box(plate,Rect2(margin,margin,265,160))
	caption(Vector2(36,46),game.NAMES[game.course],19)
	var hundredths := floori(game.elapsed*100)
	caption(Vector2(35,96),"%02d:%02d.%02d" % [floori(hundredths/6000.0),floori(hundredths/100.0)%60,hundredths%100],46)
	draw_line(Vector2(36,110),Vector2(266,110),Color("#496269"))
	caption(Vector2(36,142),"%d km/h" % roundi(game.velocity.length()*3.6),25)
	caption(Vector2(163,142),"%d%%" % floori(fraction*100),25,AQUA)
	caption(Vector2(36,165),"Speed",15,MUTED)
	caption(Vector2(163,165),"Complete",15,MUTED)

	var compass := Vector2(size.x*0.5,46)
	draw_style_box(plate,Rect2(compass-Vector2(82,26),Vector2(164,52)))
	var bearing := wrapf(rad_to_deg(game.heading),0,360)
	var cardinal: String = ["N","NE","E","SE","S","SW","W","NW"][roundi(bearing/45)%8]
	draw_set_transform(compass-Vector2(51,0),deg_to_rad(bearing))
	draw_colored_polygon(PackedVector2Array([Vector2(0,-16),Vector2(7,7),Vector2(0,3),Vector2(-7,7)]),AQUA)
	draw_set_transform(Vector2.ZERO)
	caption(compass+Vector2(-29,8),"%s  %03d°" % [cardinal,roundi(bearing)%360],21)

	var origin := Vector2(size.x-302,20)
	draw_style_box(plate,Rect2(origin,Vector2(282,155)))
	caption(origin+Vector2(15,26),"Piste elevation",18)
	caption(origin+Vector2(15,46),"Metres above finish",13,MUTED)
	var chart := Rect2(origin+Vector2(46,60),Vector2(218,65))
	for t in [0.0,0.5,1.0]:
		var y: float = chart.position.y+t*chart.size.y
		draw_line(Vector2(chart.position.x,y),Vector2(chart.end.x,y),Color("#496269"))
		caption(Vector2(origin.x+8,y+4),str(roundi(top_elevation*(1-t))),12,MUTED)
	var line := PackedVector2Array()
	for point in profile:
		line.append(chart.position+point*chart.size)
	draw_polyline(line,AQUA,2,true)
	var d := length*fraction
	var altitude: float = game.height_at(game.center(d),d)-finish_elevation
	var dot := chart.position+Vector2(fraction,1-altitude/top_elevation)*chart.size
	draw_circle(dot,6,INK)
	draw_circle(dot,3.5,Color("#e77b43"))
	caption(chart.position+Vector2(0,84),"0 m",13,MUTED)
	caption(chart.position+Vector2(157,84),"%d m" % int(length),13,MUTED)

	var foot := Vector2(20,size.y-57)
	draw_style_box(plate,Rect2(foot,Vector2(276,38)))
	var technique := "Skidding" if game.skid > 1.4 else ("Carving" if absf(game.edge)>0.36 else "Gliding")
	caption(foot+Vector2(12,25),"%s   ·   %s   ·   %d° edge" % [game.contact,technique,roundi(absf(rad_to_deg(game.edge)))],15)
