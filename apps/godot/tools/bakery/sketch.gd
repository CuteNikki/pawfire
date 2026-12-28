extends RefCounted
## Draws a picture out of curves while the game runs, with the commands that Pawfire's canvas has. They're written down as
## an SVG, which Godot makes pixels of.

## In front of all others, to mix up nothing between two pictures.
var _width: int
var _height: int
var _body := PackedStringArray()
## How many groups have to be closed for each `save`.
var _open: Array[int] = [0]
var _path := PackedStringArray()
var _made := 0


func _init(width: float, height: float) -> void:
	_width = roundi(width)
	_height = roundi(height)


## Makes 0, 0 the middle of the head's front, one unit a degree, and y point up.
func use_degrees(pixels: float, x: float, y: float) -> void:
	scale(pixels, pixels)
	translate(x, y)
	scale(1.0, -1.0)


func picture() -> Image:
	while _open.size() > 1: restore()
	for i in _open[0]: _body.append("</g>")
	_open[0] = 0
	var text := "<svg xmlns='http://www.w3.org/2000/svg' width='%d' height='%d' viewBox='0 0 %d %d'>%s</svg>" % [_width, _height, _width, _height, "".join(_body)]
	var image := Image.new()
	image.load_svg_from_string(text)
	return image


func save() -> void: _open.append(0)


func restore() -> void:
	for i in _open.pop_back(): _body.append("</g>")


func _group(what: String) -> void:
	_body.append("<g %s>" % what)
	_open[-1] += 1


func translate(x: float, y: float) -> void: _group("transform='translate(%.4f %.4f)'" % [x, y])
func scale(x: float, y: float) -> void: _group("transform='scale(%.5f %.5f)'" % [x, y])
func turn(angle: float) -> void: _group("transform='rotate(%.4f)'" % rad_to_deg(angle))


## Until the next `restore`, only what's inside of the path is drawn.
func clip() -> void:
	_made += 1
	_body.append("<clipPath id='c%d'><path d='%s'/></clipPath>" % [_made, "".join(_path)])
	_group("clip-path='url(#c%d)'" % _made)


func begin() -> void: _path.clear()
func move_to(x: float, y: float) -> void: _path.append("M%.3f %.3f" % [x, y])
func line_to(x: float, y: float) -> void: _path.append("L%.3f %.3f" % [x, y])
func quad(bx: float, by: float, x: float, y: float) -> void: _path.append("Q%.3f %.3f %.3f %.3f" % [bx, by, x, y])
func curve(ax: float, ay: float, bx: float, by: float, x: float, y: float) -> void:
	_path.append("C%.3f %.3f %.3f %.3f %.3f %.3f" % [ax, ay, bx, by, x, y])
func close() -> void: _path.append("Z")
## A whole path that's written down already.
func take(path: String) -> void: _path = PackedStringArray([path])


## Half of an ellipse, from its right to its left end, over the top or below.
func half(x: float, y: float, width: float, height: float, up: bool) -> void:
	_path.append("M%.3f %.3fA%.3f %.3f 0 0 %d %.3f %.3f" % [x + width, y, width, height, 1 if up else 0, x - width, y])


func ellipse(x: float, y: float, width: float, height: float) -> void:
	half(x, y, width, height, true)
	_path.append("A%.3f %.3f 0 0 1 %.3f %.3fZ" % [width, height, x + width, y])


func fill(color: Variant) -> void:
	_body.append("<path d='%s' %s/>" % ["".join(_path), _of(color)])


func stroke(color: Color, width: float) -> void:
	_body.append("<path d='%s' fill='none' stroke='#%s' stroke-opacity='%.4f' stroke-width='%.3f' stroke-linecap='round' stroke-linejoin='round'/>" % ["".join(_path), color.to_html(false), color.a, width])


func oval(x: float, y: float, width: float, height: float, color: Variant, angle := 0.0) -> void:
	var turned := " transform='rotate(%.3f %.3f %.3f)'" % [rad_to_deg(angle), x, y] if angle else ""
	_body.append("<ellipse cx='%.3f' cy='%.3f' rx='%.3f' ry='%.3f' %s%s/>" % [x, y, width, height, _of(color), turned])


func box(x: float, y: float, width: float, height: float, color: Variant) -> void:
	_body.append("<rect x='%.3f' y='%.3f' width='%.3f' height='%.3f' %s/>" % [x, y, width, height, _of(color)])


func _of(color: Variant) -> String:
	if color is String: return "fill='url(#%s)'" % color
	return "fill='#%s' fill-opacity='%.4f'" % [color.to_html(false), color.a]


## Colors from one spot to another one, each with how far along it is. What this gives can be used as a color.
func along(x: float, y: float, to_x: float, to_y: float, stops: Dictionary[float, Color]) -> String:
	return _gradient("linearGradient", "x1='%.3f' y1='%.3f' x2='%.3f' y2='%.3f'" % [x, y, to_x, to_y], stops)


## The same from the middle of a circle outwards.
func around(x: float, y: float, radius: float, stops: Dictionary[float, Color]) -> String:
	return _gradient("radialGradient", "cx='%.3f' cy='%.3f' r='%.3f' fx='%.3f' fy='%.3f'" % [x, y, radius, x, y], stops)


func _gradient(kind: String, where: String, stops: Dictionary[float, Color]) -> String:
	_made += 1
	var text := ""
	for at: float in stops: text += "<stop offset='%.4f' stop-color='#%s' stop-opacity='%.4f'/>" % [at, stops[at].to_html(false), stops[at].a]
	_body.append("<%s id='g%d' gradientUnits='userSpaceOnUse' %s>%s</%s>" % [kind, _made, where, text, kind])
	return "g%d" % _made
