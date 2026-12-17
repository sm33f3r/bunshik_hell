class_name ReactionTable
extends Resource
## The food-reaction table: attack x material -> one or more {reaction, damage}.
## One Resource, so every enemy reads the same rules. Nothing hardcodes "X kills Y".
## A cell is either one {"reaction", "damage"} Dictionary or an Array of them
## (e.g. fried landing = bounce_off + deteriorate). Both forms work.

const ATTACK_LANDING: String = "landing"
const ATTACK_STOMP: String = "stomp"
const ATTACK_ROLL: String = "roll"
const ATTACK_SLAM: String = "slam"
const ATTACK_SAUCE: String = "sauce"
## From a usable environment object (see EnvSpecialDef).
const ATTACK_WATER: String = "water"
const ATTACK_HEAVY_OBJECT: String = "heavy_object"
## A giant foot coming down (a hazard, not the 떡's doing).
const ATTACK_FOOT: String = "foot"
## A worker's toothpick stabbing down (a hazard, not the 떡's doing).
const ATTACK_STAB: String = "stab"
## A boiling wave or puddle from a tipped pot of the K3 range (a hazard, not the 떡's doing): it kills fried food.
const ATTACK_BOILING_WATER: String = "boiling_water"
## A fried enemy coming into the K4 fryer's oil (a hazard, not the 떡's doing): it is re-fried.
const ATTACK_FRYER_OIL: String = "fryer_oil"
## The loft's snap trap going off on the rat's jaws (a hazard, not the 떡's doing): it kills the rat (task 3c-iii-a2-4).
const ATTACK_TRAP: String = "trap"

const REACTION_DAMAGE: String = "damage"
const REACTION_KILL: String = "kill"
const REACTION_BOUNCE_OFF: String = "bounce_off"
## 🟡 bounce_off that also launches him higher (a springboard): the 단무지.
const REACTION_BOUNCE_BOOST: String = "bounce_boost"
const REACTION_KNOCK_OVER: String = "knock_over"
## The enemy spills, leaving a slippery patch (김밥 slices, landing).
const REACTION_SPILL: String = "spill"
## A line of enemies scatters into single pieces that act on their own (김밥, roll).
const REACTION_BREAK_LINE: String = "break_line"
const REACTION_HURT_PLAYER: String = "hurt_player"
## Spec §8.1 "absorb" (no effect). Also the answer for any pair the table does not know.
const REACTION_ABSORB: String = "absorb"
## One stage per hit: fresh -> broken -> crumbling -> soggy (soggy = dead).
const REACTION_DETERIORATE: String = "deteriorate"
## Permanently disables the enemy's ranged attack.
const REACTION_JAM: String = "jam"
## Water on a noodle: it grows, slows to a stop over swell_time_s, then dies.
const REACTION_SWELL: String = "swell"
## Held in place for the pin time of the object that landed on it. Contact still hurts.
const REACTION_PIN: String = "pin"
## A knocked-over bottle squirts once (the 간장 bottle; see GanjangBottle). The bottle decides if it can.
const REACTION_SQUIRT: String = "squirt"
## A stomp or a slam on a K3 stove knob: the burner it is linked to turns on or off (see StoveKnob). The knob decides what that means.
const REACTION_TOGGLE: String = "toggle"
## Re-fried in the K4 fryer's oil: a 튀김 with reduced durability is back to full (deteriorate undone), with a short cue.
const REACTION_REFRY: String = "refry"
## Sauce in the manager's loft rat's face blinds it for a while (LoftRatDef: blind_s); a refresh, not a stack. Nothing else of his reaches it.
const REACTION_BLIND: String = "blind"

## material -> attack -> {"reaction": String, "damage": int} or an Array of those
@export var entries: Dictionary = {}


## Every reaction for the pair, in order. Never empty: unknown pairs are [absorb, 0].
## Malformed items are skipped.
func lookup_all(attack: String, material: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var by_attack: Variant = entries.get(material)
	if by_attack is Dictionary:
		var cell: Variant = (by_attack as Dictionary).get(attack)
		if cell is Dictionary:
			_append_valid(out, cell)
		elif cell is Array:
			for item: Variant in cell:
				_append_valid(out, item)
	if out.is_empty():
		out.append({"reaction": REACTION_ABSORB, "damage": 0})
	return out


## The first reaction only: {"reaction": String, "damage": int}. Kept for older callers.
func lookup(attack: String, material: String) -> Dictionary:
	return lookup_all(attack, material)[0]


static func _append_valid(out: Array[Dictionary], item: Variant) -> void:
	if not item is Dictionary:
		return
	var reaction: Variant = (item as Dictionary).get("reaction")
	var damage: Variant = (item as Dictionary).get("damage", 0)
	if reaction is String and damage is int:
		out.append({"reaction": reaction, "damage": damage})
