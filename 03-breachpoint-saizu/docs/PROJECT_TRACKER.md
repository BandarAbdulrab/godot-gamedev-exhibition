# BREACHPOINT: SAIZU — Project Tracker & Session Handoff Hub

> **How to use this file:**
> 1. Keep this file updated at the end of **every** Antigravity session.
> 2. Before ending a session, tell Antigravity: **"Run End-of-Session Handoff."**
> 3. Antigravity will update the checkboxes, log changes/tuning values below, and rewrite the **NEXT SESSION PROMPT** block at the bottom.
> 4. Open a fresh Antigravity session (Neon High), copy-paste that exact **NEXT SESSION PROMPT**, and keep moving cleanly!

---

## 1. Live Milestone Dashboard

| Phase | Milestone | Target Day | Status | Git Tag / Commit |
| :--- | :--- | :--- | :--- | :--- |
| **Phase 0** | Bootstrap, Git, Assets & Godot Setup | Day 1 AM | `[x] Completed & Verified` | `m0-bootstrap` |
| **Phase 1** | M1: FPS Controller, 3 Weapons & Aim Assist | Day 1 PM | `[x] Completed & Verified` | `m1-fps-and-weapons` |
| **Phase 2** | M2: Realistic PBR Arena & UIN Saizu Branding | Day 2 | `[x] Completed & Verified` | `m2-realistic-arena` |
| **Phase 3** | M3: Animated Enemies, Hitboxes & Wave Spawner | Day 3 | `[x] Completed & Verified` | `m3-enemies-and-waves` |
| **Phase 4** | M4: Points Economy, Terminals & Health Regen | Day 4 | `[x] Completed & Verified` | `m4-economy-and-terminals` |
| **Phase 5** | M5: Exhibition Booth Mode, Leaderboard & Audio | Day 5 | `[x] Completed & Verified` | `m5-exhibition-mode` |
| **Phase 6** | M6: Playtest, Stress Test, `.exe` Export & Screenshots | Day 6 | `[ ] Not Started` | — |
| **Phase 7** | M7: Narrative Pamphlet & Booth Prep | Day 7 | `[ ] Not Started` | — |

*(Status keys: `[ ] Not Started` | `[~] In Progress` | `[x] Completed & Verified`)*

---

## 2. Detailed Task Checklist

### Phase 0 — Bootstrap & Asset Staging
- [x] Godot 4 (`Forward+`) project created & forced to RTX 3050 in Windows Graphics Settings
- [x] Git initialized with `.gitignore`
- [x] `GEMINI.md`, `docs/MASTER_PLAN.md`, `docs/PROJECT_TRACKER.md` placed in repo
- [x] `assets/branding/uin_saizu_logo.png` added
- [x] Starter 3D weapon `.glb`s (Pistol, Rifle, Shotgun) staged
- [x] Starter PBR textures (1K/2K) + dark overcast HDRI staged
- [x] Starter SFX audio files staged

---

## Finalized Asset Inventory

Confirmed asset paths inside `res://assets/`:

- **Branding:**
  - `res://assets/branding/uin_saizu_logo.png` *(converted from misnamed WebP to genuine 2048×2048 transparent RGBA PNG in M2)*
- **Weapons:**
  - `res://assets/models/weapons/pistol.glb`
  - `res://assets/models/weapons/rifle.glb`
  - `res://assets/models/weapons/shotgun.glb`
- **HDRI:**
  - `res://assets/hdri/night_overcast.hdr` *(graded into a moody midnight blue-slate storm sky via `shaders/night_overcast_sky.gdshader` in M2)*
- **PBR Textures (2K JPG, NormalGL):**
  - `res://assets/textures/asphalt/Asphalt012_2K-JPG_{Color,NormalGL,Roughness}.jpg`
  - `res://assets/textures/concrete/Concrete042A_2K-JPG_{Color,NormalGL,Roughness}.jpg`
  - `res://assets/textures/hazard/Tape001_2K-JPG_{Color,NormalGL,Roughness}.jpg`
  - `res://assets/textures/metal/Metal032_2K-JPG_{Color,NormalGL,Roughness}.jpg`
- **Audio BGM:**
  - `res://assets/audio/bgm/menu_tension.mp3`
  - `res://assets/audio/bgm/combat_loop.mp3`
- **Audio SFX:**
  - `res://assets/audio/sfx/pistol_shot.mp3`
  - `res://assets/audio/sfx/rifle_shot.mp3`
  - `res://assets/audio/sfx/shotgun_shot.mp3`
  - `res://assets/audio/sfx/reload_pistol.mp3`
  - `res://assets/audio/sfx/reload_heavy.mp3`
  - `res://assets/audio/sfx/weapon_click.mp3`
  - `res://assets/audio/sfx/hitmarker.mp3`
  - `res://assets/audio/sfx/headshot_impact.mp3`
  - `res://assets/audio/sfx/headshot_ding.mp3`
  - `res://assets/audio/sfx/player_hurt.mp3`
  - `res://assets/audio/sfx/enemy_groan.mp3`
  - `res://assets/audio/sfx/boss_groan.mp3`
  - `res://assets/audio/sfx/wave_start.mp3`
  - `res://assets/audio/sfx/boss_alarm.mp3`
  - `res://assets/audio/sfx/ui_buy.mp3`
  - `res://assets/audio/sfx/ui_highscore.mp3`
- **Enemies (for M3):**
  - `res://assets/models/enemies/regular/` (`character.fbx`, `idle.fbx`, `walk.fbx`, `run.fbx`, `attack.fbx`, `die.fbx`)
  - `res://assets/models/enemies/boss/` (`character.fbx`, `idle.fbx`, `walk.fbx`, `run.fbx`, `attack.fbx`, `die.fbx`)

### Phase 1 — M1: FPS Controller, 3 Weapons & Aim Assist
- [x] Autoload created: `autoload/events.gd` (`GameState.gd` deferred to M4 economy/wave state)
- [x] Dual Input Map configured (Gamepad + Keyboard/Mouse)
- [x] `scenes/player/player.tscn` movement (walk, sprint, crouch, jump, coyote time, smooth non-inverted look)
- [x] `scenes/player/weapon_manager.gd` + 3 `WeaponData` resources (`weapon_pistol.tres`, `weapon_rifle.tres`, `weapon_shotgun.tres`)
- [x] Controller Aim Assist (`scenes/player/aim_assist.gd`: slowdown + magnetism + ADS snap) with `@export` sliders
- [x] `scenes/ui/hud.tscn` dynamic crosshair, hitmarker, headshot *ding*, ammo display & reload bar
- [x] `scenes/main/test_range.tscn` shooting gallery verified at locked 60 FPS (floating shotgun shell extras hidden)

### Phase 2 — M2: Realistic PBR Arena & UIN Saizu Branding
- [x] `arena_courtyard.tscn` circular-flow layout (45m × 45m, central pillar, 2 catwalks, 4 spawn gates, 3 terminal bays)
- [x] 2K PBR materials applied (`resources/materials/*.tres`: wet asphalt, concrete, industrial/dark steel, hazard tape)
- [x] `WorldEnvironment` tuned (ACES Filmic, SSAO, subtle Volumetric Fog, subtle Glow, midnight storm sky shader; SDFGI/SSR OFF; 3 shadow lights max)
- [x] `LightmapGI` (`arena_courtyard.lmbake` + `arena_courtyard.exr`) + `ReflectionProbe` baked
- [x] UIN Saizu logo placed diegetically (3 glowing wall monitors, 2 weathered concrete decals on central pillar, floating hologram above Perk Bay)
- [x] `NavigationRegion3D` NavMesh baked & 60 FPS confirmed on RTX 3050

### Phase 3 — M3: Animated Enemies, Hitboxes & Wave Spawner
- [x] Mixamo enemy `.fbx` + 5 animations imported cleanly into Godot (auto-extracted, bone-retargeted & cached via `EnemyAnimationLoader`)
- [x] `enemy_base.tscn` with `NavigationAgent3D` + `AnimationTree`
- [x] Separate Head (2.5× dmg) and Body `Area3D` hitboxes + `hit_flash.gdshader`
- [x] `wave_spawner.gd` with escalating waves (Wave 1–5 + relentless Wave 6+ endless Brute/sprinter scaling), 8s intermissions, and 20-alive cap
- [x] `enemy_brute.tscn` Wave 5 heavy variant implemented & tested (`1200 HP`, glowing red chest core, `boss_groan.mp3` & `boss_alarm.mp3`)

### Phase 4 — M4: Points Economy, Terminals & Health Regen
- [x] Score/Credits system wired via `Events.gd` (`autoload/game_state.gd` registered as `GameState` autoload)
- [x] `terminal_base.tscn` with dynamic controller `[X]` / keyboard `[E]` interaction prompts, diegetic 3D screen, and purchase/deny SFX
- [x] 3 Terminals placed & balanced in `arena_courtyard.tscn` (Armory Wall-Buy, Ammo Resupply Crate, Overclock Perk Station; pistol-only arena start)
- [x] CoD-style health regen (`4.0s` delay, `22 HP/s`) + radial red edge vignette (`damage_vignette.gdshader`) + animated Wave Banner & score popups
- [x] Verified economy pacing, clean downed restart without orphan-signal crash, and native `1920×1080` fullscreen (`F11` toggle)

### Phase 5 — M5: Exhibition Booth Mode, Leaderboard & Audio
- [x] `autoload/leaderboard_manager.gd` saving/loading `user://leaderboard.json` with 10 realistic booth seed targets & clean wipe/reseed
- [x] `scenes/main/main.tscn` + `scenes/ui/title_screen.tscn` with UIN Saizu logo, live Top 10 Leaderboard, Controller Guide & Attract Mode courtyard camera orbit
- [x] `scenes/ui/game_over.tscn` with full run summary, `ui_highscore.mp3` fanfare, Gamepad Arcade Picker + Keyboard Name Entry & `< 3s` 1-button `PLAY AGAIN`
- [x] `scenes/ui/pause_menu.tscn` with live Look Sensitivity slider (`50%–200%`), Resume/Restart/Title & hidden `F9` Staff Admin Leaderboard Reset dialog
- [x] Full audio polish (`menu_tension.mp3` & `combat_loop.mp3` looping crossfade, Master bus limiter, UI SFX) + non-intrusive mid-game Leaderboard Record Achievement toast in `hud.tscn`

### Phase 6 — M6: Playtest, Export & Screenshots
- [ ] Feature freeze enforced
- [ ] Blind controller playtest with 2–3 friends completed & UX friction fixed
- [ ] Wave 8+ RTX 3050 60 FPS stress test passed
- [ ] Windows `.exe` exported and verified outside Godot
- [ ] 6 clean 1920×1080 gameplay screenshots captured (including UIN Saizu logo)

### Phase 7 — M7: Narrative Pamphlet & Booth Prep
- [ ] Game Title, Story, Screenshots, Controls & Group Member Names finalized
- [ ] Pamphlet designed & exported to print-ready PDF
- [ ] Booth leaderboard prize sign prepared & test scores cleared (`F9`)

---

## 3. Session Log & Calibrated Values (Updated Every Session)

### Calibrated `@export` Feel Values (Do Not Overwrite Without Asking)
- `look_sensitivity_gamepad`: `2.6` (`scenes/player/player.gd`)
- `mouse_sensitivity`: `0.0022` (`scenes/player/player.gd`)
- `ads_sensitivity_multiplier`: `0.55` (`scenes/player/player.gd`)
- `right_stick_deadzone`: `0.16` | `right_stick_response_curve`: `2.1` (`scenes/player/player.gd`)
- `aim_assist_slowdown`: `0.45` (`slowdown_factor` in `scenes/player/aim_assist.gd`)
- `aim_assist_magnetism_strength`: `4.2` | `ads_snap_strength`: `0.85` (`scenes/player/aim_assist.gd`)
- `enemy_base_speed`: `walk_speed = 1.95`, `jog_speed = 3.25`, `sprint_speed = 4.65` (`scenes/enemies/enemy_base.gd`)
- `enemy_groan_volume_db`: `-14.0` regular (`enemy_base.gd`, `unit_size = 2.6`) | `-5.0` boss (`enemy_brute.tscn`)
- `brute_base_max_hp`: `1200.0` (`scenes/enemies/enemy_brute.tscn`, `model_scale = 1.42`, `knockback_resistance = 0.78`)
- `wave_intermission_duration`: `8.0` | `initial_start_delay`: `4.0` | `max_alive`: `20` (`scripts/waves/wave_spawner.gd`)
- `player_hurt_volume_db`: `4.0` (`scenes/ui/hud.gd`)
- `headshot_multiplier`: `2.5`
- `economy_rewards`: `points_per_hit = 10`, `points_body_kill = 60`, `points_headshot_kill = 100`, `points_brute_kill = 500`, `points_wave_clear_bonus = 250` (`autoload/game_state.gd`)
- `terminal_costs`: `rifle_cost = 750`, `shotgun_cost = 1200`, `ammo_refill_cost = 300`, `perk_cost = 600` (`autoload/game_state.gd`)
- `overclock_perks`: `rapid_reload_time_multiplier = 0.62`, `overdrive_speed_multiplier = 1.24`, `armor_plating_bonus_hp = 50.0` (`autoload/game_state.gd`)
- `player_health_regen`: `base_max_hp = 100.0`, `health_regen_delay = 4.0`, `health_regen_rate = 22.0`, `damage_invuln_window = 0.20` (`scenes/player/player.gd`)
- `exhibition_audio_mix`: `menu_bgm_volume_db = -1.5`, `combat_bgm_volume_db = -2.5`, `paused_bgm_duck_db = -6.0`, `bgm_crossfade_duration = 1.15`, `ui_highscore_volume_db = 0.0` (`scenes/main/main.gd`; Master bus `AudioEffectLimiter` ceiling `-0.5 dB`)
- `attract_camera`: `attract_orbit_speed = 0.13`, `attract_radius_x = 11.2`, `attract_radius_z = 14.2`, `attract_base_height = 5.45`, `attract_camera_fov = 62.0` (`scenes/main/main.gd`)
- `midgame_record_milestones`: `milestone_ranks_to_announce = [10, 5, 3, 2, 1]` (`autoload/game_state.gd`)

### Key Created Files (M1)
- `autoload/events.gd` — Global decoupled signal bus (registered as `Events` autoload in `project.godot`)
- `scenes/player/player.tscn` + `scenes/player/player.gd` — FPS `CharacterBody3D` controller
- `scenes/player/aim_assist.gd` — Controller Aim Assist (reticle slowdown, LOS-checked magnetism, ADS snap)
- `scenes/player/weapon_manager.gd` + `scripts/weapons/weapon_data.gd` — Procedural weapon rig & modular `WeaponData`
- `resources/weapons/weapon_pistol.tres`, `weapon_rifle.tres`, `weapon_shotgun.tres` — 3 configured real-model weapons
- `scripts/combat/hitbox_area.gd` — Reusable `Area3D` Body/Head hitbox component (Layers 3 & 4; ready for M3 enemies)
- `scenes/combat/target_dummy.tscn` + `scripts/combat/target_dummy.gd` — Static & strafing calibration dummies
- `scenes/ui/hud.tscn` + `scenes/ui/hud.gd` — Dynamic crosshair, X hitmarker, headshot feedback, ammo/reload HUD
- `scenes/main/test_range.tscn` — M1 PBR calibration shooting gallery (current `run/main_scene`)

### Key Created Files (M2)
- `scenes/arena/arena_courtyard.tscn` + `scenes/arena/arena_courtyard.gd` — 45m × 45m circular-flow lockdown courtyard with baked `LightmapGI` (`arena_courtyard.lmbake`, `arena_courtyard.exr`), `ReflectionProbe`, baked `NavigationRegion3D`, 4 perimeter Breach Gates + `SpawnPoints` (`SpawnPoint_North/East/South/West`), 3 framed Terminal Bays + `TerminalAnchors` (`Anchor_WeaponWallBuy`, `Anchor_AmmoCrate`, `Anchor_OverclockPerk`), and diegetic UIN Saizu branding
- `shaders/hologram_logo.gdshader` — Animated sci-fi scanline/glitch/Fresnel hologram shader for the floating UIN Saizu banner above the Overclock Perk Bay
- `shaders/night_overcast_sky.gdshader` — Midnight blue-slate storm sky shader grading `res://assets/hdri/night_overcast.hdr` into the arena's night fog
- `resources/materials/mat_*.tres` (12 reusable `.tres` materials) — 2K PBR world-triplanar asphalt/concrete/metal, hazard tape, cyan/red/amber/emerald emissive accents, glowing UIN Saizu wall monitor, and hologram shader material

### Key Created Files (M3)
- `shaders/hit_flash.gdshader` — Emissive Fresnel hit-flash overlay (white body / gold headshot) attached via `material_overlay` only during impact (0 idle draw call overhead)
- `scripts/enemies/enemy_animation_loader.gd` — One-time static `AnimationLibrary` extractor, Mixamo skeleton retargeter, loop setter, and cache for regular & boss FBXs (frees temporary FBX instances immediately to save VRAM)
- `scenes/enemies/enemy_base.tscn` + `scenes/enemies/enemy_base.gd` — Animated `CharacterBody3D` (Layer 6 `EnemyPhysics`) with `NavigationAgent3D` RVO avoidance, `AnimationTree` state machine (`idle`/`walk`/`run`/`attack`/`death`), bone-tracked `HeadHitbox` (Layer 4, 2.5×) & `BodyHitbox` (Layer 3), hit flash, stagger/knockback, throttled spatial 3D groans, melee `Events.player_damaged`, and clean corpse sink/despawn
- `scenes/enemies/enemy_brute.tscn` — Wave 5+ Armored Containment Brute boss variant (`boss/*.fbx`, `1.42×` scale, `1200 HP`, `+500/+550` points, chest-tracked pulsing red `ContainmentCore` + non-shadow `OmniLight3D`, `boss_groan.mp3`)
- `scripts/waves/wave_spawner.gd` — Escalating wave controller wired into `scenes/arena/arena_courtyard.tscn` (`Enemies` + `WaveSpawner` nodes), spawning from `ArenaCourtyard.get_enemy_spawn_points()` with 8s intermission, Wave 1–5 escalation + relentless Wave 6+ endless Brute/sprinter scaling, `wave_start.mp3` & `boss_alarm.mp3`, and strict `max_alive = 20` cap

### Key Created Files (M4)
- `autoload/game_state.gd` — Global run-state, Energy Credits (`credits`), cumulative leaderboard `score`, `kills`, `headshots`, Overclock Perks (`rapid_reload`, `overdrive_speed`, `armor_plating`), and `F11` fullscreen toggle (registered as `GameState` autoload in `project.godot`)
- `scenes/arena/terminal_base.tscn` + `scenes/arena/terminal_base.gd` — Reusable glowing 3D sci-fi economy kiosk (Layer 5 `Interactable` `Area3D`, diegetic 3D labels, non-shadow pulsing `OmniLight3D`, `ui_buy.mp3` / `weapon_click.mp3`, dynamic `[X]` / `[E]` prompts), instanced at all 3 `TerminalAnchors` in `arena_courtyard.tscn` (`Terminal_WeaponWallBuy`, `Terminal_AmmoCrate`, `Terminal_OverclockPerk`)
- `shaders/damage_vignette.gdshader` — Lightweight zero-texture radial crimson edge damage vignette shader for `HUD/DamageVignette`
- Updated `scenes/player/player.gd` + `scenes/player/weapon_manager.gd` — CoD-style Health & Regen, Overclock Perk hooks, pistol-only arena start (keeping `test_range.tscn` 3-weapon unlocked), Gamepad `[X]` buy/reload separation, clean `_exit_tree()` `Events` disconnects, and temporary M4 downed restart shortcut
- Updated `scenes/ui/hud.tscn` + `scenes/ui/hud.gd` — Energy Credits counter, active Perk badges, Aegis Vitals health bar + `[REGEN]` indicator, radial red damage vignette, dynamic terminal prompt, floating score popups, animated Wave Banner, and temporary M4 `DownedOverlay` (replaced by `game_over.tscn` in M5)

### Key Created Files (M5)
- `autoload/leaderboard_manager.gd` — Persistent Top 10 `user://leaderboard.json` manager (`LeaderboardManager` autoload in `project.godot`) with 10 realistic sci-fi booth seed targets, callsign sanitization, rank prediction, and `clear_and_reseed_leaderboard(reseed_defaults)` for F9 Staff Admin wipe/reset
- `scenes/main/main.tscn` + `scenes/main/main.gd` — Root Exhibition Scene Manager (`run/main_scene` in `project.godot`) managing `TITLE_ATTRACT`, `PLAYING`, `PAUSED`, `GAME_OVER`, and `TEST_RANGE` cleanly without orphan signals; drives orbital `AttractCamera` over `arena_courtyard.tscn`, seamless looping `menu_tension.mp3` ↔ `combat_loop.mp3` BGM crossfade, UI SFX routing, and Master bus `AudioEffectLimiter`
- `scenes/ui/title_screen.tscn` + `scenes/ui/title_screen.gd` — Exhibition Title overlay with UIN Saizu logo, `BREACHPOINT: SAIZU` branding, live Top 10 Leaderboard card, visual Controller Guide strip, glowing default-focused `PLAY` button (instant `[A]` / `[START]` launch), and optional `CALIBRATION RANGE` warm-up button
- `scenes/ui/game_over.tscn` + `scenes/ui/game_over.gd` — Full run summary, `NEW #1 HIGH SCORE RECORD!` / `TOP 10 QUALIFIER!` banners + `ui_highscore.mp3`, dual Gamepad Arcade Picker (`↑/↓` letter, `←/→` slot, `LB/RB` quick-jump, `X` clear, `A`/`Start` save) + direct Keyboard typing Name Entry, live leaderboard highlight, and 1-button `< 3s` `PLAY AGAIN [A]`
- `scenes/ui/pause_menu.tscn` + `scenes/ui/pause_menu.gd` — `PROCESS_MODE_WHEN_PAUSED` pause screen with full Gamepad focus navigation, live Look Sensitivity slider (`50%–200%` synced via `GameState`/`Events.sensitivity_settings_changed`), Restart Run, Return to Title, and hidden `F9` Staff Admin Leaderboard Reset confirmation dialog
- Updated `autoload/events.gd`, `autoload/game_state.gd`, `scenes/arena/arena_courtyard.gd`, `scenes/player/player.gd`, `scenes/player/weapon_manager.gd`, `scenes/ui/hud.tscn`, `scenes/ui/hud.gd`, and `project.godot` — Bound `JOY_BUTTON_A` to `ui_accept` & `JOY_BUTTON_B` to `ui_cancel`, added `ArenaCourtyard.prepare_attract_mode()`, removed temporary M4 `DownedOverlay`/restart hacks, parented bullet tracers/impacts to the active arena, enabled native MP3 `loop=true`, and added the non-intrusive top-right `AchievementToastPanel` + fanfare SFX for breaking leaderboard records mid-game

### Known Issues / Blockers & Asset Notes
- **Weapon GLB Filename Note (Resolved in `.tres`):** On disk, `assets/models/weapons/shotgun.glb` contains the MK18 rifle (`lowpolymk18.fbx`) and `assets/models/weapons/rifle.glb` contains the Model 12 pump shotgun (`Model12_shotgun.fbx`). `weapon_rifle.tres` and `weapon_shotgun.tres` are already mapped to the matching models—do not swap them unless the `.glb` files are renamed.
- **GLB Diorama Cleanup (Resolved in `.tres`):** `pistol.glb` isolates `Frame_low` (hiding the 7m display pedestal & extra pistol/clips); `weapon_shotgun.tres` hides `shellshot` and `shell1`–`shell6`; `weapon_rifle.tres` hides `bullets`.
- **Logo Format Fix (Resolved in M2):** `assets/branding/uin_saizu_logo.png` was originally a 3840×3840 WebP renamed to `.png` (`valid=false`); converted to a genuine 2048×2048 RGBA PNG and re-imported cleanly.
- **Note for M3/M4 LightmapGI:** `LightmapGI` must remain a direct child of the scene root `ArenaCourtyard` so Godot scans `NavigationRegion3D/ArenaGeometry` static meshes (`gi_mode = 1`, `add_uv2 = true`).
- **Physics Layer 6 (`EnemyPhysics`):** Added in `project.godot` for enemy `CharacterBody3D` capsules so `WeaponManager` hitscan (`hitscan_mask = 13`: World + EnemyBody + EnemyHead) and `AimAssist` LOS always hit `HitboxArea` zones cleanly.
- **Note for M4 Weapon Progression (Resolved in M4):** `arena_courtyard.gd` (`start_with_pistol_only = true`) locks slots 2–3 on arena start while `test_range.tscn` keeps all 3 weapons unlocked for range testing.
- **Note for M5 Game Over & Pause Integration (Resolved in M5):** Temporary M4 `DownedOverlay` and downed restart shortcut were cleanly removed and replaced by `scenes/main/main.tscn`, `scenes/ui/game_over.tscn`, and `scenes/ui/pause_menu.tscn`.
- **Godot 4 AudioStreamMP3 & Gamepad UI Notes (Resolved in M5):** Never call `.duplicate()` on preloaded `AudioStreamMP3` resources (Godot 4 shallow copy drops raw MP3 data); set `.loop = true` directly on the preloaded stream and in `.mp3.import`. `ui_accept` (`JOY_BUTTON_A`) and `ui_cancel` (`JOY_BUTTON_B`) are now explicitly configured in `project.godot` and reinforced at runtime in `GameState._ensure_gamepad_ui_bindings()`.
- **Note for Display Mode (Updated in M4):** `project.godot` now uses native `1920×1080` with `window/size/mode=3` (Fullscreen) and `F11` toggles Fullscreen/Windowed cleanly.
- *No open bugs or blockers.*

### Session History
- **Pre-Session (Planning):** Master 7-day plan, tracker, and `GEMINI.md` workspace rules created. Ready to begin Session 1 (Phase 0 + Phase 1).
- **Session 1 (M1 Complete):** Synced official title `BREACHPOINT: SAIZU` and Finalized Asset Inventory across all docs; configured dual Gamepad+KBM Input Map, physics layers, and `Events` autoload; built FPS controller, Controller Aim Assist, 3 real-model weapons with procedural recoil/sway/ADS/reload/SFX, HUD, and `test_range.tscn` (verified at 60 FPS; hid floating shotgun shells on reload).
- **Session 2 (M2 Complete):** Converted misnamed WebP `uin_saizu_logo.png` to genuine 2K RGBA PNG; built `arena_courtyard.tscn` + `arena_courtyard.gd` (45m × 45m circular-flow courtyard, central pillar with UIN Saizu decals, 2 catwalks with smooth 19.1° ramps, 4 breach gates + `SpawnPoints`, 3 framed terminal bays + `TerminalAnchors`, 3 glowing UIN Saizu wall monitors, and Perk hologram via `hologram_logo.gdshader`); added `night_overcast_sky.gdshader` midnight storm grading; baked `LightmapGI` (`arena_courtyard.lmbake`) + `NavigationMesh` and verified locked 60 FPS on RTX 3050.
- **Session 3 (M3 Complete):** Inspected regular & boss Mixamo FBXs and built automatic zero-click `EnemyAnimationLoader` + `hit_flash.gdshader`; implemented `enemy_base.tscn`/`.gd` (`NavigationAgent3D` avoidance, `AnimationTree` state machine, bone-tracked Head/Body `HitboxArea`s on Layer 6 `EnemyPhysics`, hit flash, knockback, spatial 3D groans, corpse sink/despawn), `enemy_brute.tscn` Wave 5+ boss with pulsing red chest core, and `wave_spawner.gd` in `arena_courtyard.tscn`; tuned Brute HP (`1200`), 8s intermission, quieter throttled regular groans (`-14 dB`), louder `player_hurt.mp3` (`+4 dB`), and escalating Wave 6+ Brute/sprinter scaling.
- **Session 4 (M4 Complete):** Created `GameState` autoload (`autoload/game_state.gd`) with full CoD Zombies points economy, Overclock Perks, and `F11` fullscreen toggle; built reusable 3D `terminal_base.tscn`/`.gd` and placed all 3 kiosks at `arena_courtyard.tscn`'s `TerminalAnchors` with pistol-only arena start; added CoD-style Health Regeneration, `damage_vignette.gdshader`, active perk badges, floating score popups, and animated Wave Banners in `hud.tscn`/`.gd`; fixed orphan autoload signal disconnects on scene reload and switched `project.godot` to native `1920×1080` fullscreen (`m4-economy-and-terminals`).
- **Session 5 (M5 Complete):** Built `LeaderboardManager` (`user://leaderboard.json` Top 10 persistence + demo seeds), `Main` root scene manager (`run/main_scene`), Attract Mode courtyard orbit camera, `TitleScreen`, `GameOverScreen` (Gamepad Arcade Picker + Keyboard Name Entry + `< 3s` Play Again), and `PauseMenu` (live Look Sensitivity slider + hidden `F9` Staff Admin reset); fixed Godot 4 `ui_accept`/`ui_cancel` Gamepad A/B bindings and `AudioStreamMP3` BGM playback/looping (`menu_tension.mp3` `-1.5 dB` ↔ `combat_loop.mp3` `-2.5 dB` + Master bus limiter); added noticeable non-intrusive mid-game Leaderboard Record Achievement toast with `ui_highscore.mp3` fanfare (`m5-exhibition-mode`).

---

## 4. NEXT SESSION PROMPT (Copy & Paste Into New Antigravity Session)

```text
We are building "BREACHPOINT: SAIZU" (a realistic Godot 4.7.1 Forward+ CoD Zombies-style Wave Survival FPS for a live university exhibition booth, targeting locked 60 FPS at 1920x1080 on an RTX 3050 4GB Laptop).

Please follow GEMINI.md strictly, read docs/MASTER_PLAN.md and docs/PROJECT_TRACKER.md first, and verify the existing workspace file tree before writing code.

CURRENT GOAL — SESSION 6 (Phase 6 / Milestone 6: Feature Freeze, Blind Playtest Fixes, Wave 8+ RTX 3050 Stress Test, Windows `.exe` Export & 6 High-Res 1920x1080 Screenshots):
1. ENFORCE STRICT FEATURE FREEZE — ZERO new gameplay features allowed! Focus strictly on stability, bug fixes, UX polish for first-time booth visitors, RTX 3050 60 FPS verification, Windows `.exe` export, and crisp 1920x1080 screenshots for the Day 7 pamphlet.
2. Audit the full codebase for any exhibition-booth edge cases, leaks, or crash risks during a 6-hour unattended exhibition:
   - Verify every scene/script properly disconnects `Events` signals in `_exit_tree()` and frees temporary nodes (tracers, impact marks, score popups, enemy corpses) across Wave 8+ stress runs and rapid Play Again / Title transitions.
   - Verify `user://leaderboard.json` and `F9` Admin Reset behave cleanly inside an exported standalone Windows `.exe` (zero hardcoded `res://` write attempts, zero missing preloads/export filter gaps for `.fbx`, `.glb`, `.tres`, `.lmbake`, `.exr`, `.hdr`, `.mp3`, `.png`).
   - Check if any UX friction remains for blind first-time controller playtesters (first 10 seconds clarity on Title, Wave 1 start, terminal prompts, pause/resume, and Game Over name entry).
3. Add a clean, zero-overhead **Pamphlet Screenshot Helper** (optional lightweight shortcut such as `F12` in `GameState` saving crisp lossless 1920x1080 PNGs directly to `user://screenshots/` or `docs/screenshots/` if helpful — or guide the user cleanly if they prefer Windows/Godot capture) so capturing the 6 required exhibition screenshots is effortless without breaking feature freeze.
4. Guide the user step-by-step (exact click-by-click Godot 4.7.1 instructions) through:
   - Running a **Blind Controller Playtest** with 2–3 friends (no verbal tutorial) and fixing any concrete UX bugs or friction they report.
   - Running a **Wave 8+ RTX 3050 Stress Test** (checking Godot Profiler / Monitors: locked 60 FPS, VRAM < 3.5 GB, zero audio clipping, zero crashes).
   - Exporting the standalone **Windows Desktop `.exe`** (`Project -> Export -> Windows Desktop` with proper export preset / `export_presets.cfg`, embedded PCK or clean folder, forcing RTX 3050 in Windows Graphics Settings, and testing the `.exe` outside Godot).
   - Capturing the **6 high-res 1920x1080 PNG screenshots** required by `docs/MASTER_PLAN.md` (1. Title screen + UIN Saizu logo + Leaderboard, 2. ADS combat action shot, 3. Headshot/hitmarker + muzzle flash moment, 4. Glowing Overclock Perk Terminal + UIN Saizu hologram, 5. Wave 5 Boss Brute showdown, 6. Game Over high-score leaderboard screen).
5. Do NOT overwrite calibrated M1, M3, M4, or M5 `@export` feel/economy/audio values or break M2's baked `LightmapGI` / `NavigationRegion3D`. Do NOT start Milestone 7 (final Canva/Figma pamphlet assembly & booth submission ZIP) yet.
6. End with a clear Milestone 6 Verification & Release Candidate Checklist and the exact Git commit command (`m6-release-candidate`).
```