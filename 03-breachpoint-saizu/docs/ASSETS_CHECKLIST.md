# Free Assets & Import Checklist (RTX 3050 4 GB VRAM Safe)

> **Goal:** Stage real, semi-realistic PBR assets in under 60–90 minutes so Antigravity builds directly against real files instead of placeholder cubes.
> **VRAM Rule:** Always download **1K or 2K** textures (never 4K) and **`.glb`** (or Mixamo `.fbx`) models.

---

## 1. Branding (Required)
- [ ] **UIN Saizu Logo** (`assets/branding/uin_saizu_logo.png`)
  - Use a clean, high-resolution **transparent PNG** of the official UIN Saizu logo.
  - Antigravity will apply this to glowing arena wall monitors, concrete decals, the Perk Terminal hologram, and the Title/Leaderboard screen.

---

## 2. Weapons (3 Free PBR `.glb` Models)
**Where to get them:** [Sketchfab](https://sketchfab.com/) (Filter: **Downloadable** + **Free** + **glTF / .glb**) or [Poly Pizza](https://poly.pizza/) / [Quaternius](https://quaternius.com/) (Sci-Fi / Modern packs).
*Tip: Static (unrigged) weapon meshes are completely fine—Antigravity will animate recoil, sway, and reload tilt smoothly via code.*

- [ ] **Starter Pistol** → `assets/models/weapons/pistol.glb`
  - *Search terms:* `"tactical pistol free pbr"`, `"sci-fi handgun low poly"`, `"9mm pistol game ready"`
- [ ] **Assault Rifle (Wall-Buy)** → `assets/models/weapons/rifle.glb`
  - *Search terms:* `"tactical assault rifle free"`, `"sci-fi carbine game ready"`, `"m4a1 low poly pbr"`
- [ ] **Tactical Shotgun (Wall-Buy)** → `assets/models/weapons/shotgun.glb`
  - *Search terms:* `"tactical shotgun free pbr"`, `"pump shotgun game ready"`

---

## 3. Animated Enemy (Mixamo — Zero Stiff Enemies)
**Where to get it:** [Adobe Mixamo](https://www.mixamo.com/) (100% free with an Adobe/Google login).

1. **Pick 1 Character Model (SARA-Safe Sci-Fi/Containment Look):**
   - Search `"Mutant"`, `"Parasite L Starkie"`, `"Warzombie F Pedroso"`, or `"Vanguard By T. Choonyung"` (armored corrupted security unit).
   - Click **Download** → Format: **`FBX Binary (.fbx)`**, Pose: **`T-Pose`**.
   - Save to: `assets/models/enemies/enemy_rig.fbx`

2. **Download 5 Matching Animations** (select your character first, then search each animation):
   - **Settings for all 5:** Format: `FBX Binary (.fbx)` | Skin: **`Without Skin`** | Frames per Second: `30` | **Check `In Place`** for Walk and Run!
   - [ ] `Zombie Walk` (In Place) → `assets/models/enemies/anim_walk.fbx`
   - [ ] `Zombie Run` or `Running` (In Place) → `assets/models/enemies/anim_run.fbx`
   - [ ] `Zombie Attack` or `Mutant Swiping` → `assets/models/enemies/anim_attack.fbx`
   - [ ] `Zombie Reaction Hit` or `Hit Reaction` → `assets/models/enemies/anim_hit.fbx`
   - [ ] `Zombie Death` or `Falling Back Death` → `assets/models/enemies/anim_death.fbx`

*(Note: For the Wave 5 **Boss Brute**, Antigravity will reuse this rig scaled up `1.45×` with a glowing red emissive core material—zero extra rigging needed!)*

---

## 4. Arena Environment (Semi-Realistic PBR Textures & Lighting)
**Where to get PBR textures:** [ambientCG](https://ambientcg.com/) (CC0, no login required).
*Download **`1K-JPG`** or **`2K-JPG`** ZIPs. Extract only `Color`, `NormalGL` (important: **GL**, not DX!), and `Roughness`.*

- [ ] **Arena Floor (Wet Asphalt / Dark Concrete)** → `assets/textures/asphalt/`
  - *Search:* `"Asphalt012"` or `"Concrete034"` (1K-JPG or 2K-JPG)
- [ ] **Arena Walls & Pillars** → `assets/textures/concrete/`
  - *Search:* `"Concrete042A"` or `"Concrete019"`
- [ ] **Catwalks & Spawn Gates** → `assets/textures/metal/`
  - *Search:* `"Metal032"` or `"MetalPlates006"`
- [ ] **Hazard Stripes / Trim** → `assets/textures/hazard/`
  - *Search:* `"Warning"` or `"PaintedMetal"`

**Where to get the Skybox HDRI:** [Poly Haven](https://polyhaven.com/hdris) (CC0, no login).
- [ ] **Night / Moody Overcast HDRI** → `assets/hdri/night_overcast.hdr`
  - *Search:* `"overcast night"`, `"industrial night"`, or `"rainy evening"` → Download **`2K HDR`**.

---

## 5. Audio Pack (The Dopamine Core)
**Where to get SFX & Music:** [Pixabay Sound Effects](https://pixabay.com/sound-effects/) or [Freesound](https://freesound.org/) (filter: **CC0 / Royalty-Free**, download `.wav` or `.ogg`).

- [ ] **Pistol Shot** → `assets/audio/sfx/pistol_shot.wav`
- [ ] **Rifle Shot** → `assets/audio/sfx/rifle_shot.wav`
- [ ] **Shotgun Blast** → `assets/audio/sfx/shotgun_shot.wav`
- [ ] **Reload Click** → `assets/audio/sfx/reload.wav`
- [ ] **Hitmarker Tick** (short crisp click/thud) → `assets/audio/sfx/hitmarker.wav`
- [ ] **Headshot Ding** (metallic bell/ping—huge dopamine spike!) → `assets/audio/sfx/headshot_ding.wav`
- [ ] **Enemy Groan / Growl** → `assets/audio/sfx/enemy_groan.wav`
- [ ] **Wave Start Horn** (deep sci-fi alarm/siren) → `assets/audio/sfx/wave_horn.wav`
- [ ] **Terminal Buy Chime** → `assets/audio/sfx/terminal_buy.wav`
- [ ] **Dark Tension Ambient Loop** → `assets/audio/music/dark_ambient.ogg`

---

## Quick Delegation Tip for a 7-Person Team
While **you** run Antigravity Session 1 (Milestone 1 FPS Controller), two teammates can download and organize all the assets above into `assets/` in 30 minutes—then drop them straight into your project folder before Milestone 2!