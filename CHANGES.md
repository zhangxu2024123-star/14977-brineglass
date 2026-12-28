# CHANGES / 改版与开发轨迹 — BRINEGLASS (order 14977)

本文件记录的是本次制作中**真实出现并修复**的问题、取舍和复验结果（不是事后编造的变更清单）。全部 Godot/PNG/verifier 运行在 VM 上完成；本机只写文件/打包。

## 0. 起点与题材去重

- 先读 `_api_out/problem_14977_new_20261228_2116.json`：Godot 完整游戏开发题、俯视角射击、困难、$110；验收要求原始需求/起始工程/环境/参考成品、测试、rubric、权利说明。
- 要求参考 `b2_20261228/15002` 成功题包：该目录存在，借用了其**工程/验证/打包结构质量**（core 与 renderer 分离、独立 verifier、真 VM 证据、显式限制、SHA256 清单、zip 根）。没有复用其音游玩法/谱面/美术/音频/代码。
- 要求查看 `b2_20261227/14974`：该本地路径不存在。只读了工作区既有 `_14974_submission_text.md` 的交付摘要，确认旧题是 **VESPER DRIFT**（太空/信标打捞/竞技场/波次升级/青色几何），于是主动避开太空、轨道/星野、灰蓝霓虹、波次三选一升级；不读取也没有任何旧源码/素材可复制。
- 最终原创方向：**BRINEGLASS — The Lanternbreach**，潮汐灯塔/守灯庭/八发灯芯短铳/手动换弹/定向护灯盾/**日爆**蓄能/连击档位/**暗潮主母**双相弹环。英文游戏内 UI、中文题面与文档。

## 1. 第一版构建：先立确定性核心，再接真渲染

1. `tools/build_assets.py` 写成原创资产生成器：canonical `tuning.json`、五波 `waves.json`、9 个合成 WAV 和 `PROVENANCE.txt`，并复制同份数据/音频给 starter。
   - 本地 Windows Python 是 **3.7**（不是 VM 的 3.10）；最初用了 `Path.write_text(..., newline=...)`（3.7 不支持）与一处 `join` 括号错误，立即修成 `write_bytes` 并重跑：最终 `waves=5 regular_spawns=60 boss_spawns=1 audio=9`。
   - 初跑时 `starter/data` 目录尚不存在（早先 PowerShell here-doc 解析失败导致建目录命令没有执行）；生成器加 `mkdir(parents=True)` + 正确建目录后通过。
2. 写 `reference/scripts/brine_core.gd`：纯 `RefCounted`、固定 `dt`、公开输入/遥测/事件契约；`tools/probe.gd` 做第一次自动通关平衡探针：**victory，113.05 s，kills 71，score 47,560，damage 0**，证明机制可以完整走通。
3. 写 `reference/scripts/main.gd`：`_draw()` 全矢量标题/庭院/HUD/5 类敌人/技能/结算；`AudioStreamWAV.load_from_file()` 加载 9 WAV；`--capture-dir` 的 12 帧真实视口场景。

## 2. 真实暴露的工程错误与修复

| # | 现象（真实报错/失败） | 根因 | 修复 / 复验 |
|---|---|---|---|
| 1 | headless smoke：`Parse Error: Cannot use subscript operator on a base of type "null"`（main.gd `_boss_enemy` 的 4 处使用） | helper 无返回类型且有的分支返回 `null`，GDScript 静态推断该局部为 null | `_boss_enemy() -> Dictionary`，无 Boss 返回 `{}`；调用处判 `not b.is_empty()`；parse error 消失 |
| 2 | 首帧绘制：`Invalid polygon data, triangulation failed` 标题灯塔光束 | 4 个顶点的光束四边形顺序造成自交/非法三角化 | 三束光改为 3 顶点三角形；标题首图正常、无 polygon 错误 |
| 3 | 后续多帧：`Invalid polygon data` 在 `_draw_tidecaller` | 菱形兜帽四点顺序是 bow-tie（前→左→右→后） | 改为绕凸形顺序（前→右→后→左）；Tidecaller 画面恢复、同报错清零 |
| 4 | 胜利结算截图显示 **RANK D**；没有 NEW RECORD 字样 | `_draw_result` 读 `result_snapshot`，但 `rank` 只放进了打印的 `out`；`new_record/best_score` 也没回写快照 | `_enter_result` 先更新并写入 `result_snapshot` 的 `new_record/rank/best_score`，再复制打印；复拍显示 **S / NEW RECORD** |
| 5 | 第一版 `02_first_swell` 被波标题横幅压住、`06_sunburst` 处在 CROSSWATER 横幅下、`08_boss_phase_two` 被 PHASE II 横幅遮住半个 Boss | 拍摄条件只等状态标志或 `<=0.35` 秒阈值，尚未等横幅完全退场 | 将 `_ready_first` 延后到 t≈4.5 且 ≥2 活跃敌；`_ready_pulse_show` 等 `wave_banner_t<=0.0001`；`_ready_boss_two` 等 `phase_banner_t<=0.0001` 且 Boss 仍存活；重拍 12 帧全部通过 |
| 6 | 初版自动 pilot 的通关记录是 **dashes 0 / shield_blocks 0**，技能没被通关路径用到（虽然模块测试覆盖了） | 向量场闪避过强，pilot 从不进入被弹危险区；也没有主动用 dash | 不改核心规则，只强化 pilot：在 ≥4 发敌弹 + ≥2 活跃敌且冷却好时主动 dash；保留应急 lane；重测 pilot 使用 dash、Aegis block、Sunburst、reload；安全通关仍成立 |
| 7 | 手工检查发现 `waves.json` 的 `at` 不是严格升序（按敌人种类分组写入） | `schedule([...])` 之后没有按时间排序；核的 `while at<=wave_elapsed` 会让先入队的晚事件延迟，和日程表不一致 | `build_assets.py` 对所有 `wave.spawns` 做按 `at` 的稳定排序；`_begin_wave` 也在生成后用 `_spawn_before`（at，平手按原始 order）排序；数据哈希更新；重跑全套平衡/验证。修复前 pilot score 42,410 / 42 dashes，修复后 canonical 为 **51,540 / 75 kills / 55 dashes / 1 block**。这是有意改变生成日程，不是调分。 |
| 8 | verifier harness 首跑 Parse Error：`Cannot use subscript operator on a base of type "null"`（`_first_active` 返回值） | 与 #1 同类，GDScript 对返回 `null` 的 helper 局部推断过窄 | `var tracked: Variant` / `tracked2: Variant` 显式标注；harness 通过 52/52 |
| 9 | 初版 `test_core.gd` 3 个失败（对角线、首弹字段、两发时间） | **测试期望写错，不是核心 bug**：Godot 屏幕 y 向下（(1,1) 是右下）；一步后弹丸已飞行 15 px、寿命减 dt，应检查 `prev` 与 `life=1.15-dt`；60 Hz tick 下第 10 tick 的 `fire_cd` 为 0，第 11 tick 才发第二发（浮点残余），所以 10 tick 内只有 1 发 | 只改测试：用 `(1,-1)`；核对 `prev.x=662`/`pos.x=677`/`life=1.15-DT`；取 12 tick 验证两发/余 6 发。核心规则不变。再跑 **58/58**。 |
| 10 | 初版 `test_scene.gd` 全部场景对象为 nil、超时 | `SceneTree._initialize` 中 `add_child` 后 `_ready` 还未到；同步测试抢跑了 | `_initialize` 只 `call_deferred("_run")`，`_run` 里 `await process_frame` 后再断言；再跑 **25/25**。 |
| 11 | verifier 数字统计偏差 | `run_harness` 自身有 1 条 runner 检查，harness core 是 52 条；总计＝STATIC 32 + HARNESS 53 + RENDER 13 = **98**，不是先前心算的 100 | 记录 canonical **98/98**；文档所有数字以 `verify_reference.json` 为准 |

## 3. 最终测试矩阵（canonical VM 执行）

| 命令 / 候选 | 结果 | 关键证据 |
|---|---|---|
| `tests/test_core.gd` | **58/58**，exit0；`FULL_RUN PASS` | `logs/test_core.log` |
| `tests/test_scene.gd` | **25/25**，exit0；`SCENE_RUN PASS` | `logs/test_scene.log` |
| `tests/run_all.sh` | exit0；`ALL_SUITE_DONE`，`png_count=12` | `logs/run_all_console.log`, `logs/capture_vm.log` |
| starter headless smoke | exit0；只打印 scaffold 标识 | `logs/starter_smoke.log` |
| verifier reference full | **98/98 ACCEPT** (32/53/13)，exit0 | `verifier/logs/verify_reference.json`, `.log` |
| verifier starter skip-render | **32/37 REJECT**，exit1；FAIL：autopilot 缺失、缺 `reset/combo_tier/pop_events`、`data_ok=false`、`start_run=false`、stub 契约探测 | `verify_starter.json` |
| verifier `variants/no_reload` skip-render | **76/84 REJECT**，exit1；FAIL 包括 `reload.*` 三项、pilot 全胜/两阶段/技能/准确率组合 | `verify_variant_no_reload.json` |
| verifier `variants/phase_one_only` skip-render | **82/84 REJECT**，exit1；FAIL `pilot.exercises_three_shot_families_both_phases` 与 `pilot.uses_reload_sunburst_dash_aegis` | `verify_variant_phase_one_only.json` |
| Xvfb + llvmpipe capture | exit0；12×1280×720，114,498–163,431 B，distinct；9/9 AUDIO_LOAD、9/9 AUDIO_PLAY；2 RESULT、2 RESTART、`CAPTURE_DONE shots=12` | `logs/capture_vm.log`, `renders/` |

**关于负例敏感性**：两个回归是单点改动，不是“把答案抄坏”。`variants/make_variants.py` 生成它们并断言替换恰发生一次：
- `no_reload`：`try_reload()` 永远 `return false` → 弹匣打空后无法补给，oracle pilot 停在第 3 杀，超时仍在 playing（status=playing, time=260, kills=3）→ 多项 HARNESS 失败，REJECT。
- `phase_one_only`：把转相 HP 条件改为 `<= max_hp * -1.0`（永不成立）→ Boss 只发 phase I 弹环、`boss_phase_reached=1`，虽然最终可能仍被击杀，但“必须有多阶段”的验收条件失败，REJECT。可见 verifier 的拒收不是只靠 starter 的缺失文件。

## 4. 设计取舍 / 刻意不做

- 选择**单一固定种子**的困难基线而不是随机每局：为了可复现验收；模型仍接受 seed 参数并已验证不同 seed 的生成点差异。
- 选择**手动换弹 + 空弹点击无自动换弹**：这是困难向的核心张力；同理 Sunburst 蓄能只来自击杀，无初始充能。
- 不加入升级三选一/流派构筑，避免沦为 VESPER DRIFT 的题材变体；深度来自敌人弹种/扇形/召唤/Boss 转相/方向盾资源与连击收益的交互。
- 音效只做短音效，不做 BGM；受 VM 无声卡限制，不夸称听说过；不加入多人、存档槽、手柄或设置菜单。
- Pilot 是**机械自测/证据生成器**，其 0 伤害通关不代表人类难度；`PLAYTEST_RUBRIC.md` 给出人来评的操作/分数/硬否决。没有伪造真人数据。

## 5. 已知瑕疵（不隐藏）

- `test_scene.gd` 退出时 Godot 报 13 个 ObjectDB 泄漏、capture 退出报 2 个泄漏（都是警告，exit0/无 GDScript error）；这是退出清理不彻底，不影响游戏和验收，但未进一步消除，已在 README/ENVIRONMENT 标明。
- 参考场景捕获被定义为**自动脚本证据**；其中 `04_aegis` 与 `05_tidal_dash` 为专门编排的输入时刻（让两个系统在画面上出现），非人类逐帧操作。日志用 `CAPTURE_STAGE ... ok=true` 明示。
- 只有 1280×720 固定布局在 llvmpipe 上目检；窗口可缩放但其它分辨率的可读性未做矩阵测试。
- fallback 字体在不同 Godot 版本/OS 上可能不同，会让截图/文字位置像素级变化；`SHA256SUMS` 固定的是当前 canonical 运行结果。 
- 桌面 Windows 上只跑 Python 打包/文档；Windows Godot 实际运行未测试，不把它说成实机验证。
