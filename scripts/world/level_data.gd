class_name LevelData
## The six rooms, placed by hand. X and Z in metres; Rect2 is (x, z, width, depth).
## Tall walls stand on the north (-Z) and west (-X) sides, away from the camera.

const NAMES := ["The Box", "The Nave", "Candle Chapel", "The Sewing Room", "The Font", "The High Altar"]

const ROOMS := [
	{
		id = &"box", rect = Rect2(-6, -6, 12, 12), floor = "kit_floor_card",
		start = Vector3(1.2, 0, 2.2),
		exit = {side = "n", at = 0.0},
		says = ["You were held together by being loved.", "That has stopped. Now you are leaking."],
		waves = [],
		mood = {ambient = Color(0.62, 0.47, 0.40), level = 0.50, moon = 0.75, fog = Color(0.10, 0.07, 0.06)},
		lamps = [[Vector3(0, 5.5, 0), Color(1.0, 0.80, 0.55), 2.6, 11.0, true]],
	},
	{
		id = &"nave", rect = Rect2(-10, -42, 20, 32), floor = "kit_floor",
		start = Vector3(0, 0, -12),
		enter = {side = "s", at = 0.0}, exit = {side = "n", at = 0.0},
		fight_at = Rect2(-10, -42, 20, 28),
		says = ["They raised this house to call the hands back.", "The hands never came. They have been hungry since."],
		waves = [
			{foes = [["litter", -1.4, -24.6], ["litter", 1.5, -25.2], ["litter", 0.1, -26.6]], how = "wait"},
			{foes = [["litter", -2.6, -12.0], ["litter", 0.2, -11.8], ["litter", 2.8, -12.2]], how = "prowl", left = 0},
			{foes = [["litter", -4.0, -35.0], ["litter", 0.0, -37.5], ["litter", 4.0, -35.0], ["litter", -2.0, -32.0]], how = "fall", left = 0},
			{foes = [["litter", -4.5, -26.0], ["litter", 4.5, -26.0], ["litter", 3.5, -36.0], ["litter", -3.5, -36.0], ["litter", 0.0, -30.0]], how = "fall", left = 1},
		],
		mood = {ambient = Color(0.42, 0.38, 0.60), level = 0.42, moon = 1.05, fog = Color(0.055, 0.045, 0.085)},
		lamps = [[Vector3(-7.6, 2.4, -39.6), Color(1.0, 0.62, 0.30), 3.2, 9.0, true], [Vector3(7.6, 2.4, -39.6), Color(1.0, 0.62, 0.30), 3.2, 9.0, false], [Vector3(7.8, 2.2, -12.8), Color(1.0, 0.62, 0.30), 2.6, 8.0, false]],
	},
	{
		id = &"chapel", rect = Rect2(-14, -66, 24, 20), floor = "kit_floor_moss",
		start = Vector3(0, 0, -48),
		enter = {side = "s", at = 0.0}, exit = {side = "w", at = -56.0},
		fight_at = Rect2(-14, -66, 24, 17),
		says = ["The great ones only ever wanted to hold someone.", "Stand behind a flame, and let them come."],
		waves = [
			{foes = [["hugger", -2.5, -58.5]], how = "wait"},
			{foes = [["hugger", 5.5, -61.0], ["litter", -9.5, -53.0], ["litter", -7.5, -50.5]], how = "fall", left = 0},
			{foes = [["hugger", -9.0, -61.5], ["hugger", 6.0, -54.0], ["litter", -1.0, -63.0], ["litter", 1.0, -63.0]], how = "fall", left = 0},
		],
		candles = [Vector2(-9.0, -51.5), Vector2(-3.6, -52.0), Vector2(4.6, -51.6), Vector2(-6.4, -56.6), Vector2(1.6, -56.4), Vector2(7.2, -57.4), Vector2(-9.6, -61.2), Vector2(-3.0, -61.6), Vector2(3.4, -61.8)],
		shadowed = [3, 4],
		mood = {ambient = Color(0.50, 0.40, 0.42), level = 0.36, moon = 0.62, fog = Color(0.085, 0.058, 0.045)},
		lamps = [],
	},
	{
		id = &"sewing", rect = Rect2(-30, -62, 12, 12), floor = "kit_floor_warm",
		start = Vector3(-20.2, 0, -56),
		enter = {side = "e", at = -56.0}, exit = {side = "w", at = -56.0},
		says = ["Here the thread still holds.", "Rest. Take what you need. Then go and be needed."],
		waves = [], safe = true,
		hooks = [[&"rabbit_arm", -27.6, -60.3], [&"bear_arm", -24.0, -60.3], [&"elephant_arm", -20.4, -60.3]],
		mood = {ambient = Color(0.95, 0.70, 0.46), level = 0.62, moon = 0.25, fog = Color(0.14, 0.08, 0.045)},
		lamps = [[Vector3(-24, 4.6, -54.2), Color(1.0, 0.76, 0.42), 5.5, 13.0, true], [Vector3(-28, 2.2, -52), Color(1.0, 0.66, 0.34), 2.2, 7.0, false]],
	},
	{
		id = &"font", rect = Rect2(-58, -70, 24, 24), floor = "kit_floor_crypt",
		start = Vector3(-36, 0, -56),
		enter = {side = "e", at = -56.0}, exit = {side = "n", at = -48.0},
		fight_at = Rect2(-58, -70, 21, 24),
		says = ["These ones wept until the crypt filled.", "What is soaked cannot burn. What is soaked cannot run."],
		waves = [
			{foes = [["weeper", -50.5, -62.5], ["weeper", -49.0, -51.0], ["litter", -44.0, -65.0], ["litter", -42.0, -66.0]], how = "wait"},
			{foes = [["weeper", -54.0, -58.0], ["litter", -40.0, -50.0], ["litter", -38.5, -62.0], ["litter", -47.0, -67.5]], how = "fall", left = 0},
			{foes = [["weeper", -53.0, -65.0], ["weeper", -52.0, -50.0], ["hugger", -40.0, -64.0], ["litter", -38.5, -52.0]], how = "fall", left = 0},
		],
		pool = Vector3(-46.5, -58.0, 5.6),
		candles = [Vector2(-37.4, -48.6), Vector2(-37.2, -64.6), Vector2(-54.6, -66.8), Vector2(-54.8, -49.4), Vector2(-44.6, -67.4)],
		shadowed = [1, 3],
		mood = {ambient = Color(0.44, 0.52, 0.66), level = 0.50, moon = 1.0, fog = Color(0.035, 0.062, 0.080)},
		lamps = [[Vector3(-46.5, 3.0, -58), Color(0.42, 0.66, 1.0), 2.6, 12.0, false]],
	},
	{
		id = &"altar", rect = Rect2(-66, -102, 36, 28), floor = "kit_floor",
		start = Vector3(-48, 0, -76),
		enter = {side = "s", at = -48.0},
		fight_at = Rect2(-60, -100, 24, 20),
		says = ["One of us was never put away.", "One of us was kept."],
		waves = [], boss = Vector3(-48, 0, -94.4),
		candles = [Vector2(-58.5, -80.5), Vector2(-61.0, -88.0), Vector2(-58.5, -95.5), Vector2(-37.5, -80.5), Vector2(-35.0, -88.0), Vector2(-37.5, -95.5), Vector2(-53.5, -77.6), Vector2(-42.5, -77.6)],
		shadowed = [1, 4],
		mood = {ambient = Color(0.52, 0.40, 0.58), level = 0.44, moon = 1.15, fog = Color(0.075, 0.045, 0.075)},
		lamps = [[Vector3(-48, 5.2, -95), Color(1.0, 0.80, 0.52), 5.0, 14.0, true]],
	},
]

## Flags, not events: narration that can come up in any room, once each.
const WHISPERS := {
	&"loose": "Its seams are going. Take what you lack.",
	&"part": "It was not made for you. Sew it on.",
	&"lost": "Nothing borrowed stays.",
	&"low": "There is very little of you left.",
	&"torn": "So. It tears like the rest of us.",
	&"desperate": "It has never had to ask what it is without the love.",
	&"heart": "Take the heart.",
}
