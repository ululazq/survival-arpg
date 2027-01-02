extends RefCounted
## Heroes, upgrades and unique items. The rules that use them are in sim.gd.

## Freedom rule: a hero only brings a trait, base stats and a start on the tree.
## A build is a weapon for the basic attack, two passive skills, and five pieces of equipment with sockets.
## Any socket holds an active skill or a support. A support changes every skill it fits in the same piece.
## One skill is the main skill and works by itself. The others have a button, or a trigger in their piece that casts them all in turn.
## Auras need neither: they burn all the time and lock spirit for it, or HP if the build asks for that.
const Elements = preload("res://scripts/elements.gd")

const HEROES := {
	"reaver": {"name": "Bloodreaver", "sector": 0, "hp": 150.0, "speed": 200.0, "mods": {"armor": 0.12},
		"build": {"weapon": "axe", "lead": "weapon", "passives": ["thirst", "hunter"], "links": {
			"weapon": ["cleave", "heavy", "leech", "bloodburst", "crits", "wider"], "armor": ["quake", "onkill", "wider", "heavy", "knock", "opener"],
			"helmet": ["offering", "wider", "openveins", "crits"], "gloves": ["rend", "openveins", "critd", "crits"], "shoes": ["leap", "wider", "knock", "heavy"]}},
		"text": "Up to 60% more damage and 30% speed as HP drops. Takes 12% less damage. At half HP or less each kill heals 1% of max HP."},
	"dancer": {"name": "Blade Dancer", "sector": 1, "hp": 115.0, "speed": 210.0,
		"build": {"weapon": "sword", "lead": "weapon", "passives": ["echoing", "stone"], "links": {
			"weapon": ["flicker", "leech", "crits", "critd", "wider", "echo"], "armor": ["rain", "oncrit", "critd", "wider", "shock", "heavy"],
			"helmet": ["blades", "wider", "crits", "heavy"], "gloves": ["throw", "back", "multi", "critd"], "shoes": ["dash", "swift", "", ""]}},
		"text": "Pressing a skill makes your next main hit deal triple damage."},
	"monk": {"name": "Iron Palm", "sector": 2, "hp": 125.0, "speed": 215.0,
		"build": {"weapon": "fists", "lead": "weapon", "passives": ["echoing", "venom"], "links": {
			"weapon": ["palm", "swift", "echo", "shock", "conduct", "wider"], "armor": ["star", "rhythm", "shock", "wider", "heavy", "crits"],
			"helmet": ["tempest", "conduct", "wider", "heavy"], "gloves": ["hammer", "multi", "heavy", "crits"], "shoes": ["roll", "swift", "", ""]}},
		"text": "The main skill has a 15% chance to add a palm strike. Every 10th use always does."},
	"sniper": {"name": "Far Eye", "sector": 3, "hp": 100.0, "speed": 212.0,
		"build": {"weapon": "bow", "lead": "weapon", "passives": ["glacier", "chill"], "links": {
			"weapon": ["barrage", "faster", "multi", "rite_cold", "brittle", "pierce"], "armor": ["spear", "oncrit", "multi", "brittle", "faster", "critd"],
			"helmet": ["nova", "frost", "wider", "heavy"], "gloves": ["blizzard", "wider", "frost", "heavy"], "shoes": ["roll", "swift", "", ""]}},
		"text": "Up to 60% more damage the farther the target is."},
	"sage": {"name": "Cinder Sage", "sector": 4, "hp": 105.0, "speed": 205.0,
		"build": {"weapon": "fire", "lead": "weapon", "passives": ["trail", "crown"], "links": {
			"weapon": ["fireball", "slower", "wider", "ignite", "agony", "fork"], "armor": ["nova", "onmove", "wider", "frost", "swift", "heavy"],
			"helmet": ["meteor", "wider", "ignite", "heavy"], "gloves": ["flame", "wider", "ignite", "agony"], "shoes": ["blink", "swift", "", ""]}},
		"text": "Every hit burns for 45% of its damage over 3 seconds."},
	"oath": {"name": "Oathguard", "sector": 5, "hp": 145.0, "speed": 198.0,
		"build": {"weapon": "sword", "lead": "weapon", "passives": ["stone", "crown"], "links": {
			"weapon": ["lance", "wider", "heavy", "frost", "ignite", "opener"], "armor": ["ward", "onhurt", "wider", "heavy", "frost", "knock"],
			"helmet": ["quake", "wider", "heavy", "knock"], "gloves": ["v_stone", "warm", "", ""], "shoes": ["dash", "swift", "", ""]}},
		"text": "Take 20% less damage. Being hit releases a shockwave."},
	"binder": {"name": "Gravebinder", "sector": 6, "hp": 110.0, "speed": 205.0,
		"build": {"weapon": "fire", "lead": "weapon", "passives": ["grave", "wisp"], "links": {
			"weapon": ["skeletons", "swarm", "frenzy", "rite_poison", "spread", "toxin"], "armor": ["cloud", "onkill", "wider", "spread", "quickvenom", "toxin"],
			"helmet": ["golem", "frenzy", "heavy", "wider"], "gloves": ["totem", "swarm", "frenzy", "wider"], "shoes": ["blink", "swift", "", ""]}},
		"text": "Minions deal 25% more damage, and you keep one more skeleton. Every 6th kill raises one for 12 seconds. Every 3 seconds one of them takes a hit for you and falls."},
	"witch": {"name": "Thornwitch", "sector": 3, "hp": 108.0, "speed": 206.0, "mods": {"thrift": 0.25, "hex": 0.15},
		"build": {"weapon": "fire", "lead": "weapon", "passives": ["chill", "omens"], "links": {
			"weapon": ["souls", "multi", "wither", "deepcold", "frost", "heavy"], "armor": ["h_frail", "lamplight", "h_lead", "wider", "thrift", ""],
			"helmet": ["v_cold", "lamplight", "warm", ""], "gloves": ["corpse", "wider", "phantom", "heavy"], "shoes": ["blink", "swift", "reserve", ""]}},
		"text": "All auras and hexes lock 25% less, and hexes are 15% stronger."},
	"crow": {"name": "Crow Knight", "sector": 1, "hp": 120.0, "speed": 208.0,
		"build": {"weapon": "sword", "lead": "weapon", "passives": ["conductor", "stone"], "links": {
			"weapon": ["rend", "crits", "critd", "swift", "frenzyblood", "wider"], "armor": ["stormbrand", "oncrit", "tempest", "wider", "shock", "heavy"],
			"helmet": ["spear", "oncrit", "critd", "multi"], "gloves": ["v_eye", "lamplight", "", ""], "shoes": ["vault", "swift", "multi", "reserve"]}},
		"text": "Triggered skills are cast at 85% power instead of 60%."},
	"alchemist": {"name": "Rot Alchemist", "sector": 2, "hp": 112.0, "speed": 210.0, "mods": {"burn": 0.4},
		"build": {"weapon": "fire", "lead": "weapon", "passives": ["venom", "vigor"], "links": {
			"weapon": ["caustic", "toxin", "agony", "multi", "wither", "spread"], "armor": ["pods", "auto", "wider", "toxin", "weakblood", "heavy"],
			"helmet": ["v_rot", "lamplight", "", ""], "gloves": ["stormbrand", "rite_poison", "wider", "agony"], "shoes": ["roll", "swift", "", ""]}},
		"text": "Burning, bleeding and poison are 40% stronger. Every fifth enemy that dies poisoned leaves a cloud."},
	"anchorite": {"name": "The Anchorite", "sector": 5, "hp": 118.0, "speed": 200.0, "mods": {"shield": 40.0},
		"build": {"weapon": "axe", "lead": "weapon", "passives": ["vigor", "stone"], "links": {
			"weapon": ["molten", "soulleech", "wider", "heavy", "bulwark", "ignite"], "armor": ["quake", "onbreak", "wider", "heavy", "knock", "ignite"],
			"helmet": ["v_pale", "lamplight", "", ""], "gloves": ["shell", "swift", "drawnout", ""], "shoes": ["charge", "wider", "swift", ""]}},
		"text": "40 soul shield from the start. It refills 2 seconds sooner, and bursts when it breaks."},
	"crier": {"name": "Bell Crier", "sector": 0, "hp": 135.0, "speed": 200.0,
		"build": {"weapon": "axe", "lead": "weapon", "passives": ["thirst", "kin"], "links": {
			"weapon": ["cleave", "wider", "farhand", "third", "heavy", "crits"], "armor": ["c_war", "quickcry", "longcry", "bloodcry", "wider", ""],
			"helmet": ["c_dead", "quickcry", "longcry", "wider"], "gloves": ["v_phys", "lamplight", "devotion", ""], "shoes": ["leap", "wider", "knock", "heavy"]}},
		"text": "Every shout also strikes everything that hears it. Shouts recharge 25% faster."},
}

const BASE_DAMAGE := 14.0
## The weapon only decides the basic attack, which fills the time between skills. Supports never touch it.
## arc > 0 is melee (half angle in radians), otherwise it fires projectiles.
const WEAPONS := {
	"sword": {"name": "Sword", "mult": 0.5, "rate": 0.6, "range": 130.0, "arc": 1.15, "tags": ["attack", "phys"], "text": "Wide cuts in front of you. Physical."},
	"axe": {"name": "Great Axe", "mult": 0.72, "rate": 1.05, "range": 125.0, "arc": 4.0, "tags": ["attack", "phys"], "text": "Slow swings that hit all around you. Physical."},
	"fists": {"name": "Fists", "mult": 0.32, "rate": 0.32, "range": 108.0, "arc": 1.3, "tags": ["attack", "phys"], "text": "Very fast and short. Physical."},
	"bow": {"name": "Crossbow", "mult": 0.42, "rate": 0.48, "range": 390.0, "arc": 0.0, "tags": ["attack", "phys", "proj"], "text": "Quick bolts from far away. Physical projectile."},
	"fire": {"name": "Fire Staff", "mult": 0.55, "rate": 0.75, "range": 360.0, "arc": 0.0, "tags": ["attack", "fire", "proj"], "text": "Small fireballs that explode. Fire projectile."},
}

## Skills in the main slot: weaker per use than from a button, but they never stop.
## "kinds" decide which supports work with them.
const MAINS := {
	"cleave": {"rate": 0.95, "mult": 1.5, "range": 135.0, "arc": 4.0, "kinds": ["melee", "area", "use"], "tags": ["attack", "phys"], "text": "One heavy swing hits everything around you. Physical attack, melee."},
	"palm": {"rate": 0.42, "mult": 0.85, "range": 125.0, "arc": 1.3, "kinds": ["melee", "area", "use"], "tags": ["attack", "light"], "text": "Rapid palm strikes throw lightning into the enemies in front of you. Lightning attack, melee."},
	"barrage": {"rate": 0.62, "mult": 0.55, "range": 390.0, "kinds": ["proj", "use"], "tags": ["attack", "phys", "proj"], "text": "Three arrows at once in a narrow fan. Physical attack, projectile."},
	"fireball": {"rate": 0.72, "mult": 1.25, "range": 360.0, "kinds": ["proj", "area", "use"], "tags": ["skill", "fire", "proj"], "text": "A ball of fire that explodes where it hits. Fire projectile."},
	"meteor": {"rate": 1.05, "mult": 2.1, "range": 400.0, "kinds": ["area", "use"], "tags": ["skill", "fire"], "text": "Calls small meteors on the thickest crowd. Fire."},
	"star": {"rate": 0.8, "mult": 1.6, "range": 400.0, "kinds": ["area", "use"], "tags": ["skill", "light"], "text": "Stars keep falling on the thickest crowd. Lightning."},
	"nova": {"rate": 0.95, "mult": 1.7, "range": 210.0, "kinds": ["area", "use"], "tags": ["skill", "cold"], "text": "Ice bursts around you and holds enemies for a moment. Cold."},
	"quake": {"rate": 1.05, "mult": 1.9, "range": 210.0, "kinds": ["area", "use"], "tags": ["skill", "phys"], "text": "The ground around you breaks again and again. Physical."},
	"chain": {"rate": 0.65, "mult": 1.35, "range": 400.0, "kinds": ["use"], "tags": ["skill", "light"], "text": "Lightning jumps between 5 enemies. Lightning."},
	"storm": {"rate": 0.62, "mult": 0.8, "range": 330.0, "kinds": ["proj", "use"], "tags": ["skill", "phys", "proj"], "text": "Bolts fly out in 6 directions. Physical projectiles."},
	"cyclone": {"rate": 0.3, "mult": 0.5, "range": 230.0, "kinds": ["area"], "tags": ["skill", "phys"], "text": "You spin whenever enemies are near. Physical."},
	"blades": {"rate": 0.4, "mult": 0.55, "range": 260.0, "kinds": ["area"], "tags": ["skill", "phys"], "text": "Swords circle you whenever enemies are near. Physical."},
	"snare": {"rate": 1.5, "mult": 0.42, "range": 380.0, "kinds": ["area", "use"], "tags": ["skill", "phys"], "text": "Drags crowds together and cuts them, over and over. Physical."},
	"flicker": {"rate": 0.42, "mult": 1.2, "range": 330.0, "kinds": ["melee", "area", "use"], "tags": ["attack", "phys"], "text": "You vanish and strike beside a random enemy, again and again. Physical attack, melee."},
	"throw": {"rate": 0.85, "mult": 1.25, "range": 330.0, "kinds": ["proj", "use"], "tags": ["attack", "phys", "proj"], "text": "A spinning axe cuts through everything and flies back. Physical attack, projectile."},
	"orb": {"rate": 1.5, "mult": 0.85, "range": 330.0, "kinds": ["proj", "use"], "tags": ["skill", "cold", "proj"], "text": "A slow orb of ice throws shards in all directions. Cold projectile."},
	"lance": {"rate": 1.0, "mult": 2.0, "range": 390.0, "kinds": ["area", "use"], "tags": ["skill", "fire"], "text": "A line of sunfire burns everything on it at once. Fire."},
	"rain": {"rate": 0.75, "mult": 1.05, "range": 350.0, "kinds": ["area", "use"], "tags": ["skill", "phys"], "text": "Three swords fall on enemies near you. Physical."},
	"spikes": {"rate": 0.8, "mult": 1.3, "range": 330.0, "kinds": ["area", "use"], "tags": ["skill", "phys"], "text": "Bone spikes break out of the ground in a line. Physical."},
	"flame": {"rate": 0.3, "mult": 0.48, "range": 235.0, "kinds": ["area"], "tags": ["skill", "fire"], "text": "You breathe fire at whatever is near. Fire."},
	"mines": {"rate": 0.75, "mult": 2.2, "range": 480.0, "kinds": ["area", "use"], "tags": ["skill", "fire"], "text": "Keeps laying mines around you. They explode when touched. Fire."},
	"ball": {"rate": 1.35, "mult": 0.75, "range": 330.0, "kinds": ["proj", "use"], "tags": ["skill", "light", "proj"], "text": "A slow ball of lightning strikes everything it passes. Lightning projectile."},
	"souls": {"rate": 0.75, "mult": 0.85, "range": 400.0, "kinds": ["proj", "use"], "tags": ["skill", "cold", "proj"], "text": "Three lost souls hunt enemies on their own. Cold projectiles."},
	"hammer": {"rate": 0.7, "mult": 1.15, "range": 260.0, "kinds": ["proj", "use"], "tags": ["skill", "phys", "proj"], "text": "A hammer spirals out around you. Physical projectile."},
	"cloud": {"rate": 1.2, "mult": 0.4, "range": 380.0, "kinds": ["area", "use"], "tags": ["skill", "poison"], "text": "Clouds of plague gather on crowds and poison them. Poison."},
	"spear": {"rate": 0.8, "mult": 1.35, "range": 390.0, "kinds": ["proj", "use"], "tags": ["skill", "cold", "proj"], "text": "A spear of ice flies through everything on its way. Cold projectile."},
	"blizzard": {"rate": 1.2, "mult": 0.36, "range": 380.0, "kinds": ["area", "use"], "tags": ["skill", "cold"], "text": "Snowstorms gather on crowds and wear them down. Cold."},
	"spark": {"rate": 0.75, "mult": 0.5, "range": 330.0, "kinds": ["proj", "use"], "tags": ["skill", "light", "proj"], "text": "Three sparks wander over the ground and strike again and again. Lightning projectiles."},
	"tempest": {"rate": 0.7, "mult": 0.95, "range": 380.0, "kinds": ["area", "use"], "tags": ["skill", "light"], "text": "Lightning strikes three enemies near you. Lightning."},
	"viper": {"rate": 0.5, "mult": 1.0, "range": 155.0, "arc": 1.0, "kinds": ["melee", "area", "use"], "tags": ["attack", "poison"], "text": "Quick venomous stabs in front of you. Poison attack, melee."},
	"caustic": {"rate": 0.8, "mult": 0.95, "range": 360.0, "kinds": ["proj", "area", "use"], "tags": ["skill", "poison", "proj"], "text": "A flask bursts where it hits and leaves a poisonous cloud. Poison projectile."},
	"pods": {"rate": 1.0, "mult": 1.05, "range": 390.0, "kinds": ["area", "use"], "tags": ["skill", "poison"], "text": "Three rotten pods land in a crowd, swell and burst. Poison."},
	"rend": {"rate": 0.75, "mult": 1.05, "range": 150.0, "arc": 1.35, "kinds": ["melee", "area", "use"], "tags": ["attack", "phys"], "text": "Tearing cuts that always make enemies bleed. Physical attack, melee."},
	"skeletons": {"rate": 1.4, "mult": 0.7, "range": 520.0, "kinds": ["minion"], "tags": ["minion", "phys"], "text": "Keeps up to 5 skeletons fighting for you. What they strike is slowed. Minion."},
	"totem": {"rate": 2.5, "mult": 1.3, "range": 480.0, "kinds": ["minion", "proj", "area"], "tags": ["minion", "fire"], "text": "Keeps a totem throwing fireballs near you. Minion, fire projectiles."},
	"molten": {"rate": 0.62, "mult": 0.95, "range": 130.0, "arc": 1.3, "kinds": ["melee", "area", "use"], "tags": ["attack", "fire"], "text": "Each swing knocks two burning embers loose that burst around the enemy. Fire attack, melee."},
	"corpse": {"rate": 0.75, "mult": 1.35, "range": 380.0, "kinds": ["area", "use"], "tags": ["skill", "phys"], "text": "Up to three places where enemies just died burst open. Physical."},
	"stormbrand": {"rate": 1.3, "mult": 0.62, "range": 380.0, "kinds": ["area", "use"], "tags": ["skill", "light"], "text": "Brands an enemy. Lightning strikes it again and again, then the brand jumps on. Lightning."},
}

## A support changes every skill it fits in the same piece of equipment. "need" is the kind of skill it works with:
## "" fits every skill that deals damage, "any" every skill, "lead" only the main skill, "cast" only the others.
## Triggers ("trigger": true) take the button away and cast the skill at 60% power when something happens.
const SUPPORTS := {
	"swift": {"name": "Swift Use", "need": "any", "text": "Used or recharged 30% faster, 10% less damage."},
	"heavy": {"name": "Heavy Hand", "need": "", "text": "40% more damage, used or recharged 17% slower."},
	"echo": {"name": "Spell Echo", "need": "use", "text": "Every use repeats once at 45% power."},
	"crits": {"name": "Keen Edge", "need": "", "text": "+20% critical chance."},
	"critd": {"name": "Cruel Edge", "need": "", "text": "+90% critical damage."},
	"ignite": {"name": "Kindle", "need": "", "text": "Hits burn for 50% of their damage over 3 seconds."},
	"frost": {"name": "Hoarfrost", "need": "", "text": "Hits have a 15% chance to freeze for 1 second."},
	"shock": {"name": "Static", "need": "", "text": "Hits have a 25% chance to shock. Shocked enemies take 25% more damage."},
	"leech": {"name": "Life Leech", "need": "", "text": "Each hit heals 0.6 HP, up to 6 per second."},
	"cull": {"name": "Culling", "need": "", "text": "Kills enemies left below 18% HP. Works on bosses below 6%."},
	"faster": {"name": "Faster Projectiles", "need": "proj", "text": "Projectiles fly 60% faster and deal 20% more damage."},
	"slower": {"name": "Slower Projectiles", "need": "proj", "text": "Projectiles fly 40% slower, are larger and deal 35% more damage."},
	"multi": {"name": "Volley", "need": "proj", "text": "2 more projectiles, 25% less damage."},
	"pierce": {"name": "Pierce", "need": "proj", "text": "Projectiles pass through 3 more enemies."},
	"fork": {"name": "Fork", "need": "proj", "text": "Projectiles split in two at their first hit."},
	"ricochet": {"name": "Ricochet", "need": "proj", "text": "Projectiles jump to 2 more enemies."},
	"back": {"name": "Return", "need": "proj", "text": "Projectiles turn round at the end and fly back."},
	"spirit": {"name": "Spirit Blade", "need": "melee", "text": "Each swing also throws a piercing blade at 50% power. Projectile supports work on it."},
	"wider": {"name": "Wide Reach", "need": "area", "text": "35% larger area."},
	"focused": {"name": "Focused Force", "need": "area", "text": "40% more damage, 25% smaller area."},
	"swarm": {"name": "Swarm", "need": "minion", "text": "2 more skeletons, or 1 more totem."},
	"frenzy": {"name": "Feral Minions", "need": "minion", "text": "Minions attack 40% faster."},
	"oncrit": {"name": "Cast on Critical", "need": "cast", "trigger": true, "text": "Cast when another of your skills lands a critical hit. No button."},
	"onkill": {"name": "Cast on Kill", "need": "cast", "trigger": true, "text": "Cast after every 10th kill. No button."},
	"onhurt": {"name": "Cast when Hurt", "need": "cast", "trigger": true, "text": "Cast when you take a hit. No button."},
	"onmove": {"name": "Cast on Step", "need": "cast", "trigger": true, "text": "Cast when you use a movement skill. No button."},
	"rhythm": {"name": "Cast on Rhythm", "need": "cast", "trigger": true, "text": "Cast on every 6th use of the main skill. No button."},
	"onstill": {"name": "Cast at Rest", "need": "cast", "trigger": true, "text": "Cast again and again while you stand still. No button."},
	"close": {"name": "Close Quarters", "need": "", "text": "45% more damage to enemies near you, 15% less to the rest."},
	"far": {"name": "Long Shot", "need": "", "text": "Up to 50% more damage the farther the enemy is."},
	"opener": {"name": "First Blood", "need": "", "text": "Enemies that are still unhurt take 80% more damage."},
	"agony": {"name": "Lasting Agony", "need": "", "text": "Burning, bleeding and poison from this skill are 80% stronger."},
	"arcing": {"name": "Arcing Hits", "need": "", "text": "Hits have a 25% chance to arc to another enemy for 60%."},
	"finish": {"name": "Final Spark", "need": "", "text": "Enemies slain by it have a 25% chance to explode."},
	"tax": {"name": "Blood Tax", "need": "use", "text": "50% more damage, but each use costs HP: 1 for the main skill, 2 when triggered, 8 from a button."},
	"pace": {"name": "Rising Pace", "need": "lead", "text": "Each use makes the next 3% faster, up to 36%. Lost after 2 seconds without one."},
	"knock": {"name": "Heavy Impact", "need": "area", "text": "15% more damage, and enemies are thrown much farther."},
	"seek": {"name": "Seeking", "need": "proj", "text": "Projectiles turn toward enemies, 10% less damage."},
	"rite_fire": {"name": "Rite of Fire", "need": "", "text": "The skill deals fire damage, 15% more, and keeps the bonuses of its old element."},
	"rite_cold": {"name": "Rite of Frost", "need": "", "text": "The skill deals cold damage, 15% more, and keeps the bonuses of its old element."},
	"rite_light": {"name": "Rite of Storms", "need": "", "text": "The skill deals lightning damage, 15% more, and keeps the bonuses of its old element."},
	"rite_poison": {"name": "Rite of Venom", "need": "", "text": "The skill deals poison damage, 15% more, and keeps the bonuses of its old element."},
	"rite_phys": {"name": "Rite of Iron", "need": "", "text": "The skill deals physical damage, 15% more, and keeps the bonuses of its old element."},
	"spread": {"name": "Contagion", "need": "", "text": "Enemies that die pass their burning, bleeding and half of their poison on to 3 others."},
	"bloodburst": {"name": "Blood Burst", "need": "", "text": "Enemies that die bleeding explode for 20% of their max HP."},
	"openveins": {"name": "Open Veins", "need": "", "text": "Hits always make enemies bleed, and bleeding is 60% stronger."},
	"toxin": {"name": "Toxin", "need": "", "text": "Hits also add 35% of their damage as poison."},
	"quickvenom": {"name": "Quick Venom", "need": "", "text": "The skill poisons 40% harder, and all your poison works twice as fast."},
	"conduct": {"name": "Conduction", "need": "", "text": "Hits on shocked enemies arc to another one for 60%. Shocked bosses take 20% more."},
	"brittle": {"name": "Brittle Bones", "need": "", "text": "+25% critical chance against slowed or frozen enemies."},
	"devotion": {"name": "Devotion", "need": "aura", "text": "The aura is 40% stronger and locks 40% more."},
	"thrift": {"name": "Trimmed Wick", "need": "aura", "text": "The aura locks 35% less, but is 15% weaker."},
	"soulbound": {"name": "Soul Bound", "need": "aura", "text": "The aura locks soul shield instead of spirit."},
	"bloodwick": {"name": "Blood Wick", "need": "aura", "text": "The aura locks HP instead of spirit."},
	"lastlight": {"name": "Last Light", "need": "aura", "text": "The aura is 50% stronger while you have half of your max HP or less."},
	"warm": {"name": "Warm Candle", "need": "aura", "text": "Heals 2 HP per second while the aura burns."},
	"shared": {"name": "Shared Vigil", "need": "aura", "text": "While the aura burns, your minions deal 15% more damage."},
	"longcry": {"name": "Long Breath", "need": "cry", "text": "The shout lasts 60% longer, or strengthens 3 more uses."},
	"hexhand": {"name": "Carried Hex", "need": "hex", "text": "Hexes in this piece lock nothing. Hits of the other skills in it put them on enemies for 4 seconds, 20% weaker."},
	"mounting": {"name": "Mounting Wrath", "need": "lead", "text": "6% more damage for each second the skill keeps working, up to 48%. Lost after a second without a use."},
	"shade": {"name": "Lingering Shade", "need": "shade", "text": "Every 6 seconds the main skill leaves a shade behind that uses it too for 4 seconds, at 60% power. Other skills are repeated once by the shade."},
	"hoard": {"name": "Hoarded Strikes", "need": "use", "text": "While the skill is ready but unused, it stores a strike every 1.2 seconds, up to 4. The next use releases them at 45% power each."},
	"lamplight": {"name": "Lamplight", "need": "aura", "grows": true, "text": "Auras in this piece lock 12% less, and 1% less again for each level of this support."},
	"mentor": {"name": "Old Master", "need": "every", "grows": true, "text": "Skills in this piece count as 4 levels higher, and 1 more for every 4 levels of this support."},
	"auto": {"name": "Cast by Habit", "need": "cast", "trigger": true, "text": "Cast by itself whenever it is ready and enemies are near. Rests half as long again as with other triggers. No button."},
	"onflow": {"name": "Cast in Flow", "need": "cast", "trigger": true, "text": "Cast again and again once your main skill has worked for a second without a rest. No button."},
	"onbreak": {"name": "Cast on Broken Shield", "need": "cast", "trigger": true, "text": "Cast when your soul shield breaks. No button."},
	"reserve": {"name": "Held in Reserve", "need": "button", "text": "The skill can be used a second time at once. That second use takes half again as long to return."},
	"ring": {"name": "Ring of Shots", "need": "proj", "text": "4 more projectiles, and all of them fly out in a circle. 30% less damage."},
	"purist": {"name": "Pure Iron", "need": "iron", "text": "35% more damage. Only for physical skills that no rite has changed."},
	"steady": {"name": "Steady Hand", "need": "", "text": "45% more damage, but never a critical hit."},
	"clean": {"name": "Clean Blow", "need": "", "text": "40% more damage, but hits never burn, bleed, poison, freeze or shock."},
	"whole": {"name": "Unscarred", "need": "", "text": "30% more damage while your HP is full."},
	"deepcold": {"name": "Deep Cold", "need": "", "text": "35% more damage to slowed or frozen enemies."},
	"frenzyblood": {"name": "Blood Frenzy", "need": "", "text": "40% more damage to bleeding enemies."},
	"fuel": {"name": "Fuel", "need": "", "text": "35% more damage to burning enemies."},
	"weakblood": {"name": "Thin Blood", "need": "", "text": "35% more damage to poisoned enemies."},
	"third": {"name": "Third Blow", "need": "use", "text": "Every third use deals 120% more damage."},
	"restless": {"name": "Restless Element", "need": "restless", "text": "20% more damage. Each use turns to the next element: fire, cold, lightning. Keeps the bonuses of its old element."},
	"bulwark": {"name": "Bulwark", "need": "melee", "text": "After a hit you take 15% less damage for 3 seconds."},
	"surge": {"name": "Surge", "need": "other", "text": "After each cast your main skill and basic attack are 20% faster for 4 seconds."},
	"hobble": {"name": "Hobble", "need": "", "text": "Enemies hit move 45% slower for 2 seconds."},
	"wither": {"name": "Withering Touch", "need": "", "text": "Each hit makes the enemy take 2% more damage from everything, up to 24%. Lasts 4 seconds."},
	"legionfire": {"name": "Burning Legion", "need": "minion", "text": "Your minions set enemies beside them on fire."},
	"phantom": {"name": "Phantoms", "need": "", "text": "Enemies slain by the skill have an 8% chance to rise as your skeletons."},
	"soulleech": {"name": "Soul Leech", "need": "", "text": "Each hit fills 0.8 soul shield, up to 8 per second."},
	"robber": {"name": "Grave Robbing", "need": "", "text": "Enemies slain by the skill drop items 60% more often."},
	"vow": {"name": "Lone Vow", "need": "aura", "text": "The aura locks nothing, but no other aura or hex may burn."},
	"quickcry": {"name": "Quick Breath", "need": "cry", "text": "The shout recharges 40% faster."},
	"bloodcry": {"name": "Tearing Cry", "need": "cry", "text": "Enemies that hear the shout bleed."},
	"farhand": {"name": "Far Hand", "need": "farhand", "text": "Each blow also strikes 2 enemies out of reach."},
	"dice": {"name": "Grave Dice", "need": "", "text": "Each hit deals between 50% and 190% of its damage."},
	"breach": {"name": "Breach", "need": "", "text": "10% more damage, and nothing resists the element of the skill."},
	"grim": {"name": "Grim Minions", "need": "minion", "text": "Minions deal 35% more damage."},
	"longdead": {"name": "Long Dead", "need": "minion", "text": "Minions stay 60% longer."},
	"drawnout": {"name": "Drawn Out", "need": "long", "text": "The skill lasts 50% longer."},
}

const MOVES := ["dash", "roll", "blink", "leap", "charge", "ghost", "hook", "vault", "swap"]

static func main_info(id: String) -> Dictionary:
	var out: Dictionary = MAINS[id].duplicate()
	out.name = SKILLS[id].name
	out.arc = out.get("arc", 0.0)
	return out

static func mains() -> Dictionary:
	var out := {}
	for id in MAINS:
		out[id] = main_info(id)
	return out

static func moves() -> Dictionary:
	var out := {}
	for id in MOVES:
		out[id] = SKILLS[id]
	return out

## Sockets of each piece of equipment, the skill included.
const LINKS := {"weapon": 6, "armor": 6, "helmet": 4, "gloves": 4, "shoes": 4}
## Open from the start. The first 14 tree points open one more each, in this order.
const OPEN := {"weapon": 5, "armor": 2, "helmet": 1, "gloves": 1, "shoes": 1}
const OPENING := ["armor", "shoes", "weapon", "helmet", "gloves", "armor", "helmet", "gloves", "shoes", "armor", "helmet", "gloves", "shoes", "armor"]
const BUTTONS := 3 # skills with a button of their own, besides the main skill

static func sockets(points: int) -> Dictionary:
	var out := OPEN.duplicate()
	for i in mini(points, OPENING.size()):
		out[OPENING[i]] += 1
	return out

## How many points a closed socket needs. at counts from 0.
static func opens_at(place: String, at: int) -> int:
	var have: int = OPEN[place]
	for i in OPENING.size():
		if OPENING[i] == place:
			have += 1
			if have > at:
				return i + 1
	return 0

## The sockets of a build that are open already.
static func opened(links: Dictionary, points: int) -> Dictionary:
	var out := {}
	var open := sockets(points)
	for place in LINKS:
		out[place] = links[place].slice(0, open[place])
	return out

## Builds from before v0.11 had one main skill with four supports, a movement skill and a second skill.
static func linked(old: Dictionary, hero_links: Dictionary) -> Dictionary:
	var out := {}
	for place in LINKS:
		out[place] = []
	var supports: Array = old.get("supports", [])
	var casts := supports.filter(func(id): return SUPPORTS[id].has("trigger"))
	out.weapon = [old.main] + supports.filter(func(id): return not SUPPORTS[id].has("trigger"))
	var second: String = old.get("second", hero_links.armor[0])
	out.armor = [second if second != old.main else ""] + casts.slice(0, 1)
	out.shoes = [old.get("move", hero_links.shoes[0])]
	for place in LINKS:
		while out[place].size() < LINKS[place]:
			out[place].append("")
	return out

## The main skill of a build. Saves from before v0.15 name the piece of equipment that holds it.
static func leading(b: Dictionary) -> String:
	var all := []
	for place in LINKS:
		all.append_array(b.links[place])
	var home: Array = b.links[b.lead] if LINKS.has(b.lead) else ([b.lead] if b.lead in all else [])
	for id in home + all:
		if MAINS.has(id):
			return id
	return ""

## The skills in the sockets of one piece, in their order, each with the supports that change it and the trigger that casts it.
static func read(row: Array, lead: String) -> Array:
	var out := []
	for i in row.size():
		if SKILLS.has(row[i]):
			var helped := row.filter(func(k): return SUPPORTS.has(k) and works(k, row[i], row, row[i] == lead))
			var casts := helped.filter(func(k): return SUPPORTS[k].has("trigger"))
			out.append({"id": row[i], "at": i, "lead": row[i] == lead, "supports": helped, "trigger": casts[0] if not casts.is_empty() else ""})
	return out

const KINDS := {"leap": ["area"], "charge": ["area"], "hook": ["area"], "vault": ["proj"], "ward": ["area"], "golem": ["minion", "area"], "decoy": ["area"], "offering": ["area"], "swap": ["area"]}
## Skills whose effect stays for a while. As the main skill only some of them do.
const LONG := ["flame", "banner", "hour", "cyclone", "storm", "blades", "ward", "rage", "tempest", "cloud", "blizzard", "snare", "shell", "stormbrand"]
const LONG_MAIN := ["cloud", "blizzard", "snare", "stormbrand"]

## Auras burn without a button. They lock spirit while they do: 200 points for each 1.0 of "lock".
## Blood Wax and Blood Wick make them lock that part of max HP instead.
## Those with a radius "r" are hexes: they weaken enemies around the hero instead of helping him.
const AURAS := {
	"v_fire": {"lock": 0.25}, "v_cold": {"lock": 0.25}, "v_light": {"lock": 0.25}, "v_poison": {"lock": 0.25}, "v_phys": {"lock": 0.25},
	"v_haste": {"lock": 0.25}, "v_eye": {"lock": 0.25}, "v_mind": {"lock": 0.2}, "v_bone": {"lock": 0.25},
	"v_stone": {"lock": 0.15}, "v_mend": {"lock": 0.15}, "v_pale": {"lock": 0.2},
	"h_frail": {"lock": 0.25, "r": 250.0}, "h_lead": {"lock": 0.15, "r": 250.0}, "h_bare": {"lock": 0.15, "r": 250.0}, "h_reap": {"lock": 0.2, "r": 230.0}, "h_eye": {"lock": 0.2, "r": 250.0},
	"v_mist": {"lock": 0.2}, "v_rot": {"lock": 0.25}, "v_pyre": {"lock": 0.15}, "w_ash": {"lock": 0.15}, "w_ice": {"lock": 0.15}, "w_storm": {"lock": 0.15}, "h_weak": {"lock": 0.2, "r": 250.0},
}
const CRIES := ["c_war", "c_iron", "c_dread", "c_dead"]
const SPIRIT := 100.0
const SPIRIT_COST := 200.0
const MOST_LOCKED := 0.9 # some life always stays free
const PALE := 45.0       # soul shield of the Vigil of the Pale

## Max HP and soul shield of a build. "whole" is the max HP before Hollow Vessel takes it.
static func body(base: float, mods: Dictionary, perks: Array) -> Dictionary:
	var whole := roundf(base * (1.0 + mods.get("hp", 0.0)) * (0.5 if "glass" in perks else 1.0) * (0.75 if "evade" in perks else 1.0) * (0.85 if "windrunner" in perks else 1.0))
	var shield: float = mods.get("shield", 0.0)
	if "hollow" in perks:
		return {"whole": whole, "hp": 1.0, "shield": shield + roundf(whole * 0.5)}
	return {"whole": whole, "hp": whole, "shield": shield}

static func spirit(mods: Dictionary, perks: Array) -> float:
	return 0.0 if "bloodwax" in perks else SPIRIT + mods.get("spirit", 0.0)

## The auras of a build in the order of the equipment. Each lights if enough is left for it.
## rows: [skill, supports that work, strength from levels, level of Lamplight], the last two may be missing. "from" says what it locks: points of "spirit", or a part of max "hp" or of the "soul" shield, or nothing because a "hit" carries it.
static func candles(rows: Array, life: Dictionary, mods: Dictionary, perks: Array) -> Array:
	var out := []
	var hollow := "hollow" in perks
	var left := {"spirit": spirit(mods, perks), "hp": MOST_LOCKED, "soul": MOST_LOCKED, "hit": 0.0}
	var alone := ""
	for row in rows:
		if alone == "" and AURAS.has(row[0]) and "vow" in row[1]:
			alone = row[0]
	for row in rows:
		if not AURAS.has(row[0]):
			continue
		var hex: bool = AURAS[row[0]].has("r")
		var lock: float = AURAS[row[0]].lock * (1.4 if "devotion" in row[1] else 1.0) * (0.65 if "thrift" in row[1] else 1.0) * (0.88 - 0.01 * (row[3] if row.size() > 3 else 1) if "lamplight" in row[1] else 1.0) * (1.0 - minf(0.5, mods.get("thrift", 0.0)))
		var from := "spirit"
		if "hexhand" in row[1]:
			from = "hit"
			lock = 0.0
		elif "soulbound" in row[1]:
			from = "soul"
			# The same amount that would be locked of HP.
			lock = lock * life.whole / life.shield if life.shield > 0.0 else 9.0
		elif "bloodwax" in perks or "bloodwick" in row[1]:
			# One HP cannot be locked, so Hollow Vessel gives of its shield.
			from = "soul" if hollow else "hp"
		else:
			lock = roundf(lock * SPIRIT_COST)
		if row[0] == alone and from != "hit":
			lock = 0.0
		var lit: bool = lock <= left[from] + 0.0001 and (alone in ["", row[0]] or from == "hit")
		if lit:
			left[from] -= lock
		var k: float = (1.0 + mods.get("hex" if hex else "aura", 0.0)) * (1.4 if "devotion" in row[1] else 1.0) * (0.85 if "thrift" in row[1] else 1.0) * (0.8 if from == "hit" else 1.0) * (row[2] if row.size() > 2 else 1.0)
		if "hexer" in perks:
			k *= 1.6 if hex else 0.7
		out.append({"id": row[0], "supports": row[1], "lock": lock, "from": from, "lit": lit, "hex": hex, "k": k})
	var burning := out.filter(func(a): return a.lit and a.from != "hit")
	if "lonewick" in perks and burning.size() == 1:
		burning[0].k *= 2.0
	return out

static func kinds(skill: String, supports: Array) -> Array:
	if AURAS.has(skill):
		return ["aura", "wide"] if AURAS[skill].has("r") else ["aura"]
	if skill in CRIES:
		return ["none", "cry", "wide"]
	var out: Array = MAINS[skill].kinds.duplicate() if MAINS.has(skill) else KINDS.get(skill, ["none"]).duplicate()
	if "melee" in out and "spirit" in supports:
		out.append("proj")
	return out

## The element of a skill, "" if it deals no damage of its own.
static func element(id: String) -> String:
	return Elements.of(MAINS[id].tags) if MAINS.has(id) else {"ward": "cold", "decoy": "fire", "offering": "phys", "golem": "phys", "leap": "phys", "charge": "phys", "hook": "phys", "vault": "phys", "swap": "phys"}.get(id, "")

## Whether a support does anything for this skill. supports is what else sits in the same piece of equipment, skills too.
## Only one rite can turn a skill, only into an element it does not have, and only the first trigger counts.
static func works(support: String, skill: String, supports: Array, lead := true) -> bool:
	if skill == "":
		return false
	if support == "mentor":
		return true
	var have := kinds(skill, supports)
	if support == "wider" and "wide" in have:
		return true
	if support == "hexhand":
		# It joins a hex to a skill that hits, so it needs both.
		var is_hex := func(k): return AURAS.has(k) and AURAS[k].has("r")
		return supports.any(func(k): return element(k) != "") if is_hex.call(skill) else element(skill) != "" and supports.any(is_hex)
	if AURAS.has(skill):
		return SUPPORTS[support].need == "aura"
	if Elements.RITES.has(support):
		var own := element(skill)
		return own != "" and Elements.RITES[support] != own and Elements.turned(own, supports) in ["", Elements.RITES[support]]
	var need: String = SUPPORTS[support].need
	if need == "cast":
		var first: Array = supports.filter(func(id): return SUPPORTS.has(id) and SUPPORTS[id].has("trigger"))
		return not lead and not skill in MOVES and (first.is_empty() or first[0] == support)
	match need:
		"any": return true
		"other": return not lead
		"button": return not lead and not supports.any(func(id): return SUPPORTS.has(id) and SUPPORTS[id].has("trigger") and works(id, skill, supports, lead))
		"long": return skill in (LONG_MAIN if lead else LONG)
		"iron": return element(skill) == "phys" and not _turned(supports, skill)
		"restless": return "use" in have and element(skill) != "" and not _turned(supports, skill, false)
		"farhand": return "melee" in have and skill != "flicker"
		"lead": return lead
		"shade": return "use" in have and skill != "flicker"
		"": return not "none" in have
	return need in have

## Whether a rite, or Restless Element, changes the element of a skill.
static func _turned(supports: Array, skill: String, any := true) -> bool:
	return Elements.turned(element(skill), supports) != "" or (any and "restless" in supports and works("restless", skill, supports))

## Levels. A skill or support has its own from runs, up to 20, and items or Old Master may raise it further.
const TOP_LEVEL := 20
static func support_level(id: String, levels: Dictionary, mods: Dictionary) -> int:
	return levels.get(id, 1) + int(mods.get("lvl_sup", 0.0))

static func skill_level(id: String, place: String, supports: Array, levels: Dictionary, mods: Dictionary) -> int:
	var out: int = levels.get(id, 1) + int(mods.get("lvl_" + place, 0.0))
	if "mentor" in supports:
		out += 4 + support_level("mentor", levels, mods) / 4
	return out

## Damage of a skill, or strength of an aura, from its level, the levels of its supports and items that strengthen its piece.
static func growth(id: String, place: String, supports: Array, levels: Dictionary, mods: Dictionary) -> float:
	var out: float = 1.0 + (0.01 if AURAS.has(id) else 0.025) * (skill_level(id, place, supports, levels, mods) - 1) + mods.get("pow_" + place, 0.0) * (0.5 if AURAS.has(id) else 1.0)
	for s in supports:
		out += 0.005 * (support_level(s, levels, mods) - 1)
	return out

## What one more level does, for the menu.
static func level_text(id: String) -> String:
	if SUPPORTS.has(id):
		return "" if SUPPORTS[id].has("grows") else "Each level: 0.5% more damage or strength for the skills it changes."
	if AURAS.has(id):
		return "Each level: 1% stronger."
	return "Each level: 1.5% faster recharge." if element(id) == "" else ("Each level: 2.5% more damage." if MAINS.has(id) else "Each level: 2.5% more damage, 1.5% faster recharge.")

const SKILLS := {
	"dash": {"name": "Dash", "cd": 3.0, "text": "Rush forward, untouchable for a moment."},
	"roll": {"name": "Roll", "cd": 2.5, "text": "A short dodge that recharges quickly."},
	"blink": {"name": "Blink", "cd": 4.0, "text": "Teleport forward through anything."},
	"leap": {"name": "Leap", "cd": 5.0, "text": "Jump and crash down on enemies. Physical."},
	"charge": {"name": "Charge", "cd": 4.5, "text": "Run through a crowd and throw it aside. Physical."},
	"ghost": {"name": "Ghost Walk", "cd": 7.0, "text": "For 1.6 seconds nothing touches you and you move 50% faster."},
	"hook": {"name": "Grave Hook", "cd": 4.5, "text": "Pull yourself to the closest enemy and stun everything there."},
	"vault": {"name": "Vault", "cd": 3.5, "text": "Leap back and throw 7 knives ahead. Physical projectiles."},
	"cleave": {"name": "Great Cleave", "cd": 5.0, "text": "A huge swing cuts everything around you. Physical attack."},
	"palm": {"name": "Thunder Palm", "cd": 6.0, "text": "Three thunderclaps run ahead of you. Lightning."},
	"barrage": {"name": "Barrage", "cd": 6.0, "text": "Nine arrows in a wide fan. Physical projectiles."},
	"fireball": {"name": "Fireball", "cd": 6.0, "text": "One giant ball of fire. Fire projectile."},
	"flicker": {"name": "Flicker Strike", "cd": 8.0, "text": "Vanish and strike 8 times beside random enemies. Physical."},
	"throw": {"name": "Axe Throw", "cd": 6.0, "text": "Three spinning axes fly out and come back. Physical projectiles."},
	"orb": {"name": "Frozen Orb", "cd": 8.0, "text": "A large orb of ice drifts ahead and throws shards. Cold projectile."},
	"lance": {"name": "Sun Lance", "cd": 6.0, "text": "A wide line of sunfire burns everything on it. Fire."},
	"rain": {"name": "Blade Rain", "cd": 9.0, "text": "14 swords fall on enemies near you. Physical."},
	"cyclone": {"name": "Cyclone", "cd": 9.0, "text": "Spin for 3 seconds while moving. Physical."},
	"blades": {"name": "Phantom Blades", "cd": 11.0, "text": "Swords circle you for 6 seconds. Physical."},
	"quake": {"name": "Earthquake", "cd": 8.0, "text": "Shatter the ground and stun. Physical."},
	"storm": {"name": "Bolt Storm", "cd": 9.0, "text": "Spray bolts in every direction. Physical projectiles."},
	"snare": {"name": "Snare", "cd": 8.0, "text": "Drag a crowd together and cut it. Physical."},
	"meteor": {"name": "Meteor", "cd": 8.0, "text": "A heavy strike after a short delay. Fire."},
	"nova": {"name": "Frost Nova", "cd": 10.0, "text": "Freeze everything near you, and near your orbs and spears of ice. Cold."},
	"star": {"name": "Starfall", "cd": 7.0, "text": "A star strikes the thickest crowd. Lightning."},
	"chain": {"name": "Chain Lightning", "cd": 6.0, "text": "Jumps between 6 enemies. Lightning."},
	"ward": {"name": "Wind Ward", "cd": 11.0, "text": "For 4 seconds take 60% less damage and push enemies back. Cold."},
	"skeletons": {"name": "Raise Dead", "cd": 12.0, "text": "Four skeletons fight for you for 14 seconds and slow what they strike. Minion."},
	"golem": {"name": "Grave Golem", "cd": 16.0, "text": "A golem draws enemies to itself for 20 seconds. Minion."},
	"totem": {"name": "Ember Totem", "cd": 9.0, "text": "A totem throws fireballs for 9 seconds. Minion, fire."},
	"rage": {"name": "Rage", "cd": 12.0, "text": "Attack 70% faster and take 40% less damage for 4 seconds."},
	"spikes": {"name": "Bone Spikes", "cd": 7.0, "text": "Three long rows of bone spikes. Physical."},
	"flame": {"name": "Flame Breath", "cd": 9.0, "text": "Breathe fire for 3 seconds. Fire."},
	"mines": {"name": "Ember Mines", "cd": 8.0, "text": "Lay 7 mines around you. Fire."},
	"ball": {"name": "Ball Lightning", "cd": 8.0, "text": "A large ball of lightning drifts ahead. Lightning projectile."},
	"souls": {"name": "Lost Souls", "cd": 8.0, "text": "10 souls hunt enemies on their own. Cold projectiles."},
	"hammer": {"name": "Spiral Hammers", "cd": 7.0, "text": "4 hammers spiral out around you. Physical projectiles."},
	"cloud": {"name": "Plague Cloud", "cd": 10.0, "text": "A large cloud poisons a crowd for 6 seconds. Poison."},
	"spear": {"name": "Ice Spear", "cd": 6.0, "text": "Three spears of ice fly through everything. Cold projectiles."},
	"blizzard": {"name": "Blizzard", "cd": 9.0, "text": "A snowstorm rages over a crowd for 6 seconds. Cold."},
	"spark": {"name": "Wandering Sparks", "cd": 7.0, "text": "8 sparks wander over the ground and strike again and again. Lightning projectiles."},
	"tempest": {"name": "Thunder Storm", "cd": 9.0, "text": "For 5 seconds lightning strikes enemies near you. Lightning."},
	"viper": {"name": "Viper Fangs", "cd": 5.0, "text": "Four venomous bites ahead of you. Poison."},
	"caustic": {"name": "Caustic Flask", "cd": 6.0, "text": "Three flasks burst and leave poisonous clouds. Poison projectiles."},
	"pods": {"name": "Rot Pods", "cd": 8.0, "text": "7 pods land in a crowd, swell and burst. Poison."},
	"rend": {"name": "Rend", "cd": 5.0, "text": "Two wide cuts that make everything ahead of you bleed. Physical."},
	"banner": {"name": "War Banner", "cd": 13.0, "text": "Plant a banner for 8 seconds. Near it you deal 35% more damage."},
	"hour": {"name": "Dead Hour", "cd": 15.0, "text": "For 4 seconds enemies, their shots and bosses move at less than half speed."},
	"decoy": {"name": "Scarecrow", "cd": 11.0, "text": "Enemies attack it for 5 seconds. Then it explodes. Fire."},
	"offering": {"name": "Blood Offering", "cd": 6.0, "text": "Pay 15% of the HP you have left to blast everything near you. Physical."},
	"c_war": {"name": "War Cry", "cd": 10.0, "text": "For 6 seconds you deal 4% more damage for each enemy near you, up to 40%. Bosses and minibosses count as ten."},
	"c_iron": {"name": "Cry of Iron", "cd": 11.0, "text": "For 6 seconds you take 3% less damage for each enemy near you, up to 30%. Each also heals 1% of your HP and soul shield."},
	"c_dread": {"name": "Cry of Dread", "cd": 9.0, "text": "Enemies near you are thrown back and freeze in fear for a second. The next 6 uses of your main skill deal 50% more damage."},
	"v_fire": {"name": "Vigil of Embers", "text": "You deal 22% more fire damage, and burning is 25% stronger."},
	"v_cold": {"name": "Vigil of Frost", "text": "You deal 22% more cold damage, and cold hits freeze almost twice as often."},
	"v_light": {"name": "Vigil of Storms", "text": "You deal 22% more lightning damage, and lightning hits shock more often."},
	"v_poison": {"name": "Vigil of Venom", "text": "You deal 22% more poison damage, and poison hits poison 25% harder."},
	"v_phys": {"name": "Vigil of Iron", "text": "You deal 22% more physical damage, and physical hits cause bleeding twice as often."},
	"v_haste": {"name": "Vigil of Haste", "text": "Main skill and basic attack are 18% faster, and you move 8% faster."},
	"v_eye": {"name": "Vigil of the Eye", "text": "+12% critical chance and +40% critical damage."},
	"v_mind": {"name": "Vigil of the Mind", "text": "Skills with a button and triggers recharge 25% faster."},
	"v_bone": {"name": "Vigil of Bones", "text": "Minions deal 35% more damage and attack 15% faster."},
	"v_stone": {"name": "Vigil of Stone", "text": "You take 22% less damage."},
	"v_mend": {"name": "Vigil of Mending", "text": "Heals 2 HP per second."},
	"v_pale": {"name": "Vigil of the Pale", "text": "+45 soul shield."},
	"h_frail": {"name": "Hex of Frailty", "text": "Enemies near you take 18% more damage."},
	"h_lead": {"name": "Hex of Lead", "text": "Enemies near you move 30% slower, bosses 15%."},
	"h_bare": {"name": "Hex of Bone", "text": "Enemies near you lose their resistance, and their weakness counts double."},
	"h_reap": {"name": "Hex of Reaping", "text": "Enemies near you die when a hit leaves them below 12% HP, minibosses below 4%. Bosses resist it."},
	"h_eye": {"name": "Hex of the Eye", "text": "+12% critical chance and +40% critical damage against enemies near you."},
	"molten": {"name": "Ember Fists", "cd": 6.0, "text": "A burning blow, and 6 embers burst around it. Fire attack."},
	"corpse": {"name": "Open the Graves", "cd": 6.0, "text": "Up to 8 places where enemies just died burst open. Physical."},
	"stormbrand": {"name": "Storm Brand", "cd": 8.0, "text": "Brands 3 enemies for 6 seconds. Lightning strikes each again and again, and the brand jumps on when its bearer dies. Lightning."},
	"shell": {"name": "Bone Shell", "cd": 11.0, "text": "For 6 seconds a shell takes the next hits: 25 damage and a quarter of your max HP."},
	"swap": {"name": "Body Swap", "cd": 4.5, "text": "Jump to where an enemy near you just died, or a short way ahead. Both places burst. Physical."},
	"c_dead": {"name": "Cry of the Dead", "cd": 11.0, "text": "One skeleton rises for every 2 enemies that hear it, up to 5, and fights for you for 10 seconds."},
	"v_mist": {"name": "Vigil of Mist", "text": "You dodge 10% of all hits."},
	"v_rot": {"name": "Vigil of Rot", "text": "Burning, bleeding and poison are 28% stronger."},
	"v_pyre": {"name": "Living Pyre", "text": "Enemies near you burn all the time. You lose 1% of your max HP per second, but never the last of it. Fire."},
	"w_ash": {"name": "Ash Herald", "text": "Slain enemies that burn have a 40% chance to explode. Fire."},
	"w_ice": {"name": "Ice Herald", "text": "Slain enemies that are slowed or frozen have a 40% chance to burst into ice. Cold."},
	"w_storm": {"name": "Storm Herald", "text": "Slain enemies that are shocked have a 60% chance to call lightning on 2 others. Lightning."},
	"h_weak": {"name": "Hex of Weakness", "text": "While enemies are near you, you take 14% less damage."},
}

## Passive skills work on their own. A build holds two of them.
const PASSIVES := {
	"venom": {"name": "Venom Edge", "text": "Your main skill also adds 40% of its damage as poison."},
	"thirst": {"name": "Blood Thirst", "text": "Every enemy your main skill hits heals 0.5 HP, up to 5 per second."},
	"echoing": {"name": "Echoing Blows", "text": "The main skill has a 20% chance to recharge at once."},
	"hunter": {"name": "Killing Pace", "text": "Each kill adds 1% damage, up to 40%. Lost after 3 seconds without a kill."},
	"trail": {"name": "Ember Trail", "text": "Moving leaves burning ground behind you. Fire."},
	"chill": {"name": "Grave Chill", "text": "Enemies near you move 35% slower."},
	"crown": {"name": "Storm Crown", "text": "Every 2.5 seconds lightning strikes 3 enemies. Lightning."},
	"stone": {"name": "Stone Skin", "text": "Blocks one hit completely every 8 seconds."},
	"wisp": {"name": "Will-o'-Wisp", "text": "A wisp follows you and shoots nearby enemies. Minion, lightning."},
	"grave": {"name": "Open Grave", "text": "Slain enemies have a 12% chance to rise as your skeleton. Minion."},
	"rime": {"name": "Rime Guard", "text": "Being hit freezes enemies near you for 1.5 seconds, at most every 3 seconds. Cold."},
	"orbit": {"name": "Skull Orbit", "text": "Three skulls circle you and strike what they touch. Physical."},
	"pulse": {"name": "Winter Pulse", "text": "Every 4 seconds a wave of cold leaves you. Cold."},
	"fortune": {"name": "Grave Luck", "text": "Choose from four upgrades instead of three."},
	"vigor": {"name": "Second Wind", "text": "After 4 seconds without a hit, heal 2% of max HP per second."},
	"overkill": {"name": "Overkill", "text": "Damage beyond what kills an enemy strikes the one next to it."},
	"glacier": {"name": "Glacier", "text": "Frozen enemies burst into ice when they die and hit those near them. Cold."},
	"conductor": {"name": "Living Conductor", "text": "Shocked enemies strike 2 others with lightning when they die. Lightning."},
	"bloodscent": {"name": "Scent of Blood", "text": "Enemies that die bleeding heal you for 1 HP."},
	"omens": {"name": "Five Omens", "text": "Each different element that hit an enemy in the last 4 seconds adds 12% damage against it."},
	"kin": {"name": "Kinship", "text": "Each minion gives you 2% more damage and 2% less damage taken, for up to 10."},
}

## Extra upgrades offered during a run when the build contains the matching piece.
const BUILD_UPS := {
	"dash": ["ghost"], "cyclone": ["drag"], "star": ["twin"], "nova": ["shatter"], "meteor": ["rain"], "snare": ["barbs"],
	"leap": ["crush"], "rage": ["fury"], "quake": ["after"], "chain": ["fork"], "blades": ["more"], "skeletons": ["legion"], "golem": ["titan"], "totem": ["pair"],
	"barrage": ["pierce", "split"], "fireball": ["wide", "split"], "storm": ["pierce"],
	"flicker": ["after_image"], "lance": ["prism"], "rain": ["hail"], "orb": ["split"], "throw": ["split"],
	"souls": ["split"], "ball": ["split"], "hammer": ["split"], "mines": ["cluster"], "cloud": ["linger"], "flame": ["bellows"], "spikes": ["longer"],
	"spear": ["split"], "spark": ["split"], "caustic": ["split", "linger"], "blizzard": ["linger"], "pods": ["brood"], "tempest": ["wrath"],
}

const SHARED_UPS := ["blade", "hands", "reach", "echo", "blood", "vital", "boots", "focus", "magnet"]
const UPGRADES := {
	"blade": {"name": "Heavy Blows", "text": "+20% damage", "max": 6},
	"hands": {"name": "Quick Hands", "text": "Main skill and basic attack 12% faster", "max": 6},
	"reach": {"name": "Long Reach", "text": "Main skill and basic attack reach 15% farther", "max": 4},
	"echo": {"name": "Echo", "text": "Every 5th use of the main skill is stronger. Needs 1 fewer use", "max": 3},
	"blood": {"name": "Blood Price", "text": "Heal 1 HP every 4 kills", "max": 3},
	"vital": {"name": "Iron Heart", "text": "+25 max HP, heal 40", "max": 5},
	"vessel": {"name": "Deeper Vessel", "text": "+20 soul shield", "max": 5},
	"boots": {"name": "Light Boots", "text": "+8% move speed", "max": 4},
	"focus": {"name": "Clear Mind", "text": "Skills recharge 12% faster", "max": 5},
	"magnet": {"name": "Soul Magnet", "text": "+50% pickup range", "max": 3},
	"twin": {"name": "Twin Stars", "text": "Starfall strikes a second time", "max": 1},
	"ghost": {"name": "Burning Step", "text": "Dash explodes where it ends", "max": 1},
	"drag": {"name": "Undertow", "text": "Cyclone pulls enemies in", "max": 1},
	"wide": {"name": "Wildfire", "text": "Fireballs explode 30% wider", "max": 3},
	"shatter": {"name": "Shatter", "text": "Frozen enemies take 60% more damage", "max": 1},
	"rain": {"name": "Meteor Rain", "text": "Meteor brings 2 smaller ones", "max": 2},
	"pierce": {"name": "Piercing Bolts", "text": "Projectiles pass through 1 more enemy", "max": 3},
	"split": {"name": "Split Shot", "text": "+1 projectile per shot", "max": 2},
	"barbs": {"name": "Barbed Snare", "text": "Snare explodes when it ends", "max": 1},
	"crush": {"name": "Crushing Leap", "text": "Leap landing deals double damage", "max": 1},
	"fury": {"name": "Endless Fury", "text": "Rage lasts 2 seconds longer", "max": 2},
	"legion": {"name": "Larger Legion", "text": "1 more skeleton", "max": 3},
	"titan": {"name": "Heavy Golem", "text": "Golem hits 50% harder", "max": 2},
	"pair": {"name": "Second Totem", "text": "Ember Totem places one more totem", "max": 1},
	"fork": {"name": "Forked Lightning", "text": "Chain Lightning hits 2 more enemies", "max": 2},
	"more": {"name": "Extra Blade", "text": "+1 Phantom Blade", "max": 2},
	"after_image": {"name": "Afterimage", "text": "Flicker Strike also cuts where you came from", "max": 1},
	"prism": {"name": "Second Sun", "text": "Sun Lance also burns behind you", "max": 1},
	"hail": {"name": "Hail of Swords", "text": "Blade Rain drops 2 more swords", "max": 2},
	"after": {"name": "Aftershock", "text": "Earthquake hits a second time", "max": 1},
	"cluster": {"name": "Cluster Mines", "text": "Ember Mines lays 2 more mines", "max": 2},
	"linger": {"name": "Lingering Clouds", "text": "Clouds and snowstorms last 40% longer", "max": 2},
	"bellows": {"name": "Bellows", "text": "Flame Breath reaches 25% farther", "max": 2},
	"brood": {"name": "Large Brood", "text": "Rot Pods drops 1 more pod", "max": 2},
	"wrath": {"name": "Wrath", "text": "Thunder Storm strikes 1 more enemy", "max": 2},
	"longer": {"name": "Deep Roots", "text": "Bone Spikes run 2 spikes farther", "max": 2},
}

## Bosses use their moves in this order. Moves are functions in sim.gd.
const BOSSES := {
	"keeper": {"name": "The Gravekeeper", "weak": "fire", "strong": "cold", "pronoun": "He", "hp": 1.0, "r": 46.0, "speed": 85.0, "shy": false, "moves": ["slams", "charge", "ring"], "trials": ["anchors", "mourners"], "anchor": ["gravestone", "gravestones"]},
	"abbot": {"name": "The Ashen Abbot", "weak": "poison", "strong": "fire", "pronoun": "He", "hp": 1.0, "r": 38.0, "speed": 72.0, "shy": true, "moves": ["rows", "choir", "beams", "blink"], "trials": ["sanctuary", "memory"]},
	"ringer": {"name": "The Drowned Ringer", "weak": "light", "strong": "cold", "pronoun": "He", "hp": 1.05, "r": 44.0, "speed": 70.0, "shy": false, "moves": ["toll", "pools", "drag", "seekers"], "trials": ["bells", "flood"]},
	"huntress": {"name": "The Pale Huntress", "weak": "cold", "strong": "poison", "pronoun": "She", "hp": 0.95, "r": 34.0, "speed": 120.0, "shy": true, "moves": ["fans", "traps", "ambush", "hounds"], "trials": ["lanes", "tether"]},
	"plaguer": {"name": "The Plague Doctor", "weak": "fire", "strong": "poison", "pronoun": "He", "hp": 0.95, "r": 36.0, "speed": 82.0, "shy": true, "moves": ["pools", "rain", "traps", "seekers"], "trials": ["flood", "stars"]},
	"gaoler": {"name": "The Iron Gaoler", "weak": "light", "strong": "phys", "pronoun": "He", "hp": 1.15, "r": 46.0, "speed": 78.0, "shy": false, "moves": ["walls", "charge", "toll", "hounds"], "trials": ["tether", "bells"]},
	"matron": {"name": "The Weeping Matron", "weak": "cold", "strong": "light", "pronoun": "She", "hp": 0.95, "r": 36.0, "speed": 76.0, "shy": true, "moves": ["seekers", "choir", "rain", "blink"], "trials": ["mourners", "stars"]},
	"duelist": {"name": "The Red Duelist", "weak": "poison", "strong": "phys", "pronoun": "She", "hp": 0.9, "r": 34.0, "speed": 128.0, "shy": false, "moves": ["ambush", "fans", "charge", "spiral"], "trials": ["still", "lanes"]},
	"colossus": {"name": "The Bone Colossus", "weak": "phys", "strong": "poison", "pronoun": "It", "hp": 1.35, "r": 62.0, "speed": 58.0, "shy": false, "moves": ["quakes", "slams", "walls", "ring"], "trials": ["anchors", "bands"], "anchor": ["ribcage", "ribs"]},
	"smith": {"name": "The Chain Smith", "weak": "cold", "strong": "fire", "pronoun": "He", "hp": 1.15, "r": 48.0, "speed": 80.0, "shy": false, "moves": ["quakes", "drag", "charge", "rows"], "trials": ["bands", "tether"]},
	"seer": {"name": "The Blind Astrologer", "weak": "phys", "strong": "light", "pronoun": "She", "hp": 0.95, "r": 36.0, "speed": 74.0, "shy": true, "moves": ["spiral", "beams", "rain", "blink"], "trials": ["stars", "memory"]},
	"king": {"name": "The Hollow King", "weak": "light", "strong": "phys", "pronoun": "He", "hp": 2.1, "r": 52.0, "speed": 80.0, "shy": false, "moves": ["charge", "toll", "slams"], "trials": ["memory", "still", "sanctuary"],
		"later": [["beams", "hounds", "spiral", "rows"], ["ambush", "toll", "walls", "beams", "quakes", "rain"]]},
}

## Each map has its own monsters, bosses and items. "after" lists the bosses that must fall first.
## A "duel" map has no horde: the bosses wait there, one after another.
const MAPS := {
	"graveyard": {"name": "The Graveyard", "bosses": ["keeper"], "enter": "Enter the graveyard", "after": [],
		"plan": {"shape": "streets", "long": 92, "density": 0.24, "solids": [["gravestone", 18.0, false, 0.9], ["gravemarker_A", 13.0, false], ["gravemarker_B", 13.0, false], ["tree_dead_medium", 13.0, true, 0.9], ["coffin", 34.0, false, 0.75], ["post_skull", 11.0, false, 0.8]]},
		"text": "Fast skeletons, walking bombs and a keeper who charges through everything.",
		"drops": ["tempo", "glass", "lantern", "debt", "coil", "breath", "oath", "bonecrown", "still", "ballast"]},
	"abbey": {"name": "The Ashen Abbey", "bosses": ["abbot"], "enter": "Enter the abbey", "after": ["graveyard"],
		"plan": {"shape": "halls", "cols": 5, "pillars": true, "density": 0.09, "solids": [["hall_pillar", 26.0, true, 0.8], ["bench", 25.0, false, 0.9], ["hall_table_medium_broken", 30.0, false, 0.8], ["hall_column", 14.0, false]]},
		"text": "Shields that must be flanked, healers and callers that hide behind the crowd. The Abbot is hard to hurt while his choir stands.",
		"drops": ["censer", "blindfold", "choir", "hand", "wick", "thorns", "bell", "rosary", "gavel"]},
	"crypt": {"name": "The Drowned Crypt", "bosses": ["ringer"], "enter": "Enter the crypt", "after": ["abbey"],
		"plan": {"shape": "isles", "parts": 7, "open": true, "density": 0.13, "solids": [["coffin_decorated", 34.0, false, 0.75], ["pillar", 18.0, true, 0.8], ["grave_B", 26.0, false, 0.8]]},
		"text": "The drowned leave foul water where they fall, and sirens send orbs that follow you. Slip through the gap in the Ringer's waves.",
		"drops": ["robe", "embalm", "eye", "winter", "longbow", "fang", "shroud", "frostbite"]},
	"wood": {"name": "The Gallows Wood", "bosses": ["huntress"], "enter": "Enter the wood", "after": ["village"],
		"plan": {"shape": "winding", "parts": 8, "density": 0.2, "solids": [["tree_dead_small", 13.0, true], ["tree_dead_medium", 13.0, true], ["tree_dead_large", 17.0, true, 0.85], ["post_skull", 11.0, false, 0.8]]},
		"text": "Stalkers aim before they shoot, and brutes break apart into runners. The Huntress never stands still.",
		"drops": ["harvest", "grip", "noose", "runaway", "moth", "tear", "claws", "antlers", "quill"]},
	"village": {"name": "Plague Village", "bosses": ["plaguer"], "enter": "Enter the village", "after": ["graveyard"],
		"plan": {"shape": "fork", "density": 0.18, "solids": [["hall_barrel_large", 25.0, false, 0.85], ["hall_crates_stacked", 31.0, false, 0.85], ["hall_keg", 25.0, false, 0.8], ["hall_bed_frame", 32.0, false, 0.75], ["pumpkin_orange_jackolantern", 22.0, false, 0.9]]},
		"text": "Two roads lead through the sick houses, and both are full of walking bombs. The Doctor poisons the ground faster than it dries.",
		"drops": ["mask", "satchel", "ratking", "chalice", "bandolier", "sickle"]},
	"gaol": {"name": "The Black Gaol", "bosses": ["gaoler"], "enter": "Enter the gaol", "after": ["abbey"],
		"plan": {"shape": "halls", "cols": 6, "density": 0.13, "solids": [["hall_pillar", 26.0, true, 0.8], ["hall_box_stacked", 34.0, true, 0.6], ["hall_barrel_small_stack", 24.0, false, 0.85], ["hall_bed_frame", 32.0, false, 0.75]]},
		"text": "Cell after cell, held by shields. The Gaoler sends walls of iron across the yard: find the opening.",
		"drops": ["shackles", "keys", "brand", "cantor", "whisper", "sack"]},
	"orchard": {"name": "The Weeping Orchard", "bosses": ["matron"], "enter": "Enter the orchard", "after": ["wood"],
		"plan": {"shape": "fork", "wide": 4.0, "density": 0.24, "solids": [["tree_pine_yellow_medium", 17.0, true, 0.7], ["tree_pine_orange_medium", 17.0, true, 0.7], ["tree_dead_small", 13.0, true], ["pumpkin_orange", 15.0, false]]},
		"text": "Trees in the way of every shot. The Matron never stands alone for long.",
		"drops": ["veil", "cradle", "thimble", "witchlamp", "puppet", "wax"]},
	"causeway": {"name": "The Broken Causeway", "bosses": ["duelist"], "enter": "Cross the causeway", "after": ["village"],
		"plan": {"shape": "winding", "parts": 9, "wide": 3.3, "open": true, "density": 0.1, "solids": [["hall_column", 14.0, false], ["fence_pillar_broken", 9.0, false], ["hall_barrel_large", 24.0, false, 0.8]]},
		"text": "A narrow road above nothing, and the fast ones love it. The Duelist is always closer than you think.",
		"drops": ["rapier", "sash", "spurs", "barefoot", "crowfeather", "moon"]},
	"ossuary": {"name": "The Ossuary", "bosses": ["colossus"], "enter": "Enter the ossuary", "after": ["crypt"],
		"plan": {"shape": "cave", "parts": 9, "density": 0.16, "solids": [["ribcage", 27.0, false, 1.9], ["skull", 24.0, false, 1.5], ["pillar", 18.0, true, 0.8], ["post_skull", 11.0, false, 0.8]]},
		"text": "Caves packed with bones that stand up again. The Colossus is slow, but the ground is not.",
		"drops": ["femur", "molar", "spine", "pall", "twodeaths", "patchwork"]},
	"forge": {"name": "The Cinder Forge", "bosses": ["smith"], "enter": "Enter the forge", "after": ["gaol"],
		"plan": {"shape": "spiral", "open": true, "density": 0.13, "solids": [["hall_pillar", 26.0, true, 0.8], ["hall_barrel_small_stack", 24.0, false, 0.85], ["hall_column", 14.0, false]]},
		"text": "One road winds around the furnace and ends inside it. The Smith pulls you in by the chain.",
		"drops": ["maul", "apron", "ember", "lastblood", "mirror"]},
	"observatory": {"name": "The Observatory", "bosses": ["seer"], "enter": "Enter the observatory", "after": ["causeway"],
		"plan": {"shape": "cave", "parts": 10, "open": true, "density": 0.12, "solids": [["hall_pillar_decorated", 26.0, true, 0.8], ["shrine", 17.0, true], ["hall_column", 14.0, false]]},
		"text": "Casters keep their distance here. The Astrologer cannot see you, but the stars can.",
		"drops": ["orrery", "monocle", "comet", "reliquary", "compass", "scholar"]},
	"pit": {"name": "The Bone Pit", "bosses": ["keeper", "abbot", "ringer", "huntress"], "duel": true, "enter": "Enter the pit", "after": ["wood", "crypt"],
		"plan": {"shape": "arena"},
		"text": "No horde. The first four bosses, one after another. You arrive with 20 upgrades.",
		"drops": ["knuckles", "signet", "twice", "horn"]},
	"night": {"name": "The Long Night", "bosses": ["plaguer", "gaoler", "duelist", "colossus", "smith", "seer"], "duel": true, "enter": "Face the night", "after": ["ossuary", "forge", "observatory", "orchard"],
		"plan": {"shape": "arena"},
		"text": "Six bosses, one after another, with no rest but the walk between them. You arrive with 20 upgrades.",
		"drops": ["hourglass", "candelabra", "epitaph", "rod", "names"]},
	"throne": {"name": "The Hollow Throne", "bosses": ["king"], "duel": true, "enter": "Face the king", "after": ["graveyard", "abbey", "crypt", "wood"],
		"plan": {"shape": "arena"},
		"text": "The final boss. Each level opens once the graveyard, abbey, crypt and wood are won on that level. Defeating him on level 10 opens levels 13 to 20 everywhere.",
		"drops": ["collar", "locket", "sparks", "hood", "bough"]},
	"bastion": {"name": "The Iron Bastion", "bosses": ["gaoler"], "enter": "Storm the bastion", "after": ["forge"],
		"plan": {"shape": "cross", "open": true, "density": 0.14, "solids": [["hall_pillar", 26.0, true, 0.8], ["hall_box_stacked", 34.0, true, 0.6], ["hall_barrel_small_stack", 24.0, false, 0.85], ["hall_column", 14.0, false]]},
		"text": "Four iron wings over burning slag. Guards hold the gates while the Gaoler waits in the keep.",
		"drops": ["shackles", "keys", "brand", "maul", "apron", "mirror"]},
	"belfry": {"name": "The Sunken Belfry", "bosses": ["ringer"], "enter": "Climb the belfry", "after": ["ossuary"],
		"plan": {"shape": "rings", "open": true, "density": 0.11, "solids": [["pillar", 18.0, true, 0.8], ["coffin_decorated", 34.0, false, 0.75], ["grave_B", 26.0, false, 0.8], ["post_skull", 11.0, false, 0.8]]},
		"text": "Ringed walkways above black water. The bell still tolls beneath the waves.",
		"drops": ["bell", "robe", "embalm", "winter", "frostbite", "rosary"]},
	"moor": {"name": "The Blighted Moor", "bosses": ["plaguer"], "enter": "Cross the moor", "after": ["orchard"],
		"plan": {"shape": "isles", "parts": 8, "open": true, "density": 0.15, "solids": [["tree_dead_small", 13.0, true], ["tree_dead_medium", 13.0, true], ["pumpkin_orange", 15.0, false], ["hall_barrel_large", 25.0, false, 0.85]]},
		"text": "Narrow bog islands where drowned rot and splitters spill across the mud.",
		"drops": ["mask", "satchel", "ratking", "chalice", "bandolier", "sickle"]},
	"spire": {"name": "The Fallen Spire", "bosses": ["seer"], "enter": "Ascend the spire", "after": ["observatory"],
		"plan": {"shape": "rings", "open": true, "density": 0.12, "solids": [["hall_pillar_decorated", 26.0, true, 0.8], ["shrine", 17.0, true], ["hall_column", 14.0, false]]},
		"text": "Broken star-rings hung over the night sky. Every angle opens you to spells.",
		"drops": ["orrery", "monocle", "comet", "reliquary", "compass", "scholar"]},
	"catacombs": {"name": "The Catacombs", "bosses": ["colossus"], "enter": "Enter the catacombs", "after": ["belfry"],
		"plan": {"shape": "cross", "density": 0.16, "solids": [["ribcage", 27.0, false, 1.9], ["skull", 24.0, false, 1.5], ["coffin_decorated", 34.0, false, 0.75], ["pillar", 18.0, true, 0.8]]},
		"text": "Four vaulted bone halls beneath the belfry. The Colossus guards the deepest pit.",
		"drops": ["femur", "molar", "spine", "pall", "twodeaths", "patchwork"]},
	"sanctum": {"name": "The Ashen Sanctum", "bosses": ["abbot", "matron", "seer"], "duel": true, "enter": "Enter the sanctum", "after": ["bastion", "belfry", "moor", "spire"],
		"plan": {"shape": "arena"},
		"text": "No horde. The Abbot, the Matron and the Astrologer wait together, one after another. You arrive with 20 upgrades.",
		"drops": ["candelabra", "epitaph", "rod", "names", "veil", "choir"]},
	"fen": {"name": "The Frozen Fen", "bosses": ["ringer"], "enter": "Enter the fen", "after": ["crypt"],
		"plan": {"shape": "isles", "parts": 8, "open": true, "density": 0.15, "solids": [["tree_dead_small", 13.0, true], ["tree_dead_medium", 13.0, true], ["pumpkin_orange", 15.0, false], ["hall_barrel_large", 25.0, false, 0.85]]},
		"text": "Frozen pools hide drowned corpses beneath the ice mist, and sirens drift across the bog. The Ringer tolls from beneath the frozen water.",
		"drops": ["robe", "embalm", "eye", "winter", "longbow", "fang", "shroud", "frostbite"]},
	"barrow": {"name": "The Barrow Downs", "bosses": ["keeper"], "enter": "Enter the barrow", "after": ["village"],
		"plan": {"shape": "fork", "density": 0.18, "solids": [["hall_barrel_large", 25.0, false, 0.85], ["hall_crates_stacked", 31.0, false, 0.85], ["hall_keg", 25.0, false, 0.8], ["hall_bed_frame", 32.0, false, 0.75], ["pumpkin_orange_jackolantern", 22.0, false, 0.9]]},
		"text": "Brutes break from the burial mounds, and bombers stumble through the grass. The Keeper charges across the open downs.",
		"drops": ["tempo", "glass", "lantern", "debt", "coil", "breath", "oath", "bonecrown", "still", "ballast"]},
	"thicket": {"name": "The Bramble Thicket", "bosses": ["huntress"], "enter": "Enter the thicket", "after": ["wood"],
		"plan": {"shape": "winding", "parts": 8, "density": 0.2, "solids": [["tree_dead_small", 13.0, true], ["tree_dead_medium", 13.0, true], ["tree_dead_large", 17.0, true, 0.85], ["post_skull", 11.0, false, 0.8]]},
		"text": "Thorn hedges twist into a maze with no straight path, and stalkers aim from the dark. The Huntress moves through the brambles faster than you.",
		"drops": ["harvest", "grip", "noose", "runaway", "moth", "tear", "claws", "antlers", "quill"]},
	"cinder": {"name": "The Cinder Wastes", "bosses": ["smith"], "enter": "Enter the cinder", "after": ["forge"],
		"plan": {"shape": "cross", "open": true, "density": 0.14, "solids": [["hall_pillar", 26.0, true, 0.8], ["hall_box_stacked", 34.0, true, 0.6], ["hall_barrel_small_stack", 24.0, false, 0.85], ["hall_column", 14.0, false]]},
		"text": "Burnt ruins glow with embers and falling ash, and zealots walk through the cinders. The Smith drags his chain across the wastes.",
		"drops": ["maul", "apron", "ember", "lastblood", "mirror"]},
	"maw": {"name": "The Maw", "bosses": ["colossus"], "enter": "Enter the maw", "after": ["catacombs"],
		"plan": {"shape": "cave", "parts": 9, "density": 0.16, "solids": [["ribcage", 27.0, false, 1.9], ["skull", 24.0, false, 1.5], ["pillar", 18.0, true, 0.8], ["post_skull", 11.0, false, 0.8]]},
		"text": "Deep bone caverns slope down into the dark, and splitters break from the walls. The Colossus waits where the bones are thickest.",
		"drops": ["femur", "molar", "spine", "pall", "twodeaths", "patchwork"]},
	"eclipse": {"name": "The Eclipse", "bosses": ["seer"], "enter": "Enter the eclipse", "after": ["spire"],
		"plan": {"shape": "rings", "open": true, "density": 0.12, "solids": [["hall_pillar_decorated", 26.0, true, 0.8], ["shrine", 17.0, true], ["hall_column", 14.0, false]]},
		"text": "A dark eclipse turns the sky to stars and silence, and sirens hurl orbs through the dark. The Seer reads your fate from the void above.",
		"drops": ["orrery", "monocle", "comet", "reliquary", "compass", "scholar"]},
	"chapel": {"name": "The Drowned Chapel", "bosses": ["plaguer"], "enter": "Enter the chapel", "after": ["barrow"],
		"plan": {"shape": "fork", "density": 0.16, "solids": [["hall_barrel_large", 25.0, false, 0.85], ["hall_crates_stacked", 31.0, false, 0.85], ["hall_keg", 25.0, false, 0.8], ["hall_bed_frame", 32.0, false, 0.75], ["pumpkin_orange_jackolantern", 22.0, false, 0.9]]},
		"text": "A chapel half-swallowed by the downs, its doors open to the bog. The Doctor's successor walks the aisles and poisons the floor faster than it dries.",
		"drops": ["tempo", "glass", "lantern", "debt", "coil", "breath", "oath", "bonecrown", "still", "ballast"]},
	"crown": {"name": "The Bramble Crown", "bosses": ["huntress"], "enter": "Enter the crown", "after": ["thicket"],
		"plan": {"shape": "winding", "parts": 9, "density": 0.2, "solids": [["tree_dead_small", 13.0, true], ["tree_dead_medium", 13.0, true], ["tree_dead_large", 17.0, true, 0.85], ["post_skull", 11.0, false, 0.8]]},
		"text": "The brambles weave into a crown above the thicket, and the Huntress wears it. Stalkers drop from the branches the moment you pass.",
		"drops": ["harvest", "grip", "noose", "runaway", "moth", "tear", "claws", "antlers", "quill"]},
	"deep": {"name": "The Cinder Deep", "bosses": ["smith"], "enter": "Enter the deep", "after": ["cinder"],
		"plan": {"shape": "cross", "open": true, "density": 0.14, "solids": [["hall_pillar", 26.0, true, 0.8], ["hall_box_stacked", 34.0, true, 0.6], ["hall_barrel_small_stack", 24.0, false, 0.85], ["hall_column", 14.0, false]]},
		"text": "Below the cinder wastes the forge tunnels deeper, and the Smith follows the chain down into the heat. The air burns the lungs.",
		"drops": ["maul", "apron", "ember", "lastblood", "mirror"]},
	"marrow": {"name": "The Marrow Deep", "bosses": ["colossus"], "enter": "Enter the marrow", "after": ["maw"],
		"plan": {"shape": "cave", "parts": 10, "density": 0.16, "solids": [["ribcage", 27.0, false, 1.9], ["skull", 24.0, false, 1.5], ["pillar", 18.0, true, 0.8], ["post_skull", 11.0, false, 0.8]]},
		"text": "The bone caverns run deeper than the maw, and the Colossus waits where the ribs are thickest. Splitters break from the walls below.",
		"drops": ["femur", "molar", "spine", "pall", "twodeaths", "patchwork"]},
	"terrace": {"name": "The Starfall Terrace", "bosses": ["seer"], "enter": "Enter the terrace", "after": ["eclipse"],
		"plan": {"shape": "rings", "open": true, "density": 0.12, "solids": [["hall_pillar_decorated", 26.0, true, 0.8], ["shrine", 17.0, true], ["hall_column", 14.0, false]]},
		"text": "Starfall has fallen in rings across the terrace, and the Seer reads the sky above you. Every angle opens you to spells.",
		"drops": ["orrery", "monocle", "comet", "reliquary", "compass", "scholar"]},
	"gauntlet": {"name": "The Last Gauntlet", "bosses": ["plaguer", "gaoler"], "duel": true, "enter": "Face the gauntlet", "after": ["sanctum"],
		"plan": {"shape": "arena"},
		"text": "No horde. The Plague Doctor and the Gaoler back to back, one after another. You arrive with 20 upgrades.",
		"drops": ["candelabra", "epitaph", "rod", "names", "shackles", "keys"]},
}

const MAX_LEVEL := 20
## Levels open one after another up to this one. The rest wait until the king falls on KING_LEVEL.
const FREE_LEVEL := 12
const KING_LEVEL := 10
## Five levels each. Every difficulty keeps the rules of the ones before it.
const TIERS := [
	{"name": "Dusk", "text": ""},
	{"name": "Midnight", "text": "Twice as many elites, and minibosses carry an elite power. Bosses hold two trials."},
	{"name": "Witching Hour", "text": "Elites have two powers, and minibosses come in pairs. Bosses become enraged at 60% HP and hold three trials."},
	{"name": "Last Night", "text": "All enemies are 12% faster, and bosses hardly pause."},
]

static func tier(map_level: int) -> int:
	return clampi((map_level - 1) / 5, 0, TIERS.size() - 1)

## Where each map stands on the way through all of them: column and row. The roads between come from "after".
const ATLAS := {
	"fen": Vector2(0, 1), "barrow": Vector2(0, 3), "thicket": Vector2(1, 0), "cinder": Vector2(1, 4),
	"graveyard": Vector2(0, 2), "abbey": Vector2(1, 1), "village": Vector2(1, 3),
	"gaol": Vector2(2, 0), "crypt": Vector2(2, 1), "pit": Vector2(2, 2), "wood": Vector2(2, 3), "causeway": Vector2(2, 4),
	"forge": Vector2(3, 0), "ossuary": Vector2(3, 1), "throne": Vector2(3, 2), "orchard": Vector2(3, 3), "observatory": Vector2(3, 4),
	"bastion": Vector2(4, 0), "belfry": Vector2(4, 1), "night": Vector2(4, 2), "moor": Vector2(4, 3), "spire": Vector2(4, 4),
	"maw": Vector2(5, 0), "catacombs": Vector2(5, 1), "sanctum": Vector2(5, 3), "eclipse": Vector2(5, 4),
	"chapel": Vector2(6, 0), "crown": Vector2(6, 1), "deep": Vector2(6, 2), "marrow": Vector2(6, 3), "terrace": Vector2(6, 4), "gauntlet": Vector2(5, 2),
}

## Whether one map comes somewhere before another.
static func leads_to(first: String, later: String) -> bool:
	return MAPS[later].after.any(func(k): return k == first or leads_to(first, k))

## Roads that end at a map. What another road already implies is left out.
static func roads(id: String) -> Array:
	return MAPS[id].after.filter(func(k): return not MAPS[id].after.any(func(o): return leads_to(k, o)))

## Minibosses of each map: the first comes after one minute, the second, an elite boss, after two.
## [monster kind in sim.gd, name, moves]
const CHIEFS := {
	"village": [[4, "The Lamplighter", ["scatter", "rush"]], [9, "Patient Zero", ["pool", "ring", "call"]]],
	"gaol": [[5, "Turnkey Morrow", ["slam", "rush"]], [8, "The Executioner", ["rush", "rush", "slam"]]],
	"orchard": [[6, "Granny Rot", ["pool", "call"]], [10, "The Bride", ["seek", "ring", "call"]]],
	"causeway": [[1, "The Toll Taker", ["rush", "ring"]], [11, "Captain Ashgrave", ["ring", "seek", "scatter"]]],
	"ossuary": [[12, "Marrowjaw", ["slam", "scatter"]], [3, "The Bonewright", ["call", "slam", "ring"]]],
	"forge": [[8, "Foreman Cinder", ["rush", "scatter"]], [5, "The Anvil", ["slam", "ring", "slam"]]],
	"observatory": [[2, "The Lens Grinder", ["ring", "seek"]], [7, "Keeper of Hours", ["scatter", "seek", "call"]]],
	"graveyard": [[3, "Old Mossback", ["slam", "call"]], [1, "The Grave Robber", ["rush", "scatter"]]],
	"abbey": [[7, "Sister Cinder", ["scatter", "call"]], [8, "The Flagellant", ["rush", "slam", "rush"]]],
	"crypt": [[9, "The Ferryman", ["pool", "slam"]], [10, "Mother of Tides", ["seek", "ring"]]],
	"wood": [[12, "The Hanged Giant", ["slam", "rush"]], [11, "The Pathless", ["ring", "scatter", "seek"]]],
	"bastion": [[5, "Warden Hallow", ["slam", "rush"]], [8, "The Gatebreaker", ["rush", "ring", "slam"]]],
	"belfry": [[10, "The Chime Keeper", ["seek", "ring"]], [9, "Bellringer Vane", ["pool", "slam", "seek"]]],
	"moor": [[9, "Bogwalker Geth", ["pool", "rush"]], [12, "The Reed Mother", ["call", "pool", "scatter"]]],
	"spire": [[2, "Starwatcher Orin", ["scatter", "seek"]], [10, "The Void Herald", ["ring", "seek", "call"]]],
	"catacombs": [[12, "Vaultkeeper Dain", ["slam", "call"]], [3, "The Ossified", ["slam", "ring", "scatter"]]],
	"fen": [[9, "Hoarfrost Gunnar", ["pool", "rush"]], [12, "Mother Hail", ["call", "pool", "scatter"]]],
	"barrow": [[4, "Moundwarden Bryce", ["scatter", "rush"]], [9, "The Barrow Wight", ["pool", "ring", "call"]]],
	"thicket": [[12, "Briarjaw", ["slam", "rush"]], [11, "The Thornbound", ["ring", "scatter", "seek"]]],
	"cinder": [[5, "Ashwarden Cole", ["slam", "rush"]], [8, "Cinderback", ["rush", "ring", "slam"]]],
	"maw": [[12, "Bonecarver Drek", ["slam", "scatter"]], [3, "The Marrowless", ["call", "slam", "ring"]]],
	"eclipse": [[2, "Eclipsewarden Nyx", ["scatter", "seek"]], [10, "The Starless", ["ring", "seek", "call"]]],
	"chapel": [[9, "Brother Mire", ["pool", "call"]], [4, "The Bellclapper", ["scatter", "rush"]]],
	"crown": [[12, "Briarheart", ["slam", "rush"]], [11, "The Thornsworn", ["ring", "scatter", "seek"]]],
	"deep": [[5, "Forgehand Drek", ["slam", "rush"]], [8, "The Slagborn", ["rush", "ring", "slam"]]],
	"marrow": [[12, "Marrowfang", ["slam", "scatter"]], [3, "The Splintered", ["call", "slam", "ring"]]],
	"terrace": [[2, "Lightspeaker Vael", ["scatter", "seek"]], [10, "The Voidchosen", ["ring", "seek", "call"]]],
}

const MAX_MAPS_BAG := 30
const MAP_MOD_COUNT := [1, 2, 2, 3, 4]
const MAP_REROLL := 5
const MAP_REFINE := 3
const MAP_DROP_LOSS := 0.35

## Modifiers carried by map items. Each changes how a run plays and lifts the chance of unique items and drops.
const MAP_MODS := {
	"swarming": {"name": "Swarming", "find": 0.25, "text": "35% more monsters appear on the map."},
	"empowered": {"name": "Crowned", "find": 0.30, "text": "Elites carry one more power."},
	"blighted": {"name": "Blighted Dead", "find": 0.25, "text": "Every 4th slain enemy leaves foul water for 2 seconds."},
	"parched": {"name": "Parched", "find": 0.35, "text": "Healing is halved."},
	"hasted": {"name": "Restless", "find": 0.25, "text": "Enemies move 20% faster and bosses pause less."},
	"armored": {"name": "Ironhide", "find": 0.25, "text": "Enemies take 20% less damage."},
	"cruel": {"name": "Merciless", "find": 0.30, "text": "Enemies deal 25% more damage."},
	"wealthy": {"name": "Gilded", "find": 0.20, "text": "Minibosses drop an extra item, but have 40% more HP."},
	"volatile_dead": {"name": "Unstable", "find": 0.30, "text": "Every 8th slain enemy blasts after a warning."},
	"trial_plus": {"name": "Tested", "find": 0.30, "text": "Bosses hold one more trial, up to three."},
}

static func roll_map(rng: RandomNumberGenerator, map_id: String, level: int, kind: int) -> Dictionary:
	var pool: Array = MAP_MODS.keys()
	var n: int = MAP_MOD_COUNT[clampi(kind, 0, MAP_MOD_COUNT.size() - 1)]
	var picked := []
	while picked.size() < n and not pool.is_empty():
		picked.append(pool.pop_at(rng.randi() % pool.size()))
	var rolls: Array = []
	for i in picked.size():
		rolls.append(0.8 + rng.randf() * 0.4) # 0.8 to 1.2 per mod
	return {"map": map_id, "level": clampi(level, 1, MAX_LEVEL), "kind": clampi(kind, 0, MAP_MOD_COUNT.size() - 1), "mods": picked, "rolls": rolls}

static func refine_map(rng: RandomNumberGenerator, item: Dictionary) -> Dictionary:
	var out := item.duplicate()
	var rolls: Array = []
	for i in out.mods.size():
		rolls.append(0.8 + rng.randf() * 0.4)
	out.rolls = rolls
	return out

static func map_find(mods: Array, atlas_mods := {}) -> float:
	var sum := 0.0
	for i in mods.size():
		if MAP_MODS.has(mods[i]):
			var base: float = MAP_MODS[mods[i]].find
			sum += base
	return sum * (1.0 + float(atlas_mods.get("mod_bonus", 0.0)))

static func map_find_rolls(mods: Array, rolls: Array, atlas_mods := {}) -> float:
	var sum := 0.0
	for i in mods.size():
		if MAP_MODS.has(mods[i]):
			var base: float = MAP_MODS[mods[i]].find
			var roll: float = rolls[i] if i < rolls.size() else 1.0
			sum += base * roll
	return sum * (1.0 + float(atlas_mods.get("mod_bonus", 0.0)))

static func map_sound(item) -> bool:
	if not (item is Dictionary) or not MAPS.has(item.get("map", "")):
		return false
	var mods = item.get("mods", [])
	if not (mods is Array) or mods.any(func(id): return not MAP_MODS.has(id)):
		return false
	return item.get("level", 0) is int and item.get("kind", -1) is int

const MAX_RANK := 5
## Chance of a unique item for each miniboss, elite boss and boss slain. Harder levels give 2% more of it for each level.
## The first win on a map always brings one. Maps where bosses come in a row give less for each.
const FINDS := {"mini": 0.06, "elite": 0.15, "boss": 0.3}
const FINDS_ROW := 0.11

## What makes an elite, and what it lends to a hero with the Belt of Borrowed Names. The rules are in sim.gd.
const ELITES := {
	"swift": {"name": "Swift", "gain": {"speed": 0.2}},
	"volatile": {"name": "Volatile", "gain": {}, "text": "Slain enemies have a 30% chance to explode"},
	"stout": {"name": "Stout", "gain": {"armor": 0.15}},
	"foul": {"name": "Foul", "gain": {"poison": 0.4, "burn": 0.3}},
	"icy": {"name": "Icy", "gain": {"cold": 0.4, "area": 0.15}},
	"stormlit": {"name": "Stormlit", "gain": {"light": 0.4, "crit": 0.1}},
	"fiery": {"name": "Fiery", "gain": {"fire": 0.4, "proj": 0.2}},
	"warding": {"name": "Warding", "gain": {"dodge": 0.15}},
	"mending": {"name": "Mending", "gain": {"regen": 5.0}},
	"calling": {"name": "Calling", "gain": {"minion": 0.5}, "text": "3 skeletons rise at once"},
	"savage": {"name": "Savage", "gain": {"dmg": 0.3}},
	"driving": {"name": "Driving", "gain": {"aspd": 0.25, "cdr": 0.2}},
}
## One item can be worn in each of these places.
const GEAR := {"weapon": "Weapon", "helmet": "Helmet", "armor": "Armor", "gloves": "Gloves", "belt": "Belt", "shoes": "Shoes", "necklace": "Necklace", "earring": "Earring", "ring": "Ring"}
## A unique weapon also sets the kind of the basic attack ("type"). "mods" are plain bonuses with the same names as in the tree.
const UNIQUES := {
	"oath": {"name": "Twin Oath", "slot": "weapon", "type": "sword", "mods": {"attack": 0.1}, "text": "The strong 5th use of your main skill happens twice."},
	"harvest": {"name": "Harvest Moon", "slot": "weapon", "type": "axe", "mods": {"phys": 0.1}, "text": "Every 3rd basic attack also throws a spinning axe."},
	"knuckles": {"name": "Saint's Knuckles", "slot": "weapon", "type": "fists", "mods": {"aspd": 0.08}, "text": "Every 5th basic attack sends out a shockwave."},
	"longbow": {"name": "The Long Goodbye", "slot": "weapon", "type": "bow", "mods": {"range": 0.1}, "text": "The basic attack fires 3 bolts that pass through enemies."},
	"bough": {"name": "Cinder Bough", "slot": "weapon", "type": "fire", "mods": {"fire": 0.15}, "text": "Exploding projectiles blast 40% wider and set enemies on fire."},
	"glass": {"name": "Glass Crown", "slot": "helmet", "text": "+60% damage, max HP is halved."},
	"bonecrown": {"name": "Bone Crown", "slot": "helmet", "text": "3 more skeletons, but attacks deal 40% less."},
	"blindfold": {"name": "Abbot's Blindfold", "slot": "helmet", "text": "+30% critical chance, but main skill and basic attack reach 30% less far."},
	"hood": {"name": "Hangman's Hood", "slot": "helmet", "text": "Enemies below 35% HP take 50% more damage."},
	"still": {"name": "Still Heart", "slot": "armor", "text": "+80% damage while standing still, 15% less while moving."},
	"thorns": {"name": "Briar Mail", "slot": "armor", "mods": {"armor": 0.06}, "text": "Being hit drives thorns into everything around you."},
	"shroud": {"name": "Burial Shroud", "slot": "armor", "mods": {"armor": 0.2, "hp": 0.15, "speed": -0.08}, "text": "Heavy cloth from a royal grave."},
	"robe": {"name": "Plague Robe", "slot": "armor", "mods": {"burn": 0.15}, "text": "Enemies near you are always poisoned."},
	"tempo": {"name": "Widow's Tempo", "slot": "gloves", "text": "Main skill and basic attack 40% faster, deal 20% less damage."},
	"hand": {"name": "Novice's Hand", "slot": "gloves", "text": "The supports of your main skill also work on your basic attack."},
	"grip": {"name": "Strangler's Grip", "slot": "gloves", "mods": {"close": 0.1}, "text": "Enemies you hit move 45% slower for 2 seconds."},
	"claws": {"name": "Ghoul Claws", "slot": "gloves", "mods": {"crit": 0.06}, "text": "Critical hits heal 1 HP, up to 6 per second."},
	"lantern": {"name": "Grave Lantern", "slot": "belt", "text": "Slain enemies have a 20% chance to explode."},
	"censer": {"name": "Ashen Censer", "slot": "belt", "text": "Enemies that die burning, bleeding or poisoned pass it on to 3 others near them."},
	"noose": {"name": "Gallows Rope", "slot": "belt", "mods": {"area": 0.08}, "text": "Every 25th kill ropes the thickest crowd together."},
	"embalm": {"name": "Embalmer's Belt", "slot": "belt", "mods": {"dur": 0.25, "hp": 0.06}, "text": "Each level gained during a run heals 20% of max HP."},
	"debt": {"name": "Pilgrim's Debt", "slot": "shoes", "text": "Your movement skills recharge twice as fast, all others 25% slower."},
	"winter": {"name": "Winter Walkers", "slot": "shoes", "mods": {"cold": 0.12}, "text": "Your movement skill freezes enemies where it starts."},
	"runaway": {"name": "Runaway's Boots", "slot": "shoes", "mods": {"speed": 0.08}, "text": "After being hit you move 50% faster for 2 seconds."},
	"twice": {"name": "Twice-Walked Boots", "slot": "shoes", "text": "Your movement skill has a 40% chance to recharge at once."},
	"coil": {"name": "Stormcoil", "slot": "ring", "text": "The main skill has a 25% chance to strike 3 enemies with lightning."},
	"choir": {"name": "Second Voice", "slot": "ring", "text": "Skills with a button are cast twice, but recharge 60% slower. Movement skills are left out."},
	"wick": {"name": "Last Candle", "slot": "ring", "text": "Below 35% HP your skills recharge twice as fast."},
	"signet": {"name": "Champion's Signet", "slot": "ring", "mods": {"bossdmg": 0.12}, "text": "Each elite, miniboss or boss you defeat adds 5% damage until the run ends."},
	"sparks": {"name": "Band of Sparks", "slot": "ring", "mods": {"shock": 0.12}, "text": "Shocked enemies take 50% more damage instead of 25%."},
	"bell": {"name": "Funeral Bell", "slot": "earring", "text": "Every 8 seconds a bell tolls and stuns enemies near you."},
	"moth": {"name": "Grave Moth", "slot": "earring", "mods": {"pickup": 0.5, "xp": 0.1}, "text": "Every shard you pick up heals 0.3 HP."},
	"tear": {"name": "Widow's Tear", "slot": "earring", "mods": {"trigger": 0.2}, "text": "Triggers recharge 40% faster."},
	"fang": {"name": "Viper Fang", "slot": "earring", "mods": {"burn": 0.2}, "text": "Burning and poisoned enemies take 20% more damage."},
	"breath": {"name": "Last Breath", "slot": "necklace", "text": "Once per run, survive death with 40% HP and blast everything near."},
	"locket": {"name": "Locked Heart", "slot": "necklace", "mods": {"hp": 0.08}, "text": "Below half HP you heal 2% of max HP per second."},
	"eye": {"name": "Eye of the Storm", "slot": "necklace", "mods": {"light": 0.12}, "text": "Every 12th use of your main skill calls lightning on 6 enemies near you."},
	"collar": {"name": "Keeper's Collar", "slot": "necklace", "mods": {"minion": 0.2, "minions": 2.0}, "text": "Your skeletons explode when their time runs out."},
	"brand": {"name": "The Turnkey's Brand", "slot": "weapon", "type": "sword", "mods": {"fire": 0.12}, "text": "Everything except your main skill sets enemies on fire."},
	"rapier": {"name": "Red Rapier", "slot": "weapon", "type": "sword", "mods": {"aspd": 0.12}, "text": "The first basic attack after your movement skill deals 5 times the damage."},
	"femur": {"name": "The Colossal Femur", "slot": "weapon", "type": "axe", "mods": {"phys": 0.1}, "text": "Everything except your main skill deals 40% more to enemies above half HP."},
	"maul": {"name": "Chain Smith's Maul", "slot": "weapon", "type": "axe", "mods": {"area": 0.1}, "text": "Everything except your main skill has a 10% chance to hold an enemy for 1 second."},
	"candelabra": {"name": "Candelabra of the Long Night", "slot": "weapon", "type": "fire", "mods": {"fire": 0.1}, "text": "8% more damage for each burning enemy near you, up to 40%."},
	"mask": {"name": "Plague Mask", "slot": "helmet", "mods": {"burn": 0.25}, "text": "Foul water does not hurt you."},
	"veil": {"name": "Matron's Veil", "slot": "helmet", "mods": {"dodge": 0.12}, "text": "Shrines last twice as long."},
	"monocle": {"name": "Astrologer's Monocle", "slot": "helmet", "mods": {"range": 0.15}, "text": "Up to 30% more damage to enemies that are far away."},
	"cradle": {"name": "Cradle Cloth", "slot": "armor", "mods": {"hp": 0.1, "minions": 1.0}, "text": "Each of your minions heals you 0.3 HP per second."},
	"spine": {"name": "Spine of the Colossus", "slot": "armor", "mods": {"armor": 0.08}, "text": "Each hit you take adds 3% damage until the run ends, up to 30%."},
	"apron": {"name": "Smith's Apron", "slot": "armor", "mods": {"hp": 0.1, "fire": 0.1}, "text": "Touching burning enemies hurts you half as much."},
	"shackles": {"name": "Broken Shackles", "slot": "gloves", "mods": {"phys": 0.08}, "text": "Enemies close to you move 30% slower."},
	"thimble": {"name": "Grave Digger's Needle", "slot": "gloves", "mods": {"crit": 0.05, "critm": 0.35}, "text": "Sharp enough to sew a grave shut."},
	"satchel": {"name": "Powder Satchel", "slot": "belt", "mods": {"area": 0.06}, "text": "Your movement skill leaves a charge that explodes where it starts."},
	"sash": {"name": "Duelist's Sash", "slot": "belt", "mods": {"speed": 0.06}, "text": "Up to 25% more damage the longer you keep moving."},
	"spurs": {"name": "Ragged Spurs", "slot": "shoes", "mods": {"movecd": 0.15}, "text": "Your movement skill makes you 50% faster for 2 seconds."},
	"ratking": {"name": "Rat King's Ring", "slot": "ring", "mods": {"minion": 0.12}, "text": "Every 40th kill raises 4 skeletons for 10 seconds."},
	"ember": {"name": "Cinder Ring", "slot": "ring", "mods": {"fire": 0.1}, "text": "Every 6 seconds fire bursts out of you."},
	"hourglass": {"name": "The Last Hour", "slot": "ring", "mods": {"cdr": 0.08}, "text": "Falling below 30% HP slows everything hostile for 4 seconds, once every 45 seconds."},
	"molar": {"name": "Giant's Molar", "slot": "earring", "mods": {"bossdmg": 0.1}, "text": "Slaying an elite or a miniboss heals you fully."},
	"comet": {"name": "Fallen Comet", "slot": "earring", "mods": {"cold": 0.1}, "text": "Every 10 seconds a comet falls on the thickest crowd."},
	"keys": {"name": "Gaoler's Keys", "slot": "necklace", "mods": {"xp": 0.1}, "text": "Chests hold two upgrades."},
	"orrery": {"name": "Broken Orrery", "slot": "necklace", "mods": {"trigger": 0.15}, "text": "Every 12 seconds one of your skills with a button is also cast by itself, each in turn."},
	"epitaph": {"name": "Unwritten Epitaph", "slot": "necklace", "mods": {"dmg": 0.05}, "text": "Each minute of a run adds 5% damage."},
	"lastblood": {"name": "Crown of Last Blood", "slot": "helmet", "mods": {"dmg": 0.06}, "text": "At half HP or less you have 20% more critical chance and take 10% less damage."},
	"pall": {"name": "Pall of the Unburied", "slot": "armor", "mods": {"shield": 45.0}, "text": "Whatever heals you also fills half as much soul shield."},
	"cantor": {"name": "Cantor's Gloves", "slot": "gloves", "mods": {"cry": 0.2}, "text": "Each shout heals 8% of your HP and soul shield."},
	"witchlamp": {"name": "Witch's Lamp", "slot": "belt", "mods": {"hex": 0.2}, "text": "Enemies that die inside one of your hexes have a 20% chance to explode."},
	"barefoot": {"name": "Barefoot Saint", "slot": "shoes", "mods": {"shield": 20.0}, "text": "You move 20% faster while your soul shield is full."},
	"chalice": {"name": "Drained Chalice", "slot": "ring", "mods": {"thrift": 0.2}, "text": "Each burning aura heals you 0.4 HP per second."},
	"horn": {"name": "Crier's Horn", "slot": "earring", "mods": {"cry": 0.15, "spirit": 15.0}, "text": "Shouts recharge 50% faster."},
	"reliquary": {"name": "Empty Reliquary", "slot": "necklace", "mods": {"shield": 25.0}, "text": "Your soul shield starts to refill 2 seconds after a hit instead of 4."},
	"gavel": {"name": "The Last Toll", "slot": "weapon", "type": "axe", "mods": {"attack": 0.08}, "text": "Every 4th basic attack tolls like a bell and stuns everything near you."},
	"quill": {"name": "Raven Quill", "slot": "weapon", "type": "bow", "mods": {"trigger": 0.1}, "text": "A trigger has a 25% chance not to rest at all."},
	"rod": {"name": "The Master's Rod", "slot": "weapon", "type": "fire", "mods": {"lvl_weapon": 3.0}, "text": "Old hands taught it well."},
	"sickle": {"name": "Grave Sickle", "slot": "weapon", "type": "sword", "mods": {"cdr": 0.05}, "text": "Each kill takes 0.1 seconds off all your buttons."},
	"names": {"name": "Belt of Borrowed Names", "slot": "belt", "mods": {"hp": 0.06}, "text": "Elites and elite bosses you slay lend you their powers for 20 seconds."},
	"scholar": {"name": "Scholar's Skull", "slot": "helmet", "mods": {"lvl_helmet": 2.0, "lvl_sup": 5.0}, "text": "It still mutters the answers."},
	"antlers": {"name": "Antlers of the Wood", "slot": "helmet", "mods": {"hp": 0.08, "dodge": 0.05}, "text": "Dodging a hit strikes everything near you."},
	"mirror": {"name": "Mirror Plate", "slot": "armor", "mods": {"shield": 20.0}, "text": "Whenever your soul shield takes a hit, everything near you is struck."},
	"patchwork": {"name": "Patchwork Coat", "slot": "armor", "mods": {"hp": 0.06}, "text": "7% more damage for each different rarity you wear, this one included."},
	"puppet": {"name": "Puppeteer's Strings", "slot": "gloves", "mods": {"minion": 0.1}, "text": "After you use a skill with a button, minions attack 60% faster for 4 seconds."},
	"frostbite": {"name": "Frostbitten Fingers", "slot": "gloves", "mods": {"cold": 0.1}, "text": "Slowed and frozen enemies take 20% more damage."},
	"sack": {"name": "Grave Robber's Sack", "slot": "belt", "mods": {"find": 0.4}, "text": "Elites always drop an item."},
	"bandolier": {"name": "Bandolier of Vials", "slot": "belt", "mods": {"poison": 0.1}, "text": "Every 20th kill breaks a vial of plague over the thickest crowd."},
	"moon": {"name": "Moonwalkers", "slot": "shoes", "mods": {"speed": 0.05}, "text": "Walking heals you for 1 HP per second."},
	"ballast": {"name": "Drowned Anchor", "slot": "shoes", "mods": {"armor": 0.05}, "text": "While you stand still you take 30% less damage."},
	"rosary": {"name": "Hangman's Rosary", "slot": "necklace", "mods": {"spirit": 15.0}, "text": "Each burning aura makes your main skill and basic attack 4% faster."},
	"compass": {"name": "Broken Compass", "slot": "necklace", "mods": {"dmg": 0.05}, "text": "Nothing resists you."},
	"twodeaths": {"name": "Ring of Two Deaths", "slot": "ring", "mods": {"attack": 0.06, "skill": 0.06}, "text": "Every 12th kill repeats your main skill at once."},
	"wax": {"name": "Seal of Wax", "slot": "ring", "mods": {"thrift": 0.12, "aura": 0.08}, "text": "From a house that prayed all night."},
	"whisper": {"name": "Whisper of the Pit", "slot": "earring", "mods": {"rest": 0.15}, "text": "Each skill a trigger casts takes half a second off your movement skill."},
	"crowfeather": {"name": "Crow Feather", "slot": "earring", "mods": {"crit": 0.04}, "text": "Critical hits shorten the rest of all triggers by 0.05 seconds."},
}
