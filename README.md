# Godot 4 Game Development — UAS Exhibition Showcase

A collection of **three Godot Engine 4 games** developed for the **Game Development course** and showcased by **Kelompok 5 (Group 5)** at the **UAS Game Exhibition — Techno Creative Fest (UIN Saizu)**.

Together, these three projects trace a full progression across the course: starting from a **2D retro platformer**, advancing into a **3D cross-platform adventure**, and culminating in a **3D PBR wave-survival FPS** built specifically for live exhibition booth play.

<p align="center">
  <img src="showcase/exhibition-booth.jpg" alt="Kelompok 5 Exhibition Booth at Techno Creative Fest" width="49%" />
  <img src="showcase/exhibition-backdrop.jpg" alt="Kelompok 5 at Techno Creative Fest Backdrop" width="49%" />
</p>

---

## Games in This Repository

| # | Folder | Game Title | Genre | Renderer | Platforms / Input |
| :-: | :--- | :--- | :--- | :--- | :--- |
| **01** | [`01-2d-platformer/`](01-2d-platformer/README.md) | **Platform Jumper** | 2D Retro Platformer | GL Compatibility | Keyboard, Gamepad, Touch (Virtual Joystick) |
| **02** | [`02-gamedev-saintek-3d/`](02-gamedev-saintek-3d/README.md) | **Game Dev Saintek 3D** | 3D Action-Adventure Platformer | Mobile (Godot 4) | Keyboard/Mouse, Gamepad, Android Touch |
| **03** | [`03-breachpoint-saizu/`](03-breachpoint-saizu/README.md) | **BREACHPOINT: SAIZU** | 3D Wave-Survival FPS | Forward+ (PBR) | Gamepad-First & Keyboard/Mouse |

### Also Showcased at Our Booth
* **Nusantara Quiz Party 3D** — Our group's fourth exhibition title, created by a teammate in **Kelompok 5** and presented alongside these three games at our Techno Creative Fest booth.

---

## Project Highlights

### 01. [Platform Jumper](01-2d-platformer/README.md)
* Classic 16×16 pixel-art 2D platformer with double-jumping, patrol mushroom enemies, moving platforms, cherry collectibles, heart-based health tracking, pause menu, and multi-level progression.
* Built with both keyboard/gamepad controls and an on-screen virtual touch joystick.

### 02. [Game Dev Saintek 3D](02-gamedev-saintek-3d/README.md)
* Third-person 3D island platformer & action-adventure starring Sophia across custom ocean shaders (desktop + mobile variants), moving platforms, checkpoints, hazards, patrolling mobs, projectile combat, collectible coins, and a goal chest.
* Exportable to both **Windows** and **Android** with responsive touch controls.

### 03. [BREACHPOINT: SAIZU](03-breachpoint-saizu/README.md)
* Flagship exhibition 3D FPS set inside a rain-lit 45m PBR courtyard featuring an in-world **UIN Saizu** hologram, 3 realistic weapons (Pistol, Rifle, Shotgun), bone-tracked headshot hitboxes, escalating Mixamo enemy waves with an Armored Containment Brute boss, an Energy Credits economy with Weapon/Ammo/Overclock terminals, attract mode, and a persistent live exhibition leaderboard.

<p align="center">
  <img src="03-breachpoint-saizu/docs/screenshots/saizu_2026-12-10_18-49-26_01.png" alt="BREACHPOINT: SAIZU In-Game Screenshot" width="85%" />
</p>

---

## Repository Structure

```text
godot-gamedev-exhibition/
├── README.md
├── .gitignore
├── showcase/                    # Exhibition booth photos & team banner
├── 01-2d-platformer/            # Game 1 — Platform Jumper (Godot 4 project)
├── 02-gamedev-saintek-3d/       # Game 2 — Game Dev Saintek 3D (Godot 4 project)
└── 03-breachpoint-saizu/        # Game 3 — BREACHPOINT: SAIZU (Godot 4 project + docs)
```

Each numbered folder is a completely standalone Godot 4 project with its own `project.godot` file.

---

## Getting Started

> **Note on Repository Size:** Because `03-breachpoint-saizu` includes high-resolution 3D weapon models, Mixamo enemy animations, and PBR textures, cloning the full repository downloads approximately **500 MB** of source and assets.

### Running from Source (Godot Engine 4)
1. Install **[Godot Engine 4](https://godotengine.org/download)** (projects were built and tested on Godot 4.7).
2. Clone this repository:
   ```bash
   git clone https://github.com/BandarAbdulrab/godot-gamedev-exhibition.git
   ```
3. Open **Godot Project Manager** → click **Import** → select the `project.godot` file inside whichever game folder you want to run:
   * `01-2d-platformer/project.godot`
   * `02-gamedev-saintek-3d/project.godot`
   * `03-breachpoint-saizu/project.godot`
4. Press **F5** to play!

### Playable Builds (No Godot Required)
Exported binaries (Windows `.exe` and Android `.apk`) are excluded from Git tracking and distributed via **[GitHub Releases (`v2.0.0-exhibition`)](https://github.com/BandarAbdulrab/godot-gamedev-exhibition/releases/tag/v2.0.0-exhibition)**:
* **BREACHPOINT: SAIZU (Windows):** `BREACHPOINT_SAIZU.exe`
* **Game Dev Saintek 3D (Windows & Android):** `GameDevSaintek3D.exe` / `GameDevSaintek3D.apk`

---

## Credits — Kelompok 5 (Group 5)

All four games (including **Nusantara Quiz Party 3D**) were exhibited together as **Kelompok 5** at the **Techno Creative Fest — UAS Game Development Exhibition (UIN Saizu)**.

<p align="center">
  <img src="showcase/group-5-members.jpg" alt="Kelompok 5 Members Banner" width="80%" />
</p>

**Kelompok 5 Members:**
1. **Aura Safira**
2. **Bandar Qaid Ahmed** *(Developer of the 3 Godot 4 games in this repository)*
3. **Cahyo Aji**
4. **Desy Arifah**
5. **Firja Bahy Nadhif**
6. **Rio Alwi**
7. **Vani Oktaviani**

---

## License

See individual game folders for asset attributions and credits. Source code in this showcase is shared for educational and portfolio purposes.
