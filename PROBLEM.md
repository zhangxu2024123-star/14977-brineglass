# PROBLEM 14977 — BRINEGLASS: The Lanternbreach

> 订单：**[客户代发] B2 Godot·俯视角射击·困难·#05965（平台托管 $110）**
> 题包版本：v1 · Godot 4.8 · 目标平台：Linux x86_64（VM 验证），Godot 4.8 桌面版可运行

## 1. 原始需求（order 14977 brief，保留验收原意）

- 【需求】完整游戏开发题（引擎：Godot）：从原始需求出发做出可玩、可验收的游戏版本。
- 【本单玩法】俯视角射击；难度：**困难**。
- 【每题须含】原始需求、起始工程或素材、可复现运行环境、参考成品。
- 【验收材料】优先同时给：1. 可执行测试程序（预设操作校验行为）；2. Agent 试玩方案（操作说明/目标/评分 rubric）。
- 【加分】设计改版记录、AI 开发轨迹、试玩反馈。
- 【权利与合规】素材、代码、成品来源可追溯，授权覆盖 AI 模型训练与评测并允许改写加工；不得含真实生产数据、有效凭证、个人隐私或无权对外交付的第三方内容；开源或购买素材须附来源与许可证。

本包把原始 brief 落成一个**全新原创**的困难向俯视角射击题：**BRINEGLASS — The Lanternbreach**（灯笼玻璃：潮涌裂隙）。它不是音游、不是太空竞技场、不是塔防或卡牌；不沿用 `14974 VESPER DRIFT` 或 `15002 HELIOFAULT` 的题材、名称、机制与美术。

## 2. 交付目标与玩家幻想

你是浸在潮痕里的**守灯庭（lantern court）**中最后一名守灯人。灯塔已熄，礁下的潮生者循着余温上岸。你要在五道潮汐里活下来：用八发灯芯的短铳点名，用潮汐闪避穿过弹幕，用正面的**护灯盾（Aegis）**挡住直射，用杀人蓄起的**日爆（Sunburst）**清出一条环带，最后斩断**暗潮主母（The Undertow Matriarch）**的双相潮环。

必须同时满足的体验目标：

1. **俯视角、键鼠双轴操作**：移动、瞄准、点射和资源管理彼此独立又互相拉扯。
2. **困难来自决策密度**，而非随机即死：八发弹匣 + 1.15 s 手动换弹、单向盾、闪避有冷却、Boss 每一圈弹幕旋转且第二相改变数量/速度/频率/召唤。
3. **完整闭环**：标题 → 战斗 → 胜/负结算 → 从任一结局重开 → 记录写入/读回。
4. **可机器验收**：规则核心与绘制/音频分离；可独立 headless 驱动；可用 Xvfb + llvmpipe 生成真帧。
5. **原创且可追溯**：所有矢量美术、文字、数据、音效、代码均为本题新作。

## 3. 核心循环与状态机

```
title --Enter/Space/click start plate--> playing
playing --core.status=="victory"--> victory --Enter/Space/R/click retry--> playing (fresh seed 14977)
playing --core.status=="defeat" --> defeat  --Enter/Space/R/click retry--> playing (fresh seed 14977)
playing --Esc/P--> paused (Hold Breath) --Esc/P/Enter--> playing; --T--> playing (fresh)
victory/defeat --Esc--> title
```

- 固定步长由外部以 `1/60 s` 调 `step(dt, input)`；模型不读取系统时钟，不依赖 Node、窗口、音频、网络或随机时钟。`dt` 在 `(0, 0.05]` 内生效。
- 开局种子固定 `14977`；每局同种子，场景重开同种子。不同 seed 会改变生成点与部分初始开火相位。
- 第 1 波开场等待 **1.5 s**；其余波间隔 **2.2 s**。敌人生成前先在**边缘 / 指定锚点**出现传送预警（`spawn_t`），期间不可受伤、不行动、不接触。
- 清空第 1–4 波的**全部已排队生成与全部存活敌人**后立即进入下一波；Boss 波只有主母死亡才胜利（场上残留小怪被清除但不计击杀）。

## 4. 精确规则与数值（唯一数据源：`reference/data/tuning.json` + `waves.json`）

> 下列数值为 canonical。`reference/data/*.json` 带固定 SHA-256，verifier 用独立写死的期望表逐项重算；core 与渲染器从 JSON 取值。参考测试/verifier 的探测与这套表一致。

### 4.1 场地与玩家

| 项 | 值 |
|---|---|
| 视口 | 1280×720，`canvas_items` 拉伸，`keep`，GL Compatibility |
| 战斗庭院 `ARENA` | `Rect2(64, 106, 1152, 562)`，外沿 `(1216, 668)`；HUD 顶栏 96 px、底栏从 y=670 开始 |
| 起始位置 | `(640, 390)`，半径 15，位置按半径 clamp 在庭院内 |
| 生命 / 速度 | 100 HP；235 px/s；对角输入先归一化，速度不变 |
| 灯芯短铳 | 间隔 0.15 s；伤害 18；弹速 900 px/s；寿命 1.15 s；碰撞半径 4；枪口在玩家中心沿瞄准方向 `radius+7 = 22` |
| 弹匣 | 8 发；R 手动换弹；1.15 s；只能弹匣不满且未在换弹时启动；不自动换弹；空弹匣点击不发射、不重置冷却 |
| 开火限制 | 换弹中、持有 Aegis、正在 dash、冷却未归零、空弹匣、非 playing 状态均不能发射 |
| 瞄准 | 鼠标 -> 玩家方向归一化；非零 `aim` 输入才更新；起点为 `player + aim_dir*22` |
| 受击保护 | 实际承伤后 0.32 s `hurt_invuln`；护盾接触减伤也走实际承伤并触发该保护；dash 期间另有 i-frame |
| 接敌半径 | 敌人接触判定为 `dist <= enemy.radius + player.radius + 1`；每次接触后该敌人 0.85 s 接触冷却（盾挡接触为 0.8 s）并被推开 |

### 4.2 四个主动系统

**潮汐闪避 Tidal Dash（`SPACE` / `try_dash(dir)`）**

- 持续时间 0.16 s；速度 800 px/s（直线约 128 px）；冷却 1.15 s（从成功启动起算）。
- 方向：`try_dash(dir)` 的非零 `dir` 归一化；否则取当前 `aim_dir`；再否则 `(1,0)`。dash 进行中忽略方向键，使用启动时的 `dash_dir`，并且不能发射。
- i-frame 0.24 s（`dash_invuln`）；期间敌弹在命中半径内**穿过而不被删除、不造成伤害**；接触也不造成伤害。
- dash 不取消换弹计时；不造成伤害、不击杀、不清弹幕。成功启动时强制取消当前 Aegis 姿态（下一 tick 若仍满足条件可重新举盾，必须先离开 dash）。
- 冷却中或正在 dash 时再次调用返回 `false`。

**护灯盾 Aegis（按住 `SHIFT` / input `shield:true`）**

- 举盾时：移动速度 ×0.62（145.7 px/s）；不能开火；每 100 点 ward 以 26/s 消耗；可同时处于换弹计时。
- 只挡正面：来弹相对玩家方向与 `aim_dir` 的点积 ≥ 0.10，且距离 ≤ **48**（`shield_reach`）；在 `_update_hostile_shots` 中于命中判定之前结算。
- 每次格挡：删除该敌弹，`shield_blocks += 1`，额外扣 **6** ward，重置回气延迟 0.75 s；不受伤、不触发受击保护。
- 正面接触（来敌方向相对 `aim_dir` 点积 ≥0.10）：只受该敌接触伤害的 **25%**，额外扣 **8** ward；敌人被推回 22 px、进入 0.8 s 接触冷却。背面/侧面接触按原伤害。
- ward 归零：立即断盾并锁盾（`shield_lock=true`），必须松开 Shift 后才允许重新举盾。
- 非举盾时：先等 0.75 s 回气延迟，然后以 18/s 回复至 100。`shield_active` 为公开只读状态；绘图用半角 1.12 rad 表示正面弧。
- 浮点/精确判定的预期见 `verifier/logs/harness.log` 的 `shield.*` 条目（例如正面挡下一发 10 伤害弹后 HP 仍为 100、ward 为 88.80）。

**日爆 Sunburst（`E` / 鼠标右键 / `try_pulse()`）**

- `pulse_charge` 上限 100；每次击杀 +14（Boss、小怪、召唤物均算；一次击杀可跨过满值但被 clamp 到 100）。
- 只有 `charge >= 100` 且 playing 时可发动；成功后 charge 归零、`pulses_used +=1`、`pulse_flash=0.38`。
- 即时效果（不暂停时间、无额外冷却）：删除距玩家 ≤245 的敌方弹道；对距玩家 `≤ 245 + enemy.radius` 且已过生成预警的所有敌人造成 48 伤害（无衰减）。
- 日爆造成的击杀仍走正常结算：加击杀/分数/连击/蓄能，随后才 `_compact_all`；所以刚清空后可能立刻有 14 蓄能，但不足以连续二次发动。
- 换弹中/持盾中允许发动；`try_pulse()` 在未满时返回 false。

**连击 Combo 与评分**

- 每次击杀 `combo +=1`、`max_combo=max`、`combo_timer=4.5`；金/银/紫等基础分值见 4.4。
- 倍率档 `tier = 1 + min(floor(combo / 5), 4)`：1–4 杀 ×1，5–9 ×2，10–14 ×3，15–19 ×4，≥20 ×5。击杀得分 = `round(base_score * tier)`，先加连击再算倍率。
- 4.5 s 内没有击杀：时间到当 tick combo 清零，事件 `combo_drop{reason:"timeout"}`。实际承伤：combo 清零、combo_timer 清零，事件 `combo_drop{reason:"hurt"}`（dash 闪避/格挡/无敌帧挡下不算承伤）。
- 4 次普通清波奖励 `250 × 波次序号`（即 250/500/750/1000），并在清波时 `hp = min(100, hp + 12)`；Boss 波不给清波奖（胜利分只有 Boss 击杀分）。
- 无时间奖励、无受伤扣分、无装备升级、无随机掉落。

### 4.3 敌人 AI 表

所有敌人：生成预警期间 `spawn_t>0` 完全不行动且不可被弹丸/日爆命中；靠边生成点由种子 RNG 从四边 rim 选点，距玩家至少 240 px（极端 fallback 取最远角）；Boss 固定锚点 `(640,240)`。击杀基础分计入 4.2 倍率；特殊生成物与普通个体同规则。

| 敌人 | HP / 速度 / 半径 / 接触伤害 / 基础分 / 预警 | AI 与攻击 |
|---|---|---|
| **Drowner** 溺行者 | 34 / 96 / 16 / 9 / 100 / 0.70 s | 直线追玩家并带 `sin(time*2.2 + id*1.7)` 的横向摆动；与其他敌人保持软分离，避免叠成一团；无远程 |
| **Tidecaller** 唤潮者 | 30 / 72 / 15 / 7 / 150 / 0.85 s | 保持 210–345 px：过近后退、过远靠近、区间内沿切向绕行；首个开火相位 = `0.65*1.65 + rng(0,0.35)` 秒，此后每 **1.65 s**（在 560 px 内）向玩家当前位置发一发紫罗兰 bolt：速度 **300**、伤害 **10**、半径 **5**、寿命 4.4 s |
| **Bombard** 臼炮贝 | 58 / 52 / 21 / 11 / 220 / 1.00 s | 偏好 190–300 px，区间内缓慢切向绕行；首相位 = `0.55*2.35+rng(0,.35)`，此后每 **2.35 s**（在 620 px 内）喷 **3 发**琥珀扇形：以指向玩家的角度为中心，偏移 −0.25 / 0 / +0.25 rad；每发速度 **230**、伤害 **11**、半径 **7**、寿命 5.0 s |
| **The Undertow Matriarch** 暗潮主母 | **1100** / 42 / 46 / 18 / 2500 / 1.40 s | 偏好 220–330 px，切向绕行（速度按相位 ×1.0 / ×1.22）；双相，多圈弹幕 + 召唤，见下 |

**Matriarch 双相细节**

- `phase=1` 初始；生成后 `shoot_cd=1.25 s`，`summon_cd=0.82×8.5=6.97 s`（均从预警结束开始扣）。
- **Phase I**：每 **2.25 s** 发一圈 **12** 发；每发速度 **205**、伤害 **12**、半径 7、寿命 5.0 s；每 **8.5 s** 在身周 ±(78, 0.55×78) 附近生成 2 只 Drowner。每圈整体旋转角随 volley 递增（基础步进 0.19 rad/volley，另加 id 偏移）。
- **转阶段**：`phase==1` 且 `hp <= 0.60 × max_hp = 660` 时立刻进入 `phase=2`，`boss_phase_reached=2`，事件 `boss_phase{phase:2}`；把当前 `shoot_cd` 截到 ≤0.55 s、`summon_cd` 截到 ≤1.45 s，并立刻发出一次转相事件（HUD 显示两秒多的 "PHASE II // THE ABYSS UNCHAINED"，audio 提示）。
- **Phase II**：每 **1.72 s** 发一圈 **16** 发；每发速度 **235**、伤害 **12**、半径 7；每 **6.0 s** 生成 2 只 Drowner + 1 只 Tidecaller（Tidecaller 位于主母正上方约 1.1×78 处）；旋转步进 0.27 rad/volley。
- 主母被击杀：立即 `status="victory"`，`waves_cleared=5`，清空敌弹/队列，其他存活敌人标记死亡但不计入击杀；Boss 击杀照常加 2500×当前倍率、连击、蓄能。Boss 的接触伤害与推开规则同其他敌人（18 伤害）。
- 击杀分基础：Drowner 100、Tidecaller 150、Bombard 220、Matriarch 2500、召唤 Drowner/Tidecaller 同样 100/150。

### 4.4 五波日程（`reference/data/waves.json`，严格按 `at` 非降序）

初始 1.5 s 等待；每波结束后 2.2 s 等待。`at` 是相对该波开始（过完 intermission）的秒数；敌人实际变活还要再加自己的 `spawn_t`。

| # | 名称 / 题记 | 直接生成（数量） | 备注 |
|---|---|---|---|
| 1 | **FIRST SWELL** — "They remember the light." | Drowner×5 @0,0.6,1.2,1.8,2.4；Tidecaller×3 @1.8,5.0,8.2 | 共 8；引入追击和瞄准弹 |
| 2 | **CROSSWATER** — "The bells answer from below." | Drowner×6 @0,.7,1.4,2.1,2.8,3.5；Bombard×3 @1.8,5.5,9.0；Tidecaller×3 @2.8,6.5,10.0 | 共 12；引入三向扇形弹 |
| 3 | **THE BELLSTORM** — "Do not let the chorus close." | Drowner×8 @0,.5,1.0,1.5,2.0,2.5,3.0,3.5 + ×2 @7.8,8.5；Bombard×4 @1.6,4.3,7.0,9.7；Tidecaller×5 @2.4,5.1,7.8,10.5,13.2 | 共 19；中段第二组溺行者压场 |
| 4 | **REEFBREAK** — "The reef opens its thousand eyes." | Drowner×8 @0,.45,.9,1.35,1.8,2.25,2.7,3.15 + ×3 @8.0,9.0,10.0；Bombard×5 @1.5,3.5,5.5,7.5,9.5；Tidecaller×5 @2.0,5.0,8.0,11.0,14.0 | 共 21；火力最密，之后进 Boss |
| 5 | **THE UNDERTOW MATRIARCH** — "Kill the tide at its root." | Boss×1 @0.6 anchor (640,240) | Boss 波；小怪只来自主母召唤 |

- 直接生成总数：**60**（5+3 / 6+3+3 / 10+4+5 / 11+5+5），加主母 1。召唤物动态增加击杀上限，所以击杀数不固定为 61；verifier 的自动通关观测为 75。
- 每波 `spawn_events = list` 的位置、种类、时刻均固定；位置由 seed 确定生成，不能依赖运行时随机时钟。 
- 生成计时器只消费 `at <= wave_elapsed` 的队首；队伍在 `_begin_wave` 已按 `at`（同刻按原始顺序）排序。

## 5. 结算、记录与可观察结果

- `get_result()` 至少含：`outcome` (`ready`/`playing`/`victory`/`defeat`), `passed` (仅 victory 为 true), `seed`, `score`, `waves_cleared`, `wave_reached`, `kills`, `accuracy` (`shots_hit/shots_fired`，0 发时为 0), `shots_fired`, `shots_hit`, `max_combo`, `time`, `damage_taken`, `dashes_used`, `pulses_used`, `reloads_completed`, `shield_blocks`, `boss_phase_reached`, `kills_by_kind`, `hostile_shots_fired`。
- 场景进入结算时把 `rank` / `new_record` / `best_score` 写入快照并打印一行 `RESULT {JSON}`。
- **Best record**：每次胜/负结算写 `user://brineglass_record.json`（`best_score`, `victories`, `defeats`, `best_combo`, `last_outcome`, `last_time`）；新最好成绩（严格大于）才 `new_record=true`。标题/重开仍读回该文件。没有其它存档槽、撤销或回放。
- UI 段位（仅展示）：胜利且分数≥45000且承伤≤40 → S；胜利且（承伤≤65或分数≥35000）→ A；其他胜利 B；失败且清波≥2 → C；其他失败 D。 
- 失败冻结：`hp <=0` 立即 `status="defeat"`（同一 step 之后不再行动/命中结算）；从任一终局重开必清零所有单局统计、护盾锁、蓄能、弹丸、生成队列、Boss 相位与事件队列。

## 6. 可验证的公开契约（Godot 4.8 GDScript）

`reference/scripts/brine_core.gd` 是 `RefCounted`。**独立 verifier 不 import 候选的测试/autopilot**；它把 `verifier/harness_core.gd` 注入临时副本，headless 下仅通过以下公开 API 驱动（starter 是此契约的反例）。

必需方法：

```gdscript
_init(seed_value: int = 14977)
reset(p_seed: int = -1) -> void        # 保持当前 seed；置 ready；清所有状态/事件
start_run(p_seed: int = -1) -> bool    # reset 后进入 wave 1；数据失败时返回 false
step(dt: float = 1/60, inp: Dictionary = {}) -> void
try_reload() -> bool
try_dash(dir: Vector2 = Vector2.ZERO) -> bool
try_pulse() -> bool
combo_tier(combo_count: int) -> int
pop_events() -> Array
get_result() -> Dictionary
get_snapshot() -> Dictionary
```

`inp` 键：`move: Vector2`（>1 归一化），`aim: Vector2`（非零即归一化），`fire: bool`，`shield: bool`。一次性动作用方法调用，不塞进 inp。

公开状态（供渲染、试玩 harness 与合成探针读取；名称固定）：

- 流程：`status`, `data_ok`, `tuning`, `wave_defs`, `time`, `wave_index`, `wave_elapsed`, `intermission`, `spawn_queue`, `seed_value`。
- 玩家：`player_pos`, `aim_dir`, `hp`, `max_hp`, `move_speed`, `player_radius`, `ammo`, `magazine_size`, `reloading`, `reload_left`, `reload_time`, `fire_cd`, `shot_damage`, `shot_speed`, `shot_life`, `dash_speed`, `dash_time`, `dash_cd`, `dash_cooldown`, `dash_left`, `dash_invuln`, `dash_dir`, `hurt_invuln`, `hurt_flash`, `shield_active`, `shield_lock`, `ward`, `max_ward`, `ward_delay`, `pulse_charge`, `pulse_max`, `pulse_flash`, `combo`, `combo_timer`, `max_combo`。
- 遥测：`score`, `kills`, `waves_cleared`, `shots_fired`, `shots_hit`, `dashes_used`, `reloads_completed`, `pulses_used`, `shield_blocks`, `damage_taken`, `boss_phase_reached`, `kills_by_kind`, `hostile_shots_fired`。
- 动态列表：`enemies`（字典：`id,kind,pos,hp,max_hp,radius,speed,contact,touch_cd,spawn_t,flash,dead,phase,volley,orbit,shoot_cd,summon_cd`；小怪忽略不用的字段）；`shots`（`pos,prev,vel,life,damage,dead`）；`hostile_shots`（`pos,prev,vel,radius,damage,kind,life,dead`；`kind` ∈ `bolt`/`mortar`/`boss` 或合成探针标签）；`event_queue`。
- `get_snapshot()` = `get_result()` 加上 `status, wave_index, wave_name, wave_elapsed, intermission, hp, ammo, reloading, reload_left, shield_active, ward, pulse_charge, combo, enemy_count, hostile_shot_count, player_pos([x,y])`。
- 事件 `type`（`pop_events()` 消费）：`wave_queued, wave_start, wave_clear, spawn, enemy_ready, shot, hit, kill, hurt, contact, reload_start, reload_done, dash, shield_up, shield_down, pulse, block, shield_break, boss_volley, boss_phase, boss_summon, bombard_volley, combo_drop, victory, defeat`。事件里的 `pos` 为 Vector2；`phase`/`points`/`combo`/`reason` 等为普通标量。合成测试可直接写 `hostile_shots` / `enemies` 夹具，这是本契约明确允许的白盒夹具面。
- 绘图桥（`reference/scripts/main.gd`）另外暴露给固定截图场景的入口：`--capture-dir=<abs dir>`、`--scenario=full`；这不是解题必需，但参考包的证据依赖它。

## 7. 画面、音频、证据协议

### 7.1 标题/战斗/结算（参考实现）

- **标题**：月轮灯塔、三束淡光、层叠海面、七行排版（品牌 103 px "BRINEGLASS"、题记、玩法摘要、琥珀开始板），键位面板列出 WASD / MOUSE / LMB / R / SPACE / SHIFT / E｜RMB / ESC；`PRESS ENTER TO LIGHT THE BEACON` 按钮可点。 
- **战斗**：棋盘币色石庭（每 72×70.25 px 换气）+ 8 层潮汐椭圆 + 12 条辐线 + 中央琥珀灯徽 + 底部焦散弧 + 26 个漂浮灯屑；玩家（披风、青玻璃头镜、黄铜灯杖、护盾弧、dash 残影），溺行者（蟹形双钳 + 眼）、唤潮者（菱形兜帽 + 钟鳍 + 青核心）、臼炮贝（三根炮管 + 红核）、主母（六瓣弧、触手环、巨眼、相位色）；上方即时 HUD（HP、灯芯 8 格/换弹进度、Aegis、Sunburst、波名与序号、分数、连击/倒计时条），Boss 血条含 60% 相位刻线，底栏键位。 
- **反馈**：枪口火星、命中火花、击杀飘分（按倍率配色）、脉冲扩散环、受击边缘红晕/抖动、波间 528×116 标题横幅、相位 II 横幅、暂停遮罩 "HOLD BREATH"、胜/负结算牌（24 个统计字段中展示 12 项 + PULSE/DASH/RELOAD/AEGIS 一行 + 段位徽记 + NEW/BEST RECORD 行 + 重试按钮）。
- **字体**：仅 `ThemeDB.fallback_font`，不携带第三方字体；全部图形为 `_draw()` 原语。

### 7.2 音效（9 个，全部原创新作）

`shot`, `hit`, `hurt`, `reload`, `dash`, `pulse`, `boss_phase`, `victory`, `defeat` — 均为 **32,000 Hz / 单声道 / 16-bit PCM WAV**，由 `tools/build_assets.py` 里的纯 `math + random(seed)` 振荡/噪声/脉冲合成（不采样、不下载、不复用任何曲库）；`audio/PROVENANCE.txt` 记名字、时长、字节数。时长：0.12, 0.09, 0.26, 0.43, 0.20, 0.60, 0.95, 1.35, 1.30 s。

参考场景用 `AudioStreamWAV.load_from_file()` 从 `res://audio` 真实加载（打印 `AUDIO_LOAD name=... bytes=...`），12 个 `AudioStreamPlayer` 池轮转 `play()`，每种首次播放打印 `AUDIO_PLAY name=...`（音量映射：shot −15 dB, hit −18, hurt −6, reload −9, dash −10, pulse −4, boss_phase −2, victory −3, defeat −3）。VM 无声卡，ALSA 失败回退 dummy；能证明的是加载/调用/hash，不声称有人耳听过。

### 7.3 固定证据场景（`--capture-dir` + `--scenario=full`，参考实现）

`tests/run_all.sh` 用真实 Xvfb + llvmpipe 启真实视口（不是拼图/画稿），`main.gd` 在 `RenderingServer.frame_post_draw` 后 `get_viewport().get_texture().get_image().save_png()`。固定 12 帧及时刻：

| 文件 | 状态 | 产生条件 / 意图 |
|---|---|---|
| `01_title.png` | title | 标题绘完，起始 3 帧后 |
| `02_first_swell.png` | playing | bot 至 t≈4.5 s，已有数发命中/残弹，第一波进行中（波横幅已散） |
| `03_reload.png` | playing | bot 输出 `reloading && reload_left<=0.72`，HUD 显示 RELOADING 与进度 |
| `04_aegis.png` | playing | 等第一只唤潮者实弹接近，人工脚本持盾对准来弹并实挡一次后拍（盾弧/ward 消耗可见） |
| `05_tidal_dash.png` | playing | 在战斗中用 `try_dash` 启动一次真 dash 后 3 tick 拍到残影与 i-frame 圈 |
| `06_sunburst.png` | playing | 保留满蓄能到第二波波横幅完全散去，`try_pulse()` 后 4 tick：圆环、连环击杀加分 |
| `07_boss_phase_one.png` | playing | Boss 第 5 波、预警结束、phase I、场上已有 ≥4 发敌方弹 |
| `08_boss_phase_two.png` | playing | `phase>=2` 且相位横幅计时降至 0 后：16 发弹环、红相主母 + 召唤物、HUD 相位 II |
| `09_victory.png` | victory | bot 击杀主母至 `status=="victory"`，等 3 帧结算 |
| `10_restart_after_victory.png` | playing | 从 victory 调 `_start_new_game()`（与按 R/Enter 同路径）、bot 到 2.8 s 有新敌人/已开火 |
| `11_failure.png` | defeat | 从 `10` 的当次新局停止操作/开火（不重置），纯站桩直到 HP=0，等 3 帧结算 |
| `12_restart_after_failure.png` | playing | 从 defeat 调 `_start_new_game()` 后 bot 到 2.8 s |

`capture` 通过 stdout 证据协议（verifier 解析）：`STATE title|playing|victory|defeat`、`RUN_START seed=14977 from=<prior>`、`RESTART from=victory|defeat`、`CAPTURE <file> <w>x<h> err=<0> bytes=<n> state=<...> wave=<1..5> time=<t> hp=<f> shots=<n> blocks=<n> dashes=<n> pulses=<n>`、`CAPTURE_STAGE <stage> ok=true ...`、`CAPTURE_STAGE idle_defeat status=defeat ...`、`RESULT {JSON}`、`RECORD best_score=... new_record=...`、`AUDIO_LOAD/AUDIO_PLAY`、`CAPTURE_DONE shots=12`。证据场景只在 `--capture-dir` 启动且 `capturing=true` 时自动运行；正常人工启动仍由键鼠驱动 `_physics_process`。

## 8. 验收矩阵（原始需求 → 客观达标条件 → 证据）

| AC | 验收项（对应需求） | 达标条件（可检查） | 主要证据 |
|---|---|---|---|
| AC-01 | 原始需求/起始/环境/成品齐全 | `README, PROBLEM, ENVIRONMENT, RIGHTS, CHANGES, HANDOFF, PLAYTEST_RUBRIC, SHA256SUMS` + `reference/` + `starter/` + `tests/` + `verifier/` + `renders/` + `logs/` 均存在且可读 | 包内目录；`SHA256SUMS.txt` |
| AC-02 | Godot 4.8 工程可启动 | `project.godot` v5、`main_scene=res://main.tscn`、1280×720、gl_compatibility；reference 启动无 parse/runtime error | verifier STATIC；`logs/capture_vm.log` |
| AC-03 | 原创素材/授权可追溯 | 无第三方图片/字体/采样/插件/网络；9 WAV 由脚本合成并 pinned hash；代码/美术为本题新写；权利声明完整 | `RIGHTS.md`, `tools/build_assets.py`, `reference/audio/PROVENANCE.txt`, verifier sha/audio |
| AC-04 | 俯视角双轴操作 & 移动 | 235 px/s、对角归一、按半径 clamp、aim 归一、玩家起点/半径符合表 | HARNESS `move.*`；`test_core` 7–10 |
| AC-05 | 瞄准射击/弹匣/手动换弹 | 首弹字段、8 发耗尽、空击无效、装填门控/锁火 1 s/1.15 s 后满 8 发、满匣拒绝 | HARNESS `fire.*`, `reload.*`；`test_core` 11–22 |
| AC-06 | 闪避/无敌/冷却 | 0.16 s、800 px/s、沿存储方向、忽略反向摇杆、不发射、冷却 1.15 s；i-frame 穿弹不删弹，结束后实伤 9 | HARNESS `dash.*`；`test_core` 23–29 |
| AC-07 | Shield/Aegis | 举盾耗 ward、减速、禁火、正面 48 px 挡弹并扣 6、背面不挡、破盾锁、松手回气延迟/18 ps、盾接触减伤 | HARNESS `shield.*`；`test_core` 30–36；`04_aegis.png` |
| AC-08 | 技能 Sunburst/能量 | 低于 100 拒绝、消耗归零、245 半径清除敌弹、48 伤害、击杀加分/14 蓄能、不可双发 | HARNESS `pulse.*`；`test_core` 44–48；`06_sunburst.png` |
| AC-09 | Combo/得分 | 每 5 杀升一档、cap ×5、4.5 s 超时清、受伤清、清波奖 250×波次 | HARNESS `combo.*`；`test_core` 42–43；`RESULT` |
| AC-10 | 多种敌人 AI（追击） | Drowner 生成预警/追击/分离；实际距离在 30 tick 缩小 >30 px | HARNESS `waves.*`, `ai.drowner_chase`；`test_core` 37–39 |
| AC-11 | 多种敌人 AI（瞄准弹） | Tidecaller 进入第 1 波并射 300 px/s / 10 dmg / r5 bolt | HARNESS `ai.tidecaller_*`；`test_core` 40–41 |
| AC-12 | 多种敌人 AI（扇形弹/三敌种齐备） | Bombard 在通关局真实发射三向 mortar，遥测 `mortar>0`；三类敌均有击杀；Boss 波外无提前胜利 | HARNESS `pilot.*`；`logs/harness.log` 的 hostile_shots_fired；`waves.json` |
| AC-13 | 多波次/生成/清波奖励 | 5 波、60 直接怪+主母、时间表严格非降序、1.5/2.2 s 间歇、清 1–4 波回 12 HP 且奖励正确、队列清空后才进下一波 | STATIC wave oracle；HARNESS `pilot.wave_clear...`, `waves.*`；`test_core` 37–38 |
| AC-14 | Boss/多阶段 | Boss HP1100、phase 门槛 660；phase I 12 弹/2.25 s/205；phase II 16 弹/1.72 s/235、16 弹环与双召唤，事件两相位均出现；Boss 死亡才 victory | STATIC tuning；HARNESS `pilot.exercises...`；`07`/`08` 实帧 + `RESULT` |
| AC-15 | 胜利失败闭环 | 自动通关 `victory` + `waves_cleared=5`；纯无操作 `defeat` + HP0；两者由真实输入 API 到位 | HARNESS pilot/idle；`test_core` 49–58；`RESULT`×2 |
| AC-16 | 重开/结算/记录 | 从 victory 与 defeat 均可重开；单局所有计数清空；`best_score` 文件写入并在 loss 后保持；HUD 结果牌显示 score/kills/accuracy/time/combo/rank/record | `test_scene` 13–25；RENDER `state path`；`10`/`12` PNG；`RECORD` 行 |
| AC-17 | 可玩且可验收的完整画面 | 标题、HUD、5 类视觉、弹幕/召唤/护盾/技能/胜/负/暂停/按钮/重试均实绘；1280×720 真视口 PNG ≥7 张（本题 12 张） | `renders/*.png`（12 张）、`01`/`02`/`09`/`11` |
| AC-18 | 音频素材与播放 | 9 个 32k mono PCM16 非静音 WAV；加载 9/9；`AudioStreamPlayer.play()` 9/9 对应；无声卡时 dummy 回退 | verifier STATIC audio；RENDER audio；`AUDIO_LOAD/PLAY` 行 |
| AC-19 | 可复现环境与真实渲染 | 固定 Godot 4.8/VM/Xvfb/llvmpipe 命令；`run_all.sh` exit0；12 PNG 每张 1280×720 >60KB 且互异；完整胜利→重开→失败→重开日志顺序 | `ENVIRONMENT.md`；`logs/capture_vm.log`；verifier RENDER 13/13 |
| AC-20 | 独立可执行验收与敏感性 | `verify.py`：reference ACCEPT（98/98）、starter REJECT（32/37）、两个单缺陷 variant REJECT（76/84、82/84）；verifier 不 import 候选 tests/autopilot，oracle pilot 内联在 verifier 自己的 harness | `verifier/verify.py`, `verifier/harness_core.gd`, `verifier/logs/verify_*.json` |
| AC-21 | 起始工程可运行但不完整 | starter `--headless --quit-after 5` exit0、打印 `scaffold_only=true`/`STARTER_DEFECT`；core 是 stub，无 autopilot；verifier 判 REJECT | `logs/starter_smoke.log`；`starter/README.md`；`verify_starter.json` |
| AC-22 | 加分：改版/轨迹/试玩方案 | `CHANGES.md` 记录真实发现的问题/修复（含调度排序、三角化、rank/new_record、时序测试、pilot 自测等）；`PLAYTEST_RUBRIC.md` 100 分 rubric + 硬否决 + 模板；不伪造真人反馈 | `CHANGES.md`, `PLAYTEST_RUBRIC.md` |

## 9. 明确不在本题范围

多地图/多角色/难度选择、武器升级树、掉落或商店、联机/排行榜、手柄/触屏/键位重绑、音量滑杆/画质菜单、暂停后的中途存盘、回放/录像、导出 Windows/macOS 可执行文件、音乐 BGM、服务器/平台上传。可商用/可改写权利声明覆盖的是本包内原创内容；Godot Engine 仍按其 MIT 许可独立分发，未随包重分发二进制。
