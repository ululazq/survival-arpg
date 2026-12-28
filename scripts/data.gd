extends RefCounted
## Heroes, upgrades and unique items. The rules that use them are in sim.gd.

## Freedom rule: a hero only brings a passive, base stats and a start on the tree.
## Any hero can use any attack, any three skills and reach any tree node.
const HEROES := {
	"reaver": {"name": "Bloodreaver", "sector": 0, "hp": 140.0, "speed": 200.0, "attack": "axe", "skills": ["leap", "rage", "quake"], "passives": ["thirst", "hunter"],
		"text": "Up to 60% more damage and 30% attack speed as HP drops."},
	"dancer": {"name": "Blade Dancer", "sector": 1, "hp": 115.0, "speed": 210.0, "attack": "sword", "skills": ["dash", "cyclone", "blades"], "passives": ["echoing", "stone"],
		"text": "Using a skill makes your next attack deal triple damage."},
	"monk": {"name": "Iron Palm", "sector": 2, "hp": 125.0, "speed": 215.0, "attack": "fists", "skills": ["roll", "ward", "star"], "passives": ["echoing", "venom"],
		"text": "Attacks have a 15% chance to unleash a palm strike. Every 10th always does."},
	"sniper": {"name": "Far Eye", "sector": 3, "hp": 100.0, "speed": 212.0, "attack": "bow", "skills": ["roll", "storm", "snare"], "passives": ["venom", "chill"],
		"text": "Up to 60% more damage the farther the target is."},
	"sage": {"name": "Cinder Sage", "sector": 4, "hp": 100.0, "speed": 205.0, "attack": "fire", "skills": ["blink", "nova", "meteor"], "passives": ["trail", "crown"],
		"text": "Skills ignite, burning for 60% of the hit over 3 seconds."},
	"oath": {"name": "Oathguard", "sector": 5, "hp": 145.0, "speed": 198.0, "attack": "sword", "skills": ["dash", "ward", "chain"], "passives": ["stone", "crown"],
		"text": "Take 20% less damage. Being hit releases a shockwave."},
	"binder": {"name": "Gravebinder", "sector": 6, "hp": 110.0, "speed": 205.0, "attack": "fire", "skills": ["skeletons", "golem", "blink"], "passives": ["grave", "wisp"],
		"text": "Minions deal 25% more damage. Raise Dead brings one more skeleton."},
}

const BASE_DAMAGE := 14.0
## arc > 0 is melee (half angle in radians), otherwise it fires projectiles.
const ATTACKS := {
	"sword": {"name": "Sword", "mult": 1.0, "rate": 0.55, "range": 130.0, "arc": 1.15, "tags": ["attack", "phys"],
		"text": "Wide cuts. Every 5th hit sends out a shockwave."},
	"axe": {"name": "Great Axe", "mult": 1.5, "rate": 0.95, "range": 125.0, "arc": 4.0, "tags": ["attack", "phys"],
		"text": "Slow swings that hit all around. Every 5th sends out a shockwave."},
	"fists": {"name": "Fists", "mult": 0.62, "rate": 0.29, "range": 108.0, "arc": 1.3, "tags": ["attack", "phys"],
		"text": "Very fast and short. Best with effects that trigger on attack."},
	"bow": {"name": "Crossbow", "mult": 0.75, "rate": 0.43, "range": 390.0, "arc": 0.0, "tags": ["attack", "phys", "proj"],
		"text": "Quick bolts. Every 5th shot becomes a fan."},
	"fire": {"name": "Fire Staff", "mult": 1.15, "rate": 0.64, "range": 360.0, "arc": 0.0, "tags": ["attack", "fire", "proj"],
		"text": "Exploding fireballs. Every 5th is huge."},
}

const SKILLS := {
	"dash": {"name": "Dash", "cd": 3.0, "text": "Rush forward, untouchable for a moment."},
	"roll": {"name": "Roll", "cd": 2.5, "text": "A short dodge that recharges quickly."},
	"blink": {"name": "Blink", "cd": 4.0, "text": "Teleport forward through anything."},
	"leap": {"name": "Leap", "cd": 5.0, "text": "Jump and crash down on enemies. Physical."},
	"cyclone": {"name": "Cyclone", "cd": 9.0, "text": "Spin for 3 seconds while moving. Physical."},
	"blades": {"name": "Phantom Blades", "cd": 11.0, "text": "Swords circle you for 6 seconds. Physical."},
	"quake": {"name": "Earthquake", "cd": 8.0, "text": "Shatter the ground and stun. Physical."},
	"storm": {"name": "Bolt Storm", "cd": 9.0, "text": "Spray bolts in every direction. Physical projectiles."},
	"snare": {"name": "Snare", "cd": 8.0, "text": "Drag a crowd together and cut it. Physical."},
	"meteor": {"name": "Meteor", "cd": 8.0, "text": "A heavy strike after a short delay. Fire."},
	"nova": {"name": "Frost Nova", "cd": 10.0, "text": "Freeze everything near you. Cold."},
	"star": {"name": "Starfall", "cd": 7.0, "text": "A star strikes the thickest crowd. Lightning."},
	"chain": {"name": "Chain Lightning", "cd": 6.0, "text": "Jumps between 6 enemies. Lightning."},
	"ward": {"name": "Wind Ward", "cd": 11.0, "text": "For 4 seconds take 60% less damage and push enemies back. Cold."},
	"skeletons": {"name": "Raise Dead", "cd": 12.0, "text": "Four skeletons fight for you for 14 seconds. Minion."},
	"golem": {"name": "Grave Golem", "cd": 16.0, "text": "A golem draws enemies to itself for 20 seconds. Minion."},
	"totem": {"name": "Ember Totem", "cd": 9.0, "text": "A totem throws fireballs for 9 seconds. Minion, fire."},
	"rage": {"name": "Rage", "cd": 12.0, "text": "Attack 70% faster and take 40% less damage for 4 seconds."},
}

## Passive skills work on their own. A build holds two of them.
const PASSIVES := {
	"venom": {"name": "Venom Edge", "text": "Attacks poison for 60% of the hit over 3 seconds."},
	"thirst": {"name": "Blood Thirst", "text": "Every enemy your attack hits heals 0.5 HP, up to 5 per second."},
	"echoing": {"name": "Echoing Blows", "text": "Attacks have a 20% chance to repeat at once."},
	"hunter": {"name": "Killing Pace", "text": "Each kill adds 1% damage, up to 40%. Lost after 3 seconds without a kill."},
	"trail": {"name": "Ember Trail", "text": "Moving leaves burning ground behind you. Fire."},
	"chill": {"name": "Grave Chill", "text": "Enemies near you move 35% slower."},
	"crown": {"name": "Storm Crown", "text": "Every 2.5 seconds lightning strikes 3 enemies. Lightning."},
	"stone": {"name": "Stone Skin", "text": "Blocks one hit completely every 8 seconds."},
	"wisp": {"name": "Will-o'-Wisp", "text": "A wisp follows you and shoots nearby enemies. Minion, lightning."},
	"grave": {"name": "Open Grave", "text": "Slain enemies have a 12% chance to rise as your skeleton. Minion."},
}

## Extra upgrades offered during a run when the build contains the matching piece.
const BUILD_UPS := {
	"dash": ["ghost"], "cyclone": ["drag"], "star": ["twin"], "nova": ["shatter"], "meteor": ["rain"], "snare": ["barbs"],
	"leap": ["crush"], "rage": ["fury"], "quake": ["after"], "chain": ["fork"], "blades": ["more"], "skeletons": ["legion"], "golem": ["titan"], "totem": ["pair"],
	"bow": ["pierce", "split"], "fire": ["wide", "split"], "storm": ["pierce"],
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
	"split": {"name": "Split Shot", "text": "+1 projectile per shot", "max": 2},
	"barbs": {"name": "Barbed Snare", "text": "Snare explodes when it ends", "max": 1},
	"crush": {"name": "Crushing Leap", "text": "Leap landing deals double damage", "max": 1},
	"fury": {"name": "Endless Fury", "text": "Rage lasts 2 seconds longer", "max": 2},
	"legion": {"name": "Larger Legion", "text": "Raise Dead brings 1 more skeleton", "max": 3},
	"titan": {"name": "Heavy Golem", "text": "Golem hits 50% harder", "max": 2},
	"pair": {"name": "Second Totem", "text": "Ember Totem places one more totem", "max": 1},
	"fork": {"name": "Forked Lightning", "text": "Chain Lightning hits 2 more enemies", "max": 2},
	"more": {"name": "Extra Blade", "text": "+1 Phantom Blade", "max": 2},
	"after": {"name": "Aftershock", "text": "Earthquake hits a second time", "max": 1},
}

const MAX_EQUIPPED := 2
const UNIQUES := {
	"tempo": {"name": "Widow's Tempo", "text": "Attack 40% faster, deal 20% less damage"},
	"glass": {"name": "Glass Crown", "text": "+60% damage, max HP is halved"},
	"lantern": {"name": "Grave Lantern", "text": "Slain enemies have a 20% chance to explode"},
	"debt": {"name": "Pilgrim's Debt", "text": "The skill in slot 1 recharges twice as fast, the others 25% slower"},
	"coil": {"name": "Stormcoil", "text": "Attacks have a 25% chance to strike 3 enemies with lightning"},
	"breath": {"name": "Last Breath", "text": "Once per run, survive death with 40% HP and blast everything near"},
	"oath": {"name": "Twin Oath", "text": "Special attacks happen twice"},
	"bonecrown": {"name": "Bone Crown", "text": "Raise Dead brings 3 more skeletons, your own attacks deal 40% less"},
	"still": {"name": "Still Heart", "text": "+80% damage while standing still, 15% less while moving"},
}
