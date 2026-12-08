extends Resource
## The K3 gas range along the back of the lane (hazards/stove_range.gd) and everything on its top, as data. Nobody is at
## the stove: the staff are on break eating 라면, so it runs unattended. Every x is real centimetres from the range's
## left end; sizes are real centimetres (times the world scale) 🔍; every number 🟡. Data: data/stove/stove_range.tres.

const BurnerDefScript := preload("res://hazards/stove_burner_def.gd")
const PotDefScript := preload("res://hazards/stove_pot_def.gd")
const KnobDefScript := preload("res://hazards/stove_knob_def.gd")
const StepDefScript := preload("res://hazards/stove_step_def.gd")
const TrayDefScript := preload("res://hazards/fry_tray_def.gd")
const RailDefScript := preload("res://hazards/utensil_rail_def.gd")
const PrinterDefScript := preload("res://hazards/printer_def.gd")
const RabokkiDefScript := preload("res://hazards/rabokki_def.gd")
const MozzarellaDefScript := preload("res://hazards/mozzarella_def.gd")

@export_group("Range")
## The range's length (a test keeps it equal to the layout platform's), and the depth of the steel body behind the lane.
@export var length_cm: float = 260.0
@export var body_color: Color = Color(0.5, 0.53, 0.58)
@export var panel_color: Color = Color(0.4, 0.43, 0.47)
## The back riser (the steel splash panel) behind the burners, this tall over the range top.
@export var riser_height_cm: float = 52.0
@export var riser_color: Color = Color(0.58, 0.6, 0.64)

@export_group("Route")
## The platforms the checks use: the K2 counter it is entered from, the floor lane in front, and the hood ledge (the
## shelf) that only a steam lift reaches: the way on to the rest of the stove line.
@export var entry_platform_id: String = "k2_counter_line"
@export var floor_platform_id: String = "k3_floor"
@export var exit_platform_id: String = "k3_hood"
## Optional ledges a steam lift reaches (not the way on).
@export var optional_platform_ids: PackedStringArray = PackedStringArray()

@export_group("Parts")
@export var burners: Array[BurnerDefScript] = []
@export var pots: Array[PotDefScript] = []
@export var knobs: Array[KnobDefScript] = []
@export var steps: Array[StepDefScript] = []
## The tray of frozen 튀김 (slot k3_slot_frozen_fry_tray). null = none.
@export var tray: TrayDefScript

@export_group("Hood (task 3c-ii-c3)")
## The hood ledge above the range (the layout platform k3_hood; a test keeps these equal to it): where it starts and how long it is
## (real cm from the range's left end), and how high its top is over the range top. The rail, the printer and the two bits of
## scenery stand on it.
@export var hood_left_cm: float = 188.0
@export var hood_length_cm: float = 150.0
@export var hood_rise_cm: float = 44.0
## The utensil rail (slot k3_slot_utensil_rail), the order printer (k3_slot_order_printer), the 라볶이 pan (k3_slot_rabokki_pan) and the
## mozzarella bag (k3_slot_mozzarella_bag). null = none. None of them is needed to get on.
@export var rail: RailDefScript
@export var printer: PrinterDefScript
@export var rabokki: RabokkiDefScript
@export var mozzarella: MozzarellaDefScript

@export_group("Parts, continued")
## The knob's EnemyDef (material "stove_knob" in the reaction table).
@export var knob_enemy_def: Resource
@export var knob_color: Color = Color(0.16, 0.16, 0.18)
@export var knob_off_color: Color = Color(0.3, 0.3, 0.32)
@export var knob_on_color: Color = Color(1.0, 0.55, 0.1)

@export_group("Slots")
## Named slots of what the tasks put here (c2 built the frozen tray and the pot-tip splash path; the rest are for c3 and nothing is built for them now). Each is a marker of the layout
## (k3_slot_*): a frozen-튀김 tray next to the burners, a pot-tip splash path, an overhead utensil rail, an order
## printer, a 라볶이 pan and a mozzarella bag on a shelf.
@export var slot_ids: PackedStringArray = PackedStringArray()


func burner(burner_id: String) -> BurnerDefScript:
	for b: BurnerDefScript in burners:
		if b.id == burner_id:
			return b
	return null


func pot_on(burner_id: String) -> PotDefScript:
	for p: PotDefScript in pots:
		if p.burner_id == burner_id:
			return p
	return null


func knobs_of(burner_id: String) -> Array[KnobDefScript]:
	var out: Array[KnobDefScript] = []
	for k: KnobDefScript in knobs:
		if k.burner_id == burner_id:
			out.append(k)
	return out


## The places a body can stand on that are not layout platforms, as {id, left, right, top} in cm from the range's left end
## and over its top: the steps, each pot's two handles and its lid. (The soft-lock check and the hop routes use them.)
func places() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for step: StepDefScript in steps:
		out.append({"id": step.id, "left": step.x_cm, "right": step.x_cm + step.width_cm, "top": step.height_cm})
	for pot: PotDefScript in pots:
		var burner_def: BurnerDefScript = burner(pot.burner_id)
		if burner_def == null:
			continue
		var left: float = burner_def.x_cm - pot.width_cm * 0.5
		var right: float = burner_def.x_cm + pot.width_cm * 0.5
		out.append({"id": "%s_handle_l" % pot.id, "left": left - pot.handle_length_cm, "right": left, "top": pot.handle_height_cm})
		out.append({"id": "%s_handle_r" % pot.id, "left": right, "right": right + pot.handle_length_cm, "top": pot.handle_height_cm})
		out.append({"id": "%s_lid" % pot.id, "left": left, "right": right, "top": pot.height_cm})
	return out
