# 进度数据适配器（未接入场景）

`progression.gd` 是 `RefCounted`，由接入方单独持有；不注册 autoload，不生成敌人、管理 UI 或存盘。`waves.json` 和 `turrets.json` 是旧工程 `data/` 的快照，改旧工程不会自动同步；这些是历史白盒参数，不是新炮型定稿。

```gdscript
const Progression = preload("res://features/progression/progression.gd")
var progression = Progression.new()
var wave = progression.start_wave() # 字典：interceptor、bomber、total、hp_scale
# 一次生成整波，实际敌人由调用方跟踪；只有确认本波全部消灭才调用：
progression.clear_wave()
var announcements = progression.consume_fresh_unlocks()
# 波间查 is_slot_unlocked / is_variant_unlocked、variant_info / slot_info
progression.equip("port", "gatling") # bool；战斗、未知或锁定项被拒绝
```

- `compose(n)` 可预览，不推进；`start_wave()` 重入返回空字典。`clear_wave()` 不能代替真实敌人清场判定。
- `exit_battle()` 只中止当前波，不算清空；调用方必须销毁本波残留敌人。再开始会按旧调度器递增波号；`restart_run()` 在失败/重打时清除当局波次和成绩，保留累计解锁及装配。退出应用持久化**未实现**，调用方不能把它当存档。
- `crisis_cleared` 为本局成绩，`cleared_total` 为跨重打的本进程累计解锁计数。新增槽解锁后为空；默认三个首发槽为 flak，主炮不可换。`loadout()` 返回副本。
- 仅提供旧配置 flak、gatling、lance，其他新旧炮型没有属性、解锁规则或等价映射；尤其不能把重炮、反甲和 lance 合并。炮型实际行为接入需另行实现并验证。
- 退出或重启只改这个对象的数据；实际状态机、清场、炮塔血量恢复、装配画面、敌人生成都还需主工程接入。

测试：`Godot_v4.7-stable_win64_console.exe --headless --path "D:/GameProject/Starsea Helm Whitebox Trial" --script res://tests/new_progression_data_test.gd`
