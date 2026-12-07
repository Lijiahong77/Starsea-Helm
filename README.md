# Starsea Helm · 星海舵手

《星海舵手》可玩的 Godot 工程：在驾驶室监控来袭方位、接管舰炮、交战，清波后靠站换装，再次启航。仓库包含工程使用的 GLB，而非已编译的独立游戏。

## Run

1. 安装 [Godot 4.7 标准版](https://godotengine.org/download/archive/)，无需 .NET、Blender 或 Git LFS。
2. 在 GitHub 选 **Code → Download ZIP** 并完整解压，或克隆仓库。用 Godot 项目管理器导入根目录的 `project.godot`，等待首次资源导入完成。
3. 按 **F5** 运行整个工程（不是 F6 运行选中场景）；看到驾驶室后按 **Space** 启航。默认场景：`features/gameplay/playable.tscn`。

Windows 也可运行根目录的 `Play-Starsea.cmd`：先将 Godot 4.7 可执行文件设为环境变量 `GODOT_BIN`，或者将 `godot.exe` 加入 PATH。启动器会先导入资源。工程不内置引擎，也不要求开发者机器上的目录。

The prototype uses the Compatibility renderer. Imported `.glb.import` and script `.uid` files are part of the project; the generated `.godot/` cache is not.

## Project layout / 工程目录

- `features/gameplay/` — playable scene, enemy factory, tactical waves and trial configuration / 试玩整合与战术波次。
- `features/enemies/` — base enemy behavior and projectile factory / 敌机基础行为与敌弹。
- `art_v01/` — 驾驶室、舰壳及静态候选、独立炮台和敌机 GLB。驾驶室及战斗外观已接入；候选外壳不是默认船壳。
- `features/voyage/`、`features/test_bench/` — 正常航程、靠站、告警与独立 F2 测试台。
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
