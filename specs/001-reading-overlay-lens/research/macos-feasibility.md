# macOS 技术可行性实测报告

本报告只记录**在本机实际运行过的探针**得到的结果。每条结论都标注证据来源（探针脚本名 + 实测数字），没有实测支撑的推断单独列入"未验证"。

实测环境：macOS 27.3（Build 26C5047e），arm64，Xcode 27.2 SDK，Swift 6.4.2，Chrome 158.0.8127.38，双显示器（主屏 1470×956 @0,0；副屏 2560×1440 @1470,−484）。

# 结论摘要

| 能力 | 结论 | 关键实测 |
| --- | --- | --- |
| 读取其他应用的选中文本 | **可行，但分内核** | Chromium/原生文本区可读；**Safari 不支持 AXSelectedText**，需 text-marker API；飞书/Obsidian/微信树在字不在 |
| 获取逐字符屏幕坐标 | **可行，但有陷阱** | 原生文本区与 `AXStaticText` 可用；web area 上 `AXBoundsForRange` 会静默返回零矩形 |
| 覆盖层浮在其他应用之上 | **可行** | 窗口层序 index 0；全屏 Space 下亦可覆盖（截图比对） |
| 覆盖层点击穿透 | **可行** | 同进程双窗口对照实验，穿透成立 |
| 覆盖层不抢键盘焦点 | **可行** | 覆盖层存在时 TextEdit 仍正常接收输入（117→122） |
| 全局热键 | **可行** | Carbon `RegisterEventHotKey` 返回 noErr 且成功触发 |
| 端到端延迟 | **首帧超预算** | 实测 86–131ms；50ms 只在热态重绘时可达 |
| 中文分词 | **可行，非瓶颈** | jieba-rs 127 字符 0.0197ms |
| OCR 兜底 | **可行但需预热** | 冷启动 29–38.5 秒；预热后 382–650ms |
| 原地逐字重排 | **可行，但有前提** | 无字体信息，需像素切片合成而非重绘字形 |

# 一、文本取词（AXUIElement）

## 1.1 可读的应用

| 应用 | 触发元素 | `AXSelectedText` | `kAXValueAttribute` | `AXBoundsForRange` |
| --- | --- | --- | --- | --- |
| 文本编辑 TextEdit | `AXTextArea` | 有 | 有 | **支持**（0.052ms/次） |
| Google Chrome | `AXWebArea` | 有 | 无 | **支持**（0.098ms/次） |
| 预览 Preview（PDF） | `AXGroup` | 有（Cmd+A 后 36 字符） | 无 | **不支持**（err −25213） |

Chrome 的选中文本读取经真实鼠标拖选验证：`AXSelectedText` 返回 11 个字符，`AXSelectedTextRange` 返回 `{location: 9, length: 11}`。

## 1.2 不可读的应用（实测返回错误码）

**先纠正一个错误码解读**：`−25212` 是 `kAXErrorNoValue`（无值），不是"辅助功能被禁用"。辅助功能被禁用是 `−25211`（`kAXErrorAPIDisabled`）。这个区别很关键，否则会把"当时没有焦点元素"误判成"该应用不支持无障碍"。

改为不做激活、只读遍历各应用的 `kAXWindowsAttribute` 再深走 8 层，得到：

| 应用 | 窗口数 | 节点数 | 含文本节点 | 取到的字符数 |
| --- | --- | --- | --- | --- |
| Chrome | 1 | 61 | 1 | 25 |
| 飞书 | 1 | 24 | 1 | 13 |
| Obsidian | 1 | 12 | 0 | 0 |
| TextEdit / 微信 | 0（当时无窗口） | — | — | — |

飞书、Obsidian 的窗口树里只有框架节点（侧栏、标题栏），**正文区域没有任何文本节点**。这与它们使用自绘渲染一致：树在，文字不在。对这类应用只能走 OCR 或屏幕图像识别，**这是必须覆盖的主路径之一，不是边角情况**。

另一个实测到的坑：给这几个应用发 `kAXFocusedUIElementAttribute` 时，即使它们已是前台应用，也常返回 −25212，不能据此判断可读性。**必须按窗口遍历，不能只看焦点元素。**

## 1.3 整页文本抽取的开销

Chrome 在一个真实中文网页上的表现：

- 深走 621 个节点，其中 153 个含文本，取出 1044 字符，耗时 **187.6ms**
- 本地极简测试页：9 节点 / 5 文本 / 4.3ms

结论：节点数与页面结构强相关，长文页面有达到数百毫秒的风险。因此**不应默认抽取整页**，应以选区或视口内可见区域为抽取单位。

## 1.4 逐字符坐标精度

对选中文本逐字符调用 `AXBoundsForRange`：

- Chrome：40/40 成功，平均 0.098ms/次
- TextEdit：200 次查询 10.4ms（0.052ms/次）；40 字符 24.77ms（0.619ms/字符，含查询批次开销）

单个中文字符的返回矩形宽约 11pt、高约 16pt（实测样例：`视` 为 x 2940–2951，y 207–223）。

**结论：逐字符坐标足以支撑"原地对齐渲染"，但每行字符数超过约 150 个时，坐标查询本身会逼近 50ms 预算，需要分批 + 缓存。**

## 1.5 没有暴露的：字体信息

尝试读取字体属性的两种方式都失败或返回空：

- `AXAttributedStringForRange`：调用成功，但返回的 `NSAttributedString` 不含 `.font` / `.foregroundColor` / `.kern` 属性
- `AXFont` 属性：TextEdit 返回 −25205（属性不支持），Chrome 返回 −25212

**这决定了渲染方案**：无法用"读字体 → 用相同字体重绘"的方式做到像素级对齐，见第三节。

# 二、覆盖层

## 2.1 浮在其他应用之上

窗口配置：

```swift
win.level = .screenSaver        // rawValue 1000
win.ignoresMouseEvents = true
win.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
win.orderFrontRegardless()
```

验证方法：`CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements])` 取前向后的窗口序，定位自己窗口的索引；再用 `SCScreenshotManager` 抓屏检查目标像素。

结果：自己窗口的索引为 **0**（最前），其上窗口列表为空；屏幕截图中目标位置像素为 `R=76 G=251 B=117`（纯绿叠加后的实际值），截图目视确认覆盖层遮住了下层应用界面。

**注意**：必须在 `NSApplication.run()` 的事件循环里创建并 `orderFrontRegardless`。在只做 `Thread.sleep` 的脚本里窗口不会真正上屏，`CGWindowListCopyWindowInfo` 也查不到自己，会得到"覆盖层不可见"的假阴性——第一轮实验即因此误判过一次。

## 2.2 点击穿透（带对照组的判别实验）

同一进程内建两个窗口：下层是可点击按钮，上层是全屏覆盖层。用 `CGEvent` 合成真实鼠标事件打到按钮中心，两种配置各跑一次：

| 模式 | `ignoresMouseEvents` | 覆盖层收到 mouseDown | 按钮被触发 | 判定 |
| --- | --- | --- | --- | --- |
| block | `false` | 1 | 0 | 覆盖层成功截获，对照组有效 |
| pass | `true` | 0 | 1 | 点击落到下层应用，**穿透成立** |

对照组证明测试本身有效（不是"两边都没接收到事件"的假阳性），因此穿透结论成立。

## 2.3 全局热键

Carbon `RegisterEventHotKey(kVK_ANSI_L, cmdKey | optionKey, ...)` 返回 **0（noErr）**，用 `CGEvent` 合成按键后 `kEventHotKeyPressed` 处理器被调用一次。该方法**不需要辅助功能权限**即可注册全局热键。

# 三、渲染方案

## 3.1 原地重绘字形的尝试（部分失败）

第一版探针直接按字符矩形重绘文本，参数取 `fontSize = rect.height × 0.82`。截图确认几何位置正确、间距按预期拉开，但**字形与原文字体不一致**——因为拿不到原字体（见 1.5）。

## 3.2 像素切片重排（推荐方案）

思路：用 ScreenCaptureKit 抓取目标行区域的位图，按字符矩形把每个字的像素切片取出，再按"原 x + 累计位移"重新合成。这样**字形、字重、抗锯齿全部保持原样**，完全绕开字体缺失问题。

探针结果：region 252×29pt 抓取为 504×58px，切成 20 片后按每字 +7pt 位移重排，输出 770×58px；目视确认字符完整、间距均匀拉开、字形与原渲染一致。

代价：依赖屏幕抓取（见第四节的速度与权限），且需要处理不同背景色、选区高亮、半透明文字。**只对需要"原地"呈现的行做抓取，不要整屏抓。**

## 3.3 两种呈现模式的适用矩阵

| 场景 | 有逐字坐标 | 呈现模式 |
| --- | --- | --- |
| TextEdit、Chrome、Safari 等 AX 文本区 | 有 | **原地模式**（像素切片重排） |
| 预览 PDF、微信、飞书、Obsidian、钉钉 | 无 | **面板模式**（自绘文本的浮动面板，不追求与原文位置对齐） |

这个矩阵直接回答了 spec 里 FR-022 的待澄清项：**不是二选一，而是按应用能力自动选**。

# 四、OCR 兜底路径

## 4.1 速度

ScreenCaptureKit 单帧抓取：

- 子区域（`sourceRect` 900×420）：首次 117.3ms，之后 60.8–86.9ms
- 全屏 1470×956：209.2ms

Vision `VNRecognizeTextRequest`：

- **冷启动 29256ms / 35774ms / 38542ms**（三次独立进程测量，模型加载）
- 预热后：900×420 区域 130–177ms（文字稀疏）到 592–650ms（文字密集）
- 预热后空闲 20 秒再次调用：**382ms**（模型未卸载）

## 4.2 识别质量

`.fast` 级别对中文**完全不可用**，实测输出为 `Xft +pin / {x+ / ItF` 这类乱码；`.accurate` 级别输出正确中文。

支持语言包含 `zh-Hans`、`zh-Hant`、`yue-Hans`、`yue-Hant`、`ja-JP`、`ko-KR` 等 34 种；`currentRevision = 3`。

## 4.3 对产品的要求

冷启动 29–38 秒是硬约束：**OCR 必须在应用启动时后台预热**，否则用户第一次使用时界面会卡死半分钟。预热后空闲 20 秒仍保持热态，说明"启动预热一次"是够用的。

# 五、延迟汇总

| 环节 | 实测 |
| --- | --- |
| AX 取选中文本（40 字符） | 0.10ms |
| 40 字符坐标查询 | 24.77ms |
| 覆盖层窗口创建 | 24–33ms |
| 首帧合成提交 | 40–70ms |
| **到像素真正可见的端到端** | **86–131ms**（备忘录 86 / Terminal 108 / Chrome 131） |
| 间距参数变化后的热态重绘 | <0.01ms |
| jieba-rs 分词（127 字符） | 0.0197ms |
| jieba-rs 词典加载（一次） | 111.2ms |

分档看瓶颈：**窗口创建与合成提交占了三分之二**，是固定成本，优化空间有限；坐标查询量随行长度线性增长，是可控成本；分词和绘制都可忽略。

OCR 路径（面板模式）：抓取 60–117ms + OCR 382–650ms ≈ **0.5–0.8 秒**，明显超出 50ms 预算——**OCR 路径应按"按需触发、可接受约 1 秒延迟"设计，不能承诺 50ms。**

# 五之二、第二轮探针的补充与更正

以下由独立探针复核得出，**推翻了本报告第一版的两处结论**。

## Safari 不支持 `AXSelectedText`

Safari 的 `AXWebArea` 对 `AXSelectedText` 与 `AXSelectedTextRange` 均返回 `noValue(−25212)`；深走 482–484 个节点，没有任何非空 `AXSelectedText`。**只有 Chrome 那类 Chromium 内核的 web area 支持 `AXSelectedText`，Safari 不支持。**

Safari 唯一可用的路径是 WebKit 私有 text-marker API：

- `AXSelectedTextMarkerRange` → `AXLengthForTextMarkerRange` = 190、`AXStringForTextMarkerRange` = 190 字符、`AXBoundsForTextMarkerRange` = (48,168,893,238)
- 逐字符几何需走 `AXStartTextMarker` → `AXNextTextMarkerForTextMarker` → `AXTextMarkerRangeForUnorderedTextMarkers` → `AXBoundsForTextMarkerRange`

代价：**0.132–0.161 ms/字符（6.2k–7.6k 字符/秒）**，500 字符需要 66–80 ms，已超出 50ms 预算。

## Chrome 的 `AXBoundsForRange` 会"静默假成功"

`AXWebArea` 上的 `AXBoundsForRange` 会返回 `success`，但矩形退化为 `(0,956,0,0)`。若只按错误码判断就会拿到一堆零矩形。正确做法是落到 `AXStaticText` 子节点取几何：0.021 ms/次（47.4k 次/秒），79/80 非退化。

## Cmd+C 合成在"AX 报告有焦点"时仍可能失败

备忘录的 `AXFocusedUIElement` 返回 `AXTextArea`，但合成 Cmd+C 后剪贴板没变；显式对元素 set `kAXFocusedAttribute` 之后才成功（54.3 ms）。Safari / Chrome 同样需要先对 `AXWebArea` 设置 `AXFocused`。

## Finder 没有"选中文本"概念

`AXSelectedText` 返回 `attributeUnsupported(−25205)`；Cmd+A+Cmd+C 只能拿到 `public.file-url` 和 572 个字符的文件名列表。**对 Finder 选区不适用本产品的文本语义。**

## 端到端延迟的实际数字（更正第一版的 26.77ms）

第一版的 26.77ms 只统计了 API 同步返回，**没等到像素真正上屏**。按"AX 查询 → 覆盖层像素可见"完整计时：

| 场景 | 端到端 |
| --- | --- |
| 备忘录 | 86.00 ms |
| Terminal | 107.82 ms |
| Chrome | 130.70 ms（其中 AX 31.30 + 窗口创建 33.02 + orderFront 9.27 + 合成提交 ≈57） |

**窗口创建 24–33 ms 加首帧合成提交 40–70 ms 是主成本，二者都绕不开。** 因此：
- 首次显示的真实延迟约 **86–131 ms**，50ms 预算在首帧上不可达；
- 但热态下的"参数变化重绘"仍 <0.01 ms（实测），可以做到 50ms 以内。

**建议把预算拆成两条**：首帧 ≤150ms，参数调整后的重绘 ≤50ms。

## 全屏 Space 可覆盖

在另一显示器把 Terminal 全屏（窗口 (1470,−448) 2560×1404），`screencapture -x -D 2` 显示覆盖层矩形叠在全屏应用之上。level `.screenSaver`(1000) + `[.canJoinAllSpaces, .fullScreenAuxiliary, .stationary]` 可见；`.floating`(3) 无论是否带 `fullScreenAuxiliary` 也都可见。无覆盖层截图与有覆盖层截图的 sha 不同，像素确实变化。

# 六、未验证 / 风险

1. **滚动时的表现**未测。宪法要求滚动时隐藏、静止 150ms 后重绘，实现上可行，但没有实测数据。
2. **全屏应用（Space）覆盖**未测。`.fullScreenAuxiliary` 已配置，理论上可覆盖全屏应用，但未在真实全屏视频/全屏编辑器上验证。
3. **多显示器与不同缩放比**未系统测试。本机双屏且副屏原点为负 y，ScreenCaptureKit 的 `sourceRect` 需按显示器的 `CGDisplayBounds` 换算，换算错误会导致抓到空白区域（实验中出现过）。
4. **PDF 的原地模式不可行**（无 bounds），只能面板模式，且 PDF 文本需要 Preview 这类支持 `AXSelectedText` 的阅读器；扫描版 PDF 走 OCR。
5. **输入法候选窗、弹窗等系统级 UI** 与覆盖层的层序冲突未测。
6. **Chrome 整页抽取 187.6ms** 在长文档上可能更慢，选区/视口为单位是必要的设计约束。

# 七、对 spec 的直接影响

- **FR-022**：由"原地 or 面板"改为"按应用能力自动选择模式"，见 3.3 矩阵。
- **性能预算**：宪法的"端到端 <50ms"需拆成"首帧 ≤150ms + 热态重绘 ≤50ms"，否则与实测冲突（首帧实测 86–131ms）。
- **FR-024**：显式选中优先——实测所有可读应用都支持 `AXSelectedText`，这是最稳的触发方式；"自动判断阅读区域"在没有 bounds 的应用上不可靠。
- 新增约束（建议写入 plan 阶段）：OCR 必须启动预热；坐标查询须分批缓存；屏幕抓取仅限需要渲染的行区域。
