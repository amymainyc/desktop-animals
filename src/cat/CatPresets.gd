extends RefCounted

const DEFAULT_SIZE_PERCENT: float = 0.06
const MIN_SIZE_PERCENT: float = 0.03
const MAX_SIZE_PERCENT: float = 0.12

const DEFAULT_FUR_COLOR: Color = Color(1.0, 1.0, 1.0, 1.0)
const DEFAULT_SECONDARY_COLOR: Color = Color(0.22, 0.22, 0.22, 1.0)
const DEFAULT_TERTIARY_COLOR: Color = Color(0.90, 0.52, 0.20, 1.0)
const DEFAULT_EYE_COLOR: Color = Color(0.537255, 0.858824, 1.0, 1.0) # #89dbff
const DEFAULT_NOSE_COLOR: Color = Color(1.0, 0.65098, 0.92549, 1.0) # #ffa6ec
const DEFAULT_PATTERN_MODE: int = 0

const PATTERN_NAMES: Array[String] = ["Solid", "Tuxedo", "Tabby", "Calico", "Siamese"]

const PRESETS: Array[Dictionary] = [
	{
		"name": "White",
		"fur_color": Color("#ffffff"),
		"secondary_color": Color("#383838"),
		"tertiary_color": Color("#e68533"),
		"eye_color": Color("#89dbff"),
		"nose_color": Color("#ffa6ec"),
		"pattern_mode": 0,
	},
	{
		"name": "Black",
		"fur_color": Color("#34343c"),
		"secondary_color": Color("#1f1f24"),
		"tertiary_color": Color("#4a4a55"),
		"eye_color": Color("#f5d742"),
		"nose_color": Color("#c27b8d"),
		"pattern_mode": 0,
	},
	{
		"name": "Ginger",
		"fur_color": Color("#f4a259"),
		"secondary_color": Color("#c8662a"),
		"tertiary_color": Color("#ffd39b"),
		"eye_color": Color("#7ed957"),
		"nose_color": Color("#ff9bb8"),
		"pattern_mode": 2,
	},
	{
		"name": "Gray",
		"fur_color": Color("#9ca3af"),
		"secondary_color": Color("#5b6270"),
		"tertiary_color": Color("#d1d5db"),
		"eye_color": Color("#a8e6cf"),
		"nose_color": Color("#f4a8be"),
		"pattern_mode": 2,
	},
	{
		"name": "Tuxedo",
		"fur_color": Color("#ffffff"),
		"secondary_color": Color("#383838"),
		"tertiary_color": Color("#e68533"),
		"eye_color": Color("#89dbff"),
		"nose_color": Color("#ffa6ec"),
		"pattern_mode": 1,
	},
	{
		"name": "Calico",
		"fur_color": Color("#fff8f0"),
		"secondary_color": Color("#3b3532"),
		"tertiary_color": Color("#e8833a"),
		"eye_color": Color("#82c86b"),
		"nose_color": Color("#ffa6ec"),
		"pattern_mode": 3,
	},
	{
		"name": "Siamese",
		"fur_color": Color("#f5ead6"),
		"secondary_color": Color("#8d644b"),
		"tertiary_color": Color("#735542"),
		"eye_color": Color("#5ec4ff"),
		"nose_color": Color("#6e503d"),
		"pattern_mode": 4,
	},
	{
		"name": "Pink",
		"fur_color": Color("#ffd6e7"),
		"secondary_color": Color("#f29cb8"),
		"tertiary_color": Color("#fff0f6"),
		"eye_color": Color("#a6c8ff"),
		"nose_color": Color("#ff7aa8"),
		"pattern_mode": 0,
	},
]
