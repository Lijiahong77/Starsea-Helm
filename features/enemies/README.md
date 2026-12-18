# 敌机可选模块（白盒试验，未接入波次）

三份 GLB 是美术清单中同名文件的副本，SHA-256 与清单匹配。所有速度、伤害、半径、间隔、耐久和开火角均为**临时试验数值，非最终平衡**；拦截机直接复用现有 `trial_interceptor_flight.gd` 的飞行逻辑；轰炸机为参考正式项目 `strike_retreat` 实现的独立往返航线（非逐帧等价）；重甲 P1 为独立可生成的接近/停留候选，不会自动加入现有波次。三类均保留其自身飞行方式，不把拦截机实验改成所有敌机的运动方式。

## 接口

```gdscript
const ENEMIES = preload("res://features/enemies/enemy_factory.gd")
var factory = ENEMIES.new()
factory.target_provider = _find_trial_target # (origin, preferred_key) -> {key, position} 或 {}
factory.battle_enabled = _battle_is_active  # () -> bool; 必须含结果/重启等生命周期状态
factory.turret_hit.connect(_apply_enemy_damage) # 接收 (key, amount)；接收端仍需检查目标存活
add_child(factory)
var enemy = factory.spawn_enemy("bomber", spawn_world_position, enemy_parent)
# 其他 kind："interceptor", "armored"；不合法或无 provider 时返回 null。
# 可监听 factory.projectile_spawned(projectile, enemy)，enemy.damaged(...)
```

调用者负责波次计数、受击/死亡与销毁清理，**不要**同时连接现有 `_on_enemy_attack_requested`，否则会生成两套子弹；factory 已自行订阅敌机 `attack_requested`。实际接入必须明确所有目标/敌人、控制以及波次生命周期：将 factory 与在途弹一起销毁，或者在结果、准备、重启期间让 `battle_enabled` 返回 false；旧试验场景原有敌机开火逻辑本模块不会替换。可在 spawn 后但第一物理帧之前调整导出参数；需改变出生位置依赖的参数如初始轨迹时请在 spawn 接口进一步扩展，而不是在 `_ready` 后假定其重新规划。调用者应保证目标 provider 返回存活目标，目标死亡或改变时在途弹不会转向其他目标。

弹丸从对应模型实际导入的标记 `Muzzle` / `Bomber_Muzzle` / `Armored_Muzzle` 的世界位置、局部 +Z 发射。直飞非追踪；每物理帧以连续线段对选定炮台位置球体做命中判定，打空或生命周期到期消失；射击瞬间不造成伤害。试验球体不是炮台真实碰撞体，当前不检测船体/障碍遮挡，移动炮台在单物理帧中按当前位置近似；需正式集成前评估。目标无效、战斗暂停/结束和敌机被删除时由调用者管理波次与反馈。

## 验证

`tests/new_enemy_controlled.gd`：三种实例、标记、+Z、发射不即伤、连续线段命中、射偏、战斗禁用和在途取消；手动固定姿态、手动驱动弹丸，是受控测试。

`tests/new_enemy_natural_graphical.gd`：实际 `whitebox_view.tscn` 运行时动态安装本模块，暂停原有敌机/自动炮、提高炮台血量，3 倍模拟速度并使三类自然运动开火，不代表完整波次/正常游戏平衡。图形后端使用 GPU，观察截图保存到 profile scratch（可能过期）。不会改写白盒场景或正式项目。此测试是图形运行与计数，不等于玩家亲自验证可读性；视角、航线及船体碰撞覆盖有限。
