class_name MaraActor
extends Node3D
## Mara inside the station (CHAPTER_02 §2.2, "the two-person experiment"). Pure presentation:
## the Simulation decides her errands (`sim.task`), her state (`mara_condition()`) and whether she
## is holding feeder B open; this node walks her there and back through the real doors.
##
## Spots: "home" (radio room, by the map table), "panel" (power room, at the breaker panel) and
## "archive" (by the shelves, following cable K with a flashlight). Paths go spot → its door →
## the corridor → the other door → the other spot.

const WALK_SPEED := 1.1
const GAIT_UP := 0.5        # seconds from a standstill to her full walking pace
const TURN_FIRST := 1.0      # radians (~57°): facing further than this from her way, she turns first
const GAIT_DOWN := 0.7      # metres from where she stops, she starts slowing
const DROWSY_SPEED := 0.55
const LIMP_SPEED := 0.365   # the hurt leg: the limp's own pace (WALK_PACE["Injured_Walk"], measured on its planted feet), so her feet don't slide
const SPOTS := {
	"home": {"pos": Vector3(1.9, 0, -4.0), "face": Vector3(-1, 0, -0.3)},
	"panel": {"pos": Vector3(-9.7, 0, 3.75), "face": Vector3(-1, 0, 0)},
	"archive": {"pos": Vector3(-9.75, 0, -2.4), "face": Vector3(-1, 0, -0.4)},
	"cameras": {"pos": Vector3(-2.45, 0, -4.35), "face": Vector3(-1, 0, -0.55)},   # chapter 3: beside the camera bank
	"cabinet": {"pos": Vector3(-6.7, 0, -2.0), "face": Vector3(1, 0, 0)},           # chapter 3: the archive's filing cabinet
	"exit": {"pos": Vector3(11.3, 0, 0.0), "face": Vector3(1, 0, 0)},               # chapter 4: leaving by the blast door
	"k49": {"pos": Vector3(-10.0, 0, -3.46), "face": Vector3(-0.731, 0, -0.682)},   # chapter 4: kneeling at door K-49, turned to its south seam so the torch's nozzle is on the weld bead
	"k49_pull": {"pos": Vector3(-10.222, 0, -4.0), "face": Vector3(-0.375, 0, 0.927)},   # chapter 4: off door K-49's latch edge, 1.3 m from its hinges (its leaf sweeps 1.09 m), squarely facing them (her hands at her sides stay out of the sweep), reaching to its handle
	"vestibule": {"pos": Vector3(13.6, 0, 0.25), "face": Vector3(-1, 0, 0)},       # the last dawn: past the blast door, waiting for you
	"gone": {"pos": Vector3(15.25, 0, 0.0), "face": Vector3(1, 0, 0)},             # the last dawn: out into the light, alone
}
## From each spot out to the corridor axis (z = 0).
const LEGS := {
	"home": [Vector3(1.9, 0, -4.0), Vector3(2.0, 0, -3.2), Vector3(0.9, 0, -2.2), Vector3(0.0, 0, -1.25), Vector3(0.0, 0, 0.0)],   # round her mug's drum
	"panel": [Vector3(-9.7, 0, 3.75), Vector3(-9.0, 0, 3.0), Vector3(-7.75, 0, 1.6), Vector3(-7.75, 0, 0.0)],
	"archive": [Vector3(-9.75, 0, -2.4), Vector3(-9.2, 0, -2.2), Vector3(-8.25, 0, -1.6), Vector3(-8.25, 0, 0.0)],
	"cameras": [Vector3(-2.45, 0, -4.35), Vector3(-1.4, 0, -2.5), Vector3(0.0, 0, -1.25), Vector3(0.0, 0, 0.0)],
	"cabinet": [Vector3(-6.7, 0, -2.0), Vector3(-7.6, 0, -1.95), Vector3(-8.25, 0, -1.6), Vector3(-8.25, 0, 0.0)],
	"exit": [Vector3(11.3, 0, 0.0), Vector3(9.0, 0, 0.0)],
	"vestibule": [Vector3(13.6, 0, 0.25), Vector3(11.3, 0, 0.0), Vector3(9.0, 0, 0.0)],
	"gone": [Vector3(15.25, 0, 0.0), Vector3(11.3, 0, 0.0), Vector3(9.0, 0, 0.0)],
	"k49": [Vector3(-10.0, 0, -3.46), Vector3(-9.0, 0, -3.0), Vector3(-8.25, 0, -1.6), Vector3(-8.25, 0, 0.0)],   # clear of the pulled-out shelf
	"k49_pull": [Vector3(-10.222, 0, -4.0), Vector3(-10.05, 0, -3.56), Vector3(-9.0, 0, -3.0), Vector3(-8.25, 0, -1.6), Vector3(-8.25, 0, 0.0)],   # round the torch's case
}
## Spots in the same room are walked between directly (round the north side of the map table).
const SAME_ROOM := {"home|cameras": [Vector3(0.9, 0, -4.75), Vector3(-1.3, 0, -4.75)], "k49|k49_pull": [Vector3(-10.1, 0, -3.8)]}
## Every errand not listed here is at the panel.
const TASK_SPOT := {"follow_cable": "archive", "find_plan": "cabinet", "look_cam04": "cameras",
	"cut_k49": "k49", "lower_antenna": "k49", "tell_truth": "home", "descend_k": "k49"}
## Her extra clips (Meshy, same rig), as libraries "x" (sitting, dozing, talking, the radio,
## crouching, alert) and "y" (torch search, headache, drinking, seated talk, listening, the Eco,
## waving for help, collapsing). See add_extra_clips().
const EXTRA := preload("res://assets/animations/hellem_extra.res")
const EXTRA2 := preload("res://assets/animations/hellem_extra2.res")
const WORK_CLIPS := [["weld", "res://assets/animations/hellem_weld.res"], ["lower", "res://assets/animations/hellem_lower.res"],
	["point", "res://assets/animations/hellem_point.res"], ["ladder", "res://assets/animations/hellem_ladder.res"],
	["mug_stand", "res://assets/animations/hellem_mug_stand.res"], ["lamp_take", "res://assets/animations/hellem_lamp_take.res"],
	["ladder_top", "res://assets/animations/hellem_ladder_top.res"], ["lamp_search", "res://assets/animations/hellem_lamp_search.res"],
	["torch_idle", "res://assets/animations/pose_he_torch_idle.res"], ["torch_walk", "res://assets/animations/pose_he_torch_walk.res"],
	["walk", "res://assets/animations/pose_he_walk2.res"], ["idle", "res://assets/animations/pose_he_idle.res"],
	["talk", "res://assets/animations/pose_he_talk.res"], ["radio", "res://assets/animations/pose_he_radio.res"],
	["weld_steady", "res://assets/animations/hellem_weld_steady.res"],
	["hurt_idle", "res://assets/animations/hellem_hurt_idle.res"],
	["hurt_turn_l", "res://assets/animations/hellem_hurt_turn_l.res"], ["hurt_turn_r", "res://assets/animations/hellem_hurt_turn_r.res"],
	["hurt_alarm", "res://assets/animations/hellem_hurt_alarm.res"], ["hurt_stunned", "res://assets/animations/hellem_hurt_stunned.res"],
	["hurt_overwhelmed", "res://assets/animations/hellem_hurt_overwhelmed.res"]]
## Her own walk and idle (Meshy text-to-motion on her rig, 15/10): the arms close to her sides (the
## library's Walking_Woman and Idle held them out from the body). Played for those two, in place.
const OWN_CLIPS := {"Walking_Woman": "z/walk", "Idle": "z/idle", "x/Talk_with_Hands_Open": "z/talk",
	"x/Phone_Call_Gesture": "z/radio"}
const OWN_WALK_PACE := 1.28   # the ground her walk covers at its own speed (m/s, from the hips; a purposeful walk:
# the first one, 0.70, ran at 1.6× and her arms flapped — Allan, 15/10: "anda toda largadona")
## Her poses holding the flashlight up (Meshy text-to-motion on her rig, 15/10; Allan: "toda pose você
## gera no Meshy e só faz a transição"): searching, standing, and walking with it. Played in place.
const TORCH_IDLE := "z/torch_idle"
const TORCH_WALK := "z/torch_walk"
const TORCH_WALK_PACE := 0.87   # the ground her walk with it covers at its own speed (m/s, from the hips)
## Chapter 5, down the K-49 shaft (station.gd: door K-49 at (−10.88, 0, −3.3), its ladder at
## Station.K_LADDER_X): the sill she turns round on, and where she hangs on the ladder.
const SHAFT_SILL := Vector3(-10.95, 0, -3.3)
const SHAFT_LADDER := Vector3(-10.88 + Station.K_LADDER_X - 0.2, 0, -3.3)   # her hands on the stiles, her feet on the rungs
## Getting on and off the ladder at the top (z/LadderTop): the actor stands at MOUNT_ANCHOR while
## it plays, which puts her standing on the sill at its one end and on the ladder at the other (the
## clip's own floor is a metre above its start); the climb goes on from LADDER_TOP_Y.
const LADDER_TOP_SQUEEZE := 0.46
const MOUNT_ANCHOR := Vector3(-11.47, -1.02, -3.3)
const LADDER_TOP_Y := -1.02   # (dev measure: her hips stay put across the switch)
## At the bottom she goes on into the passage under the far wall (to line K), out of sight in it.
const SHAFT_PASSAGE := [Vector3(-12.2, 0, -3.3 + Station.PASSAGE_Z), Vector3(-13.65, 0, -3.3 + Station.PASSAGE_Z)]
## Searching with it (Meshy text-to-motion on her rig, 14/10): the flashlight up in her right hand at
## her chest, swept left and right as she looks (Allan: "the girl holding the flashlight looks
## strange": the library's torch clip raised her empty left hand and left the flashlight hanging).
const LAMP_SEARCH := "z/torch_idle"
const LAMP_CLIP := "z/lamp_take"   # Meshy text-to-motion on her rig: the flashlight off her strap
const LAMP_GRAB := 1.2       # her hand closes on it at the strap
const LAMP_TAKE := 0.3       # seconds for it to settle from the clip into her grip
## The flashlight clipped to her strap, in the chest bone's space (skeleton units; dev measure of
## where it is in her hand at LAMP_GRAB).
const LAMP_ON_STRAP := Transform3D(Vector3(12.50947, -36.10746, 11.8222), Vector3(-26.4396, -17.21149, -24.5909),
	Vector3(27.28481, -0.123872, -29.24934), Vector3(13.78448, 29.67773, -4.995728))
const TORCH_MODEL := preload("res://assets/models/props/cutting_torch.glb")
const TORCH_GRIP := 0.45     # its grip, this far along from the hose end (Kit.section: ~3.5 cm across)
const TORCH_ROLL := 300.0    # its turn about the grip: the bent head towards the door in the weld (dev measure)
## Taking the torch from its case by door K-49 (station.gd's cutting kit) and laying it back: she
## turns to the case and crouches (this clip), her fist closes on it at its lowest reach, she rises.
const PICK_CLIP := "x/Female_Crouch_Pick_Up_Place_Side"
const PICK_GRAB := 2.38      # the clip's lowest reach: her fist round the torch's grip on the case
const PICK_RISEN := 4.6      # up again, the torch at her side: on to the next thing
const PICK_FACE := Vector3(0, 0, -1)   # the case is on her right as she faces the door
const TORCH_TAKE := 0.45     # seconds for the torch to turn from lying on the case into her fist (and back)
## Her walks' own pace (m/s, measured from the planted foot): each plays at speed / pace, so her
## feet stay planted (13/10 finishing audit: they slid 0.2-0.4 m/s).
const WALK_PACE := {"Walking_Woman": 1.30, "Injured_Walk": 0.365, "Walk_Slowly_and_Look_Around": 0.18}
const SEARCH_SPEED := 0.32   # following the cable along the archive floor, looking
const YAW_RATE := 4.0        # rad/s, how fast she turns to face where she goes, walking
const STAND_TURN := 1.6      # rad/s turning on the spot, stepping round (z/Idle_Turn_*), ~90°/s
## Clips that are blended into (or out of) more slowly than the usual 0.35 s: kneeling down to cut
## the door and getting up from it (13/10 finishing audit: she dropped to her knees in 0.2 s).
## Cutting door K-49's bar (Meshy text-to-motion on her rig, 16/10; Allan: she swayed the torch from side to
## side, "queria que ela aproximasse no lugar... esquentando e cortando aos poucos"): kneeling close with the
## torch held steady at the seam; the flame's travel along the cut is the torch's slow tilt (torch_aim).
const WELD := "z/weld_steady"
const SLOW_BLEND := {"z/weld": 0.9, WELD: 0.9, "x/Female_Crouch_Pick_Up_Place_Side": 0.6}
const FLASHLIGHT_MODEL := preload("res://assets/models/props/flashlight_angle.glb")   # (an angle head: held up with the thumb up, its lens ahead)
## Her leg, hurt on night 1 (the bridge gave way: outcome "ferida"), carried through every night
## after it (flag hellem.leg, Allan 18/10: "passou só um dia, ela já tá com a perna boa"): she
## limps everywhere at the limp's own pace and stands with her weight off it (Meshy clip).
const HURT_IDLE := "z/hurt_idle"
## Her reactions to what the night reveals (events emit "hellem_react_<kind>"; Allan 18/10: "tantas
## revelações e a Hellem fica paradona"): she gets up if she is sitting, turns to the operator and
## shows it. Meshy clips; a reaction not shown within REACT_STALE seconds is dropped.
const REACT_CLIPS := {"listen": "y/Listening_Gesture", "alarm": "x/Alert", "stunned": "y/Look_Around_Dumbfounded",
	"overwhelmed": "y/Headache_Relief"}
const REACT_STALE := 60.0   # (mission seconds)
## The same reactions on her hurt leg: standing on the good one (Meshy clips on her rig). Listening has
## none of its own: its gesture stepped on the hurt leg, so she shows alarm instead.
const REACT_HURT := {"listen": "z/hurt_alarm", "alarm": "z/hurt_alarm", "stunned": "z/hurt_stunned",
	"overwhelmed": "z/hurt_overwhelmed"}
## Turning on the spot on the hurt leg: small hops on the good one (Meshy), slower than stepping round.
const LIMP_TURN := 0.8
## The splint on the hurt (right) shin: two slats, tape and torn cloth (Meshy), sized to the shin.
const SPLINT_MODEL := preload("res://assets/models/props/leg_splint.glb")
const SPLINT_SIZE := Vector3(0.15, 0.28, 0.13)   # metres: along the shin (y); across and front-back come from her trouser leg
const SPLINT_INNER := Vector2(0.72, 0.80)        # the model's inside over its outside, across (between the slats) and front to back
const SPLINT_HOLE_SHIFT := Vector3(0.015, 0, 0.04)   # the model's hole is not in the middle of its box: this puts it round the leg (measured, R2b)
const SPLINT_AT := 0.52                          # down the shin from the knee (0) to the ankle (1)
const LOOPS := ["Idle", "z/torch_walk", "z/walk", "z/idle", "Walking_Woman", "Injured_Walk", "Walk_Slowly_and_Look_Around",
	"Short_Breathe_and_Look_Around", "x/Chair_Sit_Idle_F", "x/Sit_and_Doze_Off", "x/Alert",
	"y/Torch_Look_Around", "y/Headache_Relief", "y/Listening_Gesture", "y/Wave_for_Help",
	"z/weld", WELD, "z/lower", "z/point", "z/Ladder_Climb", HURT_IDLE, "z/hurt_turn_l", "z/hurt_turn_r"]
## Each Meshy clip keeps its own root offset; these move the model so the hips line up from clip
## to clip. Sitting puts the hips over the seat of her chair, 0.30 m behind her spot and 0.60 m up
## (the school chair's seat is at 0.49 m); the seated clips' feet are then planted on the floor by
## leg IK (FeetOnFloor), whatever height each clip was made for.
const CLIP_OFFSET := {
	# The hurt-leg clips plant her good (left) foot where the hurt idle plants it, so it doesn't slide
	# between them (finishing inspector 18/10, measured on each clip's planted LeftFoot).
	"z/hurt_alarm": Vector3(0.18, 0.0, -0.04), "z/hurt_turn_r": Vector3(0.04, 0.0, 0.09),
	"z/hurt_turn_l": Vector3(0.065, 0.0, -0.06),
	WELD: Vector3(0.426, 0.0, -0.117),   # kneeling close at the seam: her nozzle 1.5 cm off the bar (measured on the clip's mean, 16/10)
	"z/weld": Vector3(0.0423, 0.0, 0.0453),   # 6.2 cm nearer the wall: the torch's nozzle 0.2-6.4 cm off the bar welded across door K-49's gap (never into it; its flame is 3.5 cm)
	"x/Chair_Sit_Idle_F": Vector3(-0.21, -0.06, 0.315),
	"x/Sit_and_Doze_Off": Vector3(0.0, 0.06, -0.23),
	"x/Sit_to_Stand_Transition_F": Vector3(0.0, -0.05, -0.24),
	"y/Sit_and_Drink": Vector3(0.0, 0.09, -0.275),
	"y/Sitting_Answering_Questions": Vector3(0.13, -0.08, -0.02),
}
const SIT_AFTER := 4.0       # seconds standing idle at home before she sits down
const SEAT_BACK := 0.37      # her chair, behind the home spot (origin to origin)
const ANKLE := 0.105         # ankle bone height with the foot flat on the floor
const SCAR_STEPS := 10       # points along the cut on her cheek
## Her drinking clips were made for another body: the hand stops 23 cm short of her mouth, up in
## front of her face, and the standing one drinks with the left hand (measured). For each: the hand
## that holds the mug and the sip (seconds: lifting from, at the lips from, leaving at, back by);
## during the sip an arm IK brings the mug's rim to her lips, tilted.
const DRINKS := {
	"y/Sit_and_Drink": {"hand": "Right", "sip": [3.2, 3.9, 7.0, 7.7]},
	"y/Stand_and_Drink": {"hand": "Left", "sip": [2.0, 2.9, 5.0, 5.8]},
	# Meshy text-to-motion on her rig (13/10): she takes the mug off the drum on her left, sips,
	# and puts it back: "take" and "put" are when her hand closes on it and lets it go.
	"z/mug_stand": {"hand": "Left", "sip": [2.4, 3.0, 3.7, 4.3], "take": 1.85, "put": 8.0},
}
const SIP_SLOW := 0.4       # the drinking clip's pace with the mug at her lips
const MUG_HALF := 0.0425     # half the mug's height (its rim is this far above its centre)
const MUG_TAKE := 0.35       # seconds for the mug to go from its drum into her closing hand (and back)
const MUG_RADIUS := 0.042
const CLIP_NAMES := {"Ladder_Climb_Loop": "Ladder_Climb"}   # (the library renamed it, 15/10)
const FIST_ALONG := 11.5     # the middle of her closed fist, from the wrist along the fingers (cm; measured)
const HANDLE_GAP := 2.0      # the mug's side from the middle of the fist (its handle in between, cm)
## Her rig has no finger bones: each hand is one bone, fingers straight as in the A-pose (Allan:
## "separate her hand when she drinks so she holds the thing properly"). At start each hand gets
## three bones of its own, cut from the hand's vertices: the four fingers in two joints and the
## thumb. Measured on the rest pose, in the hand bone's space (cm): along the fingers (y), across
## towards the thumb's side (a) and out of the palm (b): the knuckle line, the middle joint's
## distance from it, the fingers' middle across and through, the palm's face at the knuckles, the
## thumb's region (y from, y to, a from, b from) and its base; the mug sits across the fingers'
## middle, or a little towards the thumb (mug_across: this thumb starts above the rim). The grip round the mug was fitted by
## dev/grip_probe (every curl and thumb turn tried; the best has the most skin on the mug's side
## and the least inside it or over its open top): the curl at the knuckle and at the middle joint, and the thumb's turn
## (about the fingers, the curl axis, the palm's normal).
const GRIPS := {
	"Right": {"knuckle": 13.8, "mid": 2.4, "across": 1.6, "mug_across": 3.2, "depth": -0.6, "front": 1.2, "thumb": [9.8, 13.0, 5.4, 0.6], "thumb_base": [10.6, 5.4, 0.8],
		"curl": [88.0, 82.0], "thumb_turn": [-100.0, 20.0, 50.0]},
	"Left": {"knuckle": 15.2, "mid": 2.6, "across": -2.5, "mug_across": -1.2, "depth": 0.3, "front": 2.0, "thumb": [9.0, 15.0, 2.0, 1.2], "thumb_base": [10.4, 2.3, 1.4],
		"curl": [100.0, 46.0], "thumb_turn": [68.0, 2.0, -50.0]},
}
## A hand at rest is never quite straight: the knuckle and middle curl, and how much of the grip's
## thumb turn it keeps.
const CURL_REST := Vector2(14.0, 18.0)
const THUMB_REST := 0.12

var _model: Node3D
var _anim: AnimationPlayer
var _at: String = "home"
var _left_t: float = 0.0
var _scar: Node3D
var _going: String = ""
var _path: PackedVector3Array = PackedVector3Array()
var _leg: int = 0
var _clip: String = ""
var _footfall: FootSteps       # her footfalls, read off her walk (FootSteps)
var _feet_tail: float = 0.0   # seconds more to listen after she stops (the last foot coming down)
var _flashlight: SpotLight3D
var _body: AnimatableBody3D
var _acted_on: String = ""   # the task she already reached for (plays the lever clip once)
var _sitting: String = ""   # "" | "down" (sitting down) | "sat" | "up" (getting up)
var _idle_time: float = 0.0
var _once: String = ""      # a one-shot clip playing (lever, talk, radio, crouch)
var _limp: bool = false     # her leg hurt on night 1 (hellem.leg): she limps and stands off it
var _splint: Node3D = null  # on that shin while it is hurt
var _reacts: Array = []     # [kind, time] reactions waiting to be shown (REACT_CLIPS)
var _clip_left: float = 0.0  # seconds left of the one-shot or sit/stand clip (timed, not polled)
var _shift: Tween
var _down: String = ""      # "" | "falling" | "lying" | "rising" (collapsed from the bad air)
var _eco_seen: bool = false  # looked around dumbfounded at this Eco already
var _arrivals: int = 0       # times she came home (every other time she drinks before sitting)
var _feet: TwoBoneIK3D
var _mug: Node3D             # an enamel mug in her hand while she drinks
var _mug_rest: Transform3D   # where it stands on its drum when she is not holding it (station.gd)
var _has_rest: bool = false
var _torch: Node3D           # the cutting torch, in her right hand at door K-49
var kit_torch: Node3D        # chapters 4-5: the torch lying on its case by the door (station.gd)
var _tool := "kit"           # the torch: "kit" (on its case) | "taking" | "held" | "putting"
var _tool_t: float = 0.0
var _torch_local: Transform3D   # the torch model in her fist (its holder's space)
var _flame: Node3D           # the small blue cone at its nozzle while it is lit (its pivot at the nozzle)
var _flame_up: float = 0.0
var torch_burning: bool = false   # lit by its striker at the weld (station.gd decides when)
var _weld_since: int = 0
var _torch_tilt: float = 0.0   # the torch's tilt about its grip (rad, + raises the nozzle): the flame's travel along the cut
const TORCH_TILT_MAX := 0.26
const TORCH_TILT_SPEED := 0.03   # rad/s at most (a nozzle crawling ~1 cm a second)
var _lamp: Node3D            # the flashlight in her hand (its beam is _flashlight)
var _lamp_strap: Node3D      # the same flashlight clipped to her backpack's left strap
var _clip_drink := OS.get_cmdline_user_args().has("--clipdrink")   # dev A/B: the sip as the clip has it, no IK
var _lamp_state := "stowed"  # stowed | taking | held | stowing
var _lamp_t: float = 0.0
var _lamp_local: Transform3D   # the flashlight model in her grip (its holder's space)
var _yaw_goal: float = 0.0
var _turning: bool = false
var _detour_leg: int = -1   # the leg of her path she already stepped round the operator on   # turning on the spot: an Idle asked for meanwhile steps round instead
var epilogue_spot: String = ""   # the last night's epilogue sends her here (Epilogue)
var _shaft := ""             # chapter 5 in the K-49 shaft: "" | in | turn | down | below | up | out
var _shaft_t: float = 0.0
var _shaft_leg: int = 0
var _dismount_y: float = 0.0
var _turn_first := false        # turning on the spot before she sets off
var _gait: float = 0.0          # 0 standing … 1 at her walking pace (eased in)
var _climb_speed: float = 0.27   # m/s up or down the ladder (the climb clip's own pace)
var _posed: bool = false     # held in a dev pose: no errands, but the sip still follows the clip
var _mug_attach := {}        # "Right"/"Left" -> BoneAttachment3D on that hand
var _mug_local := {}         # "Right"/"Left" -> the mug in that hand's bone space (unscaled)
var _mug_scale: float = 100.0
var _cup: CupToLips          # aims the drinking hand at her lips
var _arm_ik := {}            # "Right"/"Left" -> TwoBoneIK3D bringing that hand there
## Door K-49, its bar cut through (station.gd): the point on its handle her fingers close round (on
## the leaf, it moves with it). She stands clear of the leaf's swing at its latch edge, reaches,
## grips and pulls; the leaf follows her hand and swings on by itself once she lets go. Station
## clears it once the leaf has stopped. door_pull: "" | "reach" | "pull" | "let_go".
var door_handle: Node3D = null
var door_pull: String = ""
var _pull_t: float = 0.0
var _pull_w: float = 0.0
var _ladder_ik := {}         # "Left"/"Right" -> [TwoBoneIK3D, target, pole]: her hands on the ladder's stiles
var _ladder_w: float = 0.0
var _hand_turn: HandTurn     # and turns it so the mug tilts to her mouth
var _head_level: HeadLevel   # keeps her face level while she drinks
var _sip_slowed: bool = false   # the clip slowed down at her lips
var _body_col: BodyCollision   # keeps her arms out of her body
var _lamp_glass: MeshInstance3D   # her flashlight's lens, lit with the beam
var _lamp_aim: LampAim       # turns her right hand so the flashlight points where she looks
var _fingers := {}           # "Right"/"Left" -> [knuckle bone, middle joint bone, thumb bone]
var _grip := {"Right": 0.0, "Left": 0.0}   # 0 relaxed … 1 closed round the mug (eased)
var _skel: Skeleton3D


func _ready() -> void:
	Sim.event_emitted.connect(func(event_name: String) -> void:
		if event_name.begins_with("hellem_react_") and REACT_CLIPS.has(event_name.trim_prefix("hellem_react_")):
			_reacts.append([event_name.trim_prefix("hellem_react_"), Sim.sim.clock.time_s if Sim.sim else 0.0]))
	_model = CitySet.MARA.instantiate() as Node3D
	HandRig.sharpen_model(_model)   # (the arms bend at the elbow and wrist only)
	add_child(_model)
	var players := _model.find_children("*", "AnimationPlayer", true, false)
	_anim = players[0] if not players.is_empty() else null
	if _anim:
		add_extra_clips(_anim)
	_feet = _plant_feet()
	# (her hands are modelled closed, as fists round a handle (Meshy, 15/10): nothing to curl)
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		_skel = skeletons[0] as Skeleton3D
	_mug = _make_mug()
	# The cutting torch (Meshy): hose fittings at its −X end, the valve body, the grip, the tubes
	# and the head bent down to the nozzle at its +X end. Held by the grip, the nozzle at the door.
	var torch_box := Kit.size_of_scene(TORCH_MODEL)
	_torch = _held(TORCH_MODEL, TORCH_GRIP, TORCH_ROLL, Vector3(torch_box.end.x - 0.004, torch_box.position.y + 0.004, 0.0))
	if _torch:
		_torch_local = (_torch.get_child(0) as Node3D).transform
		_flame = _make_flame(_torch.get_meta("tip") as Vector3)
	if _anim and _anim.has_animation("z/Ladder"):
		_climb_speed = float(_anim.get_animation("z/Ladder").get_meta("climb", 27.0)) / _mug_scale
	for clip in LOOPS:
		if _anim and _anim.has_animation(clip):
			_anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
	if _anim and _anim.has_animation(LAMP_SEARCH):   # (back and forth: its step ends 16 cm from where it began)
		_anim.get_animation(LAMP_SEARCH).loop_mode = Animation.LOOP_PINGPONG
	# A solid body so the player walks around her, not through her.
	_body = AnimatableBody3D.new()
	var shape := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.25
	capsule.height = 1.65
	shape.shape = capsule
	shape.position.y = 0.83
	_body.add_child(shape)
	_body.sync_to_physics = false   # moved with her every frame (synced, it stayed at the origin)
	add_child(_body)
	_flashlight = SpotLight3D.new()
	_flashlight.light_color = Color(1.0, 0.92, 0.8)
	_flashlight.light_energy = 3.0
	_flashlight.spot_range = 7.0
	_flashlight.spot_angle = 22.0
	_flashlight.shadow_enabled = true
	_flashlight.visible = false
	_lamp = _hold_lamp()
	if _lamp:
		var model := _lamp.get_child(0) as Node3D
		var lens := _lamp.get_meta("tip") as Vector3
		var facing := _lamp.get_meta("facing") as Vector3
		_flashlight.transform = Transform3D(Basis.looking_at(facing, Vector3.UP if absf(facing.y) < 0.99 else Vector3.FORWARD), lens)   # its beam out of the lens
		model.add_child(_flashlight)
		# Its glass, lit while the beam is on (the lens was dark, the light from nowhere).
		var disc := CylinderMesh.new()
		disc.top_radius = float(_lamp.get_meta("radius")) * 0.7
		disc.bottom_radius = disc.top_radius
		disc.height = 0.002
		var lit := StandardMaterial3D.new()
		lit.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		lit.albedo_color = Color(1.0, 0.95, 0.84)
		_lamp_glass = MeshInstance3D.new()
		_lamp_glass.mesh = disc
		_lamp_glass.material_override = lit
		_lamp_glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_lamp_glass.transform = Transform3D(Basis(Quaternion(Vector3.UP, facing)), lens - facing * 0.003)   # (its flat faces along the lens)
		model.add_child(_lamp_glass)
		_lamp.visible = false
		_lamp_strap = _make_lamp_strap()
	else:
		_attach_to_hand(_flashlight)
	global_position = SPOTS["home"]["pos"]
	_face(SPOTS["home"]["face"], true)
	_play("Idle")
	if _skel and not OS.get_cmdline_user_args().has("--nocol"):   # (last of her modifiers: her arms never into her body, whatever put them there; --nocol: dev A/B)
		for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
			if mi.skin:
				_body_col = BodyCollision.add_to(_skel, mi)
				if _body:
					_body_col.exclude = [_body.get_rid()]
				break


## Adds her extra Meshy clips to an AnimationPlayer of her model (also used by the city cameras).
static func add_extra_clips(anim: AnimationPlayer) -> void:
	for spec in [["x", EXTRA], ["y", EXTRA2]]:   # (clip libraries cut from Meshy's files: dev/extract_clips.gd)
		if not anim.has_animation_library(spec[0]):
			anim.add_animation_library(spec[0], spec[1])
	# "z": her work at the K-49 shaft and at the cameras (Meshy text-to-motion on her rig, 13/10) and
	# the shaft's ladder; one clip per file, renamed for what she does.
	if not anim.has_animation_library("z"):
		var lib := AnimationLibrary.new()
		for spec in WORK_CLIPS:
			var source := load(str(spec[1])) as AnimationLibrary
			for clip in source.get_animation_list():
				var name: String = str(spec[0]) if str(clip) == "retarget_clip" else str(CLIP_NAMES.get(str(clip), str(clip)))
				var take := source.get_animation(clip)
				if name.begins_with("hurt_turn"):   # (the code turns her: the clip keeps only its hops, its 90° taken out of the hips)
					take = take.duplicate(true) as Animation
					_hips_no_turn(take)
					if name == "hurt_turn_r":
						_cut_clip(take, 1.2)   # (past 1.2 s its hips rise 11 cm and the good foot floats: R2b)
				if name.begins_with("torch_") or name in ["walk", "idle"]:   # (Meshy's walk carries her forward in the hips: the actor walks her)
					take = take.duplicate(true) as Animation
					PlayerBody._in_place(take)
				if name in ["walk", "torch_walk", "radio", "idle", "torch_idle", "talk", "hurt_idle", "hurt_turn_l", "hurt_turn_r"]:   # (the lap closes: R1)
					if take == source.get_animation(clip):
						take = take.duplicate(true) as Animation
					PlayerBody.seam(take)
				lib.add_animation(name, take)
		# Climbing in place: the climb's rise (and its creep towards the ladder) taken out of the
		# hips, so it loops on the spot and the actor moves at that pace ("climb": cm per second).
		var climb := (lib.get_animation("Ladder_Climb") as Animation).duplicate(true) as Animation
		for t in climb.get_track_count():
			if climb.track_get_type(t) == Animation.TYPE_POSITION_3D and str(climb.track_get_path(t)).to_lower().ends_with("hips"):
				var drift := climb.position_track_interpolate(t, climb.length) - climb.position_track_interpolate(t, 0.0)
				for k in climb.track_get_key_count(t):
					var at := climb.track_get_key_time(t, k)
					climb.track_set_key_value(t, k, (climb.track_get_key_value(t, k) as Vector3) - drift * (at / climb.length))
				climb.set_meta("climb", drift.y / climb.length)
		climb.loop_mode = Animation.LOOP_LINEAR
		lib.add_animation("Ladder", climb)
		# Onto the ladder from the top and off it again: the library's "climb finish" (the last rungs
		# and the step off onto the floor), played backwards to get on. It was made for a ladder a
		# metre from the edge; the shaft's is under the sill, so its step is shortened to fit.
		if lib.has_animation("Ladder_Climb_Finish"):
			var top := (lib.get_animation("Ladder_Climb_Finish") as Animation).duplicate(true) as Animation
			for t in top.get_track_count():
				if top.track_get_type(t) == Animation.TYPE_POSITION_3D and str(top.track_get_path(t)).to_lower().ends_with("hips"):
					var z0 := (top.position_track_interpolate(t, 0.0) as Vector3).z
					for k in top.track_get_key_count(t):
						var v := top.track_get_key_value(t, k) as Vector3
						top.track_set_key_value(t, k, Vector3(v.x, v.y, z0 + (v.z - z0) * LADDER_TOP_SQUEEZE))
			lib.add_animation("LadderTop", top)
		# Stepping round on the spot: the operator's turn clips (the same Meshy bones; hips scaled to
		# her height), so she turns with her feet instead of pivoting on them.
		var op := PlayerBody.BODY_SCENE.instantiate() as Node3D
		var op_anim := op.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
		var ratio := AuroraStreet._hip_height(anim.get_parent() as Node3D) / maxf(AuroraStreet._hip_height(op), 0.001)
		for turn in ["Idle_Turn_Left", "Idle_Turn_Right"]:
			if op_anim.has_animation(turn):
				var a := (op_anim.get_animation(turn) as Animation).duplicate(true) as Animation
				for t in a.get_track_count():
					if a.track_get_type(t) == Animation.TYPE_POSITION_3D and str(a.track_get_path(t)).ends_with(":Hips"):
						for k in a.track_get_key_count(t):
							a.track_set_key_value(t, k, (a.track_get_key_value(t, k) as Vector3) * ratio)
				a.loop_mode = Animation.LOOP_LINEAR
				lib.add_animation(turn, a)
		op.free()
		anim.add_animation_library("z", lib)


## The splint, on her right shin's bone: along the shin from knee to ankle, its slats on each side
## (the model's X across her leg), scaled from the model's own size to SPLINT_SIZE, so it rides with
## the leg in every clip.
func _make_splint() -> Node3D:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return Node3D.new()
	var sk := skeletons[0] as Skeleton3D
	var knee_i := sk.find_bone("RightLeg")
	var foot_i := sk.find_bone("RightFoot")
	if knee_i < 0 or foot_i < 0:
		return Node3D.new()
	# Everything in world space at her rest pose: the knee and ankle, and her trouser leg's vertices
	# (the skinned mesh's own geometry is its rest shape).
	var knee_rest := sk.global_transform * sk.get_bone_global_rest(knee_i)
	var knee := knee_rest.origin
	var foot := (sk.global_transform * sk.get_bone_global_rest(foot_i)).origin
	var other := (sk.global_transform * sk.get_bone_global_rest(sk.find_bone("LeftLeg"))).origin
	var up := (knee - foot).normalized()
	var shin := knee.distance_to(foot)
	# Her trouser leg round the middle of the shin: centred and as wide as the cloth really is
	# (finishing inspector 18/10: centred on the bone it sat 4 cm out and the trousers came through).
	var centre := knee.lerp(foot, SPLINT_AT)
	var radius := 0.0
	for mi: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if mi.skin == null:
			continue
		var pts := PackedVector3Array()
		for v: Vector3 in (mi.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array):
			var w := mi.global_transform * v
			var t := (knee - w).dot(up) / shin
			if t < SPLINT_AT - 0.08 or t > SPLINT_AT + 0.08:
				continue
			var off := (w - knee) + up * (knee - w).dot(up)   # (off the shin's line)
			if off.length() < 0.13 and w.distance_to(knee.lerp(foot, t)) < w.distance_to(other - up * t * shin):
				pts.append(w)
		if pts.size() > 20:
			var c := Vector3.ZERO
			for w in pts:
				c += w
			c /= pts.size()
			centre = c
			for w in pts:
				radius = maxf(radius, ((w - c) - up * (w - c).dot(up)).length())
	var attach := BoneAttachment3D.new()
	attach.bone_name = "RightLeg"
	sk.add_child(attach)
	var model := SPLINT_MODEL.instantiate() as Node3D
	var box := AABB()
	var first := true
	for mi: MeshInstance3D in model.find_children("*", "MeshInstance3D", true, false):
		var b := mi.transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var side := knee - other   # (her own sideways: from the left knee to the right one, whatever way she faces)
	var across := (side - up * up.dot(side)).normalized()
	var basis := Basis(across, up, across.cross(up))
	# Its slats (the model's sides, X) and its wraps (front and back, Z) just outside the cloth.
	var fit := maxf(radius, 0.06) + 0.008
	var size := Vector3(fit * 2.0 / SPLINT_INNER.x, SPLINT_SIZE.y, fit * 2.0 / SPLINT_INNER.y)
	var scale := Vector3(size.x / maxf(box.size.x, 0.001), size.y / maxf(box.size.y, 0.001), size.z / maxf(box.size.z, 0.001))
	var world := Transform3D(basis * Basis.from_scale(scale), centre - basis * (box.get_center() * scale) + basis * SPLINT_HOLE_SHIFT)
	model.transform = knee_rest.affine_inverse() * world   # (the attachment carries the bone's own pose)
	attach.add_child(model)
	return attach


## Keys past `length` dropped and the clip ended there.
static func _cut_clip(a: Animation, length: float) -> void:
	for t in a.get_track_count():
		for k in range(a.track_get_key_count(t) - 1, -1, -1):
			if a.track_get_key_time(t, k) > length + 0.001:
				a.track_remove_key(t, k)
	a.length = length


## A turn-on-the-spot clip without its turn: the hips' yaw and their drift along the floor held at
## the first key, so looping it while the code turns her does not turn her twice.
static func _hips_no_turn(a: Animation) -> void:
	for t in a.get_track_count():
		if not str(a.track_get_path(t)).to_lower().ends_with("hips"):
			continue
		if a.track_get_type(t) == Animation.TYPE_ROTATION_3D and a.track_get_key_count(t) > 0:
			var q0 := a.track_get_key_value(t, 0) as Quaternion
			var yaw0 := Basis(q0).get_euler().y
			for k in a.track_get_key_count(t):
				var q := a.track_get_key_value(t, k) as Quaternion
				var undo := Quaternion(Vector3.UP, yaw0 - Basis(q).get_euler().y)
				a.track_set_key_value(t, k, undo * q)
		elif a.track_get_type(t) == Animation.TYPE_POSITION_3D and a.track_get_key_count(t) > 0:
			var p0 := a.track_get_key_value(t, 0) as Vector3
			for k in a.track_get_key_count(t):
				var v := a.track_get_key_value(t, k) as Vector3
				a.track_set_key_value(t, k, Vector3(p0.x, v.y, p0.z))


## Leg IK that keeps her feet flat on the floor while she sits (influence 0 otherwise).
func _plant_feet() -> TwoBoneIK3D:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var sk := skeletons[0] as Skeleton3D
	var planter := FeetOnFloor.new()
	sk.add_child(planter)
	var ik := TwoBoneIK3D.new()
	sk.add_child(ik)
	ik.set_setting_count(2)
	for i in 2:
		var side: String = ["Left", "Right"][i]
		var target := Node3D.new()
		var pole := Node3D.new()
		add_child(target)
		add_child(pole)
		planter.targets.append(target)
		planter.poles.append(pole)
		ik.set_root_bone_name(i, side + "UpLeg")
		ik.set_middle_bone_name(i, side + "Leg")
		ik.set_end_bone_name(i, side + "Foot")
		ik.set_target_node(i, ik.get_path_to(target))
		ik.set_pole_node(i, ik.get_path_to(pole))
	planter.actor = self
	ik.influence = 0.0
	return ik


## Chapter 4: the cut the torch left on her left cheek (the scar the other Hellem had on CAM-04).
## A tapered ribbon laid on the skin itself: each point of the cut is lifted onto the front of the
## mesh there, so it follows the cheek instead of sinking into it. Built in the mesh's own space
## (metres, facing +Z, her left at +X) and carried by the head bone through its bind pose.
func _make_scar() -> Node3D:
	var empty := Node3D.new()
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	var meshes := _model.find_children("*", "MeshInstance3D", true, false)
	if skeletons.is_empty() or meshes.is_empty():
		return empty
	var sk := skeletons[0] as Skeleton3D
	var mi: MeshInstance3D = null   # her body: the skinned mesh (not the torch or the mug)
	for m: MeshInstance3D in meshes:
		if m.skin and mi == null:
			mi = m
	if mi == null:
		return empty
	var bind := Transform3D()
	var found := false
	for i in mi.skin.get_bind_count():
		if mi.skin.get_bind_name(i) == "Head" or mi.skin.get_bind_bone(i) == sk.find_bone("Head"):
			bind = mi.skin.get_bind_pose(i)
			found = true
	if not found:
		return empty
	var tris := PackedVector3Array()   # the front of her head only
	var faces := mi.mesh.get_faces()
	for i in range(0, faces.size(), 3):
		if faces[i].y > 1.46 and faces[i].z > 0.06 and faces[i].x > -0.01:
			tris.append_array([faces[i], faces[i + 1], faces[i + 2]])
	# Under the cheekbone, slanting down towards the fold beside her mouth.
	var from := Vector2(0.037, 1.540)
	var to := Vector2(0.026, 1.503)
	var points: Array[Vector3] = []
	var dirs: Array[Vector3] = []
	for k in SCAR_STEPS + 1:
		var xy := from.lerp(to, float(k) / SCAR_STEPS)
		var origin := Vector3(xy.x, xy.y, 0.5)
		var best := -INF
		var n := Vector3.BACK
		for i in range(0, tris.size(), 3):
			var hit: Variant = Geometry3D.ray_intersects_triangle(origin, Vector3.FORWARD, tris[i], tris[i + 1], tris[i + 2])
			if hit != null and (hit as Vector3).z > best:
				best = (hit as Vector3).z
				n = (tris[i + 1] - tris[i]).cross(tris[i + 2] - tris[i]).normalized()
		if best == -INF:
			return empty
		if n.z < 0.0:
			n = -n
		points.append(Vector3(xy.x, xy.y, best) + n * 0.0007)
		dirs.append(n)
	var scar := Node3D.new()
	scar.name = "Scar"
	scar.transform = bind
	scar.add_child(_ribbon(points, dirs, 0.0075, 0.0, Color(0.5, 0.17, 0.14), 0.7))      # the swollen edge
	scar.add_child(_ribbon(points, dirs, 0.0028, 0.0004, Color(0.24, 0.035, 0.03), 0.3))  # the cut
	var attach := BoneAttachment3D.new()
	attach.bone_name = "Head"
	sk.add_child(attach)
	attach.add_child(scar)
	return scar


## A strip along `points` on the skin (normals `dirs`), widest in the middle and closing to a point
## at both ends, lifted `lift` metres off the skin.
static func _ribbon(points: Array[Vector3], dirs: Array[Vector3], width: float, lift: float, color: Color, rough: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var left: Array[Vector3] = []
	var right: Array[Vector3] = []
	var last := points.size() - 1
	for k in points.size():
		var along := (points[mini(k + 1, last)] - points[maxi(k - 1, 0)]).normalized()
		var side := dirs[k].cross(along).normalized()
		var w := width * 0.5 * pow(sin(PI * float(k) / last), 0.6)
		var p := points[k] + dirs[k] * lift
		left.append(p - side * w)
		right.append(p + side * w)
	for k in last:
		st.set_normal(dirs[k])
		st.add_vertex(left[k])
		st.add_vertex(right[k])
		st.add_vertex(left[k + 1])
		st.add_vertex(right[k])
		st.add_vertex(right[k + 1])
		st.add_vertex(left[k + 1])
	var mesh := MeshInstance3D.new()
	mesh.mesh = st.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = rough
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mesh


## An enamel camp mug: across the palm of whichever hand the clip drinks with, upright when the
## hand is (thumb up); plus the arm IK and hand turn that bring it to her lips for the sip.
func _make_mug() -> Node3D:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return null
	var sk := skeletons[0] as Skeleton3D
	_mug_scale = 1.0 / sk.global_transform.basis.get_scale().x if sk.is_inside_tree() else 100.0
	for side in ["Right", "Left"]:
		var bone := sk.find_bone(side + "Hand")
		if bone < 0:
			return null
		var attach := BoneAttachment3D.new()
		attach.bone_name = side + "Hand"
		sk.add_child(attach)
		_mug_attach[side] = attach
		# Hand frame from the rest pose (an A-pose: fingers along the bone, palm towards the thigh,
		# thumb forward).
		var rest := sk.get_bone_global_rest(bone).basis.orthonormalized()
		var fingers := Vector3.UP
		var palm := rest.inverse() * (Vector3.RIGHT if side == "Right" else Vector3.LEFT)
		palm = (palm - fingers * palm.dot(fingers)).normalized()
		var thumb := rest.inverse() * Vector3.BACK
		thumb = (thumb - fingers * thumb.dot(fingers) - palm * thumb.dot(palm)).normalized()
		# Her fist is modelled round a handle: a tool's handle runs through its middle along the
		# thumb's side, and the mug, held by its handle, stands off the palm's side of it (the
		# hand's space is in centimetres).
		var centre := fingers * FIST_ALONG + palm * (HANDLE_GAP + MUG_RADIUS * 100.0)
		_mug_local[side] = Transform3D(Basis(palm, thumb, palm.cross(thumb)).orthonormalized(), centre * _mug_scale / 100.0)
	var mug := Node3D.new()
	mug.name = "Mug"
	_mug_attach["Right"].add_child(mug)
	_hold_mug(mug, "Right")
	var body := MeshInstance3D.new()
	var cup := CylinderMesh.new()
	cup.top_radius = 0.042
	cup.bottom_radius = 0.038
	cup.height = MUG_HALF * 2.0
	cup.cap_top = false   # open: coffee inside, not a white lid (it read as milk; R1 review, 17/10)
	body.mesh = cup
	var enamel := StationBuilder.paint(Color(0.82, 0.83, 0.78), 0.35, 0.1).duplicate() as StandardMaterial3D
	enamel.cull_mode = BaseMaterial3D.CULL_DISABLED   # (its inside wall shows over the rim)
	body.material_override = enamel
	mug.add_child(body)
	var coffee := MeshInstance3D.new()
	var surface := CylinderMesh.new()
	surface.top_radius = 0.0405
	surface.bottom_radius = 0.0405
	surface.height = 0.002
	surface.radial_segments = 24
	coffee.mesh = surface
	coffee.position.y = MUG_HALF - 0.016
	coffee.material_override = StationBuilder.paint(Color(0.07, 0.04, 0.025), 0.08)
	mug.add_child(coffee)
	var rim := MeshInstance3D.new()
	var ring := TorusMesh.new()
	ring.inner_radius = 0.036
	ring.outer_radius = 0.044
	rim.mesh = ring
	rim.position.y = MUG_HALF
	rim.material_override = StationBuilder.paint(Color(0.1, 0.16, 0.3), 0.4, 0.2)
	# Its handle, upright on the side towards her fist, which closes through it (15/10 audit: a mug
	# without one, the fist stuck to a smooth cylinder).
	var handle := MeshInstance3D.new()
	var loop := TorusMesh.new()
	loop.inner_radius = 0.019
	loop.outer_radius = 0.027
	handle.mesh = loop
	handle.rotation_degrees.x = 90.0   # (its ring upright, in the plane through the fist)
	handle.position.x = -MUG_RADIUS + 0.002
	handle.material_override = body.material_override
	mug.add_child(handle)
	mug.add_child(rim)
	mug.visible = false
	# Drinking, her head stays level (tipped back only a little for the sip), before the mug is
	# brought to her lips.
	_head_level = HeadLevel.new()
	sk.add_child(_head_level)
	_head_level.influence = 0.0
	# The sip: aim, two-bone IK on that arm, then the hand's turn (all at influence 0 until a sip).
	_cup = CupToLips.new()
	_cup.actor = self
	_cup.target = Node3D.new()
	_cup.pole = Node3D.new()
	add_child(_cup.target)
	add_child(_cup.pole)
	sk.add_child(_cup)
	for side in ["Right", "Left"]:   # one per arm (switching one IK's bones passes through invalid chains)
		var ik := TwoBoneIK3D.new()
		sk.add_child(ik)
		ik.set_setting_count(1)
		ik.set_root_bone_name(0, side + "Arm")
		ik.set_middle_bone_name(0, side + "ForeArm")
		ik.set_end_bone_name(0, side + "Hand")
		ik.set_target_node(0, ik.get_path_to(_cup.target))
		ik.set_pole_node(0, ik.get_path_to(_cup.pole))
		ik.influence = 0.0
		_arm_ik[side] = ik
	_hand_turn = HandTurn.new()
	_hand_turn.cup = _cup
	sk.add_child(_hand_turn)
	_hand_turn.influence = 0.0
	_aim_arm("Right")
	_lamp_aim = LampAim.new()
	sk.add_child(_lamp_aim)
	_lamp_aim.influence = 0.0
	# On the K-49 shaft's ladder: each hand on its stile (its own IK, after the drinking one).
	for side in ["Left", "Right"]:
		var target := Node3D.new()
		var pole := Node3D.new()
		add_child(target)
		add_child(pole)
		var ik := TwoBoneIK3D.new()
		sk.add_child(ik)
		ik.set_setting_count(1)
		ik.set_root_bone_name(0, side + "Arm")
		ik.set_middle_bone_name(0, side + "ForeArm")
		ik.set_end_bone_name(0, side + "Hand")
		ik.set_target_node(0, ik.get_path_to(target))
		ik.set_pole_node(0, ik.get_path_to(pole))
		ik.influence = 0.0
		_ladder_ik[side] = [ik, target, pole]
	return mug


## The hand's own axes in its bone space (rest pose, an A-pose): fingers, out of the palm, across
## towards the thumb's side.
func _hand_axes(sk: Skeleton3D, side: String) -> Array[Vector3]:
	var rest := sk.get_bone_global_rest(sk.find_bone(side + "Hand")).basis.orthonormalized()
	var fingers := Vector3.UP
	var palm := rest.inverse() * (Vector3.RIGHT if side == "Right" else Vector3.LEFT)
	palm = (palm - fingers * palm.dot(fingers)).normalized()
	var thumb := rest.inverse() * Vector3.BACK
	thumb = (thumb - fingers * thumb.dot(fingers) - palm * thumb.dot(palm)).normalized()
	return [fingers, palm, thumb]


## Gives each hand finger and thumb bones (see GRIPS): adds the bones under the hand, binds them in
## a copy of the skin, and moves the vertices beyond the knuckles (and the thumb's) onto them, with a
## centimetre of blend at each joint so the skin bends instead of breaking. The mesh and the skin are
## copies: the other Hellem on the city cameras shares the imported ones.
func _split_fingers() -> void:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if skeletons.is_empty():
		return
	var sk := skeletons[0] as Skeleton3D
	_skel = sk
	var mi: MeshInstance3D = null
	for m: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		if m.skin and mi == null:
			mi = m
	if mi == null or sk.find_bone("RightHand") < 0:
		return
	var skin := mi.skin.duplicate() as Skin
	var arrays := mi.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
	var per := bones.size() / verts.size()
	for side in GRIPS:
		var g: Dictionary = GRIPS[side]
		var hand := sk.find_bone(side + "Hand")
		var hand_bind := -1
		for i in skin.get_bind_count():
			if skin.get_bind_name(i) == side + "Hand":
				hand_bind = i
		if hand < 0 or hand_bind < 0:
			continue
		var axes := _hand_axes(sk, side)
		var f: Vector3 = axes[0]
		var p: Vector3 = axes[1]
		var t: Vector3 = axes[2]
		var knuckle := t * float(g["across"]) + f * float(g["knuckle"]) + p * float(g["depth"])
		var tb: Array = g["thumb_base"]
		var thumb_at := f * float(tb[0]) + t * float(tb[1]) + p * float(tb[2])
		var ids: Array[int] = []
		var binds: Array[int] = []
		for spec in [[side + "Fingers1", hand, knuckle, knuckle], [side + "Fingers2", -1, f * float(g["mid"]), knuckle + f * float(g["mid"])], [side + "Thumb1", hand, thumb_at, thumb_at]]:
			var id := sk.add_bone(str(spec[0]))
			sk.set_bone_parent(id, int(spec[1]) if int(spec[1]) >= 0 else ids[0])
			sk.set_bone_rest(id, Transform3D(Basis(), spec[2]))
			sk.set_bone_pose_position(id, spec[2])
			ids.append(id)
			skin.add_named_bind(str(spec[0]), Transform3D(Basis(), spec[3]).affine_inverse() * skin.get_bind_pose(hand_bind))
			binds.append(skin.get_bind_count() - 1)
		var th: Array = g["thumb"]
		var k := float(g["knuckle"])
		var mid := k + float(g["mid"])
		var bind_pose := skin.get_bind_pose(hand_bind)
		for v in verts.size():
			var w := 0.0
			for j in per:
				if bones[v * per + j] == hand_bind:
					w += weights[v * per + j]
			if w < 0.95:
				continue
			var at := bind_pose * verts[v]
			var y := at.dot(f)
			var a := at.dot(t)
			var b := at.dot(p)
			var slots := [[hand_bind, 1.0], [binds[0], 0.0], [binds[1], 0.0], [binds[2], 0.0]]
			var in_thumb := y >= float(th[0]) and y <= float(th[1])
			var wt := smoothstep(float(th[2]) - 0.4, float(th[2]) + 0.4, a) * smoothstep(float(th[3]) - 0.5, float(th[3]) + 0.5, b) if in_thumb else 0.0
			if wt > 0.0:
				slots[0][1] = 1.0 - wt
				slots[3][1] = wt
			else:
				var w1 := smoothstep(k - 0.5, k + 0.5, y)
				var w2 := smoothstep(mid - 0.4, mid + 0.4, y)
				slots[0][1] = 1.0 - w1
				slots[1][1] = w1 * (1.0 - w2)
				slots[2][1] = w1 * w2
			for j in per:
				bones[v * per + j] = int(slots[j][0]) if j < 4 else hand_bind
				weights[v * per + j] = float(slots[j][1]) if j < 4 else 0.0
		_fingers[side] = ids
	arrays[Mesh.ARRAY_BONES] = bones
	arrays[Mesh.ARRAY_WEIGHTS] = weights
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, mi.mesh.surface_get_format(0) & Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS)
	mesh.surface_set_material(0, mi.mesh.surface_get_material(0))
	mi.mesh = mesh
	mi.skin = skin


## The hands follow what they hold: closed round the mug in the hand that drinks, round the torch
## in the right hand while it is lit, and otherwise relaxed (slightly curled).
func _hands_update(delta: float) -> void:
	if _lamp_glass:
		_lamp_glass.visible = _flashlight.visible
	if _lamp_aim and _lamp and _flashlight and _mug_attach.has("Right"):
		if _lamp_aim.lens_dir == Vector3.ZERO:   # (the beam in the hand's own space: it is fixed in the fist)
			var hand_basis := (_mug_attach["Right"] as Node3D).global_basis.orthonormalized()
			_lamp_aim.lens_dir = (hand_basis.inverse() * -_flashlight.global_basis.z).normalized()
		_lamp_aim.influence = 0.0   # (her Meshy poses aim it, TORCH_IDLE / TORCH_WALK: nothing turned by code)
	if _fingers.is_empty():
		return
	var skel := _skel
	var drink: Dictionary = DRINKS.get(_clip, {})
	for side: String in _fingers:
		var holding := (not drink.is_empty() and str(drink["hand"]) == side) or (side == "Right" and _lamp != null and _lamp.visible) or _ladder_w > 0.5 \
			or (side == "Right" and (door_pull == "pull" or (door_pull == "reach" and _pull_t > 0.7))) \
			or (side == "Right" and _torch != null and _torch.visible)
		_grip[side] = move_toward(float(_grip[side]), 1.0 if holding else 0.0, delta * 4.0)
		var g := smoothstep(0.0, 1.0, float(_grip[side]))
		var ids: Array = _fingers[side]
		var axes := _hand_axes(skel, side)
		var f: Vector3 = axes[0]
		var p: Vector3 = axes[1]
		var curl_axis := f.cross(p).normalized()   # turns the fingers towards the palm
		var grip: Dictionary = GRIPS[side]
		var curl := CURL_REST.lerp(Vector2(grip["curl"][0], grip["curl"][1]), g)
		skel.set_bone_pose_rotation(int(ids[0]), Quaternion(curl_axis, deg_to_rad(curl.x)))
		skel.set_bone_pose_rotation(int(ids[1]), Quaternion(curl_axis, deg_to_rad(curl.y)))
		var turn: Array = grip["thumb_turn"]
		var closed := Quaternion(Basis(f, deg_to_rad(turn[0])) * Basis(curl_axis, deg_to_rad(turn[1])) * Basis(p, deg_to_rad(turn[2])))
		skel.set_bone_pose_rotation(int(ids[2]), Quaternion.IDENTITY.slerp(closed, lerpf(THUMB_REST, 1.0, g)))


## A tool held in the right hand by its handle: the cross-section `frac` of the way along its long
## axis (its X, measured on the mesh: the torch's grip, the flashlight's barrel) across the palm along
## the thumb's direction, its −X end out on the thumb's side, set against the palm so the closed
## fingers wrap it; turned `roll` degrees about that axis. `tip`: its working end, in the model's own
## space, kept as the holder's meta "tip" (the torch's nozzle, the flashlight's lens).
func _held(scene: PackedScene, frac: float, roll: float, tip: Vector3) -> Node3D:
	if not _mug_attach.has("Right"):
		return null
	var model := scene.instantiate() as Node3D
	var scale := model.scale
	var cut := Kit.section(model, frac)
	var radius := float(cut["radius"]) * scale.x
	var frame: Transform3D = _mug_local["Right"]
	frame.origin -= frame.basis.x * (MUG_RADIUS + HANDLE_GAP / 100.0) * _mug_scale   # the handle through the fist
	var holder := Node3D.new()
	holder.transform = frame.scaled_local(Vector3.ONE * _mug_scale)
	_mug_attach["Right"].add_child(holder)
	var b := Basis(Vector3(0, -1, 0), Vector3(1, 0, 0), Vector3(0, 0, 1)) * Basis(Vector3.RIGHT, deg_to_rad(roll))
	var at := (cut["center"] as Vector3) * scale
	model.transform = Transform3D(b * Basis.from_scale(scale), -(b * at))
	holder.add_child(model)
	holder.set_meta("tip", tip)
	holder.set_meta("radius", radius)
	holder.visible = false
	return holder


## The angle-head flashlight in her right fist (HandRig.hold_angle_head: its body up through the
## fist, its lens the way her knuckles face); the holder's metas "tip" and "facing" are its lens and
## the way it faces, in the model's own space.
func _hold_lamp() -> Node3D:
	if not _mug_attach.has("Right"):
		return null
	var holder := Node3D.new()
	_mug_attach["Right"].add_child(holder)
	var model := FLASHLIGHT_MODEL.instantiate() as Node3D
	holder.add_child(model)
	var shape := HandRig.hold_angle_head(_skel, "Right", model, Vector3(0.0, FIST_ALONG, 0.0))
	holder.set_meta("tip", shape["lens_at"])
	holder.set_meta("facing", shape["lens"])
	holder.set_meta("radius", shape["radius"])
	holder.visible = false
	return holder


## Door K-49's torch: she turns to its case, crouches, her fist closes on it at the clip's lowest
## reach and it turns from lying there into her grip as she rises (`take`); at the end the same,
## the other way, laying it back where it was. True while she is at it.
func _tool_step(delta: float, take: bool) -> bool:
	if (take and _tool == "held") or (not take and _tool == "kit"):
		return false
	if _tool == "kit" or _tool == "held":
		if not _turned_to(PICK_FACE):
			_turn_to(PICK_FACE, delta)
			_play("Idle")
			return true
		_tool = "taking" if take else "putting"
		_tool_t = 0.0
		_play(PICK_CLIP)
		_anim.seek(0.0, true)
	_tool_t += delta
	var model := _torch.get_child(0) as Node3D
	var lying := (kit_torch.get_child(0) as Node3D).global_transform
	var gripped := _torch.global_transform * _torch_local
	var w := 0.0
	if _tool == "taking":
		_torch.visible = _tool_t >= PICK_GRAB
		w = smoothstep(0.0, 1.0, (_tool_t - PICK_GRAB) / TORCH_TAKE)
	else:
		_torch.visible = _tool_t < PICK_GRAB
		w = 1.0 - smoothstep(0.0, 1.0, (_tool_t - (PICK_GRAB - TORCH_TAKE)) / TORCH_TAKE)
	kit_torch.visible = not _torch.visible
	if _torch.visible:
		model.global_transform = lying.interpolate_with(gripped, w)
	if _tool_t >= PICK_RISEN:
		_tool = "held" if take else "kit"
		model.transform = _torch_local
		return false
	return true


func _turned_to(dir: Vector3) -> bool:
	return absf(angle_difference(rotation.y, atan2(dir.x, dir.z))) < 0.03


func _turn_to(dir: Vector3, _delta: float) -> void:
	_face(dir)   # (the turn itself is _process's, at YAW_RATE)


## The torch's flame: a small cone of blue at its nozzle (the nozzle opens along the model's −Y).
func _make_flame(tip: Vector3) -> Node3D:
	var model := _torch.get_child(0) as Node3D
	var scale := model.scale.x
	var cone := CylinderMesh.new()
	cone.top_radius = 0.0035 / scale
	cone.bottom_radius = 0.0
	cone.height = 0.035 / scale
	cone.radial_segments = 10
	cone.rings = 1
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	glow.albedo_color = Color(0.35, 0.55, 1.0)
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	cone.material = glow
	var flame := Node3D.new()
	flame.position = tip
	model.add_child(flame)
	var mesh := MeshInstance3D.new()
	mesh.mesh = cone
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mesh.position = Vector3(0, -cone.height * 0.5, 0)   # wide at the nozzle, its point out
	flame.add_child(mesh)
	flame.visible = false
	return flame


## Her torch is lit (at door K-49, in her hand, turned to the door).
func torch_lit() -> bool:
	return _flame != null and _flame.is_visible_in_tree()


## Knelt at door K-49 with the torch in her hand, the kneel blended in: it can be lit now.
func torch_ready() -> bool:
	if _torch == null or not _torch.visible or str(Sim.sim.task.get("id", "")) != "cut_k49" or _at != "k49" or not _path.is_empty():
		return false
	if kit_torch and not (_tool == "held" and _turned_to(SPOTS["k49"]["face"])):
		return false
	return _clip == WELD and Time.get_ticks_msec() - _weld_since > 1000


## Her flashlight lives clipped to her backpack's left strap (on the chest bone, where the take
## clip's hand closes on it, dev measure). Taking it: the clip plays (her right hand goes up to the
## strap, closes on it at LAMP_GRAB and brings it forward); putting it back: the same clip backwards,
## so it goes back exactly where it came from. True while she is at it.
func _lamp_step(delta: float, need: bool) -> bool:
	if _lamp_state == "stowed" and need:
		_lamp_state = "taking"
		_lamp_t = 0.0
		_play(LAMP_CLIP)
		_anim.seek(0.0, true)
	elif _lamp_state == "held" and not need:
		_lamp_state = "stowing"
		_lamp_t = 0.0
		_play(LAMP_CLIP, 1.0, true)
	if _lamp_state != "taking" and _lamp_state != "stowing":
		return false
	_lamp_t += delta
	var length := _anim.get_animation(LAMP_CLIP).length
	var at := _lamp_t if _lamp_state == "taking" else length - _lamp_t   # where in the clip she is
	var model := _lamp.get_child(0) as Node3D
	var clipped := (_lamp_strap.get_child(0) as Node3D).global_transform
	var gripped := _lamp.global_transform * _lamp_local
	_lamp.visible = at >= LAMP_GRAB
	_lamp_strap.visible = not _lamp.visible
	if _lamp.visible:
		var w := smoothstep(LAMP_GRAB, LAMP_GRAB + LAMP_TAKE, at)
		model.global_transform = clipped.interpolate_with(gripped, w)
	if _lamp_t >= length:
		_lamp_state = "held" if _lamp_state == "taking" else "stowed"
		model.transform = _lamp_local
		_play("Idle")
		return false
	return true


func _make_lamp_strap() -> Node3D:
	_lamp_local = (_lamp.get_child(0) as Node3D).transform
	var attach := BoneAttachment3D.new()
	attach.bone_name = "Spine02"
	_skel.add_child(attach)
	var model := FLASHLIGHT_MODEL.instantiate() as Node3D
	var strap := LAMP_ON_STRAP.orthonormalized()   # (measured for the old straight flashlight, its length along X)
	model.transform = Transform3D(strap.basis * Basis(Vector3.BACK, -PI / 2.0) * Basis.from_scale(Vector3.ONE * _mug_scale), strap.origin)
	attach.add_child(model)
	return attach


## Where the cutting torch's flame is, in the world (Vector3.INF while she is not holding it).
## The cut moves along the seam at the pace of the steel: she kneels still and the torch tilts slowly
## in her fist (a wrist's little turn) to bring the flame to `target_y` (world; INF: back to its rest).
## The turn is about the horizontal line across the torch's reach (grip to nozzle), so the nozzle
## rises and falls on the steel without coming off it.
func torch_aim(target_y: float, delta: float) -> void:
	if _torch == null or not _torch.is_visible_in_tree() or _tool == "taking" or _tool == "putting":
		_torch_tilt = 0.0   # (taking it up or laying it down is the tool step's: the torch turns in her fist only while held)
		return
	if target_y == INF and _torch_tilt == 0.0:
		return
	var model := _torch.get_child(0) as Node3D
	var reach := (_torch.global_basis * _torch_local.basis) * (_torch.get_meta("tip") as Vector3) + (_torch.global_basis * _torch_local.origin)   # grip to nozzle, untilted
	var flat := Vector3(reach.x, 0.0, reach.z)
	if flat.length() < 0.05:
		return
	if target_y != INF:
		var dy := target_y - torch_flame().y
		_torch_tilt = clampf(_torch_tilt + clampf(dy / flat.length() * 3.0, -1.0, 1.0) * TORCH_TILT_SPEED * delta, -TORCH_TILT_MAX, TORCH_TILT_MAX)
	else:
		_torch_tilt = move_toward(_torch_tilt, 0.0, TORCH_TILT_SPEED * 2.5 * delta)
	var axis := flat.normalized().cross(Vector3.UP).normalized()   # + raises the nozzle
	model.transform = Transform3D(Basis(_torch.global_basis.inverse() * axis, _torch_tilt), Vector3.ZERO) * _torch_local


func torch_flame() -> Vector3:
	if _torch == null or not _torch.is_visible_in_tree():
		return Vector3.INF
	return (_torch.get_child(0) as Node3D).global_transform * (_torch.get_meta("tip") as Vector3)


func _hold_mug(mug: Node3D, side: String) -> void:
	if mug.get_parent() != _mug_attach[side]:
		mug.reparent(_mug_attach[side], false)
	mug.transform = (_mug_local[side] as Transform3D).scaled_local(Vector3.ONE * _mug_scale)


func _aim_arm(side: String) -> void:
	_cup.side = side
	_cup.mug_local = _mug_local[side]


## While a drinking clip plays: the mug in the hand that drinks, and during the sip the hand at her
## lips (eased in and out), the mug tilting further as she drinks.
## Her mug's place on the drum by her spot: it stands there until she takes it (and goes back
## there), instead of appearing in her hand for a sip and vanishing after it.
func set_mug_rest(at: Transform3D) -> void:
	_mug_rest = at
	_has_rest = true
	_drink_update()


func _drink_update() -> void:
	if _mug == null or _cup == null:
		return
	var drink: Dictionary = DRINKS.get(_clip, {})
	var t := _anim.current_animation_position if not drink.is_empty() else 0.0
	var take := float(drink.get("take", -1.0))
	var put := float(drink.get("put", INF))
	if _has_rest and (drink.is_empty() or t < take or t >= put):   # on its drum
		if _mug.get_parent() != get_parent():
			_mug.reparent(get_parent(), false)
		_mug.global_transform = _mug_rest
		_mug.visible = true
		drink = {}
	else:
		_mug.visible = not drink.is_empty()
	if drink.is_empty():
		for ik: TwoBoneIK3D in _arm_ik.values():
			ik.influence = 0.0
		_hand_turn.influence = 0.0
		_head_level.influence = 0.0
		if _body_col:
			_body_col.skip = {}
		if _sip_slowed:
			_sip_slowed = false
			_anim.speed_scale = 1.0
		return
	var side := str(drink["hand"])
	if _cup.side != side:
		_aim_arm(side)
	_hold_mug(_mug, side)
	var sip: Array = drink["sip"]
	var w := smoothstep(float(sip[0]), float(sip[1]), t) * (1.0 - smoothstep(float(sip[2]), float(sip[3]), t))
	for other: String in _arm_ik:
		(_arm_ik[other] as TwoBoneIK3D).influence = w if other == side and not _clip_drink else 0.0
	_cup.sip = w
	if _body_col:   # (at her lips the mug's hand is meant to come in close: the arm is left alone)
		_body_col.skip = {side: w}   # (eased with the sip: no jump as it lets go)
	_head_level.influence = 0.0 if _clip_drink else 1.0
	_head_level.max_up = lerpf(4.0, 20.0, w)
	if not _posed:   # (at her lips she takes her time: the clip's sip was 0.7 s)
		_anim.speed_scale = lerpf(1.0, SIP_SLOW, w)
		_sip_slowed = true
	_hand_turn.influence = 0.0 if _clip_drink else 1.0   # the mug stays upright in her hand outside the sip
	if _has_rest and take >= 0.0:   # off the drum into her closing hand, and back
		var w_take := smoothstep(take, take + MUG_TAKE, t) * (1.0 - smoothstep(put - MUG_TAKE, put, t))
		_mug.global_transform = _mug_rest.interpolate_with(_mug.global_transform, w_take)
	var mid := (float(sip[1]) + float(sip[2])) * 0.5
	var through := clampf(1.0 - absf(t - mid) / maxf(mid - float(sip[1]), 0.01), 0.0, 1.0)
	_cup.tilt_deg = lerpf(72.0, 45.0, through)   # the mug's axis above the horizontal (45°: a sip, the fingers clear of her face)


## The flashlight rides on her right hand when the rig has one; otherwise at chest height.
func _attach_to_hand(light: Node3D) -> void:
	var skeletons := _model.find_children("*", "Skeleton3D", true, false)
	if not skeletons.is_empty():
		var sk := skeletons[0] as Skeleton3D
		for i in sk.get_bone_count():
			var bone := sk.get_bone_name(i).to_lower()
			if bone.contains("hand") and (bone.contains("right") or bone.ends_with("_r") or bone.begins_with("r")):
				var attach := BoneAttachment3D.new()
				attach.bone_name = sk.get_bone_name(i)
				sk.add_child(attach)
				attach.add_child(light)
				light.rotation_degrees = Vector3(0, 180, 0)
				return
	light.position = Vector3(0.15, 1.2, 0.2)
	light.rotation_degrees = Vector3(-15, 180, 0)
	_model.add_child(light)


func _process(delta: float) -> void:
	if _posed:
		_drink_update()
		_hands_update(delta)
		return
	var sim := Sim.sim
	if sim == null:
		return
	var off := angle_difference(rotation.y, _yaw_goal)
	_turning = _path.is_empty() and absf(off) > 0.12
	var stand_turn := LIMP_TURN if _limp else STAND_TURN
	rotation.y = rotate_toward(rotation.y, _yaw_goal, (stand_turn if _path.is_empty() or _turn_first else YAW_RATE) * delta)
	_footfalls(delta)
	if _scar == null and sim.world.is_flag("hellem.scar"):
		_scar = _make_scar()
	# Chapter 5: down the K-49 shaft to the lab (gone from the archive while she is down there), and
	# gone for good if the Eco caught her in line K.
	if _at != "exit" and _at != "gone":
		visible = not sim.world.is_flag("hellem.lost_k") and _shaft != "below"
	var condition := sim.mara_condition()
	var task_id := str(sim.task.get("id", ""))
	_limp = sim.world.is_flag("hellem.leg")
	if _limp and _splint == null:
		_splint = _make_splint()
	while not _reacts.is_empty() and sim.clock.time_s - float(_reacts[0][1]) > REACT_STALE:
		_reacts.pop_front()   # (the moment has passed: she was busy, away or asleep)
	_flashlight.visible = _lamp_state == "held" and task_id in ["follow_cable", "find_plan"]
	if _torch and kit_torch == null:   # no kit to take it from: in her hand while she cuts
		_torch.visible = task_id == "cut_k49" and _at == "k49" and _path.is_empty()
	if not torch_ready():
		torch_burning = false
	if _flame:
		var lit := torch_burning and _torch.visible
		_flame_up = minf(_flame_up + delta / 0.5, 1.0) if lit else 0.0
		_flame.visible = lit
		_flame.scale = Vector3(1.0, maxf(_flame_up, 0.05), 1.0)   # it grows out of the nozzle as it lights
	_drink_update()
	_hands_update(delta)
	if _feet:
		var seated := _sitting == "sat" or (_sitting == "down" and _clip_left < 0.6)
		_feet.influence = move_toward(_feet.influence, 1.0 if seated else 0.0, delta * 2.5)
	if not sim.eco_active:
		_eco_seen = false
	var want := _at if condition == "asleep" else _wanted_spot(sim, task_id)
	if _shaft != "" or (_at == "k49" and _path.is_empty() and task_id == "descend_k"):
		_climb(delta, task_id == "descend_k")
		return
	if _sitting != "":
		_seated(delta, condition, want, sim.eco_active)
		return
	if _down != "" or (condition == "asleep" and not (_at == "home" and _path.is_empty())):
		_collapsed(delta, condition)
		return
	if condition == "asleep":
		_sit_down()   # nods off in her chair
		return
	if _lamp_strap and _path.is_empty() and _lamp_step(delta, task_id in ["follow_cable", "find_plan"]):
		return   # the flashlight off her strap before she sets off to search, back on it after
	if kit_torch and _tool != "kit" and task_id != "cut_k49" and _at == "k49" and _path.is_empty():
		_tool_step(delta, false)   # the door is open: the torch goes back on its case first
		return
	if _path.is_empty() and want != _at:
		_start_walk(want)
	if not _path.is_empty():
		_walk(delta, condition == "drowsy")
		return
	if _once != "":
		_clip_left -= delta
		if _clip_left > 0.0:
			return
		_once = ""
	if _react_step(delta, condition, task_id):
		return
	# At a spot: reach for the lever once per errand at the panel; in the archive crouch over the
	# cable once, then search with the torch; the Eco stuns her, then she stays alert; the bad air
	# gives her a headache; at home she listens when the operator comes to her, drinks every other
	# time she gets back, then sits down.
	if _at == "panel" and task_id != "" and task_id != _acted_on:
		_acted_on = task_id
		_play_once("open_door")
	elif _at == "exit" or _at == "gone":   # she leaves by the blast door: gone once she reaches it
		_left_t += get_process_delta_time()
		_play("Idle")
		if _at == "gone" and _left_t < 1.0 and visible:   # into the daylight: she fades out in it
			for mesh in _model.find_children("*", "GeometryInstance3D", true, false):
				(mesh as GeometryInstance3D).transparency = clampf(_left_t / 0.9, 0.0, 1.0)
		if _left_t > (1.0 if _at == "gone" else 1.5) and visible:
			visible = false
			_body.process_mode = Node.PROCESS_MODE_DISABLED
			if _at == "exit":   # (at dawn the epilogue shuts the door behind her itself)
				AudioDirector.play_at("thunk", global_position + Vector3(1, 1, 0), get_parent(), -2.0, 0.6)
	elif _at == "k49_pull" and door_handle != null:
		_door_pull_step(delta)
	elif _at == "k49" and task_id == "cut_k49" and kit_torch and _tool_step(delta, true):
		pass   # taking the torch from its case
	elif _at == "k49" and task_id in ["cut_k49", "lower_antenna"]:
		if not _turned_to(SPOTS["k49"]["face"]):   # back round to the door with the torch
			_turn_to(SPOTS["k49"]["face"], delta)
			_play("Idle")
			return
		_play(WELD if task_id == "cut_k49" else "z/lower")   # the torch at the seam; the antenna cable hand over hand
	elif _at == "cameras" and task_id == "look_cam04":
		_play("z/point")
	elif _at in ["archive", "cabinet"] and task_id in ["follow_cable", "find_plan"]:
		_play(LAMP_SEARCH)   # (no crouch: it turned the beam backwards, through her)
	elif sim.eco_active:
		if not _eco_seen:
			_eco_seen = true
			_play_once("y/Look_Around_Dumbfounded")
		else:
			_play("x/Alert")
	elif condition == "drowsy":
		_play("y/Headache_Relief")
	elif _at == "home":
		if _operator_close():
			_play("y/Listening_Gesture")
			return
		if _idle_time == 0.0 and _arrivals % 2 == 1:
			_idle_time = 0.001
			_play_once("z/mug_stand" if _has_rest else "y/Stand_and_Drink")
			return
		_idle_time += delta
		if _idle_time >= SIT_AFTER:
			if not _turned_to(SPOTS["home"]["face"]):   # (back square to her chair first: after a reaction she faced the operator)
				_turn_to(SPOTS["home"]["face"], delta)
				_play("Idle")
				return
			_sit_down()
		else:
			_play("Idle")
	else:
		_play("Idle")


## Door K-49: turned to its handle, her right hand reaches it (two-bone IK, 0.7 s), her fingers
## close round it, and she pulls ("pull": station.gd moves the leaf by its handle from then on, the
## hand riding on it) until it has come ~18° or her arm is out; she lets go (the fingers open and the
## arm comes back in 0.5 s) and waits, clear of the swing, for the leaf to stop.
func _door_pull_step(delta: float) -> void:
	if not _turned_to(SPOTS["k49_pull"]["face"]):
		_turn_to(SPOTS["k49_pull"]["face"], delta)
		_play("Idle")
		return
	_play("Idle")
	_pull_t += delta
	var grip := door_handle.global_position
	var shoulder := (_skel.global_transform * _skel.get_bone_global_pose(_skel.find_bone("RightArm"))).origin
	match door_pull:
		"":
			door_pull = "reach"
			_pull_t = 0.0
		"reach":
			if _pull_t >= 0.95:   # reached (0.7 s) and the fingers closed round it (0.25 s)
				door_pull = "pull"
				_pull_t = 0.0
		"pull":
			if _pull_t > 1.2 or shoulder.distance_to(grip) > 0.62:
				door_pull = "let_go"
				_pull_t = 0.0
	var want := smoothstep(0.0, 0.7, _pull_t) if door_pull == "reach" else (1.0 if door_pull == "pull" else 0.0)
	_pull_w = want if door_pull != "let_go" else move_toward(_pull_w, 0.0, delta / 0.5)
	if _ladder_ik.is_empty():
		return
	var spec: Array = _ladder_ik["Right"]
	(spec[0] as TwoBoneIK3D).influence = _pull_w
	# the wrist a hand's length short of the grip, towards her, so the fingers wrap the lever
	var back := (shoulder - grip)
	back.y = 0.0
	(spec[1] as Node3D).global_position = grip + back.normalized() * 0.075 + Vector3(0, 0.01, 0)
	(spec[2] as Node3D).global_position = global_position + global_transform.basis * Vector3(-0.5, 0.6, -0.1)   # the elbow out and down


## Starts getting on (backwards, from standing on the sill) or off (forwards, from the ladder) at
## the top: the actor to MOUNT_ANCHOR and the clip cut in with no blend (her pose is the same at
## the switch; a blend across the actor's jump would drop her a metre and back).
func _ladder_top(on: bool) -> void:
	_snap_to("z/LadderTop", on, MOUNT_ANCHOR, Vector3(1, 0, 1) if on else Vector3(0, 1, 0))


## The actor goes to `to` as the clip cuts in; `keep`: the axes on which her hips stay where they
## were across the cut (the actor moves by the difference), so it shows no jump.
func _snap_to(clip: String, backwards: bool, to: Vector3, keep := Vector3.ZERO) -> void:
	if _anim == null or not _anim.has_animation(clip):
		return
	var before := _clip_hips_world(_clip.trim_suffix("<"), _anim.current_animation_position)
	global_position = to
	_anim.speed_scale = 1.0
	if backwards:
		_anim.play_backwards(clip, 0.0)
	else:
		_anim.play(clip, 0.0)
	_clip = clip + ("<" if backwards else "")
	if _shift:
		_shift.kill()
	_model.position = CLIP_OFFSET.get(clip, Vector3.ZERO)
	_anim.advance(0.0)   # the new pose now, in the same frame as the actor's move
	if keep != Vector3.ZERO and before != Vector3.INF:
		var after := _clip_hips_world(clip, _anim.get_animation(clip).length if backwards else 0.0)
		if after != Vector3.INF:
			global_position += (before - after) * keep


## Where a clip puts her hips at time `t`, in the world (from its hips track: the hips are the
## skeleton's root bone; the skeleton's own pose would only show the new clip a frame later).
func _clip_hips_world(clip: String, t: float) -> Vector3:
	if _anim == null or not _anim.has_animation(clip):
		return Vector3.INF
	var a := _anim.get_animation(clip)
	for track in a.get_track_count():
		if a.track_get_type(track) == Animation.TYPE_POSITION_3D and str(a.track_get_path(track)).ends_with(":Hips"):
			return _skel.global_transform * (a.position_track_interpolate(track, t) as Vector3)
	return Vector3.INF


## On the ladder her hands hold its stiles: each wrist on its side's stile at the height the climb
## clip gives it (they slide down the stiles as she goes; the clip was made for a leaning ladder and
## reached through the rungs into the wall: 13/10 finishing audit).
func _ladder_hands(delta: float) -> void:
	var on := _shaft in ["down", "up", "mount", "dismount"]
	_ladder_w = move_toward(_ladder_w, 1.0 if on else 0.0, delta * 3.0)
	if _ladder_ik.is_empty():
		return
	var rung_x := -10.88 + Station.K_LADDER_X
	for side: String in _ladder_ik:
		var spec: Array = _ladder_ik[side]
		(spec[0] as TwoBoneIK3D).influence = _ladder_w
		if _ladder_w <= 0.0:
			continue
		var hand := (_skel.global_transform * _skel.get_bone_global_pose(_skel.find_bone(side + "Hand"))).origin
		var stile_z := -3.3 + (Station.LADDER_HALF if side == "Right" else -Station.LADDER_HALF)   # (she faces +X: her right is +Z)
		(spec[1] as Node3D).global_position = Vector3(rung_x - 0.05, minf(hand.y, 0.95), stile_z)
		(spec[2] as Node3D).global_position = global_position + Vector3(-0.4, 1.0, stile_z + 3.3 + signf(stile_z + 3.3) * 0.4)


## Chapter 5, the K-49 shaft: from in front of door K-49 she steps onto the sill, turns her back to
## the pit and climbs down the ladder under the doorway, out of sight below the floor; with her errand
## done (and the Eco not on her down there) she climbs back up and steps out onto the sill.
func _climb(delta: float, going_down: bool) -> void:
	_shaft_t += delta
	_ladder_hands(delta)
	match _shaft:
		"":
			_shaft = "in"
			_shaft_t = 0.0
		"in":
			var to := SHAFT_SILL - global_position
			to.y = 0.0
			if to.length() > 0.03:
				global_position += to.limit_length(WALK_SPEED * 0.6 * delta)
				_face(to)
				_play("Walking_Woman", 0.6)
			else:
				_shaft = "turn"
				_play("Idle")
		"turn":   # round to face the doorway: her back to the pit
			_face(Vector3(1, 0, 0))
			if _turned_to(Vector3(1, 0, 0)):
				_shaft = "mount"
				_shaft_t = 0.0
				_ladder_top(true)
		"mount":   # hands on the stiles, a step back off the sill and down onto the rungs
			if _shaft_t >= _anim.get_animation("z/LadderTop").length:
				_snap_to("z/Ladder", true, Vector3(SHAFT_LADDER.x, LADDER_TOP_Y, SHAFT_LADDER.z), Vector3(0, 1, 0))
				_shaft = "down"
				_shaft_t = 0.0
		"dismount":   # up the last rungs and off onto the sill
			# (the cut in kept her hips where the climb left them; over the clip she comes back to
			# the height that leaves her standing on the sill, not above it)
			var length := _anim.get_animation("z/LadderTop").length
			global_position.y = lerpf(_dismount_y, MOUNT_ANCHOR.y, smoothstep(0.0, 1.0, _shaft_t / length))
			if _shaft_t >= length:
				_snap_to("Idle", false, SHAFT_SILL, Vector3(1, 0, 1))
				_shaft = ""
		"down":
			_play("z/Ladder", 1.0, true)
			global_position = Vector3(SHAFT_LADDER.x, maxf(global_position.y - _climb_speed * delta, -Station.K_PIT), SHAFT_LADDER.z)
			if global_position.y <= -Station.K_PIT + 0.001:   # on the pit's floor: off the ladder, into the passage
				_shaft = "away"
				_shaft_t = 0.0
				_shaft_leg = 0
			elif not going_down:
				_shaft = "up"
		"away", "back":   # along the passage's floor (away from the ladder, or back to its foot)
			var floor_y := -Station.K_PIT
			# away: the passage's mouth, then into it; back: its mouth, then the ladder's foot
			var path: Array = SHAFT_PASSAGE.duplicate() if _shaft == "away" else [SHAFT_PASSAGE[0], Vector3(SHAFT_LADDER.x, 0, SHAFT_LADDER.z)]
			_shaft_leg = mini(_shaft_leg, path.size() - 1)
			var target: Vector3 = path[_shaft_leg]
			if Vector2(target.x - global_position.x, target.z - global_position.z).length() < 0.05 and _shaft_leg < path.size() - 1:
				_shaft_leg += 1
				target = path[_shaft_leg]
			var to := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
			if _turning:
				_play("Idle")
			elif to.length() > 0.05:
				global_position += to.limit_length(WALK_SPEED * 0.8 * delta)
				_play("Walking_Woman", WALK_SPEED * 0.8 / float(WALK_PACE["Walking_Woman"]))
			global_position.y = floor_y
			_face(to if to.length() > 0.05 else (Vector3(1, 0, 0) if _shaft == "back" else Vector3(-1, 0, 0)))
			var done: bool = Vector2(target.x - global_position.x, target.z - global_position.z).length() < 0.06 and target == path[path.size() - 1]
			if _shaft == "away" and done:
				_shaft = "below"   # deep in the passage, in the dark: gone on to line K
				visible = false
			elif _shaft == "back" and done and _turned_to(Vector3(1, 0, 0)):
				_shaft = "up"
			elif _shaft == "away" and not going_down:
				_shaft = "back"
				_shaft_leg = 0
		"below":
			if not going_down:
				_shaft = "back"
				_shaft_leg = 0
				visible = true
		"up":
			visible = true
			_play("z/Ladder")
			global_position.x = SHAFT_LADDER.x
			global_position.z = SHAFT_LADDER.z
			global_position.y = minf(global_position.y + _climb_speed * delta, LADDER_TOP_Y)
			if global_position.y >= LADDER_TOP_Y - 0.001:
				_shaft = "dismount"
				_shaft_t = 0.0
				_ladder_top(false)
				_dismount_y = global_position.y


## Dev (--hellem=sit:<clip>[@seconds] | stand:<clip>[@seconds] | fall): holds her in one pose for a
## capture (frozen at that moment of the clip when a time is given).
func dev_pose(spec: String) -> void:
	var at := -1.0
	if spec.contains("@"):
		at = float(spec.get_slice("@", 1))
		spec = spec.get_slice("@", 0)
	var parts := spec.split(":", true, 1)
	_posed = true
	if _scar == null and Sim.sim and Sim.sim.world.is_flag("hellem.scar"):
		_scar = _make_scar()
	_feet.influence = 1.0 if parts[0] == "sit" else 0.0
	if parts[0] == "fall":
		_play("y/falling_down")
		return
	_play(parts[1])
	if parts[1] != LAMP_SEARCH:
		_anim.get_animation(parts[1]).loop_mode = Animation.LOOP_LINEAR
	if _torch:
		_torch.visible = parts[1] in ["z/weld", WELD]
	if _lamp:
		_lamp.visible = parts[1].contains("Torch") or parts[1] == LAMP_SEARCH
		_flashlight.visible = _lamp.visible
		if _lamp_strap:
			_lamp_strap.visible = not _lamp.visible
	if at >= 0.0:   # no cross-fade: a frozen blend would never finish
		_anim.play(parts[1], 0.0)
		_anim.seek(at, true)
		_anim.speed_scale = 0.0
	_drink_update()


## A reaction waiting (REACT_CLIPS): idle in the station, awake, with no errand in her hands, she
## turns to the operator and shows it once. True while it takes her (turning, then the clip).
func _react_step(delta: float, condition: String, task_id: String) -> bool:
	if _reacts.is_empty() or condition != "ok" or task_id != "" or _at in ["exit", "gone"]:
		return false
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player:
		var to := Vector3(player.global_position.x - global_position.x, 0, player.global_position.z - global_position.z)
		if to.length() > 0.3 and absf(angle_difference(rotation.y, atan2(to.x, to.z))) > 0.12:
			_turn_to(to.normalized(), delta)
			_play("Idle")
			return true
	var kind := str(_reacts.pop_front()[0])
	var clip := str(REACT_HURT[kind]) if _limp and _anim and _anim.has_animation(str(REACT_HURT[kind])) else str(REACT_CLIPS[kind])
	_play_once(clip)
	return true


## The operator standing near her and looking her way (she turns her attention to them).
func _operator_close() -> bool:
	var player := get_tree().get_first_node_in_group("player") as Player
	if player == null or player.console != null:
		return false
	var to_her := global_position + Vector3(0, 1.4, 0) - player.camera.global_position
	return to_her.length() < 3.0 and (-player.camera.global_transform.basis.z).dot(to_her.normalized()) > 0.85


## The bad air knocked her down where she stood: she falls, lies there and gets up once it clears.
func _collapsed(delta: float, condition: String) -> void:
	_clip_left -= delta
	match _down:
		"":
			_down = "falling"
			_path = PackedVector3Array()
			_going = ""
			_play_timed("y/falling_down", 1.0)
		"falling":
			if _clip_left <= 0.0:
				_down = "lying"
		"lying":
			if condition != "asleep":
				_down = "rising"
				_play_timed("y/falling_down", 0.55, true)
		"rising":
			if _clip_left <= 0.0:
				_down = ""
				_play("Idle")


## Hellem on the intercom (she is in the station): at the panel she answers on the radio clipped
## to her jacket; at home, by the player, she talks with her hands.
func on_line(key: String, _audible: bool) -> void:
	if key.contains(".teo.") or not _path.is_empty() or _once != "" or _down != "":
		return
	if _tool != "kit" or _shaft != "" or (_clip.begins_with("z/") and not _clip in OWN_CLIPS.values()):
		return   # her hands are busy (the torch, the ladder, the antenna cable): she talks and works on
	if _sitting == "sat":
		_play_once("y/Sitting_Answering_Questions")   # she answers from her chair
	elif _sitting == "":
		_play_once("x/Talk_with_Hands_Open" if _at == "home" else "x/Phone_Call_Gesture")


func _sit_down() -> void:
	_sitting = "down"
	_play_timed("x/Sit_to_Stand_Transition_F", 1.2, true)


func _seated(delta: float, condition: String, want: String, eco: bool) -> void:
	_clip_left -= delta
	match _sitting:
		"down":
			if _clip_left <= 0.0:
				_sitting = "sat"
		"sat":
			if want != "home" or (eco and condition == "ok") or (not _reacts.is_empty() and condition == "ok" and str(Sim.sim.task.get("id", "")) == ""):
				_sitting = "up"
				_once = ""
				_play_timed("x/Sit_to_Stand_Transition_F", 1.5)
			elif _once != "" and _clip_left > 0.0:
				pass   # a seated one-shot (a sip, an answer) plays out
			else:   # (her mug stays on its drum: she drinks standing, 13/10 finishing audit)
				_once = ""
				_play("x/Chair_Sit_Idle_F" if condition == "ok" else "x/Sit_and_Doze_Off")
		"up":
			if _clip_left <= 0.0:
				_sitting = ""
				_idle_time = 0.0
				_play("Idle")


## Plays a clip that is not looped and notes how long it lasts at that speed. (Not looped: the sit
## down, played backwards, wrapped round to its standing end for a frame and she popped up and sat
## again; Allan, 15/10: "a animação de sentar buga e aparece duas vezes".)
func _play_timed(clip: String, speed: float = 1.0, backwards: bool = false) -> void:
	if _anim and _anim.has_animation(clip) and not clip in LOOPS:
		_anim.get_animation(clip).loop_mode = Animation.LOOP_NONE
	_play(clip, speed, backwards)
	var own := str(OWN_CLIPS.get(clip, clip)) if _anim and _anim.has_animation(str(OWN_CLIPS.get(clip, ""))) else clip
	_clip_left = _anim.get_animation(own).length / speed if _anim and _anim.has_animation(own) else 0.0


## Whether she already stands where `task_id` is done, not walking (the Simulation picks her first
## words by it: no "On my way." from someone at the panel already).
func at_task_spot(task_id: String) -> bool:
	return _path.is_empty() and _at == str(TASK_SPOT.get(task_id, "panel"))


func _wanted_spot(sim: Simulation, task_id: String) -> String:
	if epilogue_spot != "":
		return epilogue_spot
	if door_handle != null and door_pull != "done":
		return "k49_pull"
	if sim.world.is_flag("hellem.left"):
		return "exit"
	if task_id != "":
		return TASK_SPOT.get(task_id, "panel")
	if not sim.power.feeder_on.get("B", true) and not sim.power.reclose_left.has("B"):
		return "panel"   # holding the city link open
	if sim.world.is_flag("mara.at_lever"):
		return "panel"   # at B's lever, waiting for the operator's "now"
	return "home"


func _start_walk(to: String) -> void:
	var path := PackedVector3Array()
	path.append(global_position)
	if SAME_ROOM.has("%s|%s" % [_at, to]) or SAME_ROOM.has("%s|%s" % [to, _at]):
		var via: Array = (SAME_ROOM.get("%s|%s" % [_at, to], []) as Array).duplicate()
		if via.is_empty():
			via = (SAME_ROOM["%s|%s" % [to, _at]] as Array).duplicate()
			via.reverse()
		for p in via:
			path.append(p)
		path.append(SPOTS[to]["pos"])
	else:
		for p in LEGS[_at]:
			path.append(p)
		var back: Array = (LEGS[to] as Array).duplicate()
		back.reverse()
		for p in back:
			path.append(p)
	_path = path
	_leg = 0
	_detour_leg = -1
	_going = to
	_acted_on = ""
	_idle_time = 0.0
	_once = ""        # a gesture from before she set off does not hold her up when she arrives
	_clip_left = 0.0


## A step where her foot lands, when it lands: walking, stepping round on the spot, and the last
## foot after she stops (a timer beside the clip drifted off her planted feet).
func _footfalls(delta: float) -> void:
	if _skel == null or not visible:
		return
	if _footfall == null:
		_footfall = FootSteps.new(_skel)
	if not _path.is_empty() or _turning:
		_feet_tail = 0.6
	elif _feet_tail > 0.0:
		_feet_tail -= delta
	else:
		_footfall.reset()
		return
	var landed := _footfall.update(self, delta)
	if landed != Vector3.INF:
		AudioDirector.play_at("step", landed, get_parent(), -8.0, randf_range(0.9, 1.08))


func _walk(delta: float, drowsy: bool) -> void:
	var speed := LIMP_SPEED if _limp else (DROWSY_SPEED if drowsy else WALK_SPEED)
	var slow_search := _going == "archive" and str(Sim.sim.task.get("id", "")) == "follow_cable" \
		and global_position.distance_to(SPOTS["archive"]["pos"]) < 3.5   # searching once in the archive
	if slow_search:
		speed = minf(speed, SEARCH_SPEED)
	# She gets going over the first steps and slows into the last one, the clip at the same pace
	# (R2 review: at full speed from the first frame of the blend out of standing, both feet slid
	# ~1.2 m/s; she also stopped dead).
	_gait = move_toward(_gait, 1.0, delta / GAIT_UP)
	speed *= lerpf(0.25, 1.0, smoothstep(0.0, 1.0, _gait))
	if _path.size() > 0:
		var left := Vector2(_path[_path.size() - 1].x - global_position.x, _path[_path.size() - 1].z - global_position.z).length()
		speed *= clampf(left / GAIT_DOWN, 0.4, 1.0)
	# Facing well away from where she sets off, she first turns on the spot (her own step-round
	# clips), then walks (R4 review: she spun 180° in place in the walk's first steps, feet sliding).
	while _leg < _path.size() - 1 and Vector2(_path[_leg + 1].x - global_position.x, _path[_leg + 1].z - global_position.z).length() < 0.05:
		_leg += 1   # (a point where she already stands: its zero-length leg read as a turn of 107°, and she spun for good; R5)
	if _leg < _path.size() - 1 and _gait < 0.2:
		var to0 := _path[_leg + 1] - global_position
		var off := angle_difference(rotation.y, atan2(to0.x, to0.z))
		if absf(off) > (0.2 if _turn_first else TURN_FIRST):   # (turned all the way before the first step: R2b, the rest was done in one step, the foot sliding)
			_turn_first = true
			_face(to0)
			_gait = 0.0
			_play("z/Idle_Turn_Left" if off > 0.0 else "z/Idle_Turn_Right")
			return
	_turn_first = false
	var remaining := speed * delta
	if _leg < _path.size() - 1:
		_step_round(_path[_leg + 1])
	while remaining > 0.0 and _leg < _path.size() - 1:
		var target := _path[_leg + 1]
		var to := target - global_position
		to.y = 0.0
		var dist := to.length()
		if dist <= remaining:
			global_position = target
			remaining -= dist
			_leg += 1
		else:
			global_position += to / dist * remaining
			remaining = 0.0
			_face(to)
			# Her last steps turn her the way she will stand, not after she has stopped (R4).
			var end := _path[_path.size() - 1]
			var to_end := Vector2(end.x - global_position.x, end.z - global_position.z).length()
			if _leg + 1 == _path.size() - 1 and to_end < GAIT_DOWN and SPOTS.has(_going):
				var k := 1.0 - to_end / GAIT_DOWN
				var final: Vector3 = SPOTS[_going]["face"]
				_face(to.normalized().lerp(Vector3(final.x, 0, final.z).normalized(), k))
	if _leg >= _path.size() - 1:
		_path = PackedVector3Array()
		_at = _going
		_going = ""
		_face(SPOTS[_at]["face"])
		if _at == "home":
			_arrivals += 1
			_idle_time = 0.0
		_gait = 0.0
		_play("Idle")
		return
	var walk := "Injured_Walk" if drowsy or _limp else ("Walk_Slowly_and_Look_Around" if slow_search else "Walking_Woman")
	_play(walk, speed / float(WALK_PACE[walk]))


## Where she should face (the model faces +Z). She turns there at YAW_RATE, never in one frame
## (13/10 finishing audit: turns of up to 178° in a frame at corners and on arrival); `instant`
## only for placing her.
## The operator standing in her way: she steps round them, on the side with room (13/10 finishing
## audit: she walked through the player in the corridor). Once per leg of her path.
func _step_round(target: Vector3) -> void:
	if _detour_leg == _leg:
		return
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player == null:
		return
	var to := Vector3(target.x - global_position.x, 0, target.z - global_position.z)
	var dist := to.length()
	if dist < 0.05:
		return
	var dir := to / dist
	var rel := Vector3(player.global_position.x - global_position.x, 0, player.global_position.z - global_position.z)
	var along := rel.dot(dir)
	var aside := rel - dir * along
	if along < 0.25 or along > minf(dist + 0.4, 1.8) or aside.length() > 0.6:
		return
	var normal := Vector3(-dir.z, 0, dir.x)
	var space := get_world_3d().direct_space_state
	var sides := [-1.0, 1.0] if aside.dot(normal) > 0.0 else [1.0, -1.0]   # away from them first
	for side: float in sides:
		var by := player.global_position + normal * side * 0.8
		by.y = global_position.y
		if _clear(space, global_position, by, player) and _clear(space, by, target, player):
			_path.insert(_leg + 1, by)
			_detour_leg = _leg
			return


func _clear(space: PhysicsDirectSpaceState3D, a: Vector3, b: Vector3, player: Node3D) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a + Vector3(0, 0.5, 0), b + Vector3(0, 0.5, 0))
	q.exclude = [_body.get_rid(), (player as CollisionObject3D).get_rid()] if player is CollisionObject3D else [_body.get_rid()]
	return space.intersect_ray(q).is_empty()


func _face(dir: Vector3, instant: bool = false) -> void:
	var flat := Vector3(dir.x, 0, dir.z)
	if flat.length() < 0.01:
		return
	_yaw_goal = atan2(flat.x, flat.z)
	if instant:
		rotation.y = _yaw_goal


func _play(clip: String, speed: float = 1.0, backwards: bool = false) -> void:
	if clip == "Idle" and _limp and not _turning and _anim and _anim.has_animation(HURT_IDLE):
		clip = HURT_IDLE   # (standing with her weight off the hurt leg)
	if clip == "Idle" and _turning:
		clip = "z/Idle_Turn_Left" if angle_difference(rotation.y, _yaw_goal) > 0.0 else "z/Idle_Turn_Right"
	if _limp and clip.begins_with("z/Idle_Turn_") and _anim and _anim.has_animation("z/hurt_turn_l"):
		clip = "z/hurt_turn_l" if clip == "z/Idle_Turn_Left" else "z/hurt_turn_r"
	if _anim == null or not _anim.has_animation(clip):
		return
	if WALK_PACE.has(clip) and clip != "Injured_Walk" and _lamp and _lamp.visible and _lamp_state == "held":
		speed *= float(WALK_PACE[clip]) / TORCH_WALK_PACE   # (the same ground, at her walk with it up)
		clip = TORCH_WALK
	elif OWN_CLIPS.has(clip) and _anim.has_animation(OWN_CLIPS[clip]):
		if clip == "Walking_Woman":
			speed *= float(WALK_PACE[clip]) / OWN_WALK_PACE
		clip = OWN_CLIPS[clip]
	_anim.speed_scale = speed
	var key := clip + ("<" if backwards else "")
	if key != _clip:
		var blend := maxf(float(SLOW_BLEND.get(clip, 0.35)), float(SLOW_BLEND.get(_clip.trim_suffix("<"), 0.35)))
		if backwards:
			_anim.play_backwards(clip, blend)
		else:
			_anim.play(clip, blend)
		_clip = key
		if clip == WELD:
			_weld_since = Time.get_ticks_msec()
		# Slide the model to this clip's offset over the cross-fade, so the hips do not jump.
		if _shift:
			_shift.kill()
		_shift = create_tween()
		_shift.tween_property(_model, "position", CLIP_OFFSET.get(clip, Vector3.ZERO), blend)


func _play_once(clip: String) -> void:
	if _anim and _anim.has_animation(clip):
		_play_timed(clip)
		_once = clip
		if _sitting == "":
			_idle_time = 0.001   # talking or drinking puts off sitting down (0 means "just home")


## Before the leg IK: each foot's target is under where the clip puts it, flat on the floor, with
## the knee pointing forward.
class FeetOnFloor:
	extends SkeletonModifier3D

	var actor: Node3D
	var targets: Array[Node3D] = []
	var poles: Array[Node3D] = []

	func _process_modification_with_delta(_delta: float) -> void:
		_place()

	func _process_modification() -> void:
		_place()

	func _place() -> void:
		var sk := get_skeleton()
		if sk == null or actor == null or targets.size() < 2:
			return
		var forward := actor.global_transform.basis.z.normalized()
		for i in 2:
			var side: String = ["Left", "Right"][i]
			var foot := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Foot")).origin
			var knee := sk.global_transform * sk.get_bone_global_pose(sk.find_bone(side + "Leg")).origin
			targets[i].global_position = Vector3(foot.x, actor.global_position.y + MaraActor.ANKLE, foot.z)
			poles[i].global_position = knee + forward * 0.6


## Before the arm IK: where the drinking hand must be for the mug's rim to rest on her lower lip,
## the mug tilted `tilt_deg` above the horizontal towards her mouth. Works in skeleton space from
## her head as the clip has it (so it follows her when she leans).
class CupToLips:
	extends SkeletonModifier3D

	var actor: Node3D
	var target: Node3D
	var pole: Node3D
	var side: String = "Right"
	var mug_local := Transform3D()
	var tilt_deg: float = 60.0
	var sip: float = 0.0        # 0 holding the mug upright … 1 at her lips
	var hand_basis := Basis()   # skeleton space, for HandTurn

	func _process_modification_with_delta(_delta: float) -> void:
		_aim()

	func _process_modification() -> void:
		_aim()

	func _aim() -> void:
		var sk := get_skeleton()
		if sk == null or target == null:
			return
		var unit := 1.0 / sk.global_transform.basis.get_scale().x   # skeleton units per metre
		var head := sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var front := sk.get_bone_global_pose(sk.find_bone("headfront")).origin
		var f := (front - head) * Vector3(1, 0, 1)
		f = f.normalized() if f.length() > 0.001 else Vector3.BACK
		var up := Vector3.UP
		var out := f.cross(up) * (1.0 if side == "Right" else -1.0)   # towards the drinking hand's side
		# This rig's Head bone is at the base of the skull (chin height); "headfront" is on the face
		# just in front of it, at the mouth: the lips are a centimetre or so ahead of it.
		var lip := front + f * (0.012 * unit) + up * (-0.006 * unit)
		var a := deg_to_rad(tilt_deg)
		var axis := (up * sin(a) - f * cos(a)).normalized()   # bottom to rim, the rim towards her lips
		var away := (f - axis * f.dot(axis)).normalized()      # across the rim, away from her face
		var rim := lip + away * (MaraActor.MUG_RADIUS * unit)  # the rim's near edge on her lower lip
		var centre := rim - axis * (MaraActor.MUG_HALF * unit)
		var palm := -out   # from the hand to the mug: inwards
		palm = (palm - axis * palm.dot(axis)).normalized()
		var mug := Transform3D(Basis(palm, axis, palm.cross(axis)).orthonormalized(), centre)
		var hand := mug * mug_local.affine_inverse()
		# Holding (not sipping): the mug upright, the palm round it from the outside.
		var flat := -out
		var upright := Basis(flat, up, flat.cross(up)).orthonormalized() * mug_local.basis.inverse()
		hand_basis = Basis(upright.get_rotation_quaternion().slerp(hand.basis.get_rotation_quaternion(), sip))
		target.global_position = sk.global_transform * hand.origin
		var shoulder := sk.get_bone_global_pose(sk.find_bone(side + "Arm")).origin
		pole.global_position = sk.global_transform * (shoulder + (up * -0.3 + out * 0.25 - f * 0.05) * unit)


## Drinking: her face no more than `max_up` degrees above level (the drinking clip threw her head
## back 40° and she seemed to stare at the ceiling: Allan, "não sei se vai beber ou olhar algo").
class HeadLevel:
	extends SkeletonModifier3D

	var max_up: float = 5.0

	func _process_modification_with_delta(_delta: float) -> void:
		_level()

	func _process_modification() -> void:
		_level()

	func _level() -> void:
		var sk := get_skeleton()
		if sk == null:
			return
		var bone := sk.find_bone("Head")
		var pose := sk.get_bone_global_pose(bone)
		var front := sk.get_bone_global_pose(sk.find_bone("headfront")).origin
		var f := (front - pose.origin).normalized()
		var flat := Vector3(f.x, 0.0, f.z)
		if flat.length() < 0.05:
			return
		flat = flat.normalized()
		var m := deg_to_rad(max_up)
		if f.y <= sin(m):
			return
		var to := (flat * cos(m) + Vector3.UP * sin(m)).normalized()
		sk.set_bone_global_pose(bone, Transform3D(Basis(Quaternion(f, to)) * pose.basis, pose.origin))


## Last: turns her right hand about its wrist so the flashlight in it points where her face is
## turned, a little down (14/10, Allan: "the girl holding the flashlight looks strange": the clips'
## hand held it across her, its beam off to her side or at the floor).
class LampAim:
	extends SkeletonModifier3D

	const WRIST_TURN := 35.0
	var lens_dir := Vector3.ZERO   # the beam's direction in the hand bone's space
	var down_deg: float = 14.0

	func _process_modification_with_delta(_delta: float) -> void:
		_aim()

	func _process_modification() -> void:
		_aim()

	func _aim() -> void:
		var sk := get_skeleton()
		if sk == null or lens_dir == Vector3.ZERO:
			return
		var head := sk.get_bone_global_pose(sk.find_bone("Head")).origin
		var front := sk.get_bone_global_pose(sk.find_bone("headfront")).origin
		var f := (front - head) * Vector3(1, 0, 1)
		if f.length() < 0.001:
			return
		f = f.normalized()
		var a := deg_to_rad(down_deg)
		var want := (f * cos(a) - Vector3.UP * sin(a)).normalized()
		# Mostly by the forearm, swung at the elbow without twisting it (turned about its own
		# length at the hand, the skin wrung like a sweet wrapper: 15/10 audit); what is left at
		# the wrist, at most WRIST_TURN degrees.
		var fore := sk.find_bone("RightForeArm")
		var hand := sk.find_bone("RightHand")
		var fp := sk.get_bone_global_pose(fore)
		var hp := sk.get_bone_global_pose(hand)
		var now := (hp.basis.orthonormalized() * lens_dir).normalized()
		if now.dot(want) < 0.9999:
			var along := (hp.origin - fp.origin).normalized()
			var swing := _swing(Quaternion(now, want), along)
			sk.set_bone_global_pose(fore, Transform3D(Basis(swing) * fp.basis, fp.origin))
			hp = sk.get_bone_global_pose(hand)
			now = (hp.basis.orthonormalized() * lens_dir).normalized()
		if now.dot(want) < 0.9999:
			var rest := Quaternion(now, want)
			if rest.get_angle() > deg_to_rad(WRIST_TURN):
				rest = Quaternion.IDENTITY.slerp(rest, deg_to_rad(WRIST_TURN) / rest.get_angle())
			sk.set_bone_global_pose(hand, Transform3D(Basis(rest) * hp.basis.orthonormalized(), hp.origin))

	## `q` without its turn about `axis` (swing–twist split).
	static func _swing(q: Quaternion, axis: Vector3) -> Quaternion:
		var v := Vector3(q.x, q.y, q.z)
		var p := axis * v.dot(axis)
		var twist := Quaternion(p.x, p.y, p.z, q.w)
		if twist.length_squared() < 0.000001:
			return q
		return q * twist.normalized().inverse()


## After the arm IK: turns the drinking hand so the mug tilts to her mouth (influence = the sip).
class HandTurn:
	extends SkeletonModifier3D

	var cup: CupToLips

	func _process_modification_with_delta(_delta: float) -> void:
		_turn()

	func _process_modification() -> void:
		_turn()

	func _turn() -> void:
		var sk := get_skeleton()
		if sk == null or cup == null:
			return
		var bone := sk.find_bone(cup.side + "Hand")
		var pose := sk.get_bone_global_pose(bone)
		sk.set_bone_global_pose(bone, Transform3D(cup.hand_basis.orthonormalized(), pose.origin))
