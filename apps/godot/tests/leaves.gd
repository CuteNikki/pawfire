extends SceneTree
# Falling leaves: two people under the same trees see the same ones, whenever they came, however fast their pictures are, and even
# with fewer of them or with less motion in the settings.

const BEGINS := 1.7e9
# How long both look, in seconds, and when the second one comes
const LOOKS := 24.0
const COMES := 6.0
# How exactly the same, in metres and in seconds
const CLOSE := 0.05

class Guest:
	var particles := Particles.new()
	var every: float
	# By where it lands: when, on the server's clock
	var seen: Dictionary[Vector3, float] = {}
	var now := 0.0

	func _init(rate: float) -> void:
		every = 1.0 / rate
		particles.land = Here.land

	func look(until: float, eyes: Vector3, nature: StringName) -> void:
		while now < until:
			now += every
			SharedTime.exact = BEGINS + now
			particles.update(every, eyes, nature)
			for i: int in particles.lying: seen[particles.lying[i]] = BEGINS + now + particles.lies_from[i] - particles.time

func _initialize() -> void:
	Here.move_to(Land.HUB_SIZE, Land.HUB_SEED)
	var weather := WeatherNow.new()
	weather.wind = 1.0
	var wrong := 0
	var said := []
	for nature: StringName in [&"summer", &"fall"]:
		for some: float in [1.0, 0.5]:
			var first := Guest.new(144.0)
			Wind.follow(weather)
			first.look(LOOKS, Vector3(25, 2, 20), nature)
			var second := Guest.new(25.0)
			second.now = COMES
			second.particles.share = some
			WeatherNow.less_motion = some < 1.0
			Wind.follow(weather)
			second.look(LOOKS, Vector3(26, 2, 21), nature)
			WeatherNow.less_motion = false
			# Those that landed long before the second one came are gone, and those from trees only one of them is close to don't count
			var strange := 0
			var shared := 0
			for spot in second.seen:
				if Vector2(spot.x - 25, spot.z - 20).length() > Particles.FALLING / 2: continue
				var is_there := first.seen.keys().any(func(other: Vector3) -> bool: return other.distance_to(spot) < CLOSE and absf(first.seen[other] - second.seen[spot]) < CLOSE)
				if is_there: shared += 1
				else: strange += 1
			# Nor does one of them miss any, unless the settings leave some out
			var missed := 0
			if some == 1.0:
				for spot in first.seen:
					if Vector2(spot.x - 25, spot.z - 20).length() > Particles.FALLING / 2 or first.seen[spot] < BEGINS + COMES or first.seen[spot] > BEGINS + LOOKS: continue
					if not second.seen.keys().any(func(other: Vector3) -> bool: return other.distance_to(spot) < CLOSE): missed += 1
			said.append("%s %.1f: %d of %d" % [nature, some, shared, first.seen.size()])
			if strange or missed or shared < 5:
				wrong += 1
				print("%s: %d leaves are the same, %d only the second one sees, %d only the first one" % [nature, shared, strange, missed])
			for guest: Guest in [first, second]: guest.particles.free()
	print("leaves.gd: %d right, %d wrong (%s)" % [4 - wrong, wrong, ", ".join(said)])
	quit(1 if wrong else 0)
