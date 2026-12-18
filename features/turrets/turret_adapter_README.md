# 副炮模型适配器接入说明

**v01 隔离整合版：** 当前默认航程已经启用本组件。`v01_rig.gd` 从 `art_v01/combat` 实例化本批美术，旧 GLB 仅提供有名关节和标记，不再绘制。六槽绑定、固定／偏航／俯仰分件、本地炮口及验收结果见[本轮记录](../../evidence/turret_v01/README.md)。下文是白盒适配器的历史接入说明，“默认未启用”、原 GLB 加载方式及原白色模型截图均不描述本轮。

## 历史：白盒原型

这是表现与炮口桥接组件，不是游戏规则或独立玩法入口。未修改现役主场景及脚本，默认运行不会自行启用。八种 GLB 从交付清单逐一 SHA-256 校验后复制到 `assets/turrets/`。前首主炮仍用船体原件，原炮口本地 +Y，不能使用本组件的 -Z 约定。

## 调用契约

```gdscript
const TURRET_ART = preload("res://features/turrets/turret_adapter.gd")
var adapter = TURRET_ART.new()
if adapter.bind_slot($Ship, "port", 0): # port/starboard/dorsal；0/1
    adapter.install("rapid") # point_defense, rapid, heavy, spread, anti_air, anti_armor, area, lance
# 在每次原有逻辑改变该槽 yaw/pitch 后：
adapter.sync_joints()
# 发射策略必须由原有游戏显式选择具体炮口，不在此决定联射或交替。
var pose = adapter.muzzle_pose(0) # {node, position, direction, model_id, index}；方向世界空间
# 若必须复用现有 _fire_sub_gun() 的 +Y 炮口：
adapter.sync_legacy_muzzle(0) # 紧接着调用原逻辑发射，避免中途再次改变关节
# 换装时 adapter.install("heavy")；卸载 adapter.uninstall()，恢复原有网格与炮口。
```

安装失败保留旧模型。绑定/安装/桥接返回 bool，错误索引的 `muzzle_pose()` 返回空字典。装配直接隐藏原底座下的网格，不隐藏原控制关节；保留原炮位和布局。`sync_joints()` 使用原控制关节的 Y 偏航和 X 俯仰绝对角度（对空模型源姿态自带20°，并非额外叠加）。不自动改变原脚本、装配界面、射界或子弹数量。运行时通过 GLTFDocument 直接读取原 GLB；如导出打包，需确保 GLB 原文件被包含并验证导出版。

**关键限制**：原有自动炮 `_fire_at` 在发射函数内重新计算并写入关节，然后立即发射；仅在帧末同步不够。集成入口必须在原计算关节之后、发射之前调用 `sync_joints()` 和 `sync_legacy_muzzle(index)`，或由新接入层修改自动发射实现来查询 `muzzle_pose()`。手动发射亦需保证相同顺序；`sync_legacy_muzzle` 改写的是场景实例内旧炮口变换，卸载会恢复。

## 已运行的验证

- `--headless --path <project> --script res://tests/new_lineup_turrets.gd`：六个真实船体槽 × 八型号 = 48 次安装；三个 yaw/pitch 姿态，所有炮口世界方向与节点位置；每个炮口桥接后通过原 `_fire_sub_gun()` 创建 78 次弹丸并检查来源和方向；错误型号保持旧模型；卸载。结果 `failures=0`。这是直接调用手动发射函数的受控测试，不是实际输入或自然战斗，也未验证自动发射接入。
- `--path <project> --script res://tests/new_lineup_turret_capture.gd`：Godot 4.7 Compatibility / NVIDIA 图形渲染，3 张固定视角截图；使用临时外部相机，手动显示全部槽并摆为零角，非玩家视角或全射界检测。近图可见新白色炮体装在原底座区域，当前白色较亮；遮挡、扫掠、战斗镜头与动态自动射击仍须集成后验证。
