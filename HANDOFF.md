# HANDOFF — 订单 14977 · BRINEGLASS: The Lanternbreach

**状态：完成，可交给外层统一打包/提交流程。** 本包已含可运行参考成品、故意不完整的可运行 starter、可复现环境、独立 verifier（含 oracle pilot）、作者测试、负例变体生成器、试玩 rubric、真实 Xvfb 截图、原始日志、权利与变更说明。**没有提交平台、没有调用 ClawHunt/GitHub/飞书、没有读 token、没有改其它订单/记忆/目录。**

## 1. 最终实测结果（全部真实执行）

| 动作 | 结果 | 证据 |
|---|---|---|
| `tests/test_core.gd`（headless） | **58/58 ok**，exit 0，`FULL_RUN PASS` | `logs/test_core.log` |
| `tests/test_scene.gd`（headless，真实 `main.tscn` / 输入路径） | **25/25 ok**，exit 0，`SCENE_RUN PASS` | `logs/test_scene.log` |
| starter headless smoke | exit 0，`BRINEGLASS_STARTER_READY scaffold_only=true` / `STATE repair_workspace`；不是可玩游戏 | `logs/starter_smoke.log` |
| `tests/run_all.sh`（完整 VM 套件） | **exit 0**，`ALL_SUITE_DONE`，`png_count=12` | `logs/run_all_console.log` |
| Xvfb + llvmpipe + Godot 4.8 真视口 capture | exit 0，**12 张 1280×720 PNG**（114,498–163,431 B），12 个互异 hash，`CAPTURE_DONE shots=12` | `logs/capture_vm.log`, `renders/` |
| `verifier/verify.py --candidate reference`（全量） | **98/98 ACCEPT**（STATIC 32 / HARNESS 53 / RENDER 13），exit 0 | `verifier/logs/verify_reference.json`, `verify_reference_console.log`, `verify.log`, `harness.log`, `render.log` |
| `verify.py --candidate starter --skip-render` | **32/37 REJECT**，exit 1 | `verifier/logs/verify_starter.json` |
| `verify.py --candidate variants/no_reload --skip-render` | **76/84 REJECT**，exit 1（8 fail） | `verifier/logs/verify_variant_no_reload.json` |
| `verify.py --candidate variants/phase_one_only --skip-render` | **82/84 REJECT**，exit 1（2 fail） | `verifier/logs/verify_variant_phase_one_only.json` |

**Canonical 自动 pilot 通关（机械 pilot，非人类）：** victory，**112.85 s**，**75 kills**，**score 51,540**，**accuracy 79.04%**（230/291 shots），**max combo 60**，reload 46，dashes 55，Sunburst 9，Aegis blocks 1，damage taken 0。见 `verifier/logs/harness.log` 与 `logs/test_core.log`。
**纯 idle 路径（harness）：** defeat，9.63 s，0 kills，0 shots，damage taken 108。见 `harness.log` 最后两条。
**真实 capture 路径：** victory，112.92 s，score 51,540，75 kills，232/297=78.11%，max combo 60，reload 45，dashes 55，pulses 9，blocks 1，damage 0，rank S，new_record true；同一次新局之后站桩 → defeat，11.10 s，damage 101，0/5 waves，score 200（此前已开火/击杀 2）。`RESULT` 两行、`RESTART` 两次、`STATE` 顺序、9 个 WAV 均真实 load/play。

## 2. 游戏一句话 / 关键数字

**BRINEGLASS — The Lanternbreach**：原创潮汐灯塔题材、俯视角键鼠射击（困难）；五波 + 双相 The Undertow Matriarch；八发灯芯短铳 + 1.15 s 手动换弹；SPACE 0.16 s / 800 px/s dash，i-frame 0.24 s，冷却 1.15 s（不删弹）；SHIFT 正面护灯盾（ward 100、消耗 26/s、挡弹扣 6、正面接触减至 25%、耗尽锁盾、0.75 s 延迟后 18/s 回气）；击杀 +14 蓄能，E/RMB `Sunburst` 100 蓄能 → 245 px / 48 dmg / 清近弹；连击每 5 杀一档、cap x5、4.5 s；四类敌人（Drowner/Tidecaller/Bombard/Matriarch）；9 个原创音效 cue 均真实加载并触发 `play()`。精确值在 `PROBLEM.md §4` 与 canonical JSON。

**题材去重：** 未复制 `14974 VESPER DRIFT`（旧路径 `b2_20261227/14974` 不存在，仅从 `_14974_submission_text.md` 读到旧摘要并避开其太空/霓虹/升级三选一）或 `15002 HELIOFAULT`（不同时音游/四轨/节拍/日蚀）。只借了 15002 的**结构质量**（core/render 分离、独立 verifier、真实 VM 证据、打包/文档）。全部新作代码、美术、音频、文字、名称、数值、BOSS。

## 3. 目录速查

```
b2_20261228_pm/14977/
  README.md                入口与结果一览（含 08_boss_phase_two 图）
  PROBLEM.md               原始需求→完整规则/精确数值/五波/公开 API/证据协议/AC-01..22
  ENVIRONMENT.md           VM 实测环境、Godot 二进制哈希、复现命令、警告说明
  RIGHTS.md                原创/许可/合规/AI 训练评测授权、Godot MIT 外部依赖
  CHANGES.md               11 项真实问题与修复、测试/负例结果、取舍/局限
  HANDOFF.md               本文件
  PLAYTEST_RUBRIC.md       Agent/人类试玩脚本、100 分 rubric、通过阈值、8 项硬否决、JSON 模板
  SHA256SUMS.txt           包内除自身外的所有文件 hash（打包后最终写入）
  reference/               完成版 Godot 工程（project.godot / main.tscn / scripts / data / audio）
  starter/                 可运行但故意不完整的 field-repair workspace（stub core, no autopilot）
  tests/                   test_core.gd (58), test_scene.gd (25), run_all.sh, README.md
  verifier/                verify.py, harness_core.gd（内联独立 oracle pilot）, README.md, logs/*
  variants/make_variants.py  生成 no_reload / phase_one_only 两份单缺陷副本（不进 zip）
  renders/                 12 张真实 PNG + README.md
  logs/                    规范 VM 日志（test_core/test_scene/starter_smoke/capture_vm/run_all_console）
  tools/                   build_assets.py（数据+WAV生成器）, probe.gd（平衡探针）, package.py（打包）
```

## 4. VM 工作副本与复跑

- 主机：`ops@192.168.1.97`；本轮目录 **`~/b2_20261228_pm/14977`**（只碰此目录）。引擎 `/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64`。VM 上生成了 `.godot/` 缓存和 `variants/no_reload`、`variants/phase_one_only` 两个回归副本；这些**不纳入最终 zip**。 
- 复跑最关键 3 条：

```bash
cd ~/b2_20261228_pm/14977
GODOT_BIN=$HOME/tools/godot48/Godot_v4.8-stable_linux.x86_64 bash tests/run_all.sh
G=/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64
python3 verifier/verify.py --candidate reference --godot "$G" --json verifier/logs/verify_reference.json --log-dir verifier/logs
python3 verifier/verify.py --candidate starter --godot "$G" --skip-render --json verifier/logs/verify_starter.json
```

- 完整命令（含 `variants/make_variants.py` 与两个负例）在 `ENVIRONMENT.md §3`。 
- `variants/make_variants.py` 使用精确替换且断言每个 old string 仅出现一次；可随时再生。负例脚本/JSON 报告已在 `verifier/logs/`。 
- 若要得到 `new_record=true` 的首次记录状态，可预先删除 VM `user://brineglass_record.json`（实际路径见 ENVIRONMENT §6）；验收报告本身不依赖 new_record 为真。

## 5. 最终 zip（外层取用）

- 最终归档：**`b2_20261228_pm/14977_brineglass_v1.zip`**（zip 根本目录 **`14977/`**；不含 `.godot/`、`__pycache__`、`variants/no_reload/`、`variants/phase_one_only/`、`.git/`、`*.tmp`、`*.zip`、临时大文件）。 
- 旁边有 **`14977_brineglass_v1.zip.sha256`**（`<sha>  <zipname>`）及交付消息中的精确 SHA-256/字节数/条目数。归档由 `tools/package.py` 固定时间戳生成；先按最终文件列表写 `SHA256SUMS.txt` 再打 zip。 
- 解压后校验：`cd 14977 && sha256sum -c SHA256SUMS.txt`（VM/Linux）或 `Get-FileHash`（Windows）。 
- **未做平台提交、未上传任何外部服务。** 外层可将 zip/sha/大小直接用于交付。

## 6. 建议复核顺序（5 分钟）

1. `README.md` 顶部结果表 + `renders/02_first_swell.png`、`04_aegis.png`、`06_sunburst.png`、`08_boss_phase_two.png`、`09_victory.png`、`11_failure.png`。
2. `verifier/logs/verify_reference.json`（`passed:true, ok:98,total:98`），`verify_starter.json`（`passed:false`），两个 variant JSON（失败 ID 不同）。
3. `logs/harness.log` 最后 8 行（oracle result、retry、idle defeat）与 `logs/capture_vm.log`（`CAPTURE_DONE shots=12`、两条 `RESULT`、两条 `RESTART`）。
4. `logs/test_core.log` 末尾 `# pass 58 / # fail 0`；`logs/test_scene.log` 末尾 `# pass 25 / # fail 0`；`logs/run_all_console.log` 的 `ALL_SUITE_DONE`。
5. `PROBLEM.md §4`、`CHANGES.md`、`ENVIRONMENT.md` 的实际环境、`RIGHTS.md`、`PLAYTEST_RUBRIC.md`。

## 7. 必须如实告知的限制 / 未做项

- **没有真人试玩**；所有分数/dash/Aegis/Sunburst 通关是机械 pilot 和内置自动 capture 场景。`PLAYTEST_RUBRIC.md` 是待执行的方案，不声称已获得外部 Agent/人类评分。 
- VM **无声卡**（ALSA 失败→dummy driver）：9 个 WAV 实际 `load_from_file` 并 `play()` 调用有日志，但不能声称人耳听过/混音已验收。 
- 渲染仅在 Ubuntu 22.04 / Mesa llvmpipe 软件 GL / Xvfb 1280×720×24 目检；**无 GPU、无 Windows 实机运行**；其它分辨率/平台/字体量化可能变。 
- 已知无功能影响的警告：`test_scene` 退出 13 个 ObjectDB instances leaked、capture 退出 2 个 instances leaked；无 SCRIPT ERROR/parse/polygon 错误。ALSA/VSync 环境噪声已在 verifier 中区分，非 GDScript 错误。 
- 单个固定困难基线（seed 14977），无难度菜单/可访问性选项/手柄/重绑/音量设置/BGM/存档槽/导出二进制/联机/排行榜；不声称难度已被真人校准。 
- 起始 Python 3.7 本机没有 Godot；所有真实 Godot/PNG/验证在 VM 上完成，本机仅写文件、生成 WAV/JSON、打包。 
- 未提交平台，未调用 ClawHunt/GitHub/飞书，未读取 token；`14974` 旧目录缺失，仅读取既有摘要做题材避重。 
