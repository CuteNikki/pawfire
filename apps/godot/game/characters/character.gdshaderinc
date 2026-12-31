// All paint of a character: fur, face, neckwear, hat and clothes, each by where a corner was before it was bent.
#define SOFT
#include "res://game/light.gdshaderinc"
#include "res://game/characters/loose_ends.gdshaderinc"
#include "res://game/characters/left_out.gdshaderinc"

// What corners know: CUSTOM0 has the three numbers of their own that go by the piece (which side of the body, how far from
// the colored parts of a head, or the color of fabric), and in the last one 8 times the piece, how fabric is dyed, and how
// much of a fold it's in times 0.9. CUSTOM1 is where they were.
const int BODY = 0;
const int ARM = 1;
const int HEAD = 2;
const int NECKWEAR = 3;
const int BELL = 4;
const int HAT = 5;
const int CLOTHES = 6;
const int GLASSES = 8;
const int CLOSE_HAT = 9;
const int BACK = 10;
const int FACE = 11;

// What an animal has on its body whatever the pattern
const int RINGED = 1;
const int BARE = 2;
const int DAPPLED = 3;
const int WOOLLY = 4;

// How fabric is dyed
const int DYE_OWN = 0;
const int DYE_PRINTED = 1;
const int DYE_MARK = 2;
const int DYE_WOVEN = 3;
const int DYE_DARK = 5;
const int DYE_RIBBED = 6;

const float ARM_LENGTH = 0.2;
const float NECK_HEIGHT = 0.487;
const vec3 HORNS = vec3(0.71569, 0.50888, 0.27468);
// As if a head were an egg: the muzzle and the ears would bend the edge of the shade into odd shapes
const vec3 EGG = vec3(0.13, 0.09, 0.09);

// How high up the soles are where a body was sculpted
uniform float soles;

// All colors are linear
uniform sampler2D faces : filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2DArray furs : filter_linear_mipmap, repeat_enable;
// How far each spot is from the soft inside of an ear, and from its colored part, as seen from the front: from 0 to 0.6 m aside
// and from 0.7 m down to -0.3 m
uniform sampler2DArray ears : filter_linear, repeat_disable;
uniform int ear_layer;
const float EARS_FAR = 0.04;
// What's on the head, see `face.gd`. These colors are as on the screen, for they're mixed like that.
uniform vec3 iris_left;
uniform vec3 iris_right;
uniform vec3 eye_line;
uniform vec3 mouth_line;
uniform vec3 nose_color;
uniform vec3 blush;
uniform vec3 whisker_line;
uniform vec3 whisker_edge;
uniform vec3 brow_line;
// A cell, how big it is, and how far it's moved
uniform vec4 left_eye = vec4(0.0, 1.0, 0.0, 0.0);
uniform vec4 right_eye = vec4(1.0, 1.0, 0.0, 0.0);
// A small cell, how far it turns down on the outside, and where it is
uniform vec4 left_lash = vec4(-1.0, 0.0, 0.0, 0.0);
uniform vec4 right_lash = vec4(-1.0, 0.0, 0.0, 0.0);
uniform float lash_size = 1.0;
// A small cell, how high up it is, and how far it turns down on the outside
uniform vec3 left_brow = vec3(-1.0, 0.0, 0.0);
uniform vec3 right_brow = vec3(-1.0, 0.0, 0.0);
uniform bool has_tears;
uniform int mouth_cell;
uniform vec3 nose = vec3(-1.0, 1.0, 1.0);
// Whether there's a line from it down to the lips
uniform bool nose_line;
uniform int cheek_cell = -1;
uniform int whisker_cell = -1;
uniform vec2 whiskers_at = vec2(49.0, -23.0);
uniform ivec2 fur_layers;
uniform vec3 face_light;
uniform vec3 face_dark;
uniform vec3 pattern_color;
uniform bool pattern_under;
uniform bool pattern_fades;
uniform mat3 head_turn = mat3(1.0);
uniform vec3 coat;
uniform vec3 fair;
uniform vec3 paws;
uniform vec3 beans;
uniform vec3 inner_ear;
uniform vec3 bands;
uniform vec3 marks;
uniform vec3 spots;
uniform vec3 left_ear;
uniform vec3 right_ear;
uniform int kind;
uniform bool spotted;
uniform vec2 hat_line = vec2(-1.0, 0.0);
uniform vec4 tail_end = vec4(0.0, 0.0, -9.0, 0.0);
uniform vec3 bell_middle;
uniform vec3 cloth_color;
uniform vec3 cloth_mark;
uniform int cloth_print;
// What's around the neck is a tube, or two of them: how high the upper and the lower one are, how far around, how thick, and how
// much wider than deep
uniform vec4 neck_top = vec4(0.487, 0.15, 0.03, 1.08);
uniform vec4 neck_bottom = vec4(0.487, 0.15, 0.03, 1.08);
uniform vec3 hat_dye;
uniform vec3 hat_mark;
uniform int hat_print;
uniform vec3 glasses_dye;
uniform vec3 face_dye;
uniform vec3 clothes_dye;
uniform vec3 clothes_mark;
uniform int clothes_print;
uniform vec3 back_dye;
uniform vec3 back_mark;
uniform int back_print;

varying vec3 own;
varying vec3 spot;
varying vec3 egg;
varying flat int piece;
varying flat int dye;
// How far it is from a pixel to the next ones, aside and down, where it stands and on what was never bent, and how large a pixel is there, in
// metres. `fragment()` asks for them before any `if` or `discard`: after those, the answer isn't defined, and prints had thin lines along all triangles
// on iPhones.
varying vec3 stands_x;
varying vec3 stands_y;
varying vec3 spot_x;
varying vec3 spot_y;
varying float pixel;

void vertex() {
	own = CUSTOM0.xyz;
	spot = CUSTOM1.xyz;
	piece = int(CUSTOM0.w + 0.01) / 8;
	if (piece == CLOSE_HAT) piece = HAT;
	dye = int(CUSTOM0.w + 0.01) % 8;
	// Turned with the head, but not with its ears
	egg = mat3(VIEW_MATRIX) * mat3(MODEL_MATRIX) * (head_turn * (spot / EGG));
	if (piece == NECKWEAR) VERTEX += on_neck(spot) + end_blown(VERTEX, spot, MODEL_MATRIX);
	if (piece == CLOTHES) VERTEX += cloth_moved(VERTEX, spot, CUSTOM2.w, legs.w, MODEL_MATRIX);
	else if (piece == BODY) VERTEX += below_lap(VERTEX, spot);
	else if (piece == BACK) VERTEX += on_back(VERTEX, NORMAL, spot, CUSTOM2.w, MODEL_MATRIX);
	vec4 closer = PROJECTION_MATRIX * (MODELVIEW_MATRIX * vec4(VERTEX, 1.0) + vec4(0.0, 0.0, hangs_nearer(spot), 0.0));
	STEP_OUT;
	if (piece == NECKWEAR && !IN_SHADOW_PASS) POSITION.z = closer.z / closer.w * POSITION.w;
}

// 1 where a value is below an edge, softened by a pixel
float below(float edge, float value) {
	float soft = max(fwidth(value), 1e-5);
	return 1.0 - smoothstep(edge - soft, edge + soft, value);
}

// How much longer an arm is right now where a spot is
float longer() {
	vec2 change = vec2(spot_x.y, spot_y.y);
	float both = dot(stands_x, stands_y);
	float area = dot(stands_x, stands_x) * dot(stands_y, stands_y) - both * both;
	float steep = change.x * change.x * dot(stands_y, stands_y) - 2.0 * change.x * change.y * both + change.y * change.y * dot(stands_x, stands_x);
	return clamp(sqrt(max(area, 0.0) / max(steep, 1e-20)), 1.0, 3.0);
}

float ball(vec3 p, vec3 middle, vec3 size) {
	vec3 q = (p - middle) / size;
	return length(q) * (length(q) - 1.0) / max(length(q / size), 1e-4);
}
float melt(float a, float b, float k) {
	float near = max(k - abs(a - b), 0.0) / k;
	return min(a, b) - near * near * k * 0.25;
}
float oval(vec2 at, vec2 size) { return (length(at / size) - 1.0) * min(size.x, size.y); }
// How far a spot is from the soft parts under a paw: a pad, and three toes further up
float to_paw(vec2 at) {
	at.x = abs(at.x);
	float pad = melt(oval(at - vec2(0.0, -0.012), vec2(0.024, 0.02)), oval(at - vec2(0.015, -0.023), vec2(0.017, 0.014)), 0.012);
	float toes = min(oval(at - vec2(0.0, 0.034), vec2(0.0125, 0.0155)), oval(at - vec2(0.033, 0.021), vec2(0.0115, 0.0145)));
	return min(pad, toes);
}

// Fur, by how far a spot is from the fair, bands, marks, paws, spots and the soft parts under a paw
vec3 fur_color(float to_light, float to_bands, float to_marks, float to_paws, float to_spots, float to_beans, bool under) {
	vec3 fur = mix(coat, bands, below(0.0, to_bands));
	float marked = below(0.0, to_marks);
	if (kind != WOOLLY) fur = mix(fur, marks, marked);
	fur = mix(fur, paws, below(0.0, to_paws));
	float spotty = below(0.0, to_spots);
	if (spotted) fur = mix(fur, spots, spotty);
	fur = mix(fur, fair, below(0.0, to_light));
	if (kind == WOOLLY) fur *= 1.0 - 0.13 * marked;
	float soft = below(0.0, to_beans);
	return mix(fur, beans, under ? soft : 0.0);
}

vec3 body_color(vec3 p, float aside) {
	// The belly, up into the head
	float to_light = melt(ball(p, vec3(0.0, 0.25, 0.17), vec3(0.125, 0.15, 0.1)), ball(p, vec3(0.0, 0.42, 0.14), vec3(0.085, 0.13, 0.08)), 0.08);
	to_light = min(to_light, distance(p, tail_end.xyz) - tail_end.w);
	// Feet and the tip of the tail, unless that is light
	float to_paws = max(p.y - soles - 0.078, -0.16 - p.z);
	if (tail_end.w == 0.0 && kind == 0) to_paws = min(to_paws, max(0.4 - p.y, p.z + 0.3));
	float to_beans = to_paw(vec2(abs(p.x) - 0.105, p.z - 0.032) / 1.2);
	// Three strokes across the back that end in a point, and rings around the tail
	float curve = p.y - abs(p.x) * 0.3;
	float back = min(min(abs(curve - 0.2), abs(curve - 0.28)), abs(curve - 0.36));
	back -= 0.019 * (1.0 - smoothstep(-0.1, 0.0, p.z)) - 0.003;
	float to_bands = p.z < -0.2 ? abs(mod(p.y - p.z * 0.8, 0.1) - 0.05) - 0.016 : back;
	float to_marks = 1.0;
	if (kind == RINGED) {
		to_marks = max((abs(fract(aside * 1.45) - 0.5) - 0.23) * 0.08, (0.6 - aside) * 0.1);
		to_bands = max(to_bands, -0.2 - p.z);
	}
	if (kind == BARE) to_marks = (0.75 - aside) * 0.1;
	if (kind == DAPPLED) {
		// In rows down its back, every other one half a step along
		vec2 at = vec2(atan(p.x, -p.z) / TAU * 14.0, (p.y - 0.17) / 0.062);
		at.x += mod(floor(at.y), 2.0) * 0.5;
		to_marks = max(length((fract(at) - 0.5) * vec2(0.075, 0.062)) - 0.0135, max(abs(p.y - 0.294) - 0.124, max(p.z + 0.03, -0.19 - p.z)));
	}
	if (kind == WOOLLY) {
		// Little arcs in rows, all the way around
		vec2 at = vec2(atan(p.x, p.z) * 0.17, p.y - 0.15) / vec2(0.089, 0.066);
		at.x += mod(floor(at.y), 2.0) * 0.5;
		vec2 curl = (fract(at) - 0.5) * vec2(0.089, 0.066);
		to_marks = max(abs(length(curl) - 0.017) - 0.0032, max(curl.y - 0.004, max(abs(p.y - 0.282) - 0.132, -0.15 - p.z)));
	}
	float to_spots = min(
		min(ball(p, vec3(0.14, 0.33, -0.1), vec3(0.12, 0.12, 0.13)), ball(p, vec3(-0.13, 0.15, 0.03), vec3(0.11, 0.12, 0.15))),
		ball(p, vec3(0.0, 0.3, -0.42), vec3(0.12, 0.1, 0.12)));
	// A tail with colors of its own keeps them
	if (kind == RINGED || kind == BARE) to_spots = max(to_spots, -0.2 - p.z);
	return fur_color(to_light, to_bands, to_marks, to_paws, to_spots, to_beans, p.y < soles + 0.055);
}

vec3 arm_color(vec3 p, float aside) {
	float outward = p.x * aside;
	float to_bands = min(abs(p.y + 0.07), abs(p.y + 0.115)) * longer() - (0.0155 * smoothstep(-0.06, 0.05, outward) - 0.003);
	// On the palm, which faces ahead and down, with the toes towards the tip
	vec3 q = p - vec3(0.0, -ARM_LENGTH, 0.006);
	float to_beans = to_paw(vec2(q.x, dot(q, vec3(0.0, -0.893, -0.45))));
	// One arm only
	float to_spots = aside > 0.0 ? ball(p, vec3(0.03, -0.17, 0.0), vec3(0.1, 0.075, 0.1)) : 1.0;
	return fur_color(1.0, to_bands, 1.0, p.y + ARM_LENGTH * 0.72, to_spots, to_beans, dot(q, vec3(0.0, -0.45, 0.893)) > 0.0);
}

// The same numbers as in `face_cells.gd`
const vec2 CELLS = vec2(10.0, 8.0);
const vec2 SMALL_CELLS = CELLS * 2.0;
const vec2 EYE_CELLS = CELLS * vec2(2.0, 1.0);
const vec2 EYE_SPAN = vec2(26.0, 39.76);
const vec2 MOUTH_SPAN = vec2(30.0, 22.94);
const vec2 CHEEK_SPAN = vec2(60.0, 45.88);
const float FUR_FAR = 16.0;
const vec3 INK = vec3(0.2, 0.14118, 0.18039);
const vec3 WHITE = vec3(1.0, 0.98039, 0.94902);
const vec3 MOUTH = vec3(0.70980, 0.28235, 0.35294);
const vec3 TONGUE = vec3(1.0, 0.60392, 0.61961);
const vec3 FRECKLE = vec3(0.43137, 0.19608, 0.17647);
const vec3 WET = vec3(0.83137, 0.94510, 1.0);
const vec3 TEAR = vec3(0.74902, 0.90980, 1.0);

// How much of each of its colors is in a spot of a cell, this many degrees from its middle
vec4 cell_of(vec2 cells, int number, vec2 at, vec2 span, vec2 dx, vec2 dy) {
	vec2 place = vec2(at.x, -at.y) / span;
	if (number < 0 || abs(place.x) > 0.49 || abs(place.y) > 0.49) return vec4(0.0);
	vec2 size = 1.0 / (span * cells);
	int columns = int(cells.x);
	return textureGrad(faces, (vec2(float(number % columns), float(number / columns)) + 0.5 + place) / cells, dx * size, dy * size);
}
vec4 cell(int number, vec2 at, vec2 span, vec2 dx, vec2 dy) { return cell_of(CELLS, number, at, span, dx, dy); }
// For something that turns down on the outside by an angle
vec2 turned_by(vec2 at, float angle) { return vec2(at.x * cos(angle) - at.y * sin(angle), at.x * sin(angle) + at.y * cos(angle)); }
// Lays the colors of a cell over the fur: those of its red, green and blue, and of what is none of them
void lay(inout vec3 fur, vec4 parts, vec3 red, vec3 green, vec3 blue, vec3 black) {
	if (parts.a < 0.004) return;
	vec3 color = parts.r * red + parts.g * green + parts.b * blue + max(parts.a - parts.r - parts.g - parts.b, 0.0) * black;
	fur = mix(fur, linear(color / parts.a), parts.a);
}

// Little arcs in rows on a head, as on a body: all over it but for the face. Fewer fit around the higher up a row is.
float to_wool(vec2 angles) {
	const float HIGH = 14.0;
	const float BIG = 0.33;
	float row = floor(angles.y / HIGH);
	float middle = (row + 0.5) * HIGH;
	float many = max(round(cos(radians(middle)) * 21.0), 3.0);
	float at = (angles.x / 360.0 + 0.5) * many + row * 0.5;
	float side = ((floor(at) + 0.5 - row * 0.5) / many - 0.5) * 360.0;
	side = abs(side - 360.0 * round(side / 360.0));
	if (middle < mix(42.0, 0.0, smoothstep(50.0, 90.0, side))) return 1.0;
	vec2 curl = vec2((fract(at) - 0.5) / many * TAU * cos(radians(angles.y)), radians(angles.y - middle)) * BIG;
	return max(abs(length(curl) - 0.02) - 0.0035, curl.y - 0.004);
}

// How the angles of `head_color` change, in degrees, without the jump there is at the back
vec2 turns(vec3 change) {
	float flat_far = max(length(spot.xz), 1e-3);
	return degrees(vec2((spot.z * change.x - spot.x * change.z) / flat_far, change.y - spot.y * dot(spot, change) / dot(spot, spot)) / flat_far);
}

vec3 head_color(vec3 ear) {
	vec2 to_ear = textureLod(ears, vec3(abs(spot.x) / 0.6, 0.7 - spot.y, float(ear_layer)), 0.0).rg;
	ear.xy = max(ear.xy, (to_ear * 2.0 - 1.0) * EARS_FAR);
	vec3 look = normalize(spot);
	vec2 angles = degrees(vec2(atan(look.x, look.z), asin(clamp(look.y, -1.0, 1.0))));
	vec2 dx = turns(spot_x);
	vec2 dy = turns(spot_y);
	const vec2 AROUND = vec2(1.0 / 360.0, -1.0 / 180.0);
	vec2 around = angles * AROUND + 0.5;
	// Degrees around get shorter towards the top, where a pixel would be all of them at once, and show a bit of everything
	vec2 shorter = vec2(length(look.xz), 1.0);
	float soft = max(length(vec2(length(dx * shorter), length(dy * shorter))) * 0.7, 0.05);
	vec2 along = dx * shorter * AROUND;
	vec2 down = dy * shorter * AROUND;
	vec4 far = vec4(textureGrad(furs, vec3(around, float(fur_layers.x)), along, down).rg,
		textureGrad(furs, vec3(around, float(fur_layers.y)), along, down).rg);
	vec4 covers = 1.0 - smoothstep(-soft, soft, (far * 2.0 - 1.0) * FUR_FAR);
	if (pattern_fades) covers.z = 1.0 - smoothstep(0.12, 0.85, far.z);
	vec3 fur = coat;
	if (pattern_under) fur = mix(fur, pattern_color, covers.z);
	fur = mix(fur, face_light, covers.x);
	fur = mix(fur, face_dark, covers.y);
	if (!pattern_under) fur = mix(mix(fur, pattern_color, covers.z), face_light, covers.w);
	if (kind == WOOLLY) fur *= 1.0 - 0.13 * below(0.0, to_wool(angles)) * (1.0 - covers.x);
	fur = mix(fur, spot.x > 0.0 ? left_ear : right_ear, below(0.0, ear.y));
	fur = mix(fur, HORNS, below(0.0, ear.z));

	// Everything of a face is on its front
	if (abs(angles.x) < 85.0 && abs(angles.y) < 45.0) {
		bool is_left = angles.x > 0.0;
		vec2 side = vec2(is_left ? 1.0 : -1.0, 1.0);
		vec2 half_way = angles * side;
		vec2 cheek = half_way - vec2(49.0, -23.0);
		lay(fur, cell(cheek_cell, cheek, CHEEK_SPAN, dx, dy), blush, FRECKLE, blush, blush);
		lay(fur, cell(whisker_cell, half_way - whiskers_at, CHEEK_SPAN, dx, dy), whisker_line, whisker_edge, whisker_line, whisker_line);
		vec4 eye = is_left ? left_eye : right_eye;
		vec4 lash = is_left ? left_lash : right_lash;
		vec2 at = (angles - vec2(30.0 * side.x, -8.0) - eye.zw) / eye.y;
		lay(fur, cell_of(EYE_CELLS, int(eye.x), at, EYE_SPAN, dx, dy), is_left ? iris_left : iris_right, WHITE, eye_line, INK);
		lay(fur, cell_of(SMALL_CELLS, int(lash.x), turned_by((half_way - lash.zw) / lash_size, lash.y), MOUTH_SPAN, dx, dy), eye_line, eye_line, eye_line, eye_line);
		vec3 brow = is_left ? left_brow : right_brow;
		lay(fur, cell_of(SMALL_CELLS, int(brow.x), turned_by(half_way - vec2(30.0, brow.y), brow.z), MOUTH_SPAN, dx, dy), brow_line, brow_line, brow_line, brow_line);
		if (has_tears) {
			fur = mix(fur, linear(WET), 1.0 - smoothstep(-soft, soft, oval(half_way - vec2(30.0, -16.6), vec2(6.4, 2.6))));
			fur = mix(fur, linear(TEAR), 1.0 - smoothstep(-soft, soft, oval(half_way - vec2(36.2, -17.6), vec2(2.5, 3.4))));
			fur = mix(fur, linear(WHITE), 1.0 - smoothstep(-soft, soft, oval(half_way - vec2(35.6, -16.8), vec2(0.9, 1.1))));
		}
		lay(fur, cell_of(SMALL_CELLS, mouth_cell, angles - vec2(0.0, -24.0), MOUTH_SPAN, dx, dy), MOUTH, TONGUE, mouth_line, WHITE);
		// As thick for everyone, however big their nose
		if (nose_line) fur = mix(fur, linear(mouth_line), 1.0 - smoothstep(-soft, soft, max(abs(angles.x) - 1.0, abs(angles.y + 16.7) - 1.7)));
		vec2 grown = (angles - vec2(0.0, -15.8)) / nose.yz - vec2(0.0, 1.8);
		lay(fur, cell(int(nose.x), grown, MOUTH_SPAN, dx, dy), nose_color, nose_color, mouth_line, nose_color);
	}
	// Only out of the top of a hat
	float inner = below(0.0, ear.x) * step(hat_line.x + spot.z * hat_line.y, spot.y);
	return mix(fur, inner_ear, inner);
}

// How `around()` changes, without the jump there is where it begins
float turned(vec3 change, float laid) {
	return (spot.z * change.x - spot.x * change.z) / max(dot(spot.xz, spot.xz), 1e-6) / TAU * laid;
}
// How much of a print is where a spot is on its sheet, by how that changes from pixel to pixel. Its dots stay round and its stripes as
// wide as they are, however long an arm gets and however wide a belly is: they're measured in the world, by how far it is there right
// now for one step across the sheet, and for one up it.
// Pixels that are this close to being on one line on the sheet say nothing about how it lies
const float FLAT = 1e-4;
float printed(int print, vec2 sheet, vec2 sheet_x, vec2 sheet_y, float size) {
	float area = sheet_x.x * sheet_y.y - sheet_x.y * sheet_y.x;
	bool is_lost = !(abs(area) > max(FLAT * length(sheet_x) * length(sheet_y), 1e-14));
	area = is_lost ? 1.0 : area;
	vec3 across = (stands_x * sheet_y.y - stands_y * sheet_x.y) / area;
	vec3 up = (stands_y * sheet_x.x - stands_x * sheet_y.x) / area;
	// As if nothing were stretched
	if (is_lost) {
		across = vec3(size, 0.0, 0.0);
		up = vec3(0.0, size, 0.0);
	}
	// From the middle of the closest stripe or dot, in metres
	vec3 far;
	float wide;
	if (print == 1) {
		vec3 along = across / max(length(across), 1e-6);
		far = (up - along * dot(up, along)) * (mod(sheet.y, 0.062) - 0.031);
		wide = 0.0125 * size;
	} else {
		vec2 cell = mod(vec2(sheet.x + sheet.y, sheet.x - sheet.y), 0.074) - 0.037;
		far = (across * (cell.x + cell.y) + up * (cell.x - cell.y)) * 0.5;
		wide = 0.0117 * size;
	}
	vec3 way = far / max(length(far), 1e-6);
	float soft = is_lost ? pixel : max(abs(dot(way, stands_x)) + abs(dot(way, stands_y)), 1e-6);
	return 1.0 - smoothstep(wide - soft, wide + soft, length(far));
}

// How long something with a print is laid out around the middle, for the print to fit in a whole number of times and have no seam
float around(vec3 p, float radius, float each) {
	float times = max(round(TAU * radius / each), 1.0);
	return atan(p.x, p.z) / TAU * times * each;
}

// How much further it is along a tube than up, from its widest spot to one this much higher
float curl(vec4 tube, vec3 p, float higher) {
	float inward = length(vec2(p.x, (p.z - 0.005) * tube.w)) - tube.y;
	return max(tube.z * atan(max(higher, 0.0), inward) - max(higher, 0.0), 0.0);
}

float up_neckwear(vec3 p) { return p.y + curl(neck_top, p, p.y - neck_top.x) - curl(neck_bottom, p, neck_bottom.x - p.y); }

vec3 cloth_paint() {
	if (cloth_print == 0) return cloth_color;
	float up = up_neckwear(spot);
	// Laid out flat: metres around the neck, and up. Stripes go aslant.
	bool dots = cloth_print > 1;
	float each = dots ? 0.044 : 0.052;
	float laid = round(TAU * (dots ? 0.15 : 0.12) / each) * each;
	vec2 sheet = vec2(atan(spot.x, spot.z) / TAU * laid, up);
	vec2 sheet_x = vec2(turned(spot_x, laid), up_neckwear(spot + spot_x) - up);
	vec2 sheet_y = vec2(turned(spot_y, laid), up_neckwear(spot + spot_y) - up);
	mat2 lies = (dots ? mat2(1.0) : mat2(vec2(1.0), vec2(-1.0, 1.0))) * ((dots ? 0.074 : 0.062) / each);
	return mix(cloth_color, cloth_mark, printed(cloth_print, lies * sheet, lies * sheet_x, lies * sheet_y, dots ? 0.574 : 0.72));
}

// A seam, a slit that ends in a round hole, and a shine
vec3 bell_paint() {
	vec3 p = spot - bell_middle;
	vec3 gold = vec3(0.93011, 0.50888, 0.03560);
	float hole = min(length(p.xy - vec2(0.0, -0.02)) - 0.009, max(abs(p.x) - 0.0035, p.y + 0.02));
	float front = p.z > 0.0 ? 1.0 : 0.0;
	gold = mix(gold, vec3(0.16, 0.06, 0.03), below(0.0, hole) * front);
	// The seam between its two halves
	gold = mix(gold, vec3(0.62, 0.3, 0.05), below(0.0, abs(p.y - 0.004) - 0.0028));
	float shine = length((p.xy - vec2(-0.019, 0.026)) * vec2(1.0, 1.5)) - 0.0085;
	return mix(gold, vec3(1.0, 0.95, 0.75), below(0.0, shine) * front);
}

// Fabric, whose print is laid out this far around the middle, in metres, and this big
vec3 fabric(vec3 dyed, vec3 mark, int print, float radius, float size) {
	// Rings from the middle out, as straw is laid
	float strand = below(0.0, abs(mod(length(spot.xz) - spot.y * 0.6, 0.034) - 0.017) - 0.0022);
	bool above = piece == HAT && normalize(spot).y > 0.8;
	if (dye == DYE_OWN) return own;
	// Knitted ribs
	if (dye == DYE_RIBBED) return dyed * (0.8 - 0.16 * below(0.0, abs(mod(around(spot, radius, 0.022), 0.022) - 0.011) - 0.003));
	if (dye == DYE_MARK) return mark;
	if (dye == DYE_DARK) return dyed * 0.78;
	if (dye == DYE_WOVEN) return mix(own, own * 0.84, strand);
	if (dye != DYE_PRINTED || print == 0) return dyed;
	float laid = max(round(TAU * radius / size / 0.074), 1.0) * 0.074;
	vec2 sheet = above && print > 1 ? spot.xz / size : vec2(atan(spot.x, spot.z) / TAU * laid, spot.y / size);
	vec2 sheet_x = above && print > 1 ? spot_x.xz / size : vec2(turned(spot_x, laid), spot_x.y / size);
	vec2 sheet_y = above && print > 1 ? spot_y.xz / size : vec2(turned(spot_y, laid), spot_y.y / size);
	return mix(dyed, mark, printed(print, sheet, sheet_x, sheet_y, size));
}

void fragment() {
	stands_x = dFdx(stands_at);
	stands_y = dFdy(stands_at);
	spot_x = dFdx(spot);
	spot_y = dFdy(spot);
	LEAVE_OUT;
	BEGIN;
	pixel = is_away * 2.0 / (PROJECTION_MATRIX[1][1] * VIEWPORT_SIZE.y);
	// Shade under the chin
	float chin = below(NECK_HEIGHT - 0.055 + spot.x * spot.x * 1.2, spot.y);
	float collar = below(NECK_HEIGHT + 0.004, spot.y);
	if (piece == BODY) {
		paint = body_color(spot, own.x);
		// Where the coat goes on without the belly
		shade = spot.z < -0.2 ? 1.0 : chin;
	} else if (piece == ARM) paint = arm_color(spot, own.x);
	else if (piece == HEAD) {
		paint = head_color(own);
		NORMAL = normalize(egg);
	} else if (piece == NECKWEAR) {
		paint = cloth_paint();
		shade = collar;
	// Metal isn't softened like all the rest
	} else if (piece == BELL) paint = bell_paint() / 0.9;
	else if (piece == HAT) paint = fabric(hat_dye, hat_mark, hat_print, 0.3, 1.35);
	else if (piece == GLASSES) paint = fabric(glasses_dye, glasses_dye, 0, 0.3, 1.35);
	else if (piece == FACE) paint = fabric(face_dye, face_dye, 0, 0.3, 1.35);
	else if (piece == CLOTHES) {
		paint = fabric(clothes_dye, clothes_mark, clothes_print, 0.17, 1.0);
		shade = chin;
	} else if (piece == BACK) paint = fabric(back_dye, back_mark, back_print, 0.22, 1.0);
	else paint = fabric(clothes_dye, clothes_mark, clothes_print, 0.08, 1.0);
	// A thin line of light along the top of the shape, inside the drawn outline
	if (piece != HEAD && piece != BELL) {
		float edge = 1.0 - max(dot(normalize(-(VIEW_MATRIX * vec4(stands_at, 1.0)).xyz), NORMAL), 0.0);
		rim = smoothstep(0.62, 0.68, edge) * smoothstep(0.1, 0.5, NORMAL.y) * 0.22;
	}
}

void light() { LIGHT_UP; }
