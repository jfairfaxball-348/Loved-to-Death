class_name Parts
## What every part is, where it goes and what its button does.

const DB := {
	&"scrap_head": {slot = &"head", name = "Your own head", does = "A weak headbutt", act = &"butt", bare = true},
	&"scrap_arm": {slot = &"arm", name = "Your own arm", does = "A feeble slap", act = &"slap", bare = true},
	&"scrap_stump": {slot = &"arm", name = "Nothing", does = "Only a torn seam", act = &"none", bare = true},
	&"scrap_legs": {slot = &"legs", name = "Your own legs", does = "A short dodge", act = &"dodge", bare = true},
	&"rabbit_head": {slot = &"head", name = "Rabbit head", does = "Shriek. Everything near you is stunned", act = &"shriek"},
	&"rabbit_arm": {slot = &"arm", name = "Rabbit arm", does = "Fast jabs that leave them Unravelling", act = &"jab"},
	&"rabbit_legs": {slot = &"legs", name = "Rabbit legs", does = "A long hop, over their heads", act = &"hop"},
	&"bear_head": {slot = &"head", name = "Bear head", does = "Bite and shake. Restores stuffing", act = &"bite"},
	&"bear_arm": {slot = &"arm", name = "Bear arm", does = "A slow slam that throws them back", act = &"slam"},
	&"bear_legs": {slot = &"legs", name = "Bear legs", does = "Shoulder barge. Knocks them down", act = &"barge"},
	&"elephant_head": {slot = &"head", name = "Elephant head", does = "Spray. Soaks them and drowns fire", act = &"spray"},
	&"elephant_arm": {slot = &"arm", name = "Elephant arm", does = "Wide sweep. Double damage to the Soaked", act = &"sweep"},
	&"elephant_legs": {slot = &"legs", name = "Elephant legs", does = "Stomp. You can't be Soaked", act = &"stomp"},
	&"fox_arm": {slot = &"arm", name = "The Favourite's arm", does = "Golden thread. It never wears out", act = &"combo", eternal = true},
	&"heart": {slot = &"heart", name = "Its heart", does = "It squeaks once", act = &"none"},
}
const BUTTON := {&"head": "Q", &"legs": "SPACE", &"arm_l": "RIGHT MOUSE", &"arm_r": "LEFT MOUSE"}
const SLOT_NAME := {&"head": "head", &"legs": "legs", &"arm_l": "left arm", &"arm_r": "right arm"}


static func info(id: StringName) -> Dictionary:
	return DB.get(id, DB[&"scrap_stump"])


static func fits(id: StringName, slot: StringName) -> bool:
	var s: StringName = info(id).slot
	return slot == s or (s == &"arm" and slot in [&"arm_l", &"arm_r"])


static func bare(slot: StringName) -> StringName:
	return {&"head": &"scrap_head", &"legs": &"scrap_legs", &"arm_l": &"scrap_stump", &"arm_r": &"scrap_arm"}[slot]


static func is_bare(id: StringName) -> bool:
	return info(id).get("bare", false)
