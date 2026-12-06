# Abyss Diver

Godot 4.6+, GL Compatibility renderer, portrait 540×960.

- **Step 1:** player, floating joystick, Harpoon auto-weapon, pooling (`scenes/main/test_arena.tscn`).
- **Step 2 (main scene, `scenes/main/run.tscn`):** data-driven enemies (Jelly Swarmer, Shell Brute),
  a wave table with crowd separation, XP pearls with magnet pull, a level-up draft that pauses the
  game, 7 upgrades with Common/Rare/Abyssal rarity, a HUD with a depth gauge, and the first
  deep-sea visual pass.
- **Step 3:** Sonar Ping and Drone Blades join the Harpoon, plus the Echo Chamber passive (area).
  Three evolutions appear as a guaranteed first card once a weapon is at level 5 and its passive is
  owned: Harpoon + Pressure Valve → Railgun Harpoon, Sonar Ping + Echo Chamber → Shockwave Choir,
  Drone Blades + Ballast Core → Maelstrom. Three new enemies: Spitter Eel (keeps range, spits orbs),
  Lunger (coral tell, then dash) and Splitter Blob (splits into two small blobs).

The look follows the **Abyss Diver — Visual Design** canvas: water that sinks from teal to ink,
a lamp that shrinks with depth, bioluminescent halos on enemies and loot, Silkscreen and
Space Grotesk type. Sprites are drawn as text in `assets/sprites/src/*.pxa` (pixel-art skill)
and exported to 1× PNGs.

## Run it

1. Open Godot 4.6+ → **Import** → pick `abyss-diver/project.godot`.
2. Press **F5**. The main scene is `scenes/main/run.tscn`.
3. Move with WASD or the arrow keys, or click-drag in the lower 70% of the window (mouse emulates touch).

Everything the prompt listed as editor steps is already in the files: autoloads (`EventBus`,
`PoolManager`), stretch and orientation, Nearest filtering, the five named physics layers, the input map,
and **Emulate Touch From Mouse**.

## Collision setup

| Node | Layer | Mask |
| --- | --- | --- |
| Player (CharacterBody2D) | 1 Player | none |
| Player/Hurtbox | none | 2 Enemies, 5 EnemyProjectiles |
| Player/PickupRadius | none | 4 Pickups |
| Projectile | 3 PlayerProjectiles | 2 Enemies |
| DummyEnemy | 2 Enemies | none (monitoring off) |

## Layout

```
autoload/event_bus.gd, pool_manager.gd
resources/weapon_data.gd          class WeaponData (attack_range, since `range` is a GDScript built-in)
data/weapons/harpoon.tres
shaders/hit_flash.gdshader
scenes/player/                    player.tscn/.gd, shake_camera.gd
scenes/ui/joystick/               virtual_joystick.tscn/.gd
scenes/weapons/                   weapon_base.gd, harpoon/harpoon.tscn/.gd
scenes/projectiles/               projectile.tscn/.gd
scenes/enemies/                   dummy_enemy.tscn/.gd (test target; replaced in step 2)
scenes/main/                      test_arena.tscn/.gd, grid_background.gd
```

The joystick and the player never reference each other. `test_arena.gd` connects
`VirtualJoystick.direction_changed` to `Player.set_move_input`, and the run scene will do the same.

## Checklist

1. **Desktop movement:** WASD starts fast and stops almost instantly, with no slide.
2. **Desktop joystick:** clicking in the lower 70% shows the ring under the cursor, and the knob stops at the rim. Clicking in the top 30% does nothing. Releasing returns `Move` to (0, 0).
3. **Auto-fire:** bolts fire only when a dummy is within about 380 px. Dummies flash white, die after 3 hits, and respawn so 30 stay active.
4. **Pooling:** the debug label's pooled counts stop growing after a few seconds (about 64 projectiles and 40 dummies).
5. **Damage:** standing in the crowd flashes the diamond, blinks it during i-frames and shakes the camera. At 0 HP the player stops, then revives at full HP after 1.5 s.
6. **Android device:** export with the Compatibility renderer. The joystick appears under the thumb, a second finger doesn't steal it, the game stays portrait and the label reads about 60 FPS.

Next: build step 2 (enemy base, spawner, pearls, level-up panel).

## Run length & fast-forward

A dive lasts **20 minutes** of game time and reaches 500 m at 20:00. Tap the button at the
top right (`> 1×` / `>> 2×`) to play at double speed and finish the dive in 10 real minutes.
`GameSpeed` (autoload) owns `Engine.time_scale`. Effects like hit-stop must call
`GameSpeed.set_effect_scale()` and must not write the time scale directly.

## Build step 4: bosses and the end of a dive

| Time | Depth | Event |
|------|-------|-------|
| 5:00 / 10:00 / 15:00 | 125 / 250 / 375 m | **Shell Titan** (mini-boss, HP ×1 / ×2.4 / ×4.2). It plants itself, rings the floor in coral, then slams. It drops a **boss chest**. |
| 20:00 | 500 m | **The Leviathan** surfaces and most of the crowd scatters. It cycles three patterns: **Spiral** (orb rings), **Charge** (coral lane, then a dash) and **Erupt** (bursting circles under you). Below 50% HP every pattern gets faster and denser. |

A banner warns 8 s before each boss, and a boss bar shows under the HUD.

- **Boss chest:** three reels spin and stop on three upgrades. You keep the centre prize for free, or watch an ad to *claim all 3*.
- **Death:** a revive offer appears once per dive. Reviving restores full hull, gives 2 s of shield and fires a clear pulse. Otherwise you go to the **results**.
- **Results:** shows the near-miss headline (distance to the Leviathan, its remaining HP, or how close you came to your depth record), your stats and the **Salvage** count-up. **Double Salvage** is an ad, and **Dive again** restarts.

Rewarded ads go through `Monetization.show_rewarded(placement)`, which uses a mock provider for now. Ads only appear on paused screens, the player starts every one, and each placement has a cap per run (revive 1, reroll 2, claim-all 1, double salvage 1). `SaveData` keeps Salvage, your best depth and Leviathan kills in `user://save.cfg`.

## Build step 5: the hub (meta progression and daily systems)

The game now opens on the **hub** (`scenes/hub/hub.tscn`). Everything it sells is listed in `resources/meta_catalog.gd`, and all its state lives in `SaveData`.

The hub has three tabs over one animated backdrop (`hub_backdrop.gd`). The hand-drawn pieces are in `hub_widgets.gd`.

- **Home** is a cross-section of the ocean. Your station sits on the surface at night, and your diver hangs on its cable. Below them the water darkens through the sunlit, twilight and midnight zones, down to the Leviathan's eyes at 500 m. The depth scale marks the three titans (lit once you've reached them), your **last dive** and your **record**. A line above DESCEND names your next goal. Pressing DESCEND drops the diver down the cable before the run loads.
- **Workshop** shows your diver on a lit pedestal, with a gear socket on each side; tap a socket to open its drawer. The four upgrades are pressure dials.
- **Daily** shows the streak as a string of seven pearls, the salvage drone as a small sub whose tank fills over 12 hours, and a chest that glows and rattles when it's ready.
- A red dot on a tab means something there is waiting: a reward to claim, or an upgrade you can afford.

- **Salvage** is earned at the end of every dive. Your first dive each day pays +50%, and an ad can double the total on the results screen.
- **Upgrades:** Hull, Damage, Speed and Magnet, 5 levels each, applied at the start of every dive.
- **Gear:** one weapon-mod slot (Barbed Tips, Overclock Coil, Wide Bore) and one suit slot (Kelp Weave, Fin Suit, Lantern Suit). Buy an item once; tap it to equip or unequip.
- **Divers:** the Brass Diver starts with the Harpoon. **Lumen** (1500 Salvage) glows teal and starts with Sonar Ping.
- **Daily rewards:**
  - A 7-day streak that pays 50 → 400. A freeze covers a missed day, and a full week earns one back.
  - The Salvage Drone (AFK chest) fills for up to 12 h. An ad doubles it, twice a day.
  - A free daily chest.
- **Energy:** 5 max, each dive costs 1, and you get 1 back every 30 min. An ad gives +2, twice a day.

`SaveData.debug_time_offset` shifts the clock, so tests can skip days.

## Build step 6: game feel, sound, save format, performance

- **Crits:** 8% chance for ×2 damage, shown as a gold "77!" with a ping and a short **hit-stop**. Hit-stop also fires when you get hurt (50 ms), when a titan dies (180 ms), when the Leviathan enrages and when it dies (300 ms). `GameSpeed.hit_stop()` runs on real time, so it feels the same at 1× and 2×.
- **Damage numbers:** pooled and capped at 70 on screen (crits always show). They sit on their own canvas layer, so the midnight darkness doesn't dim them.
- **Sound:** `Sfx.play(&"kill")`, with 19 placeholder sounds synthesised by `tools/sfx_synth.py`. Run `python3 tools/sfx_synth.py` to regenerate them. Each sound has a minimum gap and a little random pitch. Pearl pickups climb in pitch while you chain them. There's an ambient drone loop in the run and the hub, and the hub has a sound toggle.
- **Save:** `user://save.json` with `{"schema": 1, "meta": {...}}`. Old `save.cfg` saves are imported automatically.
- **Performance (headless worst case: about 170 enemies, three evolved weapons, about 200 pearls):** total CPU is about 1.4 ms per frame on a desktop core, down from 1.7 ms. Crowd separation now runs every other tick. GPU cost (additive glows, water shader) still needs measuring on a real Android device.

## Build step 7: grafts, the chart, the station, pressure

**Grafts** (`scenes/grafts/`) are the run mechanic that sets the game apart from other horde-survivors. Level-up cards still add stats. Grafts change what your hits, kills and wounds *do*.

- Every 75 s (sooner in deeper trenches) an **elite** appears. Elites are bigger and tougher, and ringed with motes in their organ's colour; when one is off-screen, an arrow on the screen edge points to it.
- Killing an elite drops its **organ**. Collecting it opens the graft panel, where you can graft the organ into a slot, deepen a graft you already have (tier I to III), replace a graft, or dissolve the organ to heal 30%.
- There are five organs:

  | Organ | Comes from | What it does |
  | --- | --- | --- |
  | Eel Nerve | eels | Hits can arc lightning to nearby creatures |
  | Jelly Bell | jellies | Kills can leave stinging clouds |
  | Mitosis Gland | splitters | Hits can burst into shards |
  | Shell Plate | brutes | Being hit fires shell spikes; also adds HP |
  | Angler Lure | lungers | Every few seconds a lure drags the crowd in, then bursts |

- Five **hybrids** wake when two particular grafts are fitted together: Storm Bell (Eel Nerve + Jelly Bell), Live Wire (Eel Nerve + Mitosis Gland), Anchor (Angler Lure + Shell Plate), Siren (Jelly Bell + Angler Lure) and Shrapnel (Mitosis Gland + Shell Plate). The panel shows which hybrid a graft would wake, and which it would break.
- You start with 2 slots. The Bio Lab adds a 3rd and a 4th.

**The chart** (`resources/trench_catalog.gd`) has four trenches. Each is its own 20-minute dive through a different depth band, with its own creature mix, hazard, Leviathan, colours and material:

| Trench | Depth | Hazard | Boss | Material |
| --- | --- | --- | --- | --- |
| The Shelf | 0 to 500 m | none | The Leviathan | Leviathan Scale |
| Vent Fields | 500 to 1,500 m | Vents erupt under you, and burn creatures too | The Magma Leviathan | Vent Glass |
| Wreck Graveyard | 1,500 to 4,000 m | Currents drag you and the crowd sideways | The Wreck Wyrm | Wreck Iron |
| Hadal Trench | 4,000 to 11,000 m | A tiny lamp, and the dark keeps closing in | The Abyssal Leviathan | Hadal Pearl |

Beating a trench's boss opens the next trench, as long as the Sub Pen can reach it. Pick a trench on the CHART tab; DESCEND on HOME dives there.

**The station** (STATION tab) has six modules, built with Salvage plus materials. Each one appears on the rig on the home screen:

- **Sub Pen** reaches the deeper trenches.
- **Bio Lab** adds graft slots.
- **Machine Shop** raises the upgrade cap from 5 to 10, 15, then 20.
- **Sonar Mast** makes elites appear more often.
- **Drone Bay** makes the salvage drone earn more.
- **Lamp Beacon** gives you a bigger lamp.

**Pressure** (also on the CHART tab) adds up to ten stacking modifiers to a trench you've cleared, from "+30% HP" through to "no revive". Each level pays 30% more Salvage, and pressure N opens once you've cleared that trench at N-1.

The hub now has five tabs: HOME, CHART, STATION, GEAR (the old Workshop) and DAILY.

## Playing on iPhone (web build)

`docs/abyss-diver/` holds a single-threaded WebGL2 build that runs in iOS Safari. It's served by GitHub Pages at
**https://itadan2-lgtm.github.io/CLaude-code/abyss-diver/** once Pages is switched on: go to **Settings → Pages → Deploy from a branch**, choose this branch and the `/docs` folder.
In Safari, use **Share → Add to Home Screen** to get a full-screen app icon. Rebuild with `tools/export_web.sh`.

On the web, ads stay mocked and saves live in the browser's storage. If you clear Safari's site data, you lose your progress.
