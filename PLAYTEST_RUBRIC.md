# PLAYTEST RUBRIC — BRINEGLASS / order 14977

> 面向**独立 Agent 或人类试玩者**的实操方案。`reference/` 内置的自动 pilot 只用于作者自测/证据（机械脚本，不是试玩）；`logs/`、`renders/` 的自动结果不能冒充这里的真人/Agent 手工评分。若你没有真的通过键鼠界面玩过，请如实填 `"completed": false`，不要编造分数与反馈。

## 1. 目标与边界

- **被试**：`reference/`（完整参考成品）。不要修改 `reference/` 的规则/脚本/数据来“通过”；不得用调试器、改内存、改 JSON、注入脚本、伪造日志或盗用 `renders/` 冒充现场截图。可用外部截图/计时器做记录，试玩过程只能通过标题按钮/键鼠输入驱动游戏。
- **建议环境**：1280×720 的真实桌面（VM 可用 Xvfb/远程桌面，或本机 Godot 4.8；VM 无声卡时在记录中注明未听音）。从干净的 `user://brineglass_record.json` 开始，或先记录已有 `best_score`。
- **目标**：在困难难度下，用真实操作完成至少一次从 title 到 `THE LANTERN HOLDS` 的完整通关，并验证至少一次失败与两种结局的重开；通过分项评分评估题面与体验质量。
- **时间预算**：完整游玩与记录约 15–25 分钟；允许重试若干次，但需在记录中写下每次尝试的结果和总时长；暂停不计入。
- **允许的观察**：看 `PROBLEM.md` 的公开操作规则、读取 HUD/结算牌；先阅读全部规则并不扣分，因为这是可复现基准题。 
- **不评分的**：自动 pilot 的速度（它是机械调试工具）；随机手速/运气；是否偏爱灯塔题材。

## 2. 操作速查（被试必须先读到的公开信息）

| 键位 | 动作 | 关键现象（用于自查） |
|---|---|---|
| `W A S D` / 方向键 | 移动 | 235 px/s；对角不会更快；不能出石庭 |
| 鼠标移动 / 左键 | 瞄准 / 按住连射 | 8 发弹匣；HUD LAMP CHARGE 逐格减少；0.15 s 间隔 |
| `R` | 手动换弹 | 弹匣未满才可；1.15 s 内禁火，HUD 显示 RELOADING + 进度，完成后 8 发 |
| `SPACE` | 潮汐闪避 | 0.16 s 蓝绿残影，i-frame；1.15 s 冷却；dash 中不能开枪，**不删除敌弹** |
| 按住 `SHIFT` | 护灯盾 Aegis | 前方金色弧；每击挡 1 弹，ward 扣；ward 会耗尽、必须松开再回气；禁火、移速变慢 |
| `E` / 右鼠标键 | 日爆 Sunburst | 仅蓄能 100 时；金环扩张 245 px，清近弹，48 伤害；击杀再涨 14 |
| `ESC` / `P` | 暂停 "HOLD BREATH" | 时间不走；再按恢复；暂停里 `T` 重开 |
| `ENTER` / 点开始板 | 开始 | 进入第一波，先等 1.5 s 并出现红色生成预警 |
| 结算 `ENTER`/`R`/点按钮；`ESC` | 再来一局；回标题 | 重开清空所有单局统计；`ESC` 回标题 |

HUD 从左到右：`WARDEN'S VITAL`、`LAMP CHARGE`（换弹时显示秒数与进度）、`AEGIS`、`SUNBURST`、中央 `TIDE xx/05 + 波名`、右侧 `SCORE`、`COMBO xx x倍率` 与 4.5 s 细条。Boss 波顶部额外出现 `THE UNDERTOW MATRIARCH // PHASE I/II` 血条与 60% 刻线。

## 3. 被试执行脚本（按顺序；收集证据）

建议每步截图一张（命名 `playtest_01_...png`，不要覆盖/重命名包内 `renders/`）；至少保留 title、第一波战斗、一次换弹、护盾、日爆、Boss、胜利结算、失败结算、重开后的画面共 9 张；若设备不允许截图，记录时间与确切的 HUD 数值并在表内注明“无截图”。

1. **启动/可读性（2 min）**：全新启动；读标题和键位牌；用鼠标点开始板（另试一次 `ENTER`）；确认 screen 是游玩状态、波名 FINAL 见到 "FIRST SWELL"、HUD 条正确。暂停再恢复，确认 HUD 时间/位置未动。
2. **基础战斗（第一波）**：只靠鼠标瞄准 + 左键射击/走位清掉至少 3 个敌人；观察击杀飘分；按住左键直到弹匣打空，**不按 R** 确认空弹不发射；按 R 观察 1.15 s 进度与禁火；补满后再开火。记录一次得分与连击档位变化（每 5 杀升一档：x2 在 5 连，x3 在 10 连…）。
3. **闪避与方向盾（第一/二波）**：`SPACE` 冲过一发敌弹（确认残影/冷却；对比是否伤害被闪掉）；面对 Tidecaller 的紫弹按住 `SHIFT` 对准，确认紫弹消失、AEGIS 数值下降、HP 不变；**背对**一发紫弹举盾应仍被击中（不要为验证在真实通关局里故意送命；可在单独的失败尝试中观察）；保持举盾至 ward 低/耗尽，松开等回气。记录实际 ward/HP 数字。
4. **蓄能与日爆（前 3 波）**：持续击杀攒满 SUNBURST 100；在有敌人/敌弹的近处按 E（或右鼠标），观察 245 px 金环、得分/连击/再次蓄能变化；立刻再按一次应不能发动（14 蓄能 ≠100）。记录你使用时的波次/是否清掉紫弹。
5. **推进五波 / Boss**：至少打穿第 1–4 波，记录每波名字、召唤密度感受、清波后 HP 回 12 与波间标题；进 Boss 后看见 12 发琥珀环 → 打到 **60% 以下**出现 `PHASE II` 横幅/提示音与 16 发红环/更密召唤 → 击杀主母。结算牌必须显示 `THE LANTERN HOLDS`、5/5 waves、分数、击杀、准确率、最佳连击、用时、受伤、PULSE/DASH/RELOAD/AEGIS 一行与段位。
6. **失败/重开/记录**：另起一局，故意不操作直到被溺行者打完（或自然输掉；记录时间、结算 `THE TIDE TAKES ALL` 与 `0/5`）；按 `R` 或点按钮重开，确认 HP100、弹药8、分数0、Boss/波次回到第 1 波、暂停/回合 HUD 清零；再退出并重新启动游戏，确认最佳记录仍在（结算 `BEST RECORD` 值）；在胜利结算也按一次 `ENTER` 重开，确认同样清零。若一开始已有纪录，先记录旧值。
7. **独立核对**：运行 `verifier/verify.py --candidate reference ...`，确认实际 98/98；对照 `logs/` 的自动证据理解但不能替代手工分数。检查 `SHA256SUMS`。

## 4. 分项评分（满分 100）

每项按 **达标描述** 给档：完全达标＝该项满分；部分达标＝60–90%；明确未达＝0–40%。边缘判断在 `notes` 写证据。**独立按实际看到/做到的给分**；不可因自动 pilot 赢就默认人工项满分。

| 维度 | 分值 | 完全达标标准（全部做到才满分） | 主要观察 |
|---|---:|---|---|
| **A 入口、规则可读性、反馈** | 10 | 标题/目标/操作键位一眼可读；鼠标与 Enter 均可开始；HUD 各资源/波次/分数读得懂；暂停清楚，恢复后状态一致；标题画风与灯塔主题统一 | 标题截屏；步骤 1 |
| **B 射击基本功：移动/瞄准/弹匣/换弹** | 20 | WASD 移动跟手，对角与边界正确；能打到生成预警后的敌人；会看 8 格灯芯；空弹不发；能按时按 R、观察 1.15 s 进度、换完补满；知道护盾/闪避时不能开火 | 第一波截屏、HUD 数值、试玩记录 |
| **C 生存系统深度：闪避 i-frame / 方向盾** | 16 | 能主动用 SPACE 穿过一发弹且未掉血，知道冷却与“不删弹”；能朝来弹举 SHIFT 挡下并看到 ward 扣 6、HP 不变；知道背弹不挡；经历 ward 将尽/耗尽后松开回气，不把盾当无限无敌 | 步骤 3 记录、截图 |
| **D 爆发与风险回报：Sunburst / 连击** | 12 | 能通过击杀蓄满；在密集处用 E/右键清弹并伤敌；解释/看到清光后仅约 14 蓄能不能再发；能说出每 5 杀升档与受伤/超时重置连击；会为更高档位在生存与贪分间取舍 | 步骤 4 记录、结算 combo |
| **E 敌人可读性与波次结构** | 12 | 能凭形状/颜色/弹型辨别并分别描述 Drowner 追击、Tidecaller 紫弹、Bombard 三向琥珀扇；能说出生成预警不是伤害阶段；至少看见 1–4 波的名称与不同密度；清波后 HP 回 12；未卡在空波/无敌人 | 各波实际截图、口述/notes |
| **F Boss 双相与高潮** | 14 | 进入第 5 波见 12 发环 + 召唤；将血量打到 ≤60% 时确实触发 PHASE II（不是只读文档）；见到/躲过 16 发红环与更快频率；最终亲自击杀主母、胜利结算出现 | 07/08 式截图、`RESULT` |
| **G 胜负、重开、记录、持久化** | 10 | 经历过至少 1 次真实胜利和 1 次真实失败（允许不同尝试）；两种终局都能重开且单局清零；退出重进后 `best_score` 仍保留；能报出结算牌的准确率/最佳连击/减伤结果 | 结算截图、重开截图、record |
| **H 困难度、公平性、打磨（主观但需举例）** | 6 | 在不改难度的情况下，认为失败主要归因于可学习的走位/换弹/护盾取舍；没有“无解开局/无法闪避的连环必中”感受；视觉/音频反馈不干扰读弹；用具体回合/波次支撑感受（例如“Boss 第二相 16 环需先 dash 再盾”），不是空泛“好玩/难” | 试玩总结 3–5 句 |

### 4.1 通过阈值

- **总分 ≥ 80 / 100**；且 **A、B、C、D、E、F、G 每个维度不得低于其满分的 60%**（即 A≥6, B≥12, C≥9.6, D≥7.2, E≥7.2, F≥8.4, G≥6）。H 只要不是 0 且无否决即可。
- 任一硬否决触发 → **整次不通过**，无论总分；记录 `hard_veto_triggered` 和具体证据。
- 一次“未完成通关”的试玩只能得部分分且不能通过（G/F 至少未达 F 满分条件，且通常 F/G 低于 60%）；不把阅读规则或看自动 pilot 当作手工通关。
- 困难题允许多次尝试；多次尝试中至少一次真实胜利，并完整记录所有尝试（失败也计反馈）。不要求零伤害，不要求 S 段位（段位只是表现，不代替 rubric）。

## 5. 硬否决（任一即整次不通过）

1. 无法启动、无法从标题进入游玩、或在正常键盘/鼠标操作中崩溃、卡死、出现影响游玩的 GDScript 错误。
2. 核心战斗不工作：不能移动/瞄准/有效命中；不能手动换弹导致弹药无法补充；无法被敌人伤害或无法死亡（无失败路径）。
3. 缺少/不可用的完整机制：八发/手动换弹、0.16 s i-frame dash、0.24 s CD1.15 秒、方向 Aegis、蓄能 Sunburst 中任一不存在或在真实手玩中不可用（仅测试脚本能调不算通过）。
4. 没有多波次，或没有 Boss 双相（`PHASE II` 不出现/不出 16 环与加速召唤）；或只靠改代码/调试器才能达成胜利。
5. 胜利/失败结算缺失；重开不清零（HP/弹药/分数/波次/Boss 相位残留）；`best_score` 关进程后丢失；不能从至少一个终局返回可玩状态。
6. 证据造假：试玩者篡改 `reference/`、把 `renders/` 自动截图当作自己现场手工截图、伪造 verifier/日志/真人分数、或声称做过实际未做的测试。
7. 交付物主体缺失/被替换：`reference`、`starter`、`verifier`、`PROBLEM`、README/环境/权利文档缺失；`SHA256SUMS` 与包不一致；或 verifier 的 reference 不是 ACCEPT / starter 不是 REJECT（属于交付质量否决，由验收者复核）。
8. 非原创/无权内容：引入第三方版权素材、真实个人数据、有效凭证或复制其它订单/产品内容。

## 6. 试玩记录 JSON 模板（请复制后真实填写）

```json
{
  "order": 14977,
  "tester": "agent-or-human-id",
  "tester_type": "independent_agent | human",
  "date": "YYYY-MM-DD",
  "mode": "desktop_keyboard_mouse | xvfb_remote_desktop | other",
  "engine": "Godot 4.8.stable.official.6b1d9928d",
  "display": "1280x720",
  "audio_device": "speaker | headphones | dummy_no_sound",
  "record_before": 51540,
  "completed": true,
  "total_attempts": 1,
  "attempts": [
    {"n": 1, "result": "victory", "time_sec": 0.0, "score": 0, "kills": 0,
     "accuracy": 0.0, "best_combo": 0, "damage_taken": 0, "rank": "A|B|S",
     "reached_wave": 5, "boss_phase2_seen": true, "notes": "实际观察，不编造"}
  ],
  "observed": {
    "title_mouse_and_enter_start": true,
    "pause_resume_no_advance": true,
    "empty_click_no_fire": true,
    "reload_115_blocks_fire": true,
    "dash_through_bolt_no_damage": true,
    "aegis_blocked_front_bolt": true,
    "aegis_rear_bolt_hit": true,
    "ward_break_and_regen": true,
    "sunburst_at_100_cleared_bolts": true,
    "second_sunburst_refused": true,
    "combo_tier_5kills": "x1 -> x2",
    "wave_names_seen": ["FIRST SWELL", "..."],
    "boss_phase2_at_hp_percent": 60,
    "victory_result_values": {"score": 0, "waves_cleared": 5, "kills": 0, "accuracy": 0.0, "max_combo": 0, "time_sec": 0.0, "damage_taken": 0, "rank": "A|B|S"},
    "defeat_result": {"time_sec": 0.0, "waves_cleared": 0, "damage_taken": 0},
    "restart_after_victory_clean": true,
    "restart_after_defeat_clean": true,
    "record_persisted_after_relaunch": true
  },
  "scores": {"A": 0, "B": 0, "C": 0, "D": 0, "E": 0, "F": 0, "G": 0, "H": 0},
  "total_score": 0,
  "hard_veto_triggered": [],
  "pass": false,
  "evidence_files": ["playtest_01_title.png", "playtest_02_wave1.png"],
  "feedback_notes": [
    "具体、可定位：哪一波/哪种行为顺手或不顺手，哪些数字读数不一致",
    "例如：第 4 波在 10.0 s 的 Drowner 增援与 Bombard 重叠时，没有清晰听觉提示（只当真的话）",
    "不确定/未验证的必须写不确定"
  ],
  "reviewer_signature": "typed-name-or-agent-session-id"
}
```

### 6.1 验收者反查表

| 报告中的自述 | 核对方式 |
|---|---|
| 我赢了 | 报出与现场结算相符的 score/time/kills/accuracy/max_combo/rank；有自己的结算截图；必要时对照 `logs/capture_vm.log` 的自动分数只作格式参照（自动局 51,540/112.92 s 不是人工必须达到的数） |
| 我打了五波/见了两相 | 报出五波名、主母转相时大概 hp 百分比、12→16 环；有自己的 Boss 截图 |
| 我重开且记录还在 | 报出重开后的 HP/弹药/分数/波次与重启后的 BEST；检查 `user://brineglass_record.json`（VM 路径见 ENVIRONMENT） |
| 我独立看过 verifier | 运行 `verify.py --candidate reference --skip-render` 至少应 85/85（无 render）；完整有 Xvfb 98/98；starter 应 REJECT |
| 我没改文件 | 对比 `SHA256SUMS` 与 `reference/`；如试玩只产生外部记录，不更改包内代码 |

### 6.2 反馈如何回填（非强制）

可将真实试玩记录（脱敏、不含个人数据/凭据）交给验收者作为加分反馈；仅当确实发生过。不要把自动 pilot 的 `ORACLE_PILOT_RESULT` 改写成 “人类试玩”。本次交付没有完成的真人反馈，因此没有对应“试玩已通过”的声称；本文件只是方案与验收工具。
