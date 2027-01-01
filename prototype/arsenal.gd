extends RefCounted
## What can be carried, one of each. Magazines, what the P90, the Zat and the staff do to somebody and that these two never run dry are the
## original's; the original's pistol hits no harder than a round of the P90 and its shotgun ten times as hard, which is evened out here.

const ORDER := ["p90", "pistol", "spas12", "zat", "staff", "disruptor", "stinger"]
const ALL := {
	"none": {"name": "", "how": "", "set": "bare", "clip": 0, "auto": false, "gap": 1.0, "kick": 0.0, "damage": 0.0},       # before he has any
	"p90": {"name": "P90", "how": "AUTO", "set": "p90", "clip": 50, "pocket": 450, "most": 950, "box": 200, "rounds": "5.7 mm rounds", "damage": 15.0, "head": 500.0, "gap": 0.1, "auto": true, "pellets": 1, "spread": 0.018, "kick": 0.006,
		"reload": "P90_reload_P90", "reload_time": 2.2, "reload_sound": "P90reload", "select": "P90select"},
	"pistol": {"name": "Beretta M9", "how": "SEMI", "set": "pistol", "clip": 15, "pocket": 60, "most": 150, "box": 30, "rounds": "9 mm rounds", "damage": 30.0, "head": 500.0, "gap": 0.16, "auto": false, "pellets": 1, "spread": 0.01, "kick": 0.014,
		"reload": "pistol_com_reload", "reload_time": 1.9, "reload_sound": "handgunreload", "select": "handgunselect", "sound": "handgunfire"},
	"spas12": {"name": "SPAS-12", "how": "PUMP", "set": "spas12", "clip": 9, "pocket": 27, "most": 54, "box": 18, "rounds": "shells", "damage": 22.0, "head": 44.0, "gap": 0.85, "auto": false, "pellets": 7, "spread": 0.05, "kick": 0.045,
		"select": "shotgunselect", "sound": "shotgunFire"},
	"zat": {"name": "Zat'nik'tel", "how": "ENERGY", "set": "zat", "clip": 4, "refill": 5.0, "damage": 100.0, "gap": 0.42, "auto": false, "kick": 0.008, "select": "zatselect"},
	"disruptor": {"name": "Kull disruptor", "how": "ENERGY", "set": "p90", "clip": 5, "refill": 7.0, "damage": 750.0, "gap": 0.8, "auto": false, "kick": 0.03, "select": "kullselect"},
	"stinger": {"name": "Stinger", "how": "MISSILE", "set": "spas12", "clip": 1, "refill": 4.0, "damage": 600.0, "gap": 1.5, "auto": false, "kick": 0.05, "select": "staffselect"},
	"staff": {"name": "Staff weapon", "how": "ENERGY", "set": "staff", "clip": 5, "refill": 6.0, "damage": 100.0, "gap": 0.7, "auto": false, "kick": 0.03, "select": "staffselect"},
}
const LYING := {"P90Pickup": "p90", "PistolPickup": "pistol", "ShotgunPickup": "spas12", "ZatGunPickup": "zat", "StaffWeaponPickup": "staff", "StingerPickup": "stinger", "KullDisruptorPickup": "disruptor", "KullDisruptorAmmoPickup": "disruptor"}


static func full(kind: String) -> Dictionary:
	return {"clip": ALL[kind]["clip"], "pocket": ALL[kind].get("pocket", 0), "charge": float(ALL[kind]["clip"])}


static func at_start() -> Dictionary:
	return {"p90": full("p90"), "pistol": full("pistol")}
