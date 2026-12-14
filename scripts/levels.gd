class_name Levels
extends RefCounted
## The campaign: one entry per level, played in order.
## regions: settings picked by a representative cell (see Level); unlisted regions get 4m stone ceilings.
## env: optional overrides for the world environment / moonlight.
## start: what the player carries when a level is started directly (e.g. --level=2), not reached by play.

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
]
