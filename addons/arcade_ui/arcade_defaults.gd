class_name ArcadeDefaults
extends RefCounted

## Smarte Controller- und Spieler-Defaults für Couch-Multiplayer-Spiele.
## 1 Gamepad -> P1=Gamepad 0, P2..P4=Bots. N Gamepads -> P1..PN=Gamepad 0..N-1. 0 Gamepads -> P1=KB1, P2..P4=Bots.

## Für Messe-/Werbeauftritte zentral auf true setzen und per sync_addons.py verteilen.
const SHOW_BRANDING_BY_DEFAULT: bool = false

static func detect_slot_modes(slot_count: int = 4) -> Array[Dictionary]:
	var pads: Array[int] = Input.get_connected_joypads()
	var result: Array[Dictionary] = []
	for i in range(slot_count):
		if i < pads.size():
			result.append({"kind": "gamepad", "device": pads[i]})
		elif i == 0 and pads.is_empty():
			result.append({"kind": "keyboard", "device": 0})
		else:
			result.append({"kind": "bot", "device": -1})
	return result

## Gleicht gespeicherte Slot-Modi (Array aus {"kind": "gamepad"|"keyboard"|"bot", "device": int})
## mit aktuell verbundenen Gamepads ab und verhindert verwaiste Gamepad-Slots.
static func reconcile_slot_modes(saved: Array[Dictionary], connected_pads: Variant = null) -> Array[Dictionary]:
	var pads: Array[int] = []
	if connected_pads == null:
		pads = Input.get_connected_joypads()
	else:
		for p in connected_pads:
			pads.append(int(p))

	if saved.is_empty():
		return detect_slot_modes(4)

	var out: Array[Dictionary] = []
	var has_human := false
	for s in saved:
		var kind := str(s.get("kind", "bot"))
		var dev := int(s.get("device", -1))
		if kind == "gamepad":
			if pads.has(dev):
				out.append({"kind": "gamepad", "device": dev})
				has_human = true
			else:
				out.append({"kind": "bot", "device": -1})
		elif kind == "keyboard":
			out.append({"kind": "keyboard", "device": dev})
			has_human = true
		else:
			out.append({"kind": "bot", "device": -1})

	if not has_human and not out.is_empty():
		if not pads.is_empty():
			out[0] = {"kind": "gamepad", "device": pads[0]}
		else:
			out[0] = {"kind": "keyboard", "device": 0}
	return out

static func apply_fullscreen() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("embedded"):
		return
	if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
