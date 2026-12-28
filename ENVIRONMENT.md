# ENVIRONMENT — BRINEGLASS / order 14977

## 1. 实际验证环境（所有最终日志、PNG、报告都产于此 VM）

| 项 | 实测值 |
|---|---|
| SSH 目标（内部） | `ops@192.168.1.97`；工作目录 `~/b2_20261228_pm/14977`（不触碰其它订单目录） |
| 主机名/内核 | `clawhunt-pg16`；`Linux 5.15.0-78-generic x86_64 GNU/Linux` |
| 发行版 | Ubuntu **22.04.3 LTS** (Jammy Jellyfish) |
| CPU / 内存 | 8 vCPU；`free -h` 总内存 15Gi（报告为 16 GB 级） |
| GPU | **无 GPU**；所有正式渲染使用 CPU 软件 GL |
| Godot | `/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64`；`--version` → `4.8.stable.official.6b1d9928d`；文件 138,918,352 bytes；SHA-256 `282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a` |
| Python | `/usr/bin/python3` **3.10.12**（只用于 verifier 编排/打包；游戏不需要 Python） |
| 虚拟显示 | Xvfb / `xvfb-run`；包 `xvfb 2:21.1.4-2ubuntu1.7~22.04.16`，`xserver-xorg-core` 存在 |
| 软件 OpenGL | 日志：`OpenGL API 4.5 (Core Profile) Mesa 23.2.1-1ubuntu3.1~22.04.4 - Compatibility - Using Device: Mesa - llvmpipe (LLVM 15.0.7, 256 bits)`；`libgl1-mesa-dri 23.2.1-1ubuntu3.1~22.04.4` |
| 音频设备 | **无声卡/无声输出**。ALSA 打不开 `default`，Godot `All audio drivers failed, falling back to the dummy driver.`；WAV 仍真实加载并 `AudioStreamPlayer.play()`。 |
| 渲染尺寸 | 项目 1280×720；Xvfb screen 1280×720×24；实际视口取图 1280×720（12/12） |
| 用户数据目录 | `/home/ops/.local/share/godot/app_userdata/BRINEGLASS - The Lanternbreach/`（`user://brineglass_record.json` 实际落盘处） |

**引擎不随包重分发。** Godot Engine 是外部 MIT 许可工具；若重建同环境，请获取官方 Godot 4.8-stable Linux x86_64 构建并核对上面的版本串/binary SHA。游戏本身没有第三方插件、资源包、字体、Python 运行时、Node 或网络依赖；只有 `reference/` 的 GDScript 和数据/WAV 资产。

## 2. 无需任何导入步骤

- `.tscn` 只引用一个 GDScript；图像、字体、音频不进入导入管线（音频在运行时从 `res://audio/*.wav` 按绝对路径 `AudioStreamWAV.load_from_file` 读取）。没有 `.import`、`.tscn` 图片、autoload、插件、导出预设。
- 因此无需先开编辑器；直接 headless 或在有 X11 的 VM 启动即可。第一次运行生成的 `.godot/`、`shader_cache/` 是缓存，不属于交付包，不应打进 zip。
- 包内 `reference/data/*.json`、`reference/audio/*.wav` 哈希固定；`starter/` 保存同份 canonical 数据与 WAV（供解题者使用），但逻辑是 stub。

## 3. 标准复现命令（在 VM 的包根目录执行）

```bash
cd ~/b2_20261228_pm/14977
G=/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64
"$G" --version
# expected: 4.8.stable.official.6b1d9928d

# 1) full author suite: headless core 58, headless scene 25, starter boot, Xvfb capture 12 PNGs
GODOT_BIN="$G" bash tests/run_all.sh
# canonical result: exit 0, ALL_SUITE_DONE; logs/test_core.log # pass 58 / # fail 0;
# logs/test_scene.log # pass 25 / # fail 0; png_count=12; capture_exit=0

# 2) full independent verifier on reference (headless harness + live Xvfb render)
python3 verifier/verify.py --candidate reference --godot "$G" \
  --json verifier/logs/verify_reference.json --log-dir verifier/logs > verifier/logs/verify_reference_console.log 2>&1
# canonical: exit 0; VERIFY SUMMARY: 98/98 checks passed (STATIC 32, HARNESS 53, RENDER 13)

# 3) starter / negative regressions: logic-only, fast
python3 verifier/verify.py --candidate starter --godot "$G" --skip-render \
  --json verifier/logs/verify_starter.json > verifier/logs/verify_starter_console.log 2>&1
# canonical: exit 1; 32/37 REJECT (missing autopilot, stub API failures)

python3 variants/make_variants.py
python3 verifier/verify.py --candidate variants/no_reload --godot "$G" --skip-render \
  --json verifier/logs/verify_variant_no_reload.json > verifier/logs/verify_variant_no_reload_console.log 2>&1
# canonical: exit 1; 76/84 REJECT (reload timing + pilot failure)
python3 verifier/verify.py --candidate variants/phase_one_only --godot "$G" --skip-render \
  --json verifier/logs/verify_variant_phase_one_only.json > verifier/logs/verify_variant_phase_one_only_console.log 2>&1
# canonical: exit 1; 82/84 REJECT (phase-II and associated check failures)
```

注意 `variants/make_variants.py` 会在 `variants/no_reload/` 与 `variants/phase_one_only/` 写出完整副本用于回归测试；它们**不在 zip 内**，可随时重新生成。`--skip-render` 对有 Xvfb 的完整验收不要使用；它只是让逻辑迭代快一些。

## 4. 无显示器复跑：headless 与 Xvfb 的真实命令

```bash
# headless core tests (no display, no GPU, exit 0 expected)
"$G" --headless --path reference --script "$PWD/tests/test_core.gd" 2>&1 | tee logs/test_core.log

# headless real-scene input test (needs one deferred frame; no renderer; exit 0 expected)
"$G" --headless --path reference --script "$PWD/tests/test_scene.gd" 2>&1 | tee logs/test_scene.log

# starter smoke: boots OK but is not a game
"$G" --headless --path starter --quit-after 5 2>&1 | tee logs/starter_smoke.log
# stdout includes BRINEGLASS_STARTER_READY scaffold_only=true, STATE repair_workspace, STARTER_DEFECT ...

# real renderer capture used by run_all.sh / verifier
xvfb-run -a --server-args="-screen 0 1280x720x24" env LIBGL_ALWAYS_SOFTWARE=1 \
  "$G" --path reference --rendering-method gl_compatibility --resolution 1280x720 -- \
  --capture-dir="$PWD/renders" --scenario=full 2>&1 | tee logs/capture_vm.log
grep -E '^CAPTURE|^CAPTURE_DONE' logs/capture_vm.log
```

- `--capture-dir` 可用任意绝对目录；在 verifier 中指向临时目录，不改包内 `renders/`。 
- 正常人工试玩不需要 capture 参数：`"$G" --path reference`（或在桌面 Godot 4.8 打开 `reference/project.godot` 按 F5）。固定窗口 1280×720，`canvas_items/keep`；需要鼠标（X11/Wayland/Windows 桌面）以便瞄准与点击按钮。
- 在无显示环境只运行游戏而不 `--headless` 会因 X11 缺失失败；用 `xvfb-run` 或 headless 测试。

## 5. 原始日志里允许的警告（不等于 GDScript 失败）

1. **Xvfb/llvmpipe**：`WARNING: Could not set V-Sync mode...`（软件 GL 不支持改 VSync）。
2. **ALSA**：`ALSA lib ...` + 一行 `ERROR: Condition "status < 0" is true. Returning: ERR_CANT_OPEN` + `WARNING: All audio drivers failed, falling back to the dummy driver.` 这来自 `audio_driver_alsa.cpp`，是 VM 无声卡；我们的 verifier 忽略这类环境噪声，只禁止 GDScript/parse/Invalid polygon/Invalid call。
3. **退出时 ObjectDB/tiny leak warning**：`test_scene.gd` 退出打印 `WARNING: 13 ObjectDB instances were leaked at exit`（测试侧 `AudioStreamWAV`/节点在强制 quit 时尚未由树释放），以及 capture 末尾 `WARNING: 2 ObjectDB instances were leaked at exit`。无运行时功能影响；如果要零警告可在 `--verbose` 清理或结束前释放资源。所有脚本退出码仍为 0。 
4. **无脚本错误**：`logs/test_core.log`、`logs/test_scene.log`、`logs/capture_vm.log` 没有 `SCRIPT ERROR` / `Parse Error` / `Invalid polygon data` / `Invalid call`。verifier RENDER 的该检查为 PASS。

## 6. 记录/重置 & 环境注意事项

- 高分/胜负数存在 `user://brineglass_record.json`，VM 实际在 `/home/ops/.local/share/godot/app_userdata/BRINEGLASS - The Lanternbreach/brineglass_record.json`。它持久化跨重开/退出；要清空最佳记录（如为“NEW RECORD”截图做全新复现）可删除此文件。验收逻辑**不依赖** `new_record=true`，只要求 `best_score >= 本次 score` 且败局后最佳纪录不变。
- 引擎命令行版本若与 4.8 不符，verifier 打 warning 但仍尝试运行；最终证据均为 4.8.stable.official.6b1d9928d。换用别的 Godot 4.8 小版本可能改变软件 GL 读取像素/字体度量，截图 hash 会变；复现应优先用相同 binary。
- Xvfb 的 `-a` 自动挑显示号；并发多路 capture 在单机同时运行可能占用大量 CPU（每路 llvmpipe 约数十秒 CPU），不要并行压测。
- 本机 Windows 只用于写文档/打包/生成 JSON 与 WAV；本地 Python 版本较旧（3.7），但 `tools/build_assets.py`、`variants/make_variants.py` 的语法兼容它；正式验证用 VM Python 3.10.12。所有真实 Godot/PNG/日志在 VM 上执行，未声称 Windows 实机渲染。

## 7. 交付完整性与重打包

- `tools/package.py` 仅使用 Python 标准库；根目录默认取脚本上一级；生成 `../14977_brineglass_v1.zip`（根 `14977/`），排除 `.godot/`、`__pycache__/`、`*.pyc`、`_vm/`、`variants/no_reload/`、`variants/phase_one_only/`、`.git/`、`*.tmp`、`*.zip`。固定时间戳使同输入可重复。
- 打包前重写 `SHA256SUMS.txt`（每个交付文件，不含自身）；zip 外写 `14977_brineglass_v1.zip.sha256`。
- 复验 zip：解压后用 `sha256sum -c SHA256SUMS.txt`（在 `14977/` 内），或 `python3` 校验；再按第 3 节复跑。实际最终 zip/sha/大小见 `HANDOFF.md` 与交付消息。
