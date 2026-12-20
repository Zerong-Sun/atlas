class_name SceneDensity
extends RefCounted

## Map event scene.bg → one of six scene classes (AUDIO_PLAN.md §4).
## Scene changes density / reverb feel / which stem layers & ambients play —
## never the cultural mode.

const TOWN := "town"
const PORT := "port"
const WILD := "wild"
const COURT := "court"
const SHRINE := "shrine"
const INN := "inn"
## Between cities: open road. Uses the departure culture's stems with a
## journey pulse and the road ambients (wind, camel bells, hooves).
const JOURNEY := "journey"

const _BG_TO_CLASS := {
	"caravan-city": TOWN,
	"canal-city": TOWN,
	"desert-town": TOWN,
	"oasis-town": TOWN,
	"monsoon-port": PORT,
	"spice-harbour": PORT,
	"scene-quanzhou-harbor": PORT,
	"desert-night": WILD,
	"steppe-camp": WILD,
	"palace-gate": COURT,
	"temple-interior": SHRINE,
	"cave-shrine": SHRINE,
	"caravanserai": INN,
	"desert-market": INN,
}


## Author weather once for both the painted backdrop and ambient mix.
## Rain imitated by drums, rain in dialogue and route hazards stay dry.
const RAIN_SCENES := [
	"ev-kinsay-umbrellastall", "ev-caiju-umbrella", "ev-paukin-threadcover",
	"ev-road-fadlan-30", "ev-coast-road-9", "ev-dufar-entry", "ev-thread-dufar-view",
	"ev-melibar-entry", "ev-thread-melibar-view", "ev-thread-melibar-return",
	"ev-voyage-south2-4b", "ev-voyage-south3-2a",
]


# Branches can change the weather or move indoors. Use stable translation
# keys, never localized sentences or the order of the choices.
const CLEAR_RESULTS := [
	"ev.kinsay.umbrellastall.result.deliver", "port.road.9.1.end",
	"ev.ev_road_fadlan_30.choice_2_result",
]
const INDOOR_RESULTS := [
	"port.road.9.0.end", "ev.ev_dufar_entry.choice_1_result",
	"ev.ev_dufar_entry.choice_2_result", "ev.ev_melibar_entry.choice_1_result",
	"ev.ev_melibar_entry.choice_2_result",
]


static func result_scene(event: Dictionary, key: String) -> Dictionary:
	if key in CLEAR_RESULTS:
		return event.merged({"weather": "clear"}, true)
	if key in INDOOR_RESULTS:
		return event.merged({"sheltered": true}, true)
	if key == "ev.ev_samarcanda_c_followup.choice_1_result":
		return event.merged({"weather": "rain"}, true)
	return event


static func background(event: Dictionary) -> String:
	var scene: Variant = event.get("scene", "")
	return str(scene.get("bg", "")) if scene is Dictionary else str(scene)


static func sheltered(event: Dictionary) -> bool:
	# These two plates borrow an outdoor city view for a warehouse and a cabin.
	return event.get("sheltered", false) or event.get("id", "") in [
		"ev-voyage-south2-4a", "ev-voyage-coast11-2b"] or classify(background(event)) in [INN, SHRINE, COURT]


static func weather(place: Dictionary, event: Dictionary = {}) -> String:
	if sheltered(event):
		return ""
	if event.has("weather"):
		return str(event.weather)
	if event.get("id", "") in RAIN_SCENES:
		return "rain"
	return str(place.get("weather", ""))


static func classify(scene_bg: String) -> String:
	return String(_BG_TO_CLASS.get(scene_bg, TOWN))


## Per-layer base gains before mood modulation. Keep a quiet melodic thread
## everywhere so exploration does not collapse into continuous drone.
static func layer_gains(scene_class: String) -> Dictionary:
	match scene_class:
		TOWN:
			return {"drone": 1.0, "pulse": 0.7, "melody": 1.0, "color": 0.2}
		PORT:
			return {"drone": 1.0, "pulse": 0.6, "melody": 1.0, "color": 0.2}
		WILD:
			return {"drone": 0.8, "pulse": 0.0, "melody": 0.6, "color": 0.2}
		COURT:
			return {"drone": 1.0, "pulse": 0.45, "melody": 0.75, "color": 0.15}
		SHRINE:
			# Sparse, quiet notes preserve contemplation without a wall of hum.
			return {"drone": 0.75, "pulse": 0.0, "melody": 0.45, "color": 0.25}
		INN:
			return {"drone": 1.0, "pulse": 0.4, "melody": 0.55, "color": 0.2}
		JOURNEY:
			# A caravan keeps its rhythm: pulse leads, melody thins so the road
			# ambients (wind, bells, hooves) can carry the scene.
			return {"drone": 1.0, "pulse": 0.95, "melody": 0.55, "color": 0.2}
		_:
			return {"drone": 1.0, "pulse": 0.6, "melody": 0.7, "color": 0.2}


## Ambient stem filenames under assets/audio/ambient/ (no extension).
## Keep ≤4 names — AudioDirector allocates 4 ambient players.
static func ambients(scene_class: String, context: Dictionary = {}) -> PackedStringArray:
	var names := PackedStringArray()
	var kind := str(context.get("kind", "land"))
	match scene_class:
		TOWN, INN: names = PackedStringArray(["market_crowd", "dishes"])
		PORT:
			if str(context.get("water", "sea")) == "river":
				names = PackedStringArray(["river", "ropes_mast"])
			else:
				names = PackedStringArray(["waves", "ropes_mast", "seabirds"])
		WILD: names = PackedStringArray(["wind_sand", "fire"])
		COURT: names = PackedStringArray(["footsteps_echo"])
		JOURNEY:
			if kind == "sea":
				names = PackedStringArray(["waves", "ropes_mast", "seabirds"])
			elif kind == "river":
				names = PackedStringArray(["river", "ropes_mast"])
			else:
				names = PackedStringArray(["wind_sand", "horse_hooves"])
	# A possible storm hazard is not observed weather. Only explicit weather
	# can introduce rain, and indoor beds remain dry.
	if scene_class in [TOWN, PORT, WILD, JOURNEY] and str(context.get("weather", "")) in ["rain", "storm"]:
		names.append("rain")
	return names


## Wetness hint 0..1 for future reverb bus; used now as ambient ducking.
static func reverb(scene_class: String) -> float:
	match scene_class:
		WILD: return 0.65
		COURT: return 0.7
		SHRINE: return 0.95
		PORT: return 0.45
		_: return 0.2
