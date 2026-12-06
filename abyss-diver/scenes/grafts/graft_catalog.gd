# res://scenes/grafts/graft_catalog.gd
# Grafts: organs harvested from elite creatures and sewn into the diver's suit for the
# rest of the dive. Unlike level-up cards they don't add a few percent; each one changes
# what your hits, kills or wounds DO. Graft the same organ again to deepen it (tier 1-3).
# Two particular grafts together wake a hybrid.
class_name GraftCatalog
extends RefCounted

const MAX_TIER := 3

## id -> {name, source (enemy id), color, trigger, tiers: [text per tier]}
const ORGANS: Dictionary = {
	&"eel_nerve": {
		"name": "Eel Nerve", "source": &"spitter_eel", "color": Color("73F2FF"), "trigger": "ON HIT",
		"tiers": ["15% of hits arc lightning to 2 more", "22% of hits arc to 3 more", "30% of hits arc to 4 more"],
	},
	&"jelly_bell": {
		"name": "Jelly Bell", "source": &"jelly_swarmer", "color": Color("C77DFF"), "trigger": "ON KILL",
		"tiers": ["Kills may leave a stinging cloud", "Clouds come more often and grow", "Clouds everywhere, wide and cruel"],
	},
	&"mitosis_gland": {
		"name": "Mitosis Gland", "source": &"splitter_blob", "color": Color("9BFF7A"), "trigger": "ON HIT",
		"tiers": ["20% of hits burst into 2 shards", "30% of hits burst into 3 shards", "40% of hits burst into 4 shards"],
	},
	&"shell_plate": {
		"name": "Shell Plate", "source": &"shell_brute", "color": Color("FFB070"), "trigger": "WHEN HURT",
		"tiers": ["Taking a hit fires 6 shell spikes, +15 HP", "8 spikes, +30 HP", "12 spikes, +45 HP, shorter stun"],
	},
	&"angler_lure": {
		"name": "Angler Lure", "source": &"lunger", "color": Color("FF7A8A"), "trigger": "EVERY FEW SECONDS",
		"tiers": ["Every 6 s a lure drags the crowd in, then bursts", "Every 5 s, stronger pull", "Every 4 s, huge burst"],
	},
}

## Two grafts fitted together, at any tier. {a, b, name, text}
const HYBRIDS: Array[Dictionary] = [
	{"a": &"eel_nerve", "b": &"jelly_bell", "name": "Storm Bell", "text": "Clouds crackle and arc lightning"},
	{"a": &"eel_nerve", "b": &"mitosis_gland", "name": "Live Wire", "text": "Shards can arc lightning"},
	{"a": &"angler_lure", "b": &"shell_plate", "name": "Anchor", "text": "Lure bursts throw shell spikes"},
	{"a": &"jelly_bell", "b": &"angler_lure", "name": "Siren", "text": "Lure bursts leave a giant cloud"},
	{"a": &"mitosis_gland", "b": &"shell_plate", "name": "Shrapnel", "text": "Shell spikes split on hit"},
]


static func organ_for(enemy_id: StringName) -> StringName:
	for id in ORGANS:
		if ORGANS[id]["source"] == enemy_id:
			return id
	return &""


static func organ(id: StringName) -> Dictionary:
	return ORGANS.get(id, {})


static func hybrids_for(ids: Array) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for h in HYBRIDS:
		if h["a"] in ids and h["b"] in ids:
			out.append(h)
	return out
