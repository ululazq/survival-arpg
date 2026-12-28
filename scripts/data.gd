extends RefCounted
## Heroes, upgrades and unique items. The rules that use them are in sim.gd.

const HEROES := {
	"knight": {"name": "Warden", "text": "Sturdy swordsman. Every 5th hit sends out a shockwave.",
		"hp": 120.0, "speed": 205.0, "dmg": 14.0, "rate": 0.55, "range": 130.0, "arc": 1.15,
		"skills": ["dash", "cyclone", "star"], "ups": ["ghost", "drag", "twin"]},
	"mage": {"name": "Ember Witch", "text": "Frail caster. Fireballs explode, every 5th is huge.",
		"hp": 105.0, "speed": 208.0, "dmg": 17.0, "rate": 0.62, "range": 360.0, "arc": 0.0,
		"skills": ["blink", "nova", "meteor"], "ups": ["wide", "shatter", "rain"]},
	"ranger": {"name": "Nightshot", "text": "Quick archer. Every 5th shot becomes a fan of bolts.",
		"hp": 95.0, "speed": 225.0, "dmg": 10.5, "rate": 0.43, "range": 390.0, "arc": 0.0,
		"skills": ["roll", "storm", "snare"], "ups": ["pierce", "split", "barbs"]},
	"berserker": {"name": "Ravager", "text": "Slow, brutal axe. Every swing hits all around.",
		"hp": 140.0, "speed": 195.0, "dmg": 21.5, "rate": 0.95, "range": 125.0, "arc": 4.0,
		"skills": ["leap", "rage", "quake"], "ups": ["crush", "fury", "after"]},
}

const SKILLS := {
	"dash": {"name": "Dash", "cd": 3.0}, "cyclone": {"name": "Cyclone", "cd": 9.0}, "star": {"name": "Starfall", "cd": 7.0},
	"blink": {"name": "Blink", "cd": 4.0}, "nova": {"name": "Frost Nova", "cd": 10.0}, "meteor": {"name": "Meteor", "cd": 8.0},
	"roll": {"name": "Roll", "cd": 2.5}, "storm": {"name": "Bolt Storm", "cd": 9.0}, "snare": {"name": "Snare", "cd": 8.0},
	"leap": {"name": "Leap", "cd": 5.0}, "rage": {"name": "Rage", "cd": 12.0}, "quake": {"name": "Earthquake", "cd": 8.0},
}

const SHARED_UPS := ["blade", "hands", "reach", "echo", "blood", "vital", "boots", "focus", "magnet"]
const UPGRADES := {
	"blade": {"name": "Heavy Blows", "text": "+20% damage", "max": 6},
	"hands": {"name": "Quick Hands", "text": "+12% attack speed", "max": 6},
	"reach": {"name": "Long Reach", "text": "+15% attack range", "max": 4},
	"echo": {"name": "Echo", "text": "Special attack needs 1 fewer hit", "max": 3},
	"blood": {"name": "Blood Price", "text": "Heal 1 HP every 4 kills", "max": 3},
	"vital": {"name": "Iron Heart", "text": "+25 max HP, heal 40", "max": 5},
	"boots": {"name": "Light Boots", "text": "+8% move speed", "max": 4},
	"focus": {"name": "Clear Mind", "text": "Skills recharge 12% faster", "max": 5},
	"magnet": {"name": "Soul Magnet", "text": "+50% pickup range", "max": 3},
	"twin": {"name": "Twin Stars", "text": "Starfall strikes a second time", "max": 1},
	"ghost": {"name": "Burning Step", "text": "Dash explodes where it ends", "max": 1},
	"drag": {"name": "Undertow", "text": "Cyclone pulls enemies in", "max": 1},
	"wide": {"name": "Wildfire", "text": "Fireballs explode 30% wider", "max": 3},
	"shatter": {"name": "Shatter", "text": "Frozen enemies take 60% more damage", "max": 1},
	"rain": {"name": "Meteor Rain", "text": "Meteor brings 2 smaller ones", "max": 2},
	"pierce": {"name": "Piercing Bolts", "text": "Bolts pass through 1 more enemy", "max": 3},
	"split": {"name": "Split Shot", "text": "+1 bolt per shot", "max": 2},
	"barbs": {"name": "Barbed Snare", "text": "Snare explodes when it ends", "max": 1},
	"crush": {"name": "Crushing Leap", "text": "Leap landing deals double damage", "max": 1},
	"fury": {"name": "Endless Fury", "text": "Rage lasts 2 seconds longer", "max": 2},
	"after": {"name": "Aftershock", "text": "Earthquake hits a second time", "max": 1},
}

const MAX_EQUIPPED := 2
const UNIQUES := {
	"tempo": {"name": "Widow's Tempo", "text": "Attack 40% faster, deal 20% less damage"},
	"glass": {"name": "Glass Crown", "text": "+60% damage, max HP is halved"},
	"lantern": {"name": "Grave Lantern", "text": "Slain enemies have a 20% chance to explode"},
	"debt": {"name": "Pilgrim's Debt", "text": "First skill recharges twice as fast, the others 25% slower"},
	"coil": {"name": "Stormcoil", "text": "Attacks have a 25% chance to strike 3 enemies with lightning"},
	"breath": {"name": "Last Breath", "text": "Once per run, survive death with 40% HP and blast everything near"},
	"oath": {"name": "Twin Oath", "text": "Special attacks happen twice"},
	"still": {"name": "Still Heart", "text": "+80% damage while standing still, 15% less while moving"},
}
