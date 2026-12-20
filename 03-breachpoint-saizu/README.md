# BREACHPOINT: SAIZU

> *"Hold the Perimeter. Beat the Board. Survive the Breach."*

A **3D Wave-Survival First-Person Shooter** built in **Godot Engine 4 (Forward+)** for the **Techno Creative Fest — UAS Game Exhibition (UIN Saizu)** by **Kelompok 5**.

<p align="center">
  <img src="docs/screenshots/saizu_2026-12-10_18-49-26_01.png" alt="BREACHPOINT: SAIZU Gameplay" width="85%" />
</p>

---

## Story

At 00:05 hours, an unscheduled power surge struck **Research Sector 05**, knocking out the primary containment grid. Activated as the facility's last **Aegis Defense Unit**, you must hold the central courtyard against escalating waves of corrupted autonomous constructs—culminating in heavily armored **Containment Brutes**—while spending harvested Energy Credits at surviving terminals to survive and claim #1 on the live exhibition leaderboard.

---

## Key Features

* **Tactical Gunplay & 3 Weapons:** Pistol, Rifle, and Shotgun with ADS, recoil kick, spread, smart gamepad aim assist, and muzzle flash feedback (`scenes/player/weapon_manager.gd`).
* **Animated Enemies & Boss Waves:** Mixamo-rigged enemies with bone-tracked hitboxes (**2.5× headshot damage**), hit flash feedback, and escalating wave scaling (`scripts/waves/wave_spawner.gd`).
* **Points Economy & Interactive Terminals:** Earn Energy Credits per takedown and spend them mid-fight at glowing **Weapon**, **Ammo**, and **Overclock Perk** terminals (`autoload/game_state.gd`).
* **Rain-Lit PBR Arena:** 45m courtyard with NavMesh pathfinding, baked lighting, reflection probes, atmospheric volumetric fog, and an in-world **UIN Saizu** hologram (`scenes/arena/arena_courtyard.tscn`).
* **Exhibition Mode:** Attract mode title screen, pause menu, mid-game record notifications, combat/menu BGM, and a persistent live **Leaderboard** (`autoload/leaderboard_manager.gd`).
* **Gamepad-First & KB/M Support:** Full Xbox/PlayStation controller navigation across gameplay and every UI menu, plus standard Keyboard & Mouse controls.

---

## Controls

| Action | Gamepad (Xbox / PS) | Keyboard & Mouse |
| :--- | :--- | :--- |
| **Move / Sprint** | Left Stick / `L3` | `W` `A` `S` `D` / `Shift` |
| **Aim** | Right Stick (with Aim Assist) | Mouse |
| **Aim Down Sights** | `LT` / `L2` | Right Click |
| **Fire** | `RT` / `R2` | Left Click |
| **Reload / Interact** | `X` / Square | `R` / `E` |
| **Switch Weapon** | `Y` / Triangle | `1` `2` `3` / Scroll |
| **Jump** | `A` / Cross | `Space` |
| **Pause** | Start / Options | `Esc` |

---

## Documentation

Full development milestones, architecture notes, and exhibition materials are included in [`docs/`](docs/):
* [`docs/MASTER_PLAN.md`](docs/MASTER_PLAN.md) — Architecture & milestone blueprint
* [`docs/PROJECT_TRACKER.md`](docs/PROJECT_TRACKER.md) — Calibrated feel values & milestone log (`m0`–`m6`)
* [`docs/PAMPHLET_BLUEPRINT.md`](docs/PAMPHLET_BLUEPRINT.md) — Exhibition booth tri-fold pamphlet design
* [`docs/ASSETS_CHECKLIST.md`](docs/ASSETS_CHECKLIST.md) — 3D models, PBR textures, and audio inventory

---

## Running in Godot

1. Open **Godot Project Manager** (Godot 4.7+, Forward+ capable GPU recommended).
2. Click **Import** and choose `03-breachpoint-saizu/project.godot`.
3. Press **F5** to launch `scenes/main/main.tscn`.
