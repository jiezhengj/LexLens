# 现有开源项目与技术路线盘点

本文件回答两件事：GitHub 上真实存在哪些相关项目（**逐个用 `gh` 核实过仓库存在性、star、最后推送时间、实际内容**），以及"全局覆盖"这条路在各平台到底走不走得通。

## 一、GitHub 项目核实

核实方法：`gh api` 逐个仓库读取 metadata；对内容有疑问的仓库克隆后直接看源码与文本统计。**下表所有 star 数与推送时间均为核实当时的值。**

### RSVP 类（快速序列视觉呈现）

| 仓库 | 星 | 最后推送 | 核实到的事实 |
| --- | --- | --- | --- |
| `jamestomasino/stutter` | 181 | 2026-07-31 | 浏览器插件，选中段落原地高速闪现，支持 40 多种语言长词切分。真实存在，活跃。 |
| `jamestomasino/stutter-android` | 28 | 2026-07-23 | 同名安卓客户端，真实存在。 |
| `sami-29/speeedy` | 68 | 2026-12-01 | 本地优先 Web/PWA 离线 RSVP 阅读器，支持拖入 PDF 与 EPUB，有遇标点/长难词自动减速的自适应引擎。**当前最活跃的一个。** |
| `Zer0codestuff/Rapid-Reader` | 42 | 2026-10-07 | macOS 原生 SwiftUI，支持 PDF/EPUB/DOCX/Markdown 的 RSVP 与全文视图切换。 |

**评价**：这一族全部是「把文本喂给 RSVP 引擎」的**应用层**实现。它们都不碰系统级覆盖，都只处理"已经拿到的文本"（网页选中、拖入的文件）。这正好是 LexLens 想补的那一层——**取文本**。可以复用它们的渲染思路，不必重写。

### 色彩引导换行

| 仓库 | 星 | 最后推送 | 核实到的事实 |
| --- | --- | --- | --- |
| `corollari/waspline-reader` | 119 | **2022-01-03** | BeeLine Reader 的开源替代，给网页段落加首尾同色的渐变着色。**已停更近四年**，浏览器 API 兼容性风险高。 |

### 「中文专属」项目——这里是背景资料夸大最严重的地方

| 仓库 | 星 | 最后推送 | 核实到的事实 |
| --- | --- | --- | --- |
| `Freead-Life`（字由跳阅） | — | — | **组织存在**（name "Freead 字由跳阅"，blog https://www.freead.life/，2026-04-28 创建），但 `public_repos: 2`，只有 `.github` 和 `freead_user_handbook`。**GitHub 上没有任何可用的开源阅读器代码。** |
| `AmberTreelet/accessible-tools` | 1 | 2026-06-05 | 仓库真实但无 description。实际内容为 4 个 HTML 单页工具（index / reading-aid / speech-to-text / aac-board）+ reading-aid-extension。 |
| `khodekia/Saccade` | 9 | 2026-11-18 | PyQt6 PDF 阅读器，自动把双栏 PDF 重排为单栏流式文本、保留公式渲染、F2 触发鼠标跟随段落聚光灯。真实且较活跃。 |

**`AmberTreelet/accessible-tools` 的源码统计**（直接对 `reading-aid.html` 做词频统计）：

- `RSVP` 出现 17 次
- `bionic` 出现 16 次
- `line-height` 出现 4 次
- 「行聚焦」出现 4 次
- **`分词` / `jieba` / `segmentation` 出现 0 次**

**结论**：背景资料称它「面向中文电子书，整合了防跳动字形渲染与视听双通道同步」——**中文分词部分根本不存在**，就是个英文 RSVP + bionic 的 HTML 玩具。这是典型的把"仓库名 + 想象"当成事实写进资料。

**`Freead-Life` 的情况更需要强调**：资料称它是"专为中文阅读障碍与 ADHD 用户开发的开源智能排版平台，重点重构中文文本的视觉节奏与布局切分"。**该组织在 GitHub 上没有公开任何阅读器代码。** 资料把一家公司的主页介绍当成了开源项目。

### 端侧大模型 / 文本简化

| 仓库 | 星 | 最后推送 | 核实到的事实 |
| --- | --- | --- | --- |
| `Paulhb7/Accessible.ai` | 0 | — | Chrome 插件，基于 Chrome 内置 Prompt API / Gemini Nano 做本地摘要。0 star，实际可用性未验证。 |
| `probablyabdullah/dyslexiview` | 2 | — | 结合 Tesseract OCR 与文本简化 Transformer，把长难句改写为低句法复杂度表达。2 star。 |

### 字体

| 仓库 | 星 | 状态 | 核实到的事实 |
| --- | --- | --- | --- |
| `googlefonts/lexend` | 321 | **已 archived（2023-12-15）** | 字体本身仍可下载，但仓库归档。**且该字体没有任何同行评审对照实验支持（见 `02-interventions-verified.md` 第 4 条）。** |
| `googlefonts/atkinson-hyperlegible` | 326 | **已 archived（2021-04-30）** | 同上，仓库归档。字形区分度设计合理，但缺少对照实验。 |

资料把这两个称为「经过视光学对照实验验证」——**对 Lexend 查无实据**，对 Atkinson Hyperlegible 我也没有找到对照实验，它更多是基于可读性设计原则的产物。

### 分词引擎（真正可用的基础设施）

| 仓库 | 星 | 事实 |
| --- | --- | --- |
| `messense/jieba-rs` | 997 | Rust 版结巴分词，可作为端侧分词选型。**这是 LexLens 真正该复用的东西。** |
| `fxsjy/jieba` | 35262 | Python 原版，生态成熟。 |

## 二、核实结论汇总

**背景资料里点名的 10 个「可用的开源项目」，实际能用的：**

| 项目 | 资料的说法 | 核实结果 |
| --- | --- | --- |
| `jamestomasino/stutter` | RSVP 浏览器插件 | ✅ 真实、活跃 |
| `sami-29/speeedy` | 本地优先 RSVP | ✅ 真实、活跃 |
| `Zer0codestuff/Rapid-Reader` | macOS 原生 RSVP | ✅ 真实 |
| `khodekia/Saccade` | PDF 重排 + 聚光灯 | ✅ 真实 |
| `corollari/waspline-reader` | 色彩引导换行 | ⚠️ 真实但停更四年 |
| `AmberTreelet/accessible-tools` | 中文阅读辅助工具箱 | ❌ **无中文分词**，与描述不符 |
| `Freead-Life` | 开源中文排版平台 | ❌ **无公开代码** |
| `Paulhb7/Accessible.ai` | 端侧大模型摘要 | ⚠️ 真实但 0 star |
| `probablyabdullah/dyslexiview` | OCR + 文本简化 | ⚠️ 真实但 2 star |
| `googlefonts/lexend` | 对照实验验证的字体 | ❌ 已归档且**无对照实验证据** |

**关键发现：没有一个开源项目在做「跨应用的全局覆盖 + 中文分词 + 排版重构」。**
这正是 LexLens 的空白位。所有现有项目都局限在"浏览器插件"或"独立阅读器"里——用户反馈的"使用场景太窄"是准确的，不是错觉。

## 三、平台可行性：全局覆盖在各 OS 上走不走得通

用户的核心判断是对的：**修改别人的排版不可能，唯一的路是「读取无障碍文本树 + 覆盖独立渲染层」。**

### macOS — 可行，社区路径清晰

- 核心 API：`AXUIElementCopyParameterizedAttributeValue` + `kAXBoundsForRangeParameterizedAttribute`，可以取到**任意应用**中选中文本及其屏幕矩形坐标。取插入符位置需把 `CFRange` 包成 `AXValueCreate(.cfRange)`。
- 社区实现参考：
  - https://dev.to/godnick/how-mac-apps-add-text-suggestions-to-every-app-the-accessibility-api-explained-1bfj
  - https://macdevelopers.wordpress.com/2014/02/05/how-to-get-selected-text-and-its-coordinates-from-any-system-wide-application-using-accessibility-api/
- 覆盖层：无边框 `NSWindow` + `ignoresMouseEvents = true`（点击穿透）。
- 门槛：用户需在「系统设置 → 隐私与安全性 → 辅助功能」手动授信；Electron/Chromium 应用需主动发送 `AXManualAccessibility` 才会暴露无障碍树；**无法上架 Mac App Store**，只能开发者公证后独立分发。

### Windows — 可行，可行性最高

- 核心 API：UI Automation（`TextPatternRange.GetBoundingRectangles` 拿文本与精确行坐标）。
- 覆盖层：`WS_EX_LAYERED` + `WS_EX_TRANSPARENT` 实现分层置顶与点击穿透。
- 效果分布：对 Win32、WPF、WinUI、Chrome/Edge/Electron 效果极好；对自绘 Canvas（部分在线文档、游戏）拿不到文本节点，需降级到 `Windows.Media.Ocr` 截屏识别。
- 分发：独立安装包，无商店限制。

### Android — 可行，但分发有合规风险

- 核心 API：`AccessibilityService`，开启 `canRetrieveWindowContent` 遍历 `AccessibilityNodeInfo`。
- 覆盖层：`TYPE_ACCESSIBILITY_OVERLAY`，可覆盖在所有应用乃至系统界面之上。
- 门槛：**自 2021-11-03 起，targetSdk ≥31 且含 AccessibilityService 的应用必须在 Play Console 完成权限声明表**，Google 会审核用途。侧载 APK 或国内渠道无此限制。
  https://support.google.com/googleplay/android-developer/answer/10964491

### iOS / iPadOS — 基本不可行

- 严禁读取其他 App 的无障碍树，无全局悬浮窗权限。
- 唯一曲线方案：ReplayKit 录屏扩展后台抓帧 + Vision 本地 OCR + 画中画浮窗推流重排文字。延迟高、耗电大、无法原地对齐坐标，工程性价比极低。

### 系统原生竞品：Apple Accessibility Reader — 已存在，且是真实威胁

- 已确认是 **macOS 26 Tahoe / iOS 26** 的真实系统功能：可在任意 App 内以可自定义字体、背景色、行距、链接与语音朗读的全屏阅读视图呈现屏幕文字。
- macOS 设置路径：系统设置 → "Read & Speak"（朗读与朗读内容）→ Accessibility Reader。
- 来源：https://api.abilitynet.org.uk/how-to-make-reading-or-listening-to-content-easier-on-your-apple-computer-with-the-accessibility-reader-app-in-macos-26-tahoe
  与 https://www.applevis.com/blog/macos-tahoe-new-features-changes-improvements-bugs-blind-deaf-blind-low-vision-users
- **战略含义**：Apple 已经做了「抓屏 + 可调排版覆盖层」这件事。LexLens 在 macOS 上的差异化必须落在：① 中文分词与微词距（Accessibility Reader 不做）② 按需点读而非全屏朗读 ③ 跨平台一致（Windows/Android 也有）。

## 四、对 LexLens 的架构建议（技术层）

**这条流水线是可行的，但顺序要调整——按证据强度排，而不是按技术炫技排。**

1. **第一层：文本与坐标捕获**
   - macOS：AXUIElement 优先，Vision OCR 兜底
   - Windows：UIA 优先，Windows.Media.Ocr 兜底
   - Android：AccessibilityNodeInfo 优先，ML Kit OCR 兜底
   - **注意**：自绘 Canvas（飞书、Notion、微信、扫描 PDF）会返回空值或整块大图，OCR 兜底不是"可选项"而是**必需项**。

2. **第二层：中文分词**
   - `jieba-rs`（997 star，Rust，可嵌入，单段处理毫秒级）。这是唯一需要"自研集成"的基础设施。
   - 关键设计决策：**不插入半角空格，用微词距渲染**。这条有眼动证据支撑（非词间空格对所有组有害）。

3. **第三层：覆盖渲染**
   - 点击穿透 + 置顶 + 低眩光底色。
   - **优先级按证据排**：词距可调（A 级）> 行聚焦（B 级）> 行高/行宽 > 按需点读 > 方向锚定（D 级，可开关）。

4. **必须避开的设计**
   - 不要在滚动时实时追踪重绘（必然掉帧重影）。监听全局滚轮 → 立即隐藏 → 停止后 150ms 重绘。
   - 不要宣称任何"读得更快"的魔法（RSVP 理解代价、仿生阅读无效、特殊字体无效）。
   - 全部本地离线完成，端到端 <50ms；仅用户主动点"AI 总结"时才发脱敏文本。

## 五、市场空白确认

| 能力 | 现有开源项目 | LexLens 目标 |
| --- | --- | --- |
| 跨应用全局读取文本 | ❌ 无 | ✅ 核心 |
| 中文分词 | ❌ 无（`AmberTreelet` 的"中文"是假的） | ✅ 核心 |
| 不插空格只加微词距 | ❌ 无 | ✅ 核心 |
| 行聚焦覆盖层 | ⚠️ 仅浏览器插件内 | ✅ 全局 |
| 按需点读而非全屏朗读 | ❌ 无 | ✅ 核心 |
| RSVP | ✅ 4 个成熟项目 | 复用思路，不作主打 |
| PDF 重排 | ✅ Saccade | 复用思路 |

**结论：用户说的"没有一款软件可以做到侵入覆盖其他软件、把文字都变成高行距并做好中文分词"是对的。这个空白是真实的。**
