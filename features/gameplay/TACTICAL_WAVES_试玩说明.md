# 战术波次试验（非定稿）

入口 `features/gameplay/playable.tscn`；按空格开战，整波一次生成，清空后休整。`features/progression/waves.json`、重甲与支援的旧配置不变；1–7 波继续旧配比与位置。第 8 波起由阶段池按权重选择符合解锁条件的试验配方，增员叠加旧波；具体规则、种子与提交时机见 `战术阶段池说明.md`。这些增员、波号、敌量与数值只是试玩假设，可能明显提高难度，尚未平衡或批准为定稿。清波进度、HP 缩放、解锁、失败、R 重开仍由原系统处理，无磁盘存档修改。

## 修改配方

编辑 `features/gameplay/tactical_waves.json`：`version` 当前必须为 1；`recipes` 是可复用配方，`sequence` 的字符串波号指向配方 ID，未列出的波号尝试阶段池，池不适用时由 `fallback: legacy` 处理。比如给第 12 波添加 `"12": "crossfire"` 即复用该配方；当前各序列项是**增加**在原波上的组，不取代原波。组例如：

```json
{"kind":"interceptor", "count":2, "direction":"port", "target":"starboard", "target_policy":"sustained"}
```

开战时一次生成两架左舷来机，持续优先右舷可用炮位；这是目标意图而非出生方向。`kind` 可用 `interceptor`、`bomber`、`armored`、`jammer`、`drone_carrier`；`count` 为正整数，每组和配方总计上限均为 100。`direction` 是舰体本地坐标：`front` = −Z、`port` = −X、`starboard` = +X、`dorsal` = +Y；没有后炮或底炮。玩家提示显示战术名称和增员来源，旧波本身依然来自原圆形部署，提示不表示其他方位安全。

`target` 为 `auto`、`main`、`port`、`starboard`、`dorsal`；`target_policy` 可省略（等同 `initial`）或设为 `initial` / `sustained`，其他值阻止开战。`initial` 保留旧行为：侧舷初始优先一号炮，阶段变化后可能重选。`sustained` 每次选目标优先指定区域最近的存活炮位，整个区域不可用时由原 provider 回退；区域恢复后重新优先该区域，不强制命中。`auto` 使用原 provider，不因策略改变。试验池的轻量战术及双侧夹击、高位掩护、支援掩护中的部分攻击组采用 sustained，母机及未配置的组保持旧行为。

拦截机、轰炸机、重甲、干扰机沿各自原航线与攻击规则运行；不是舰队协同 AI，也不保证一定能向偏好目标开火。母机没有自卫攻击，其 sustained 配置不改变母机行为，释放的子机也不继承；子机仍独立选目标。现有攻击依然使用实际炮口方向、原射程/瞄准锥和非追踪弹的几何命中判断，未改变弹丸或伤害逻辑；现有弹丸路径没有单独的遮挡射线检测，不应宣称具备完整视线遮挡。

文件缺失、版本/结构不合法、引用不存在、敌种/方位/目标或数量无效会阻止开战，显示错误且不计通关；生成中途失败回滚本波。当前校验针对被选择的配方，尚未预先审查所有未引用配方。

## 扩展敌种

`factory.gd` 的 `register_enemy_kind(id, builder)` 可注册 callable，签名 `(factory, world_position, parent) -> Node3D`；需要在开战前注册。builder 负责实例化、接入模型与自身完整行为，把实体放入提供的 parent，设置目标 provider、攻击信号和原有战斗开关；返回实体须有 `max_hp`、`hp`、`_target_key`、`damaged` 信号和 `take_trial_damage()`。启用非 auto 的 sustained 还须提供可赋值的 `target_provider` 并在每次选目标时调用它：`(origin, preferred_key) -> {key, position}`；攻击侧必须使用实体实际选出的 `_target_key`。实体须正确加入 `trial_enemies`，攻击必须接到 factory 的伤害/弹丸路径，死亡必须发送原有 `damaged` 信号。动态子机还须通过 `drone_spawned` 注册，才能阻止提前清波；有新型行为或受击反应需自己实现，不会由注册自动生成。测试扩展使用现有拦截机作为 builder 替身，仅验证注册、生成与计数，并非新敌种实装。

## 范围限制

支持波号阶段池与加权抽选，但不支持波内定时/分批刷新、事件触发或持久化。当前组配置出生、数量、敌种和目标偏好，不改变速度、航线或特定动作参数；数值仍在原试玩配置/脚本。未做画面可读性、手感、性能及完整自然推进试玩验收；headless 测试不代表视觉体验通过。
