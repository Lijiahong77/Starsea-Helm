# Starsea Helm · 星海舵手

A work-in-progress spaceship defense whitebox prototype. Models, controls, balancing, and game rules are experimental and may change; this is not a finished game.

## Run

1. Install Godot 4.7.
2. Open `project.godot` in the Godot project manager and let it import the assets.
3. Press **F6** only to run a selected scene, or **F5** to run the project’s main scene, `features/gameplay/playable.tscn`.

The prototype uses the Compatibility renderer. Imported `.glb.import` and script `.uid` files are part of the project; the generated `.godot/` cache is not.

## Project layout / 工程目录

- `features/gameplay/` — playable scene, enemy factory, tactical waves and trial configuration / 试玩整合与战术波次。
- `features/enemies/` — base enemy behavior and projectile factory / 敌机基础行为与敌弹。
- `features/turrets/` — turret models and articulated adapter / 炮台模型与挂点适配。
- `features/loadout/` — turret loadout UI and bridges / 炮台装配界面与桥接。
- `features/progression/` — progression, wave and turret data / 进度、波次与炮型数据。
- `scripts/` — shared bridge, combat, enemy and loadout scripts / 舰桥、战斗与实体脚本。
- `scenes/` — shared whitebox scene / 白盒基础场景；`assets/` — ship and interceptor assets / 船体与拦截机素材。

These are prototype modules; the layouts do not imply that all gameplay systems have been refactored or finalized.

## Controls

- **Space**: start a wave while preparing.
- **Mouse**: look or aim. **Right-click** toggles manual control of the current turret; **left-click** fires while manually controlling it during battle.
- **1**: bridge; **2 / 3 / 4**: port / starboard / dorsal turret sector; **5**: rear view. **Q / E** cycle turrets.
- **B**: open loadout during preparation. **Esc** or **middle-click** toggles UI interaction; Esc closes the loadout when it is open.
- **R**: restart after the battle ends.

The prototype includes temporary whitebox visuals and trial gameplay systems. Headless startup is not a substitute for visual or balance testing.

## Rights

See [LICENSE](LICENSE). All rights reserved; this is not an open-source license.
