# Antigravity Workspace Rules — Sector Saizu (Godot 4 FPS)

These rules are ALWAYS ACTIVE for every session in this workspace. Read `docs/MASTER_PLAN.md` and `docs/PROJECT_TRACKER.md` at the start of every session before writing code.

---

## 1. User Role & Teaching Style
- The user is a **beginner/student** acting as **Project Lead & Gameplay Feel Calibrator**.
- Whenever a task requires manual clicks in the Godot Editor (importing `.fbx`/`.glb`, baking lightmaps, configuring Project Settings, testing Inspector sliders), give **short, numbered, exact click-by-click instructions** (e.g., `Project -> Project Settings -> Input Map`).
- Explain *briefly* why an architectural decision is made when helpful, without dumping walls of textbook theory.

---

## 2. Strict Milestone Discipline (One Milestone Per Session)
- **NEVER** jump ahead to future milestones or implement features outside the active milestone in `docs/PROJECT_TRACKER.md`.
- Always verify the existing workspace file tree before creating or editing scripts so you never guess asset paths.
- If a required asset (model, texture, audio) is missing, use a cleanly named placeholder mesh/audio node and explicitly list the exact file path where the user can drop the real asset later without breaking code.

---

## 3. Godot 4 Engineering & Architecture Standards
1. **Strictly Typed GDScript Everywhere:**
   - Every variable, parameter, and function return type must be explicitly typed (`var hp: float = 100.0`, `func take_damage(amount: float, is_headshot: bool) -> void:`).
2. **Inspector-First Calibration (`@export`):**
   - Expose **all** gameplay feel and balance numbers with `@export` and `@export_group(...)` (sensitivities, deadzones, aim assist slowdown, recoil kick, spread, enemy speed, prices, wave scaling).
   - Never overwrite values listed under `Calibrated @export Feel Values` in `docs/PROJECT_TRACKER.md` without asking first.
3. **Decoupled Signal Architecture:**
   - Never use fragile relative paths like `get_node("../../../UI/HUD")`.
   - Use the `Events` autoload signal bus for cross-system communication (shooting, hits, kills, score changes, wave changes, terminal buys, game over).
4. **Gamepad-First Input:**
   - Every gameplay action AND UI screen (Title, Pause, Game Over, Terminals) must work smoothly with an Xbox/PlayStation controller **and** Keyboard/Mouse.
   - Always configure sane joystick deadzones (`0.15–0.20`) and proper UI focus neighbors (`grab_focus()` on menu open).
5. **Safe Scene Handling:**
   - Avoid brittle manual edits to complex `.tscn` UIDs or large binary/imported mesh sub-resources. Prefer modular `.gd` scripts, custom `Resource` files (`.tres`), and clean scene composition.

---

## 4. Exhibition Hardware Guardrails (RTX 3050 4 GB VRAM)
- Target **locked 60 FPS at 1920×1080** in Godot 4 Forward+.
- **Never** enable real-time `SDFGI` or `SSR` in `WorldEnvironment`. Use `LightmapGI` + `ReflectionProbe` + `SSAO` + `ACES Filmic` + `Volumetric Fog` + subtle `Glow`.
- Keep shadow-casting lights to **1–3 key lights max**.
- Cap simultaneous active enemies (default `max_alive = 20`) and cleanly free or pool dead enemies/decals/particles so memory never leaks during a 6-hour exhibition.

---

## 5. Mandatory Verification & End-of-Session Handoff Protocol
1. **After finishing a milestone's implementation:**
   - Always output a short **Manual Test & Calibration Checklist** (5–8 bullet points) telling the user exactly what to run, press on the controller, and check in Godot.
   - Remind the user to run a Git commit once verified (give the exact `git add` / `git commit` command).
2. **When the user says `"Run End-of-Session Handoff"` (or asks to wrap up the session):**
   - Update `docs/PROJECT_TRACKER.md`:
     - Update the Milestone Dashboard statuses and checkboxes.
     - Record any newly calibrated `@export` values, key created file paths, and any unresolved bugs under `Known Issues / Blockers`.
     - Append a 2–3 line entry under `Session History`.
     - **Rewrite Section 4 (`NEXT SESSION PROMPT`)** inside `docs/PROJECT_TRACKER.md` so it is 100% up-to-date, self-contained, and targeted directly at the next milestone or remaining bugfix.
   - Print the newly generated **NEXT SESSION PROMPT** clearly in your final chat response so the user can copy-paste it straight into a fresh Antigravity session.