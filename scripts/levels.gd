class_name Levels
extends RefCounted
## The campaign: one entry per level, played in order.
## regions: settings picked by a representative cell (see Level); unlisted regions get 4m stone ceilings.
## env: optional overrides for the world environment / moonlight.
## start: what the player carries when a level is started directly (e.g. --level=2), not reached by play.
## music / boss_music: tracks for the level, and for once its boss has noticed the player.

const LIST := [
	{
		"file": "res://levels/level1.txt",
		"title": "THE ASHGATE",
		"subtitle": "Find a way through the sealed gate",
		"end": "THE ASHGATE IS BEHIND YOU",
		"music": "music1",
		"regions": [
			{"cell": Vector2i(10, 30), "outdoor": true},
			{"cell": Vector2i(30, 26), "ceil": 6.0, "tex": "ceil_stone"},
			{"cell": Vector2i(30, 10), "ceil": 5.0, "tex": "ceil_stone"},
			{"cell": Vector2i(42, 26), "ceil": 4.5, "tex": "ceil_wood"},
			{"cell": Vector2i(10, 12), "ceil": 7.0, "tex": "ceil_stone"},
		],
		"start": {},
	},
	{
		"file": "res://levels/level2.txt",
		"title": "THE CINDER ABBEY",
		"subtitle": "Its bells have not rung in a hundred years",
		"end": "THE ABBEY FALLS SILENT",
		"music": "music2",
		"regions": [
			{"cell": Vector2i(25, 37), "outdoor": true},
			{"cell": Vector2i(25, 22), "ceil": 7.5, "tex": "ceil_stone"},
			{"cell": Vector2i(8, 21), "ceil": 4.5, "tex": "ceil_wood"},
			{"cell": Vector2i(41, 15), "ceil": 5.0, "tex": "ceil_stone"},
			{"cell": Vector2i(25, 8), "ceil": 9.0, "tex": "ceil_stone"},
		],
		"env": {
			"fog": Color(0.11, 0.06, 0.05), "fog_density": 0.026,
			"ambient": Color(0.48, 0.37, 0.36), "moon": Color(0.95, 0.6, 0.45),
		},
		"start": {"has_staff": true, "mana": 60},
	},
	{
		"file": "res://levels/level3.txt",
		"title": "THE HOLLOW SPIRE",
		"subtitle": "Light the beacon that guards the chasm",
		"end": "THE BEACON BURNS AGAIN",
		"music": "music3",
		"regions": [
			{"cell": Vector2i(27, 40), "outdoor": true},
			{"cell": Vector2i(27, 26), "ceil": 5.0, "tex": "ceil_stone"},
			{"cell": Vector2i(9, 25), "ceil": 4.0, "tex": "ceil_wood"},
			{"cell": Vector2i(40, 22), "ceil": 6.0, "tex": "ceil_stone"},
			{"cell": Vector2i(48, 12), "ceil": 5.0, "tex": "ceil_stone"},
			{"cell": Vector2i(39, 10), "ceil": 7.0, "tex": "ceil_stone"},
			{"cell": Vector2i(44, 3), "ceil": 9.5, "tex": "ceil_stone"},
			{"cell": Vector2i(27, 12), "ceil": 10.0, "tex": "ceil_stone"},
		],
		"env": {
			"fog": Color(0.04, 0.08, 0.09), "fog_density": 0.03,
			"ambient": Color(0.32, 0.42, 0.46), "moon": Color(0.55, 0.85, 0.9),
		},
		"start": {"has_staff": true, "mana": 80},
	},
	{
		"file": "res://levels/level4.txt",
		"title": "THE EMBER THRONE",
		"subtitle": "End the reign of the Cinder King",
		"end": "THE CINDER KING IS ASH",
		"music": "music4",
		"boss_music": "music_boss",
		"regions": [
			{"cell": Vector2i(25, 41), "outdoor": true},
			{"cell": Vector2i(25, 30), "ceil": 5.0, "tex": "ceil_stone"},
			{"cell": Vector2i(8, 30), "ceil": 4.5, "tex": "ceil_stone"},
			{"cell": Vector2i(41, 28), "ceil": 6.0, "tex": "ceil_wood"},
			{"cell": Vector2i(25, 15), "ceil": 12.0, "tex": "ceil_stone"},
		],
		"env": {
			"fog": Color(0.12, 0.04, 0.02), "fog_density": 0.024,
			"ambient": Color(0.5, 0.32, 0.26), "moon": Color(1.0, 0.5, 0.3),
		},
		"start": {"has_staff": true, "has_bow": true, "mana": 120},
	},
]
