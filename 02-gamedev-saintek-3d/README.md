# Game Dev Saintek 3D

A third-person **3D Action-Adventure Platformer** developed in **Godot Engine 4** using **GDScript** (Mobile renderer) for the Game Development course and showcased at the UAS Exhibition.

---

## Features

* **Third-Person 3D Platforming & Combat:** Control Sophia across elevated islands with jumping, aiming, and projectile combat (`scripts/weapon.gd`, `scripts/projectile.gd`).
* **Custom Ocean Shaders:** Stylized animated water surface with both high-quality desktop (`ocean.gdshader`) and optimized mobile (`ocean_mobile.gdshader`) shaders plus an out-of-bounds ocean killzone (`scripts/ocean_killzone.gd`).
* **Level Mechanics:** Moving platforms (`scripts/moving_platform.gd`), hazard obstacles (`scripts/hazard.gd`), checkpoint respawns (`scripts/checkpoint.gd`), collectible coins (`scripts/collectible.gd`), patrolling mobs (`mob.gd`), and a victory goal chest (`scripts/goal_chest.gd`).
* **Cross-Platform Support:** Playable on **Windows** (Keyboard/Mouse & Gamepad) and **Android** with custom on-screen touch controls (`scripts/touch_controls.gd`).
* **HUD & Audio System:** Score, coin counter, HP, elapsed timer (`scripts/hud.gd`), and pooled BGM/SFX playback (`scripts/audio_manager.gd`).

---

## Controls

| Action | Keyboard / Mouse | Gamepad | Mobile |
| :--- | :--- | :--- | :--- |
| **Move** | `W` `A` `S` `D` / Arrow Keys | Left Stick | Virtual Joystick |
| **Jump** | `Space` | `A` / Cross | Touch Button |
| **Shoot** | `F` / Left Click | `RT` / `X` | Touch Button |
| **Aim / Camera** | Mouse / Right Click | Right Stick / `LT` | Touch Drag |

---

## Running in Godot

1. Open **Godot Project Manager** (Godot 4.7+).
2. Click **Import** and choose `02-gamedev-saintek-3d/project.godot`.
3. Press **F5** to launch `game.tscn`.
