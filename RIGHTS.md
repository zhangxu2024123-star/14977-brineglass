# RIGHTS & PROVENANCE — BRINEGLASS / order 14977

## 1. 交付物组成与来源

本订单的全部交付内容（除外部 Godot Engine 工具外）均为 **2026-12-28 为 order 14977 新作**：

| 组成 | 位置 | 作者 / 来源 | 权利说明 |
|---|---|---|---|
| 游戏设计、规则、数据表、五波日程 | `reference/data/*.json`、`tools/build_assets.py` 中的 `TUNING/WAVES` | 本题原创；不是任何现有游戏的数值表或关卡复制 | 可用、可改、可再分发、可用于 AI 训练/评测 |
| 参考实现代码 | `reference/scripts/*.gd`、`project.godot`、`main.tscn` | 本题从零编写；没有引入 `14974`/`15002` 或其它项目代码 | 同上（Godot 引擎本身除外，见 §3） |
| 原创矢量美术 | `reference/scripts/main.gd` 的 `_draw_*` 函数 | 纯 GDScript `draw_*` 原语；没有图片、描图、图库、AI 图或第三方字体文件 | 同上；界面只用 Godot fallback font |
| 音效 | `reference/audio/*.wav`、`reference/audio/PROVENANCE.txt` | `tools/build_assets.py` 用 Python stdlib `wave/math/random` 从正弦、泛音、噪声包络合成；无采样/循环库/录音 | 同上；9 个文件各有 pinned hash |
| 起始工程 | `starter/`（可运行壳 + stub core + 同一份授权数据/音频） | 本题新写；有意不完整 | 同上 |
| 验收代码/数据 | `tests/`、`verifier/`、`variants/make_variants.py` | 本题新写；verifier 的 oracle 不含候选 autopilot/test 导入 | 同上 |
| 文档/证据 | `README.md`, `PROBLEM.md`, `ENVIRONMENT.md`, `CHANGES.md`, `HANDOFF.md`, `PLAYTEST_RUBRIC.md`, `logs/`, `renders/`, `verifier/logs/` | 本题编写并由 VM 实际运行产生 | 同上 |

**没有包含：** 真实个人数据、客户/平台生产数据、有效凭证/密钥/cookie/token、聊天记录、第三方付费素材、未授权字体、盗版引擎、其它订单的代码或素材、任何 `14974 VESPER DRIFT` 或 `15002 HELIOFAULT` 的图片/音频/文本/代码片段、真实人的试玩分数或反馈。

`README`/`CHANGES` 中对 `14974`/`15002` 的提及只为说明**结构性参考与差异**：读过其交接/结构文档，仅学习 Godot task-package 的工程/验证/打包布局（如 core 与渲染分层、独立 verifier、日志约定）。BRINEGLASS 的世界观、名称、五波/Boss 设定、灯笼/护灯盾/日爆/潮汐闪避机制、标题灯塔与所有美术、9 个 WAV、所有文档文字、数据、GDScript 与验证器均为本次重新编写。特别没有复制 HELIOFAULT 的音游谱面/四轨/节拍机制，也没有复制 VESPER DRIFT 的太空/霓虹题材、灰蓝/青色配色或数值。

## 2. 授权覆盖（面向订单方与后续使用者）

在适用法律允许的最大范围内，提交者/作者对上述原创内容授予订单方及其指定的验收者、终端客户、后续 AI 与人类使用者：

- 永久、全球、非独占、免版税的**使用、复制、运行、修改、改写、合并、再分发、制作衍生作品**权利；
- **用于 AI 模型训练、微调、评测、基准与合成数据**的权利，包括将题面/代码/素材用于生成改进版本；
- 为验收、展示、再包装而公开展示截图、报告与文档的权利。

无需另行署名或逐项付费；如公开再分发，保留本 `RIGHTS.md`/来源说明即可。作者保留在其他项目中使用同类通用概念（俯视角射击、弹幕、灯塔题材）的权利；本包不主张任何商标或排他性题材权。

本声明不覆盖、也不得被解释为授予任何第三方内容权利；本包未包含这样的第三方内容（外部 Godot Engine 除外）。

## 3. 唯一外部依赖：Godot Engine（MIT）

- 项目：**Godot Engine 4.8-stable**（`4.8.stable.official.6b1d9928d`），官方 Linux x86_64 二进制在 VM `/home/ops/tools/godot48/Godot_v4.8-stable_linux.x86_64`，SHA-256 `282e94c68452b889e85f8ce42bc08ddc3bab8fce0633c567ddd4856c02e1942a`。
- Godot Engine 及其标准库采用 **MIT License**；版权归 Godot Engine contributors / Juan Linietsky、Ariel Manzur 等；许可全文见 Godot 官方仓库 `LICENSE.txt`（未随包复制引擎源码或二进制）。MIT 允许使用、复制、修改与再分发，条件是保留版权与许可声明；本包只分发自己的 GDScript 资产，不分发引擎。
- 没有其它运行时、图片库、字体、音频库、插件或服务；Python 仅作为 VM 上的构建/验收脚本运行器，不随游戏运行。 
- 游戏中的默认字体渲染来自 Godot 内置 fallback font，未携带或再分发独立字体文件；如果将来更换字体，需自行核查字体许可证。

## 4. 可追溯性与可复现性

- `tools/build_assets.py` 是数据的单一真源：可重写 `reference/data/tuning.json`、`waves.json`、9 个 WAV、`audio/PROVENANCE.txt` 以及 starter 的同份数据/音频副本。固定 seed 的合成使音频字节可复现。
- `SHA256SUMS.txt`（包根）列出除自身外的交付文件哈希；`verifier/verify.py` 固定了 canonical 数据/音频哈希（`EXPECTED_SHA`），任何篡改或误配都会被 static group 抓到。
- `logs/test_core.log`、`logs/test_scene.log`、`logs/capture_vm.log`、`logs/run_all_console.log`、`verifier/logs/verify_*.json`、`renders/*.png` 都是 VM 上真实运行的产物；时间戳/系统路径保留原样，没有伪造。 
- 引擎和 VM 的具体版本、二进制哈希、Xvfb/Mesa 软件栈见 `ENVIRONMENT.md`。

## 5. 诚实声明 / 非承诺

- 本包是基准题交付物与可玩参考成品，不是商业发行级产品；不提供任何明示/默示担保（包括适销性、特定用途适用性、不侵权）。 
- 没有进行真人试玩或法律意见审查；`PLAYTEST_RUBRIC.md` 是留给独立 Agent/人类试玩的方案，不是伪造的“已试玩反馈”。所有自动 pilot 结果明确标注为 mechanical / automatic，不是 human。 
- 声卡缺失，音频只做了格式/峰值/哈希/加载/播放调用的客观验证，没有耳听混音质量检验；在 GPU 驱动矩阵/Windows 实机/移动端上的视觉表现未实机测试。 
- 如订单平台或终端客户有额外合规要求（例如进一步署名格式、法域、再分发许可文本），提交者可在该要求下补充，但本包已覆盖订单 brief 明确要求的 AI 训练/评测/改写加工授权范围。

**Order 14977 · BRINEGLASS: The Lanternbreach · 2026-12-28**
