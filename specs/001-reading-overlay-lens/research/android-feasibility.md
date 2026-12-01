# Android 技术可行性实测报告

全部结论来自 Android 模拟器上的真实探针（含自建 APK、真实点击注入、`dumpsys` 取证），环境：macOS 27.3 arm64 上运行 Android emulator 37.3.10.0（Hypervisor.Framework 加速可用），设备 `sdk_gphone16k_arm64:17/CP41.260828.004.A7`，SDK 37（16KB 页），1080×2400 @420dpi，脚本无交互启动、`sys.boot_completed=1` 用时 30 秒。

# 结论摘要

| 能力 | 结论 | 关键实测 |
| --- | --- | --- |
| 读取其他应用的中文文本 | **可行** | Chrome 1000 段落页：1037 节点 / 1002 文本节点 / 541ms |
| 读取用户**选中**的文本 | **仅在原生控件可行** | EditText 可；Chrome/WebView 选区 `selStart=−1` |
| 逐字符 / 逐行屏幕坐标 | **不可行** | 只有整段矩形，SDK 37 无逐行 API |
| 覆盖层浮在其他应用之上 | **可行** | `TYPE_ACCESSIBILITY_OVERLAY`，无需额外授权 |
| 覆盖层点击穿透 | **可行** | `FLAG_NOT_TOUCHABLE`，真实 tap 落到下层应用 |
| 自行启用无障碍服务 | **不可行** | 必须用户手动开启 |
| 后台读剪贴板 | **不可行** | 前台切换后 `hasPrimaryClip=false` |
| 原地逐字重排 | **不可行** | 无几何数据，只能整段替换 |

# 一、无障碍服务能读到什么

## 1.1 原生控件

`EditText` 上执行 `ACTION_SET_SELECTION`（带 `ACTION_ARGUMENT_SELECTION_START_INT/_END_INT`）返回 `ok=true`，随后 `getTextSelectionStart/End = 0/12`，`getText()` 返回 `你好世界这是可选中的中文`，与预期完全一致。选区的 `TYPE_VIEW_TEXT_SELECTION_CHANGED` 事件也会正常发出。

## 1.2 Chrome / WebView：选区读不到，但正文逐段读得到

**选区失败**：长按在 Chrome 里确实产生了真实选区（工具栏出现「复制/分享/全选/网页搜索」），但 WebView 节点报告 `selStart=−1 selEnd=−1`，`len=21`（只有页面标题），且**完全没有发出 `TEXT_SELECTION_CHANGED` 事件**。Android 没有 `ACTION_GET_SELECTION` 这类 API。

**但正文是逐段可读的**——这是本平台最重要的正面结论。网页里的每个 `<p>`、`<li>`、`<span>`、`<a>` 都是独立节点，各自带文本、矩形和 DOM id：

```
TEXT len=75 viewId=p1  cls=android.widget.TextView  bounds=[21,626][1060,813]
     txt=[第一段：这是用于测试无障碍服务能否逐段读取网页文本的中文段落。The quick brown fox...]
TEXT len=59 viewId=p2  ...
TEXT len=33 viewId=p3  ...
```

真实站点验证（`zh.wikipedia.org/wiki/人工智能`）：453 节点 / 236 个文本节点，平均长度 5.4、最长 56——粒度是**小节和段落**，不是整页一坨。唯一"一坨"的是 WebView 根节点本身（只有标题），内容都在它的子节点里。

`findAccessibilityNodeInfosByViewId` 也很好用：HTML 的 id 会直接成为 viewId（如 `p1`、`firstHeading`），可以精确定位段落后再读。

## 1.3 几何：只有整段矩形

`getBoundsInScreen()` 给的是**整个 View / 整个段落**的矩形：

- 324 字符、折行约 6 行的段落 → 单个矩形 `[21,317][1060,1172]`（高 855px）
- 列表项的项目符号 → `[84,1180][105,1246]`；正文 → `[126,1180][417,1246]`

而且**屏幕外的节点矩形会退化成零高度**：第 998–1000 段全部返回 `[21,2337][1060,2337]`（y1==y2）。Wikipedia 页面上只有 194/453 个节点有非空矩形。

SDK 37 的 `ExtraRenderingInfo` 只有 `getTextSizeInPx()` / `getTextColor()` / `getLayoutSize()`，**没有行或 span 级几何 API**，且在 WebView 内容上全部返回 `null`。

**这一条直接否定了 Android 上的"原地逐字/逐行加宽"方案**：没有行几何，就无法知道一个段落在屏幕上的第一行在哪里、每行多长。

# 二、覆盖层

`dumpsys window windows` 取证：

```
mOwnerUid=10230 package=com.lexlens.probe appop=CREATE_ACCESSIBILITY_OVERLAY
mAttrs={(40,300)(wrapxwrap) gr=TOP START CENTER ty=ACCESSIBILITY_OVERLAY fmt=TRANSLUCENT
  fl=NOT_FOCUSABLE NOT_TOUCHABLE LAYOUT_IN_SCREEN LAYOUT_NO_LIMITS HARDWARE_ACCELERATED}
```

- 用 `TYPE_ACCESSIBILITY_OVERLAY`（由无障碍服务添加）**不需要 `SYSTEM_ALERT_WINDOW` 权限**，除了在设置里启用服务之外没有任何额外授权。
- **穿透是真实点击验证的**：带 `FLAG_NOT_TOUCHABLE` 时两次 `adb shell input tap 400 370` 都落到下层应用（`APPTAP n=1`、`n=2`，节点回读 `taps=2`）；去掉该 flag 后覆盖层自己收到点击（`OVERLAY_GOT_TAP n=1`）。截图确认覆盖层正确渲染在 Chrome 之上。

# 三、做不到的事（对产品范围有直接影响）

1. **不能自己启用无障碍服务**。`WRITE_SECURE_SETTINGS` 的保护级别是 `signature|privileged|development|installer|role`，普通应用拿不到。探针是用 `adb shell settings put secure enabled_accessibility_services` 打开的，正式产品必须引导用户去设置页手动开启，且无法用弹窗直接跳转。
2. **后台读不到剪贴板**。服务运行中、Chrome 在前台时 `hasPrimaryClip=false`；同一服务、自己应用在前台时 `hasPrimaryClip=true`。这是 Android 10+ 的前台剪贴板限制，无障碍服务不豁免。
3. **点不动 Chrome 的选区工具栏**。找到了 `Copy` 节点 `[85,708][169,834]`（`android:id/floating_toolbar_menu_item_text`），但 `performAction(ACTION_CLICK)` 返回 `false`，剪贴板仍为空；`KEYCODE_COPY` 与 `CTRL+C` 也无效——只有真实手指点击才复制成功。**这堵死了"模拟复制再读剪贴板"这条常见迂回路线。**
4. **没有逐行或逐字符几何**，见 1.3。

# 四、性能

| 目标 | 节点 / 文本节点 | 遍历耗时 |
| --- | --- | --- |
| 设置首页 | 155 / 45 | **17 ms**（重复 0–28ms） |
| Chrome 57 节点页 | 57 / 16 | 51ms 冷 / 0–9ms 热 |
| Chrome 1000 段落页 | 1037 / 1002 | **541 ms** |
| Chrome + Wikipedia 中文 | 453 / 236 | **458–753ms 冷**，2–9ms 热 |
| Chrome + Wikipedia 中文（**页面加载中**） | 425 / 222 | **18.9–33.2 秒** |

分阶段计时（`TIMED` 探针）显示成本**全部在遍历本身**：`traverse_ms=458`，而 `getText_ms=0`、`getBounds_ms=1`、`getViewId_ms=0`——取值读的是进程内缓存，真正的开销是每个子节点一次 binder 往返。

**18–33 秒那三行是最严重的风险**：页面导航后的连续三次遍历都撞上忙碌的 Chromium 渲染进程，每次 80ms/节点。产品必须**在内容静止（`TYPE_WINDOW_CONTENT_CHANGED` 静默后）才开始遍历，绝不能在页面加载中遍历**。

# 五、对 spec 的直接影响

Android 与 macOS 的能力差是**结构性的**，不是程度差：

| 能力 | macOS | Android |
| --- | --- | --- |
| 逐字符坐标 | 有（原生文本区、`AXStaticText`、Safari 走 marker） | **没有** |
| 原地逐字加宽 | 可行（像素切片） | **不可行** |
| 段落级取词 | 有 | 有，质量更好（DOM id、逐段） |
| 选区取词 | 大部分应用可用 | **仅原生控件** |
| 覆盖层穿透 | 可行 | 可行 |
| 自行授权 | 系统设置一次 | 系统设置手动开启，无法跳转 |

因此"三、两种呈现模式"在 Android 上退化为**只剩面板模式**：读出段落文本，在自己的展示区里按用户设定重排呈现，而不是去改原文排版。

这也意味着两个平台的**核心卖点不同**：
- macOS：真的能把原文排开（非侵入式、视觉上只改间距）
- Android：把内容"取出来"重排（更接近阅读器，而不是透镜）

这个差异必须在 spec 与 plan 里明确，不能用一个统一的"覆盖层"叙事掩盖。
