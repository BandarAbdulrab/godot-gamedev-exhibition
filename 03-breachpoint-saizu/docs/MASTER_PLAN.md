# BREACHPOINT: SAIZU — 7-Day Master Development Plan

> **Genre:** Call of Duty Zombies-Style Endless Wave Survival FPS (3D, Semi-Realistic)
> **Engine:** Godot 4 (Forward+ Renderer)
> **Target Audience:** Live University Exhibition Booth Visitors (Gamepad-First + Keyboard/Mouse Fallback)
> **Prize Loop:** Live Local Leaderboard (Highest Score & Highest Wave win booth prizes)
> **AI Workflow:** Antigravity (Neon High) for Architecture, Systems & UI + Human Manual Calibration for Controller Feel & Level Polish

---

## 1. Hard Constraints & Compliance Checklist

Every milestone must respect these non-negotiable constraints:

1. **Exhibition-Ready Playability:**
   - Any visitor must understand how to move, aim, and shoot within **5 seconds** (zero long tutorials).
   - Average run lasts **2–4 minutes** to keep the booth line moving while creating intense spectator energy.
   - **Full Gamepad Support (Xbox/PlayStation layouts)** with built-in **Controller Aim Assist** (slowdown + subtle magnetism + ADS chest snap).
   - **3-Second Restart Loop** (`Press A / Enter to Play Again`) and automatic local leaderboard saving (`user://leaderboard.json`).
2. **Mandatory Project Rules:**
   - **Zero SARA Content:** Pure sci-fi bio-cyber containment breach theme. Enemies are malfunctioning security drones/bio-cyber test drones or mutated containment constructs (no religious, ethnic, racial, or political symbolism).
   - **UIN Saizu Logo Integration (Diegetic + UI):**
     - Glowing wall monitors (`StandardMaterial3D` Emission) inside the arena.
     - Weathered concrete `Decal` on the central courtyard pillar.
     - Floating holographic banner above the Perk/Upgrade Terminal.
     - Clean header placement on the Title Screen, Leaderboard, and Pamphlet.
   - **Narrative Pamphlet Deliverable:** Includes Game Title, Background Story, In-Game Screenshots, Controls Guide, and Group Member Names/Roles.
3. **Target Hardware Budget (Exhibition Laptop):**
   - **CPU:** Intel Core i9-13900H | **RAM:** 16 GB | **GPU:** NVIDIA GeForce RTX 3050 Laptop (**4 GB VRAM**)
   - **Performance Target:** Locked **60 FPS at 1920×1080**.
   - **4 GB VRAM Safety Rules:**
     - Use **1K or 2K PBR textures maximum** (never 4K across the map).
     - Use **Baked `LightmapGI` + `ReflectionProbe` + `SSAO` + `ACES Filmic Tonemapping` + `Volumetric Fog` + subtle `Glow`**.
     - **DISABLE** real-time `SDFGI` and `SSR` (too heavy for 4 GB VRAM at 1080p60).
     - Limit real-time shadow-casting lights to **1–3 key lights** (use non-shadow `OmniLight3D` for muzzle flashes and terminal glows).
     - Force Windows Graphics Settings to run Godot and the exported `.exe` on the **RTX 3050** (not Intel Iris Xe).

---

## 2. Core Game Design & Dopamine Loop

### 2.1 Background Story (SARA-Safe Sci-Fi)
During a midnight energy spike at **Research Sector Saizu**, an automated bio-cyber containment bay loses primary power. Corrupted autonomous test constructs breach the lower security gates and swarm the central courtyard. Deployed as the facility's emergency **Aegis Security Unit**, you must hold the lockdown perimeter, earn Energy Credits from neutralized threats, unlock upgraded weaponry and tactical overclocks at surviving terminals, and survive as many waves as possible before the core fails.

### 2.2 Core Gameplay Mechanics
- **Movement:** Smooth FPS walk, sprint (`L3` / `Shift`), crouch (`B` / `Ctrl`), jump (`A` / `Space`).
- **3-Weapon Progression:**
  1. **Starter Pistol (`Pulse-9`)** — Free, snappy, crisp headshots, reliable Wave 1–2 weapon.
  2. **Assault Rifle (`VX-47 Carbine`)** — Wall-Buy Terminal (**750 pts**), automatic fire, high DPS, controlled recoil.
  3. **Tactical Shotgun (`Breacher-12`)** — Wall-Buy Terminal (**1,200 pts**), multi-pellet cone blast, heavy knockback + screen punch.
- **Dopamine Feedback Stack:**
  - Dynamic crosshair bloom + crisp X-shaped hitmarker (White = body hit, Gold/Red = headshot/kill).
  - **2.5× Headshot Multiplier** with an unmistakable loud metallic *ding* audio cue.
  - Procedural weapon recoil kick, camera punch, muzzle flash light, and reload tilt animation.
  - Floating `+60` / `+100 HEADSHOT` score popups.
  - **CoD-Style Health Regeneration:** Red vignette pulses at screen edges when hit; automatically regenerates after 4.0 seconds without taking damage.
- **Points Economy & 3 Glowing In-World Terminals (`X` / `Square` / `E` to interact):**
  - `+10 pts` per hit | `+60 pts` per kill | `+100 pts` per headshot kill | `+250 pts` per wave clear bonus.
  - **Terminal A — Weapon Wall-Buys** (Rifle: 750 pts, Shotgun: 1,200 pts).
  - **Terminal B — Ammo Resupply Crate** (300 pts to refill active weapon).
  - **Terminal C — Overclock Perk Station** (600 pts for selectable/rotating perks: *Rapid Reload*, *Overdrive Speed*, or *Armor Plating +50 Max HP*).
- **Wave Escalation:**
  - **Wave 1 (Confidence Builder):** 6 slow shamblers so every booth visitor gets kills immediately.
  - **Wave 2:** 10 enemies (mix of walkers + first joggers).
  - **Wave 3–4:** 14–18 enemies with fast sprinters + tighter spawn cadence.
  - **Wave 5 (Boss Wave):** Includes 1–2 **Armored Containment Brutes** (larger scale, glowing red core, 4× HP, +500 bonus points).
  - **Wave 6+:** Endless scaling (`enemy_count`, `hp_scale`, `speed_scale` capped to keep 60 FPS with max 20 simultaneous active enemies).

---

## 3. Clean Project Folder Structure

```text
sector-saizu/
├── GEMINI.md                     # Auto-loaded Antigravity workspace rules
├── docs/
│   ├── MASTER_PLAN.md            # This master blueprint
│   ├── PROJECT_TRACKER.md        # Live checklist & Next Session Prompt hub
│   └── PAMPHLET_CONTENT.md       # Created on Day 6–7
├── assets/
│   ├── branding/                 # uin_saizu_logo.png
│   ├── models/
│   │   ├── weapons/              # pistol.glb, rifle.glb, shotgun.glb
│   │   ├── enemies/              # zombie_rig.fbx + AnimationLibrary .res
│   │   └── props/                # terminal.glb, crate.glb, barricade.glb
│   ├── textures/                 # 1K/2K PBR folders (concrete, asphalt, metal)
│   ├── hdri/                     # night_rain_overcast.hdr
│   └── audio/
│       ├── sfx/                  # shots, reload, hitmarker, headshot_ding, groan
│       └── music/                # dark_ambient_loop.ogg, wave_horn.wav
├── autoload/
│   ├── events.gd                 # Global signal bus (zero hardcoded node paths)
│   ├── game_state.gd             # Score, wave, credits, perks, game over state
│   └── leaderboard_manager.gd    # Persistent user://leaderboard.json save/load
├── scenes/
│   ├── main/
│   │   ├── main.tscn             # Root scene manager (Menu <-> Arena)
│   │   └── test_range.tscn       # Day 1 calibration shooting gallery
│   ├── player/
│   │   ├── player.tscn           # CharacterBody3D + Camera + WeaponRig + AimAssist
│   │   └── weapon_manager.gd
│   ├── enemies/
│   │   ├── enemy_base.tscn       # CharacterBody3D + NavAgent + Head/Body Hitboxes
│   │   └── enemy_brute.tscn      # Inherited Boss variant
│   ├── arena/
│   │   ├── arena_courtyard.tscn  # 45m x 45m PBR lockdown bay + UIN Saizu branding
│   │   └── terminal_base.tscn    # Reusable interactable buy/perk terminal
│   └── ui/
│       ├── hud.tscn              # Crosshair, hitmarker, ammo, wave, score, prompts
│       ├── title_screen.tscn     # Live leaderboard + Attract Mode + Play button
│       ├── game_over.tscn        # Name entry + Top 10 board + Instant Restart
│       └── pause_menu.tscn       # Resume, sensitivity slider, Admin Reset (F9)
└── shaders/
    ├── hit_flash.gdshader        # Brief white flash when enemy takes damage
    └── hologram_logo.gdshader    # Sci-fi scanline glow for UIN Saizu logo
```

---

## 4. Complete 7-Day Phase & Milestone Schedule

### Phase 0 — Project Bootstrap & Asset Staging (Day 1 Morning | ~2 Hours)
**Goal:** Zero-error Godot 4 project, Git initialized, real starter assets staged in `assets/`, and Antigravity connected.
- **Tasks:**
  - Create Godot 4 (`Forward+`) project in `sector-saizu/`.
  - Force Windows Graphics Settings → `High Performance (RTX 3050)` for Godot.
  - Initialize Git repo (`git init`) and `.gitignore` (ignore `.godot/`).
  - Place `GEMINI.md`, `docs/MASTER_PLAN.md`, and `docs/PROJECT_TRACKER.md`.
  - Stage core assets: `uin_saizu_logo.png`, 3 free PBR weapon `.glb`s, 1 Mixamo enemy rig + 5 animations (Walk, Run, Attack, Hit React, Death), 4 ambientCG 1K/2K PBR texture sets, 1 Poly Haven dark overcast HDRI, and basic CC0 SFX.
- **Verification Gate:** Project opens cleanly in Godot with zero console errors; initial Git commit `m0-bootstrap` created.

---

### Phase 1 — Milestone 1: FPS Controller, 3 Weapons & Controller Aim Assist (Day 1 Afternoon)
**Goal:** Shooting feels tight, punchy, and effortless on a gamepad inside `test_range.tscn`.
- **AI Agent Builds:**
  - Autoloads: `Events.gd`, `GameState.gd`.
  - Input Map supporting **Gamepad + Keyboard/Mouse** seamlessly (`move`, `look`, `fire`, `ads`, `reload`, `jump`, `sprint`, `interact`, `weapon_swap`, `pause`).
  - `player.tscn`: Smooth movement, sprint, crouch, camera bob, and damage vignette.
  - `weapon_manager.gd`: Modular `WeaponData` custom `Resource` for Pistol, Assault Rifle, and Shotgun (damage, fire rate, spread, recoil, mag size, reload time, pellet count).
  - **Controller Aim Assist Module:** Reticle sensitivity slowdown over enemies (`@export var aa_slowdown := 0.45`), subtle magnetism cone, and gentle ADS snap.
  - Basic `hud.tscn`: Dynamic crosshair, hitmarker flash, headshot *ding*, ammo counter.
  - `test_range.tscn`: Flat shooting gallery with static Head + Body target dummies to tune feel.
- **Human Calibration Gate (CRITICAL):**
  - Plug in controller. Test right-stick deadzone, look curve, ADS zoom, recoil kick, and aim-assist lock on moving/static targets. Adjust `@export` sliders until aiming feels natural.
  - Commit `m1-fps-and-weapons`.

---

### Phase 2 — Milestone 2: Semi-Realistic PBR Arena & UIN Saizu Branding (Day 2)
**Goal:** One cohesive, moody, atmospheric 45m × 45m lockdown arena running at locked 60 FPS on RTX 3050.
- **AI Agent + Human Build:**
  - Circular-flow layout (`arena_courtyard.tscn`) so players can "train" zombies around cover without getting unfairly trapped in dead ends:
    - Central reactor/monument pillar (with weathered UIN Saizu `Decal`).
    - 2 elevated side catwalks with ramps and guardrails.
    - 4 glowing breach spawn gates on the perimeter.
    - 3 dedicated spots for Weapon, Ammo, and Perk terminals.
  - **Visual Realism Pass:**
    - Apply 1K/2K ambientCG PBR materials (wet concrete, dark asphalt, brushed steel, hazard stripes).
    - Configure `WorldEnvironment`: Poly Haven night/overcast HDRI, **ACES Filmic Tonemapping**, `SSAO`, subtle `Volumetric Fog`, `Glow/Bloom`.
    - Add 2–3 moody overhead spotlights + glowing red/cyan containment strip lights.
    - Build `hologram_logo.gdshader` and place UIN Saizu logo on wall monitors + central hologram.
    - Bake `LightmapGI` + `ReflectionProbe` and bake `NavigationMesh` (`NavigationRegion3D`).
- **Human Verification Gate:**
  - Walk the entire arena with the controller. Check Godot Profiler: confirm **60+ FPS** and VRAM well under 3.5 GB.
  - Commit `m2-realistic-arena`.

---

### Phase 3 — Milestone 3: Animated Enemies, Hitboxes & Wave Spawner (Day 3)
**Goal:** Fluid, non-stiff enemies chase the player, react to bullets, die satisfyingly, and spawn in escalating waves.
- **Human Prep (~25 mins):** Import Mixamo `.fbx` rig + 5 animations into Godot and save as a clean `AnimationLibrary`.
- **AI Agent Builds:**
  - `enemy_base.tscn`: `NavigationAgent3D` pathfinding with avoidance, `AnimationTree` state machine (`Walk` / `Run` / `Attack` / `HitReact` / `Death`), separate `HeadHitbox` (2.5× damage + forgiving capsule size) and `BodyHitbox` (`Area3D`s).
  - `hit_flash.gdshader` + hit stagger + knockback impulse + death fade/despawn pooling so corpses never tank FPS.
  - `wave_spawner.gd`: Spawns from the 4 perimeter breach gates with wave intermission timer (5 seconds), wave start horn, enemy count/HP/speed scaling, and max-alive cap (20) for RTX 3050 stability.
  - `enemy_brute.tscn`: Wave 5 glowing heavy boss variant.
- **Human Calibration Gate:**
  - Fight through Waves 1–5 with the controller. Tune enemy sprint speed, melee attack reach, headshot hitbox forgiveness, and spawn pacing so Wave 1 is fun for beginners and Wave 4–5 gets intense.
  - Commit `m3-enemies-and-waves`.

---

### Phase 4 — Milestone 4: CoD Zombies Economy, Terminals & Health Regen (Day 4)
**Goal:** Complete strategic survival loop where killing funds better guns, ammo, and perks.
- **AI Agent Builds:**
  - Points economy wired through `Events.gd` (`+10` hit, `+60` kill, `+100` headshot, `+250` wave clear).
  - `terminal_base.tscn`: Glowing 3D terminal with proximity `Area3D` showing dynamic controller prompt (`[X] Buy VX-47 Carbine — 750 PTS` or red `NEED 750 PTS`).
  - 3 configured terminals in `arena_courtyard.tscn`:
    1. **Armory Wall-Buy** (unlocks Rifle & Shotgun into weapon slots).
    2. **Ammo Resupply Crate** (refills reserve ammo for 300 pts).
    3. **Overclock Perk Station** (Speed Boost, Rapid Reload, Max Armor).
  - Player Health Regeneration + low-health red screen vignette + heartbeat SFX.
  - Floating damage/score popups and Wave Banner HUD animation (`WAVE 3 — CONTAINMENT FAILING`).
- **Human Calibration Gate:**
  - Play 3 full runs. Verify players can realistically afford the Rifle by Wave 2 and first Perk by Wave 3.
  - Commit `m4-economy-and-terminals`.

---

### Phase 5 — Milestone 5: Exhibition Booth Mode, Leaderboard & Audio Polish (Day 5)
**Goal:** Turn the playable game into an unattended-ready arcade exhibition showcase.
- **AI Agent Builds:**
  - `leaderboard_manager.gd`: Saves/loads Top 10 entries (`name`, `score`, `wave`, `headshots`) to `user://leaderboard.json` with pre-seeded placeholder scores to beat.
  - `title_screen.tscn`: Shows UIN Saizu logo, Game Title, live Top 10 Leaderboard, `Press A / Click to Play`, and **Attract Mode** (slow cinematic camera orbit over the dark lit arena).
  - `game_over.tscn`: Shows run summary (Final Score, Wave Reached, Headshots), highlights if player beat a leaderboard record, quick Name Entry (supports keyboard OR gamepad D-pad/letter picker), and 1-button `Play Again`.
  - `pause_menu.tscn`: Resume, Look Sensitivity slider (instant adjustment for picky visitors), Restart, and hidden **Admin Clear Leaderboard** shortcut (`F9` + confirmation) to wipe test scores before the expo opens.
  - Full Audio Pass: Layered dark ambient loop, rain/hum background, punchy weapon SFX with slight random pitch variation (`0.95–1.05`), zombie spatial 3D audio (`AudioStreamPlayer3D`), UI click sounds.
- **Human Calibration Gate:**
  - Test the full booth cycle 5 times without touching the keyboard: Sit down → Press Start → Play → Die → Enter Name → Leaderboard updates → Instant Restart.
  - Commit `m5-exhibition-mode`.

---

### Phase 6 — Milestone 6: Playtest, Stress Test, Export & Screenshots (Day 6)
**Goal:** Feature freeze. Bulletproof stability and crisp visual assets for the pamphlet.
- **Tasks:**
  - **Zero new features allowed.** Bug fixes and tuning only.
  - Have 2–3 classmates playtest using the controller *without* explaining the controls. Fix anything confusing within the first 10 seconds.
  - Wave 8+ stress test on RTX 3050: confirm zero crashes, zero audio clipping, locked 60 FPS.
  - Export Windows `.exe` (`Project → Export → Windows Desktop`) and test the standalone `.exe` outside Godot.
  - Capture **6 high-res 1920×1080 PNG screenshots**:
    1. Title screen + UIN Saizu logo + Leaderboard.
    2. Player aiming down sights at incoming wave (action shot).
    3. Headshot/hitmarker combat moment with muzzle flash.
    4. Interacting with the glowing Overclock Perk Terminal + UIN Saizu hologram.
    5. Wave 5 Boss Brute showdown.
    6. Game Over high-score leaderboard screen.
- **Verification Gate:** Standalone `.exe` runs flawlessly on the exhibition laptop. Commit `m6-release-candidate`.

---

### Phase 7 — Milestone 7: Narrative Pamphlet & Booth Readiness (Day 7)
**Goal:** Deliver a print/PDF-ready pamphlet and booth materials that match the game's polish.
- **Tasks:**
  - Assemble a bi-fold or tri-fold pamphlet in **Canva or Figma**:
    - **Front Cover:** Title (*BREACHPOINT: SAIZU*), tagline, hero screenshot, UIN Saizu logo.
    - **Inside Left:** Background story (2–3 crisp paragraphs, 100% SARA-safe).
    - **Inside Center:** Core mechanics + clean Xbox/PS Controller button layout diagram.
    - **Inside Right:** 3–4 annotated gameplay screenshots.
    - **Back Cover:** Group member names, Student IDs (NIM), individual roles, and tech stack credits.
  - Print a small booth sign showing the **Booth Challenge & Prize Rules** (e.g., *"Beat #1 on the Leaderboard — Win Rp 10,000!"*).
  - Clear test leaderboard entries using `F9`, pack spare USB controller cable + laptop charger.
- **Final Sign-Off:** Final backup ZIP of `.exe` + Godot project + Pamphlet PDF. Commit `m7-final-submission`.