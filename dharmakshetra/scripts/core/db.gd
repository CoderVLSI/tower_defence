class_name Db
extends RefCounted
## All tunable game data. Pure constants: no nodes, no state. Shared by sim, view and UI.

const BOARD_COLS := 6
const BOARD_ROWS := 8          # rows 0..3 = player (row 0 nearest the camera), rows 4..7 = enemy
const PLAYER_ROWS := 4
const BENCH_SLOTS := 7
const SHOP_SLOTS := 5
const MAX_LEVEL := 8
const START_GOLD := 6
const START_LIFE := 100
const REROLL_COST := 2
const XP_COST := 4
const XP_GAIN := 4
const XP_PER_ROUND := 2
const XP_TO_LEVEL := {1: 2, 2: 4, 3: 6, 4: 10, 5: 18, 6: 28, 7: 40}   # xp needed to leave this level
const MAX_STAR := 3
const STAR_MULT := [1.0, 1.8, 3.2]                                       # hp and atk, by star-1
const MAX_ROUND := 15
const TIER_COLORS := {1: Color("a9a196"), 2: Color("4fae6a"), 3: Color("3f8fe0"), 4: Color("b05be0"), 5: Color("f2a92c")}
const SHOP_ODDS := {   # level -> percent for cost 1..5
	1: [100, 0, 0, 0, 0], 2: [75, 25, 0, 0, 0], 3: [60, 32, 8, 0, 0], 4: [45, 35, 18, 2, 0],
	5: [32, 34, 25, 8, 1], 6: [22, 30, 30, 15, 3], 7: [15, 24, 32, 22, 7], 8: [10, 18, 30, 28, 14]}
const POOL_COPIES := {1: 20, 2: 16, 3: 13, 4: 10, 5: 8}

## ability.shape: strike (target) | aoe (circle `radius` cells round target) | self_aoe (round caster)
##   | line (every enemy in the row of cells from caster through target, `length` cells) | volley (`count` nearest enemies)
##   | leap (jump beside the farthest enemy, then aoe) | allies (all allies within `radius` of caster) | summon (enemy only: `summon` id, `count`)
## ability.power: damage by star (or 0). Optional extras applied to those hit: stun s, slow s, burn (total dmg over 3 s).
## Optional: heal [by star], shield [by star] (self; for shape "allies" every ally hit). kind: "phys" | "astra".
const UNITS := {
	"nakula": {"name": "Nakula", "deva": "नकुल", "cost": 1, "origin": "pandava", "cls": "yoddha", "hp": 690, "atk": 52, "aspd": 0.80, "range": 1, "armor": 30, "ward": 20, "mana": 60, "color": Color("2a8c6b"),
		"ability": {"name": "Khadga Dance", "desc": "Whirls his blade, cutting every foe around him.", "shape": "self_aoe", "radius": 1.5, "power": [170, 270, 450], "kind": "phys"}},
	"eklavya": {"name": "Ekalavya", "deva": "एकलव्य", "cost": 1, "origin": "vana", "cls": "dhanurdhara", "hp": 460, "atk": 50, "aspd": 0.80, "range": 4, "armor": 15, "ward": 15, "mana": 60, "color": Color("6b8f3a"),
		"ability": {"name": "Silent Volley", "desc": "Looses arrows at the 3 nearest foes.", "shape": "volley", "count": 3, "power": [140, 220, 360], "kind": "phys"}},
	"angada": {"name": "Angada", "deva": "अङ्गद", "cost": 1, "origin": "vanara", "cls": "gadadhara", "hp": 720, "atk": 48, "aspd": 0.65, "range": 1, "armor": 38, "ward": 20, "mana": 70, "color": Color("c9772f"),
		"ability": {"name": "Immovable Foot", "desc": "Plants his foot: gains a shield and stuns adjacent foes.", "shape": "self_aoe", "radius": 1.5, "power": [80, 130, 210], "kind": "phys", "stun": 1.2, "shield": [220, 350, 600]}},
	"nila": {"name": "Nila", "deva": "नील", "cost": 1, "origin": "vanara", "cls": "astradhari", "hp": 460, "atk": 42, "aspd": 0.70, "range": 3, "armor": 15, "ward": 25, "mana": 60, "color": Color("d9562b"),
		"ability": {"name": "Agni's Heir", "desc": "Hurls sacred fire that burns a small area.", "shape": "aoe", "radius": 1.2, "power": [140, 220, 360], "kind": "astra", "burn": 90}},
	"abhimanyu": {"name": "Abhimanyu", "deva": "अभिमन्यु", "cost": 2, "origin": "pandava", "cls": "yoddha", "hp": 680, "atk": 60, "aspd": 0.85, "range": 1, "armor": 32, "ward": 25, "mana": 70, "color": Color("d8a21f"),
		"ability": {"name": "Pierce the Chakravyuha", "desc": "Leaps into the enemy back line with a crashing strike.", "shape": "leap", "radius": 1.5, "power": [180, 280, 460], "kind": "phys", "shield": [150, 240, 400]}},
	"jatayu": {"name": "Jatayu", "deva": "जटायु", "cost": 2, "origin": "vana", "cls": "yoddha", "hp": 730, "atk": 56, "aspd": 0.75, "range": 1, "armor": 28, "ward": 28, "mana": 65, "color": Color("8a5a3c"),
		"ability": {"name": "Talon Dive", "desc": "Dives on the farthest foe, slowing those nearby.", "shape": "leap", "radius": 1.5, "power": [175, 280, 450], "kind": "phys", "slow": 2.0}},
	"ashwatthama": {"name": "Ashwatthama", "deva": "अश्वत्थामा", "cost": 2, "origin": "kuru", "cls": "dhanurdhara", "hp": 640, "atk": 66, "aspd": 0.85, "range": 4, "armor": 22, "ward": 28, "mana": 70, "color": Color("8f2f3f"),
		"ability": {"name": "Narayana Rain", "desc": "A burning arrow storm falls around his target.", "shape": "aoe", "radius": 1.5, "power": [190, 300, 490], "kind": "astra", "burn": 120}},
	"bhima": {"name": "Bhima", "deva": "भीम", "cost": 3, "origin": "pandava", "cls": "gadadhara", "hp": 980, "atk": 78, "aspd": 0.62, "range": 1, "armor": 42, "ward": 25, "mana": 75, "color": Color("b8432f"),
		"ability": {"name": "Gada of Vayu", "desc": "Slams his mace, stunning all foes around him.", "shape": "self_aoe", "radius": 1.6, "power": [280, 440, 750], "kind": "phys", "stun": 1.5}},
	"drona": {"name": "Drona", "deva": "द्रोण", "cost": 3, "origin": "kuru", "cls": "astradhari", "hp": 670, "atk": 64, "aspd": 0.72, "range": 3, "armor": 22, "ward": 35, "mana": 70, "color": Color("e6e0cf"),
		"ability": {"name": "Agneyastra", "desc": "A line of celestial fire scorches all in its path.", "shape": "line", "length": 7, "power": [300, 475, 800], "kind": "astra", "burn": 120}},
	"jambavan": {"name": "Jambavan", "deva": "जाम्बवान्", "cost": 3, "origin": "vanara", "cls": "gadadhara", "hp": 1020, "atk": 70, "aspd": 0.60, "range": 1, "armor": 40, "ward": 32, "mana": 85, "color": Color("4b3a33"),
		"ability": {"name": "Elder's Counsel", "desc": "Heals and shields every ally near him.", "shape": "allies", "radius": 2.6, "power": [0, 0, 0], "kind": "astra", "heal": [150, 240, 400], "shield": [100, 160, 270]}},
	"arjuna": {"name": "Arjuna", "deva": "अर्जुन", "cost": 4, "origin": "pandava", "cls": "dhanurdhara", "hp": 700, "atk": 88, "aspd": 0.95, "range": 4, "armor": 24, "ward": 28, "mana": 70, "color": Color("2f6fd0"),
		"ability": {"name": "Gandiva Unleashed", "desc": "Gandiva sings: astral arrows strike 5 foes.", "shape": "volley", "count": 5, "power": [260, 410, 900], "kind": "astra"}},
	"karna": {"name": "Karna", "deva": "कर्ण", "cost": 4, "origin": "kuru", "cls": "dhanurdhara", "hp": 800, "atk": 84, "aspd": 0.85, "range": 4, "armor": 34, "ward": 34, "mana": 75, "color": Color("f0b030"),
		"ability": {"name": "Vasavi Shakti", "desc": "One radiant spear, one devastating strike.", "shape": "strike", "power": [680, 1080, 2400], "kind": "astra", "stun": 1.0}},
	"bhishma": {"name": "Bhishma", "deva": "भीष्म", "cost": 5, "origin": "kuru", "cls": "yoddha", "hp": 1100, "atk": 96, "aspd": 0.80, "range": 1, "armor": 50, "ward": 45, "mana": 90, "color": Color("dfe6ee"),
		"ability": {"name": "Terrible Vow", "desc": "His vow shields every ally nearby and strikes fear in foes.", "shape": "self_aoe", "radius": 2.6, "power": [260, 420, 1200], "kind": "astra", "stun": 1.2, "shield": [250, 400, 1000]}},
	"agastya": {"name": "Agastya", "deva": "अगस्त्य", "cost": 5, "origin": "vana", "cls": "astradhari", "hp": 880, "atk": 78, "aspd": 0.75, "range": 4, "armor": 28, "ward": 50, "mana": 80, "color": Color("e07b2a"),
		"ability": {"name": "Drinker of Oceans", "desc": "Releases the ocean he once drank over a wide area.", "shape": "aoe", "radius": 2.6, "power": [420, 660, 1800], "kind": "astra", "slow": 2.5}},
	"shikhandi": {"name": "Shikhandi", "deva": "शिखण्डी", "cost": 2, "origin": "pandava", "cls": "dhanurdhara", "hp": 540, "atk": 60, "aspd": 0.85, "range": 4, "armor": 18, "ward": 24, "mana": 60, "color": Color("a83f9c"),
		"ability": {"name": "Amba's Vow", "desc": "One arrow bearing an old vow. The foe struck forgets its power.", "shape": "strike", "power": [340, 540, 900], "kind": "phys", "slow": 2.0, "drain": true}},
	"sugriva": {"name": "Sugriva", "deva": "सुग्रीव", "cost": 3, "origin": "vanara", "cls": "yoddha", "hp": 880, "atk": 72, "aspd": 0.72, "range": 1, "armor": 34, "ward": 26, "mana": 70, "color": Color("e0641c"),
		"ability": {"name": "Shala Tree Hurl", "desc": "Hurls an uprooted tree through a whole line of foes.", "shape": "line", "length": 4, "power": [260, 410, 720], "kind": "phys", "stun": 0.8}},
	"ghatotkacha": {"name": "Ghatotkacha", "deva": "घटोत्कच", "cost": 4, "origin": "pandava", "cls": "gadadhara", "hp": 1080, "atk": 86, "aspd": 0.62, "range": 1, "armor": 42, "ward": 28, "mana": 85, "color": Color("5f86b8"),
		"ability": {"name": "Falling Mountain", "desc": "Grows vast as a hill and crashes down on the back line.", "shape": "leap", "radius": 2.0, "power": [330, 520, 1150], "kind": "phys", "stun": 1.3}},
}

## Asura hosts. scale = model scale in view. boss = shows a boss bar.
const ENEMIES := {
	"danava": {"name": "Danava", "deva": "दानव", "hp": 500, "atk": 45, "aspd": 0.70, "range": 1, "armor": 20, "ward": 10, "mana": 80, "scale": 1.0, "color": Color("7a3030"),
		"ability": {"name": "Savage Cleave", "desc": "A heavy blow.", "shape": "strike", "power": [130, 210, 340], "kind": "phys"}},
	"pishacha": {"name": "Pishacha", "deva": "पिशाच", "hp": 380, "atk": 49, "aspd": 1.05, "range": 1, "armor": 8, "ward": 15, "mana": 70, "scale": 0.9, "color": Color("4e7a63"),
		"ability": {"name": "Night Pounce", "desc": "Leaps at the back line.", "shape": "leap", "radius": 1.0, "power": [100, 160, 260], "kind": "phys"}},
	"nagasura": {"name": "Nagasura", "deva": "नागासुर", "hp": 400, "atk": 49, "aspd": 0.75, "range": 4, "armor": 12, "ward": 20, "mana": 70, "scale": 1.0, "color": Color("2f8f7a"),
		"ability": {"name": "Halahala Spit", "desc": "Venom that burns.", "shape": "aoe", "radius": 1.2, "power": [90, 150, 240], "kind": "astra", "burn": 110}},
	"mayavi": {"name": "Mayavi", "deva": "मायावी", "hp": 460, "atk": 47, "aspd": 0.70, "range": 3, "armor": 14, "ward": 35, "mana": 80, "scale": 1.0, "color": Color("7b3fb0"),
		"ability": {"name": "Web of Maya", "desc": "Illusion stuns a hero.", "shape": "aoe", "radius": 1.0, "power": [120, 190, 310], "kind": "astra", "stun": 1.3}},
	"kumbhakarna": {"name": "Kumbhakarna", "deva": "कुम्भकर्ण", "boss": true, "hp": 2600, "atk": 110, "aspd": 0.45, "range": 1, "armor": 35, "ward": 20, "mana": 100, "scale": 1.7, "color": Color("6d5a48"),
		"ability": {"name": "Waking Quake", "desc": "Stomps, stunning all nearby.", "shape": "self_aoe", "radius": 2.2, "power": [180, 290, 470], "kind": "phys", "stun": 1.2}},
	"mahishasura": {"name": "Mahishasura", "deva": "महिषासुर", "boss": true, "hp": 5600, "atk": 190, "aspd": 0.60, "range": 1, "armor": 45, "ward": 30, "mana": 90, "scale": 1.7, "color": Color("3c3f52"),
		"ability": {"name": "Buffalo Charge", "desc": "Charges the farthest hero.", "shape": "leap", "radius": 1.8, "power": [320, 510, 820], "kind": "phys", "stun": 1.0}},
	"ravana": {"name": "Ravana", "deva": "रावण", "boss": true, "hp": 9400, "atk": 260, "aspd": 0.70, "range": 2, "armor": 50, "ward": 50, "mana": 90, "scale": 1.75, "color": Color("a02020"),
		"ability": {"name": "Ten-Headed Fury", "desc": "Ten voices, ten strikes.", "shape": "volley", "count": 10, "power": [400, 620, 1000], "kind": "astra", "burn": 120}},
}

## tiers: [[unique units needed, effect], ...]; the highest met tier applies. Effects (fractions unless noted):
## atk, hp, aspd, armor (flat), ward (flat), lifesteal, crit, spell, mana_start (flat), start_shield (fraction of max hp), stun_on_hit (chance, 0.6 s)
## `all`: true = whole team, else only units with the trait.
const TRAITS := {
	"pandava": {"name": "Pandava", "deva": "पाण्डव", "kind": "origin", "color": Color("e8b23a"), "desc": "Brothers of dharma. All allies gain attack.", "all": true, "tiers": [[2, {"atk": 0.12}], [4, {"atk": 0.35}]]},
	"kuru": {"name": "Kuru", "deva": "कुरु", "kind": "origin", "color": Color("b8405a"), "desc": "Veterans of Hastinapura gain armor and ward.", "all": false, "tiers": [[2, {"armor": 35, "ward": 35}], [4, {"armor": 70, "ward": 70}]]},
	"vana": {"name": "Vana", "deva": "वन", "kind": "origin", "color": Color("5aa04a"), "desc": "Forest-dwellers heal from the damage they deal.", "all": false, "tiers": [[2, {"lifesteal": 0.20}], [3, {"lifesteal": 0.35, "hp": 0.15}]]},
	"vanara": {"name": "Vanara", "deva": "वानर", "kind": "origin", "color": Color("d9822b"), "desc": "The forest host attacks faster.", "all": false, "tiers": [[2, {"aspd": 0.30}], [3, {"aspd": 0.40, "hp": 0.10}]]},
	"yoddha": {"name": "Yoddha", "deva": "योद्धा", "kind": "class", "color": Color("c94f3d"), "desc": "Warriors begin battle with a shield.", "all": false, "tiers": [[2, {"start_shield": 0.25}], [4, {"start_shield": 0.60, "atk": 0.15}]]},
	"dhanurdhara": {"name": "Dhanurdhara", "deva": "धनुर्धर", "kind": "class", "color": Color("4d8fd6"), "desc": "Archers gain critical chance (double damage).", "all": false, "tiers": [[2, {"crit": 0.30}], [4, {"crit": 0.55}]]},
	"gadadhara": {"name": "Gadadhara", "deva": "गदाधर", "kind": "class", "color": Color("a9764a"), "desc": "Mace-bearers gain health and may stun on hit.", "all": false, "tiers": [[2, {"hp": 0.20, "stun_on_hit": 0.10}], [3, {"hp": 0.35, "stun_on_hit": 0.18}]]},
	"astradhari": {"name": "Astradhari", "deva": "अस्त्रधारी", "kind": "class", "color": Color("9a62d8"), "desc": "Bearers of celestial weapons empower all astras.", "all": true, "tiers": [[2, {"spell": 0.30}], [3, {"spell": 0.50, "mana_start": 20}]]},
}

## Blessings. Deities are never units: they are only honoured here. Chosen 1 of 3 after rounds in BLESSING_ROUNDS.
## effect: same keys as traits (whole team), or run effects: gold_now, gold_per_round, xp_now, life_now, free_rerolls (per round), revive (heroes saved once per battle at 30% hp), team_size
const BLESSING_ROUNDS := [2, 5, 8, 11]
const BLESSINGS := {
	"ganesha": {"name": "Ganesha", "deva": "गणेश", "title": "Remover of Obstacles", "desc": "One more hero may take the field.", "effect": {"team_size": 1}, "color": Color("e8683a")},
	"lakshmi": {"name": "Lakshmi", "deva": "लक्ष्मी", "title": "Giver of Fortune", "desc": "+2 gold every round.", "effect": {"gold_per_round": 2}, "color": Color("e85a9a")},
	"saraswati": {"name": "Saraswati", "deva": "सरस्वती", "title": "River of Wisdom", "desc": "Gain 10 experience and +15% astra power.", "effect": {"xp_now": 10, "spell": 0.15}, "color": Color("f0ead8")},
	"hanuman": {"name": "Hanuman", "deva": "हनुमान्", "title": "Strength and Devotion", "desc": "Heroes gain +20% health and +10% attack.", "effect": {"hp": 0.20, "atk": 0.10}, "color": Color("e8782a")},
	"durga": {"name": "Durga", "deva": "दुर्गा", "title": "The Invincible", "desc": "Heroes gain +25% attack.", "effect": {"atk": 0.25}, "color": Color("d02a3a")},
	"shiva": {"name": "Shiva", "deva": "शिव", "title": "Lord of Transformation", "desc": "The first hero to fall each battle rises again.", "effect": {"revive": 1}, "color": Color("7aa6d8")},
	"vishnu": {"name": "Vishnu", "deva": "विष्णु", "title": "The Preserver", "desc": "Heroes begin battle with a shield worth 25% health.", "effect": {"start_shield": 0.25}, "color": Color("3a62c8")},
	"surya": {"name": "Surya", "deva": "सूर्य", "title": "Radiance of Dawn", "desc": "Heroes begin battle with 30 mana.", "effect": {"mana_start": 30}, "color": Color("f5b52a")},
	"vayu": {"name": "Vayu", "deva": "वायु", "title": "Breath of the World", "desc": "Heroes attack 20% faster.", "effect": {"aspd": 0.20}, "color": Color("9fd6d0")},
	"kartikeya": {"name": "Kartikeya", "deva": "कार्त्तिकेय", "title": "Commander of the Devas", "desc": "Heroes gain +20% critical chance.", "effect": {"crit": 0.20}, "color": Color("4a9a5a")},
}

## Divine astras: gifts of the devas that the player invokes in battle, each once per battle. Chosen 1 of 3 after ASTRA_ROUNDS.
## aim: "mightiest" (the foe with most health) | "cluster" (the densest circle of `radius`) | "foes" (all) | "heroes" (all).
## power, stun, slow, burn: as for abilities, but the arrays go by act instead of star. Also:
## health: extra damage, as a share of the foe's present health (halved on bosses)
## hint: what it does, in two or three words   drain: empties the mana of those struck
## mend / guard: heals / shields heroes by a share of their full health    cleanse: ends burning, slowness and stun on heroes
## bane: {enemy id: power by act}, struck wherever they stand.
const ASTRA_ROUNDS := [1, 4, 7, 10]
const ASTRA_FOE_HP := 0.12       # the asura host answers each astra the player holds with this much more health
const ASTRAS := {
	"brahmastra": {"hint": "One mighty foe", "name": "Brahmastra", "deva": "ब्रह्मास्त्र", "title": "Gift of Brahma", "desc": "Falls upon the mightiest foe with the fire of creation.", "color": Color("ffc24a"),
		"aim": "mightiest", "kind": "astra", "power": [1250, 2600, 4600], "burn": 300},
	"pashupatastra": {"hint": "A crowd of foes", "name": "Pashupatastra", "deva": "पाशुपतास्त्र", "title": "Gift of Shiva", "desc": "Consumes the thickest press of foes.", "color": Color("8a7cf0"),
		"aim": "cluster", "radius": 1.5, "kind": "astra", "power": [420, 850, 1450]},
	"narayanastra": {"hint": "Every foe", "name": "Narayanastra", "deva": "नारायणास्त्र", "title": "Gift of Vishnu", "desc": "Rains missiles on every foe, hardest on the mightiest.", "color": Color("4a86f0"),
		"aim": "foes", "kind": "astra", "power": [130, 260, 420], "health": 0.12},
	"varunastra": {"hint": "Slows all foes", "name": "Varunastra", "deva": "वरुणास्त्र", "title": "Gift of Varuna", "desc": "A flood slows every foe and quenches fire on your heroes.", "color": Color("2fb0d8"),
		"aim": "foes", "kind": "astra", "power": [140, 280, 450], "slow": 5.0, "cleanse": true},
	"vayavyastra": {"hint": "Drains all foes", "name": "Vayavyastra", "deva": "वायव्यास्त्र", "title": "Gift of Vayu", "desc": "A great wind staggers every foe and scatters all their mana.", "color": Color("9fd6d0"),
		"aim": "foes", "kind": "astra", "power": [110, 220, 360], "stun": 0.8, "drain": true},
	"sammohanastra": {"hint": "Sleep for all foes", "name": "Sammohanastra", "deva": "सम्मोहनास्त्र", "title": "Weapon of Enchantment", "desc": "The whole asura host falls asleep where it stands.", "color": Color("c07ae0"),
		"aim": "foes", "kind": "astra", "power": [0, 0, 0], "stun": 3.0},
	"prajnastra": {"hint": "Heals heroes", "name": "Prajnastra", "deva": "प्रज्ञास्त्र", "title": "Weapon of Awakening", "desc": "Clears the mind and mends the wounds of every hero.", "color": Color("ffe39a"),
		"aim": "heroes", "kind": "astra", "power": [0, 0, 0], "mend": 0.35, "cleanse": true},
	"garudastra": {"hint": "Shields heroes", "name": "Garudastra", "deva": "गरुडास्त्र", "title": "Gift of Garuda", "desc": "Golden wings shield every hero and strike down serpents.", "color": Color("f0953a"),
		"aim": "heroes", "kind": "astra", "power": [0, 0, 0], "guard": 0.22, "bane": {"nagasura": [450, 850, 1500]}},
}

## Treasures of the epics, each carried by one hero and only by one at a time. Chosen 1 of 3 after ITEM_ROUNDS.
## effect: same keys as traits, for the bearer only; `rise`: returns once per battle with that share of health.
## bearer: the hero it belongs to in the epics. In those hands every effect is BEARER_BONUS times as strong.
const ITEM_ROUNDS := [3, 6, 9, 12]
const ITEM_FOE_HP := 0.05        # added health of the asura host for each item carried into battle
const BEARER_BONUS := 1.5
const ITEMS := {
	"kavacha": {"name": "Kavacha Kundala", "deva": "कवच कुण्डल", "title": "Karna's golden armour", "desc": "The armour and earrings Karna was born with.", "color": Color("f2b63a"), "bearer": "karna", "effect": {"start_shield": 0.35, "armor": 25}},
	"gandiva": {"name": "Gandiva", "deva": "गाण्डीव", "title": "Arjuna's bow", "desc": "The celestial bow whose string sounds like thunder.", "color": Color("4d9ae8"), "bearer": "arjuna", "effect": {"aspd": 0.30, "atk": 0.12}},
	"gada": {"name": "Vrishaparva's Mace", "deva": "गदा", "title": "Bhima's mace", "desc": "A mace as strong as a hundred thousand, given to Bhima.", "color": Color("d08040"), "bearer": "bhima", "effect": {"atk": 0.25, "stun_on_hit": 0.12}},
	"mani": {"name": "Shiromani", "deva": "शिरोमणि", "title": "Ashwatthama's gem", "desc": "The jewel from his brow, which keeps away harm.", "color": Color("e8506a"), "bearer": "ashwatthama", "effect": {"hp": 0.20, "ward": 35}},
	"tunira": {"name": "Akshaya Tunira", "deva": "अक्षय तूणीर", "title": "The endless quiver", "desc": "However many arrows fly, it is never empty.", "color": Color("6fc0b0"), "bearer": "", "effect": {"mana_start": 40, "aspd": 0.15}},
	"khadga": {"name": "Khadga", "deva": "खड्ग", "title": "Nakula's sword", "desc": "The keen blade of a peerless swordsman.", "color": Color("a8c4d8"), "bearer": "nakula", "effect": {"crit": 0.25, "lifesteal": 0.15}},
	"kamandalu": {"name": "Kamandalu", "deva": "कमण्डलु", "title": "Agastya's water pot", "desc": "A sage's vessel that once held a whole river.", "color": Color("5ab0e0"), "bearer": "agastya", "effect": {"spell": 0.35, "mana_start": 15}},
	"keyura": {"name": "Keyura", "deva": "केयूर", "title": "Angada's armlet", "desc": "The golden armlet of the prince of Kishkindha.", "color": Color("e89a3a"), "bearer": "angada", "effect": {"hp": 0.35}},
	"taladhvaja": {"name": "Taladhvaja", "deva": "तालध्वज", "title": "Bhishma's banner", "desc": "The palm-tree banner that never bowed in war.", "color": Color("7fb85a"), "bearer": "bhishma", "effect": {"armor": 30, "ward": 30, "lifesteal": 0.08}},
	"sanjivani": {"name": "Sanjivani", "deva": "सञ्जीवनी", "title": "Herb of life", "desc": "The healing herb whose mountain Jambavan knew.", "color": Color("66d08a"), "bearer": "jambavan", "effect": {"rise": 0.35}},
}

## The effects of an item in the hands of a hero.
static func item_effect(item: String, hero: String) -> Dictionary:
	if not ITEMS.has(item): return {}
	var fx: Dictionary = (ITEMS[item]["effect"] as Dictionary).duplicate()
	if ITEMS[item]["bearer"] == hero:
		for k: String in fx: fx[k] *= BEARER_BONUS
	return fx

## Waves: list of [enemy id, star, col, row]. Rows 4 (front) .. 7 (back). Intro text shows before the round.
const ACTS := {1: {"name": "Dandaka Forest", "deva": "दण्डक वन"}, 6: {"name": "The Field of Kurus", "deva": "कुरुक्षेत्र"}, 11: {"name": "Shores of Lanka", "deva": "लङ्का"}}
const WAVES := {
	1: [["danava", 1, 2, 4]],
	2: [["danava", 1, 1, 4], ["pishacha", 1, 4, 4]],
	3: [["danava", 1, 2, 4], ["danava", 1, 3, 4], ["nagasura", 1, 3, 6]],
	4: [["pishacha", 1, 0, 4], ["pishacha", 1, 5, 4], ["danava", 1, 2, 4], ["danava", 1, 3, 4], ["mayavi", 1, 3, 6]],
	5: [["kumbhakarna", 1, 2, 5], ["danava", 2, 4, 4], ["danava", 1, 1, 4], ["nagasura", 1, 3, 7], ["nagasura", 1, 1, 7]],
	6: [["danava", 2, 2, 4], ["danava", 2, 3, 4], ["nagasura", 2, 1, 6], ["nagasura", 1, 4, 6], ["pishacha", 2, 5, 4]],
	7: [["pishacha", 2, 0, 4], ["pishacha", 2, 5, 4], ["danava", 2, 2, 4], ["danava", 2, 3, 4], ["mayavi", 2, 2, 6], ["mayavi", 2, 3, 6]],
	8: [["danava", 2, 1, 4], ["danava", 3, 2, 4], ["danava", 2, 3, 4], ["danava", 2, 4, 4], ["nagasura", 2, 1, 6], ["nagasura", 2, 4, 6], ["mayavi", 2, 3, 7], ["pishacha", 2, 5, 4]],
	9: [["danava", 3, 2, 4], ["danava", 3, 3, 4], ["pishacha", 2, 0, 4], ["pishacha", 3, 5, 4], ["pishacha", 2, 4, 4], ["mayavi", 2, 2, 7], ["nagasura", 2, 3, 7], ["nagasura", 2, 1, 7]],
	10: [["mahishasura", 1, 3, 5], ["danava", 3, 1, 4], ["danava", 3, 5, 4], ["danava", 2, 2, 4], ["nagasura", 2, 1, 7], ["mayavi", 2, 4, 7], ["pishacha", 2, 0, 4]],
	11: [["danava", 3, 2, 4], ["danava", 3, 3, 4], ["danava", 3, 1, 4], ["nagasura", 3, 1, 6], ["nagasura", 3, 4, 6], ["mayavi", 3, 2, 7], ["pishacha", 3, 5, 4]],
	12: [["pishacha", 3, 0, 4], ["pishacha", 3, 5, 4], ["pishacha", 3, 4, 4], ["danava", 3, 1, 4], ["danava", 3, 2, 4], ["danava", 3, 3, 4], ["mayavi", 3, 1, 6], ["mayavi", 3, 4, 6], ["nagasura", 3, 2, 7]],
	13: [["kumbhakarna", 2, 2, 5], ["danava", 3, 0, 4], ["danava", 3, 1, 4], ["danava", 3, 4, 4], ["nagasura", 3, 1, 7], ["nagasura", 3, 4, 7], ["nagasura", 3, 2, 7], ["mayavi", 3, 3, 7], ["pishacha", 3, 5, 4]],
	14: [["mahishasura", 1, 1, 5], ["kumbhakarna", 2, 4, 5], ["mayavi", 3, 2, 7], ["mayavi", 3, 3, 7], ["nagasura", 3, 1, 7], ["nagasura", 3, 4, 7], ["danava", 3, 3, 4], ["danava", 3, 2, 4], ["pishacha", 3, 5, 4]],
	15: [["ravana", 1, 2, 5], ["danava", 3, 1, 4], ["danava", 3, 4, 4], ["danava", 3, 3, 4], ["danava", 3, 2, 4], ["pishacha", 3, 0, 4], ["pishacha", 3, 5, 4], ["pishacha", 3, 5, 5], ["mayavi", 3, 0, 7], ["mayavi", 3, 3, 7], ["nagasura", 3, 5, 7], ["nagasura", 3, 2, 7]],
}

## The endless march, after Ravana has fallen: five hosts in turn, stronger with every round.
const ENDLESS := [
	[["danava", 3, 1, 4], ["danava", 3, 2, 4], ["danava", 3, 3, 4], ["danava", 3, 4, 4], ["pishacha", 3, 0, 4], ["pishacha", 3, 5, 4], ["pishacha", 3, 0, 5], ["pishacha", 3, 5, 5], ["nagasura", 3, 1, 7], ["nagasura", 3, 4, 7], ["mayavi", 3, 2, 7], ["mayavi", 3, 3, 7]],
	[["kumbhakarna", 2, 2, 5], ["kumbhakarna", 1, 4, 5], ["danava", 3, 1, 4], ["danava", 3, 3, 4], ["nagasura", 3, 0, 7], ["nagasura", 3, 5, 7], ["nagasura", 3, 3, 7], ["mayavi", 3, 2, 7]],
	[["pishacha", 3, 0, 4], ["pishacha", 3, 1, 4], ["pishacha", 3, 4, 4], ["pishacha", 3, 5, 4], ["danava", 3, 2, 4], ["danava", 3, 3, 4], ["mayavi", 3, 1, 6], ["mayavi", 3, 4, 6], ["mayavi", 3, 2, 7], ["nagasura", 3, 3, 7], ["nagasura", 3, 0, 7], ["nagasura", 3, 5, 7]],
	[["mahishasura", 1, 1, 5], ["mahishasura", 1, 4, 5], ["danava", 3, 2, 4], ["danava", 3, 3, 4], ["pishacha", 3, 0, 4], ["pishacha", 3, 5, 4], ["mayavi", 3, 2, 7], ["mayavi", 3, 3, 7], ["nagasura", 3, 5, 7]],
	[["ravana", 1, 2, 5], ["kumbhakarna", 2, 4, 5], ["mahishasura", 1, 0, 5], ["danava", 3, 1, 4], ["danava", 3, 3, 4], ["pishacha", 3, 5, 4], ["mayavi", 3, 1, 7], ["mayavi", 3, 4, 7], ["nagasura", 3, 3, 7], ["nagasura", 3, 2, 7]],
]
const ENDLESS_LIFE := 50         # the march begins with at least this much life

static func wave(r: int) -> Array:
	if r <= MAX_ROUND: return WAVES.get(r, [])
	return ENDLESS[(r - MAX_ROUND - 1) % ENDLESS.size()]

## How much stronger the asuras of an endless round are, as effects.
static func foe_might(r: int) -> Dictionary:
	var n := maxi(0, r - MAX_ROUND)
	return {} if n == 0 else {"hp": 0.10 * n + 0.012 * n * n, "atk": 0.06 * n, "spell": 0.06 * n}

static func has_blessing(r: int) -> bool:
	return BLESSING_ROUNDS.has(r) or (r > MAX_ROUND and r % 5 == 0)

static func has_item(r: int) -> bool:
	return ITEM_ROUNDS.has(r) or (r > MAX_ROUND and r % 5 == 2)

static func def(id: String) -> Dictionary:
	return UNITS[id] if UNITS.has(id) else ENEMIES[id]

static func is_hero(id: String) -> bool:
	return UNITS.has(id)

static func model_path(id: String) -> String:
	return "res://assets/models/%s.glb" % id

static func portrait_path(id: String) -> String:
	return "res://assets/portraits/%s.png" % id

static func sell_value(id: String, star: int) -> int:
	var c: int = UNITS[id]["cost"]
	return c if star == 1 else c * int(pow(3, star - 1)) - 1

## Unique-unit trait counts for a list of hero ids -> {trait: count}
static func trait_counts(ids: Array) -> Dictionary:
	var seen := {}; var out := {}
	for id in ids:
		if seen.has(id) or not UNITS.has(id): continue
		seen[id] = true
		for t in [UNITS[id]["origin"], UNITS[id]["cls"]]:
			out[t] = out.get(t, 0) + 1
	return out

## Index of the active tier (0-based) or -1.
static func trait_tier(t: String, count: int) -> int:
	var r := -1
	for i in TRAITS[t]["tiers"].size():
		if count >= TRAITS[t]["tiers"][i][0]: r = i
	return r

## 1, 2 or 3: how strong the divine astras are. The endless march keeps the third.
static func act_number(r: int) -> int:
	return 3 if r > MAX_ROUND else scene_number(r)

## 1, 2 or 3: where a round is fought. The endless march walks through all three again and again.
static func scene_number(r: int) -> int:
	return ACTS.values().find(act_for_round(r)) + 1

static func act_for_round(r: int) -> Dictionary:
	var best: Dictionary = ACTS[1]
	for k in ACTS:
		if (r - 1) % MAX_ROUND + 1 >= k: best = ACTS[k]
	return best
