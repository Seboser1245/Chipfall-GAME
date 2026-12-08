# Chipfall — progress

**Engine:** Godot 4.7.2 (portable, `Desktop\Godot_v4.7.2-stable_win64.exe\`)
**Where:** `C:\Users\Vincek\Desktop\Safe\Chipfall`
**Play:** double-click **`Desktop\Chipfall.exe`** (standalone, single file, no
install). Source alternative: `PLAY Chipfall.bat` in the project folder.

Premise: a dark casino you bring back to life. First-person collector. Vacuum
chips, turn them into XP, earn **skill points** on a steepening curve, spend
them on a 128-node constellation tree — or **wager them at the tables**. Reach
level 20 and **prestige** to keep the permanent meta-progression.

---

## Checkpoints

- [x] **10%** — Slice: first-person controller, walkable casino interior,
      chip piles, chip counter + skill points + XP.
- [x] **20%** — Real models + feel:
      - supplied chip FBX baked (`tools/bake_chip.py`): 178k → 1.4k tris,
        colour + normal baked to a 1k texture, single material
      - hero LOD (`tools/build_chip_detail.py`): 59k-tri mesh used for the
        10 nearest chips and every chip in flight
      - 3 real slot machines (`slot_a/b/c.glb`) placed in two rows
      - real roulette table (`roulette_table.glb`) with PBR textures
      - black chip faces lifted with faint emission so piles read as solid
      - ceiling, wainscot, gold rail, brighter lighting
      - F1 dev panel for live light tuning
      - pickup reworked: 1 chip at a time, no magnet until upgraded
- [x] **30%** — Vertical industrial atrium:
      - 4-level concrete/steel atrium (40×40 footprint, 6 m floors, 16×16 void)
      - balcony ring walkways wrap the void; steel railings with landing gaps
      - switchback stairs in the void's north side: 3 flights, all walkable
      - bare-bulb industrial lighting + shaft lights; slot strip lights
      - ~1.28 M chips across 4 floors, solid stacked columns, no air pockets
      - **Minecraft-style selection box** on the chip under the crosshair
      - **click-only pickup** with range + multi-grab capacity hooks
      - perf: single-pass chip shader, chip shadows off; ~180 FPS at 720p
        (steady state, vsync off on the RTX 3050 laptop)
- [x] **40%** — Stat pipeline + chip wallet + economy
- [x] **50%** — Tree data model, effects wired (Luck touches the tables)
- [x] **60%** — Constellation UI
- [x] **70%** — 128 node icons + full tree playable (7 branches)
- [x] **80%** — Slots + roulette + prestige + versioned saves
      - slot reels and roulette wheel/ball animate in 3D, only on the cabinet
        that was played
      - prestige at level 20: keeps `prestige_*` nodes + marks, wipes the run
      - versioned JSON save in `user://chipfall_save.json`; autosaves every
        15 s, on close, and after prestige; the picked-chip field is saved too
- [x] **90%** — Balance simulation + 45–60 min curve
      - `tests/balance.gd` models the live XP formula and denomination mix
      - hand-only first run reaches level 20 in ~49 min (target 45–60)
      - upgrade costs grow ×1.6 per level; XP thresholds ×1.225 per level
- [x] **100%** — Polish, audio, menus, export preset
      - procedurally generated sound bank (`scripts/sfx.gd`), no audio assets
      - slot cabinets: lever clunk, spinning reel ticks, reel-stop, win/jackpot
        chimes; roulette: spin whoosh + ball drop
      - HUD decluttered to corners only; **H** reveals the discreet tooltip cards
      - title card + ESC pause menu (resume / save / quit)
      - `export_presets.cfg` for Windows Desktop, single-file embedded PCK

---

## Direction (reference)

Reference is an **industrial multi-storey atrium**, not a ballroom: concrete
walls, steel railings, balcony walkways wrapping a central void, stairs,
bare bulb lights, and a floor buried in gold chips. So:

- architecture goes concrete/steel/utilitarian, gold stays as the money accent
- verticality is the point: you look down/across at other floors full of chips
- each floor is a playable ring with slots + tables, chips spilling everywhere
- the fancy carpet/pillars stay only where they earn it (high-roller floor?)

## Interaction changes

- **Pickup is click-only.** No walking over a chip to collect it. Crosshair
  in the centre, raycast to the chip under it, click → chip flies to you.
  The crosshair must actually land on the chip surface, so bare concrete or
  deck can never grab a neighbouring stack.
- **Base tools (no cooldowns):**
  - hand: `hand_pull` **1** chip per click, reach **3.8 m**
  - magnet: `magnet_pull` **10** chips per pulse, radius **5 m**
  - bag: **50** chips; `pickup_capacity` = **chips per click** (1 at base)
  - both tools are instant — click as fast as you like; only the unlockable
    abilities (Q/R) have recharge timers
- **Magnet tool.** Bought in the MAGNET branch (**Field Coil**, 30 SP). Once
  owned it is a selectable tool, not a forced replacement: **G** toggles between
  the **hand** and the **magnet**, and the equipped viewmodel shows which is
  active. Left click or **F** uses the active tool. The branch raises pull
  count, radius,
  ability recharge and inventory storage. A first-person magnet viewmodel sits
  in the lower-right corner only while the magnet is equipped: the supplied FBX
  (`assets/models/magnet.fbx`), normalised to 22 cm, red body with cyan poles,
  drawn over the world so chip piles cannot swallow it.
- **Cooldowns live on unlockable skills, not on tools.** Two 12 SP abilities:
  **Pulse Nova** (MAGNET, requires Field Coil, **Q**, 9 s) yanks 4× the magnet
  pull in double radius; **Gold Rush** (VALUE, requires Chip Expert, **R**,
  20 s) instantly vacuums nearby chips at 3× value. Recharge-reduction nodes
  (`ability_cooldown`) shorten both.
- **Greedy Grip** (REACH, 2 SP) is felt on the next click: every rank adds one
  more chip to the same hand grab (it used to only raise the in-flight batch
  cap). **Event Horizon** multiplies that capacity. Both stack with
  Two-Handed Grab's `hand_pull`.
- **Machines are never buried in the coins.** Each cabinet's collider is
  scaled with its model, and the chip field carves a shallow apron around the
  slot rows and the exchange booth standing on the start floor, lowering those
  columns under the slab. Chips can no longer sit inside a cabinet, so nothing
  the player can see is unpickable. Only the start-bowl row is carved: it joins
  the spawn pocket, while the far rows and the tables stay sunk in the dune as
  scenery (carving them would leave a one-way pit).
- **Two-Handed Grab** (REACH, 10 SP) raises hand grab from 1 to 2 chips per
  click; **Coil Overdrive** (MAGNET, 10 SP, requires Field Coil) adds +5 magnet
  pull. The rest of the tree carries the scaling that used to sit in the base
  values.
- **One selection outline, Minecraft-style.** A single gold cursor disk marks
  the exposed chip under the crosshair; it is hidden on bare floor.

---

## Controls

| Input | Action |
|---|---|
| WASD | move (relative to look) |
| Mouse | look, free pitch |
| Left click / F | use the active tool (hand grab or magnet pulse, no cooldown) |
| G | switch hand ↔ magnet (once Field Coil is bought) |
| Q | Pulse Nova ability (once unlocked) |
| R | Gold Rush ability (once unlocked) |
| E | use the table / cash exchange in front of you |
| Mouse wheel | raise / lower the SP bet |
| Shift | sprint |
| Space | jump |
| Tab | open / close PROFICIENCIES |
| H | show / hide the discreet help tooltips |
| F1 | dev panel (light tuning) |
| F2 | admin panel (testing shortcuts) |
| Esc | pause menu (resume / save / quit) |

First-person only. No character model. Camera is the player.

---

## Credits

Three Sketchfab models are used under **CC BY 4.0**; attribution is shown on the
title card and the pause menu, with full links in `CREDITS.md`:

- **"Magnet"** — HanSoloSnipe — magnet viewmodel
- **"Roulette Table 2"** — crittaa — roulette tables
- **"Slot_machine"** — morrrtu1o — slot cabinet

Everything else is original: the chip model (author-supplied, baked with
`tools/bake_chip.py`), all architecture/props (built in-engine), and all audio
(generated procedurally by `scripts/sfx.gd`). Engine: Godot 4.7.2 (MIT).

---

## Prestige

- Gate: **level 20**. The PROFICIENCIES header shows a prestige bar; it needs
  two clicks to confirm, so it cannot be triggered by accident.
- A prestige run resets level, XP, chips, inventory, skill points, the magnet
  unlock, abilities and every **normal** node.
- Permanent: `prestige_marks` and every `prestige_*` node level.
- Meta effects: Fresh Start (+5 SP per level), Legacy Wealth (start chips),
  Bloodline / Dynasty / Eternal Return / Paradox / True High Roller (global
  stat multipliers), Inheritance (keep a share of chips).
- Global multipliers run through `Stats` and deliberately **exclude**
  `ability_cooldown`, so prestige never makes abilities slower.

## Saves

- Versioned JSON at `user://chipfall_save.json` (`SAVE_VERSION = 1`).
- Stored: chips, lifetime chips, inventory, SP, level, XP, bet, prestige marks,
  every node level, magnet unlock, active tool, abilities, and the **column
  height grid** of the chip field.
- The field snapshot is why picked chips never respawn: on load the exact
  column heights are restored, then cores, collision, exposed surface and the
  HUD remaining-count are rebuilt from them.
- Autosave every 15 s, on window close/focus loss, and immediately after a
  prestige. Admin and pause menus also have manual save/load.

## Build / export

- Windows Desktop preset in `export_presets.cfg`, `binary_format/embed_pck=true`
  (the PCK is appended to the exe) and the console wrapper off → **one file**.
- Built with `--export-release "Windows Desktop" build/windows/Chipfall.exe`
  → 168 MB standalone; copied to `Desktop\Chipfall.exe`.
- Export templates: only the Windows release template was needed, so it was
  pulled out of the 1.28 GB template archive with HTTP range requests into
  `%APPDATA%\Godot\export_templates\4.7.2.stable\` (`version.txt` included).
- Re-export after any change:
  ```
  Godot_v4.7.2-stable_win64_console.exe --headless --path <project> \
    --export-release "Windows Desktop" build/windows/Chipfall.exe
  ```
  The `build/windows` folder must already exist.

## HUD

Deliberately sparse, so the chip pile stays the star:

- top-left: remaining chips, then inventory
- top-right: skill points, with a compact `LV` + XP bar tucked underneath
- centre: crosshair, interaction prompt (`E — SPIN SLOTS · BET 2 SP`), toasts
- bottom-right: a dim `H` glyph. **H** toggles two small, low-opacity cards —
  **TOOL MOVES** (hand vs magnet, `click/F`, `G`) and **OTHER KEYS** (tables,
  abilities, bet wheel, sprint, jump, F1/F2/ESC). Nothing else sits on screen;
  the old bottom legend of controls/tool/ability/level/bet/XP is gone.

## Audio + menus

- `scripts/sfx.gd` is a tiny procedural bank (22 kHz 16-bit WAVs generated at
  load): chip ticks, level chord, purchase, Pulse Nova sweep, Gold Rush chord,
  prestige chord, error buzz, plus table audio — slot lever clunk, reel ticks,
  reel-stop thunk, win chime, jackpot fanfare, roulette whoosh and ball drop.
  No external audio files.
- Title card on launch (NEW RUN / WELCOME BACK), dismiss with click or Enter.
- ESC pause menu: RESUME, SAVE GAME, QUIT TO DESKTOP.

---

## Dev panel (F1)

Sliders update the world live: Ambient, Sun, Chandelier, Wall lamps, Player
light, Chip glow, Fog density, Exposure. **COPY** writes the exact values to
the clipboard; **RESET** restores the shipped defaults.

Current defaults to report against: ambient 0.8 · sun 1.35 · chandelier 2.9 ·
wall 1.7 · player 1.4 · chip glow 0.045 · fog 0.01 · exposure 1.0.

---

## Admin panel (F2)

Testing shortcuts only. Buttons: **+10 SP**, **+100 SP**, **+1 LEVEL**,
**+1,000 CHIPS**, **UNLOCK MAGNET**, **TOGGLE TOOL**, **FILL BAG**,
**EMPTY BAG**, **UNLOCK ALL NODES**, **RESET TREE**, **TELEPORT SPAWN**,
**TELEPORT FLOOR**, **SAVE GAME**, **LOAD GAME**, **PRESTIGE**,
**DELETE SAVE**, **GOD: ALL STATS**, **RESET RUN**. A status line shows
chips / SP / level / bag / field count / tool / magnet state.

---

## Balance notes

- XP per chip: `(0.25 + sqrt(value) * 0.6) * xp_gain`.
- Level threshold: `34 * 1.225^(level-1)`; each level grants **2 SP**; start
  with **0 SP**.
- Tree node cost: base cost × `1.6^level` (rounded), so deep nodes get steep.
- First run (hand only, ~2.2 clicks/s) reaches level 20 in ~49 min:
  ```
  BALANCE hand x1  xp/s=2.43  L10@6m  L20@49m
  ```
  Magnet play is faster, which is the point of the 30 SP unlock.

## Notes

- World is a first-person **3D** atrium: 4 levels, 6 m each, 40×40 footprint,
  16×16 central void, 12 m ring walkways, switchback stairs on the north side.
- Models in `assets/models/`. Rebuild scripts in `tools/`:
  `bake_chip.py`, `build_chip_detail.py`, `build_real_kit.py`, `build_kit.py`.
- Chips are a **column-height grid** (~1.28 M chips) drawn as exposed surface
  chips in two MultiMeshes (hero + far LOD). A second MultiMesh of per-column
  cylinders uses `shaders/chip_column.gdshader` to paint every buried coin
  layer, so the pile reads as solid stacks with no black gaps and no extra
  instances. A `HeightMapShape3D` carries collision.
- The spawn pocket is a wide, walkable chip bowl: 3.4 m flat pad then a gentle
  ramp up to the dune tops. Cash exchanges sit on the spawn pad and on the
  west side of every floor.
- A single magnet/ability click can pop dozens of chips. Column changes are
  queued (`_dirty_cells` / `_exposed_dirty`) and flushed once per frame, so the
  exposed list and collision heightmap rebuild once per click, not per chip.
- Cash Exchange drains inventory on a timed 0.35–2.2 s animation and grants
  nothing; it only frees inventory space. Its chip stream is capped at 18 low,
  short-lived particles so it never blankets the view.
- Tables wager **skill points** (never chips). Slots spin reels on the cabinet
  and roulette spins the painted wheel + ball; only the specific cabinet that
  was played animates. Slot cabinets are scaled up.
- `project.godot` autoloads `GameState`, `Stats`, `Tables`, `Sfx`.

## Tests

- `res://tests/capture.tscn` — renders the real scene, saves screenshots to
  `_captures/`, and prints DIAG lines for look, click, magnet, abilities,
  god-mode timing, floor rejection, drops, walking, surfaces, exchange, tables,
  animations, table audio, interaction, tools, tree, prestige, save/load, the
  F2/F1 panels, the H help cards and the pause menu. Includes `CARVE_DIAG`
  (chips cleared out of the start-bowl cabinets), `CAPACITY_DIAG` (a Greedy
  Grip rank really grabs two chips on the next click) and `STUCK_DIAG`
  (must be 0 exposed chips inside a reachable cabinet).
- `res://tests/balance.gd` — headless progression model.
- `res://tests/perf.gd` — FPS-over-time probe.

## Snapshots

Git isn't installed, so each chunk is zipped to `_saves/`. The latest is
`chunk_10_pickup_capacity_machine_clearance.zip` (source only; `build/` holds
the exported exe).
