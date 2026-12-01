# 可行性探针与基准脚本

宪法「性能预算」条款要求性能数字必须有可复现的基准脚本支撑。本目录即那些脚本。

所有脚本都是独立 Swift 可执行文件，**不依赖项目代码**，用于在提出方案前验证平台能力边界。它们不是产品代码，不进入构建。

# 运行方式

每个脚本单独编译运行：

```bash
swiftc -O src/01-ax-capture-latency.swift -o /tmp/b01 && /tmp/b01
```

脚本假设终端已获得「辅助功能」与「屏幕录制」授权（系统设置 → 隐私与安全性）。未授权时返回的错误码会被打印出来，可作为权限路径的验证。

# 探针清单

| 脚本 | 验证什么 | 关键结论 |
| --- | --- | --- |
| `01-ax-capture-latency.swift` | 从 AX 取选中文本、取逐字符坐标、到覆盖层首帧的全链路耗时 | 取词 0.10ms + 40 字符坐标 24.77ms + 首帧 1.90ms |
| `02-overlay-clickthrough.swift` | 覆盖层点击穿透（带对照组的判别实验） | `ignoresMouseEvents=true` 时点击落到下层；`false` 时被拦截。两模式各跑一次才构成有效对照 |
| `03-screencapturekit-ocr.swift` | ScreenCaptureKit 抓屏 + Vision OCR 的速度 | 子区域抓取 60–117ms；OCR 冷启动 29–38 秒，预热后 382–650ms |
| `04-overlay-stacking.swift` | 覆盖层能否浮在其他应用与全屏 Space 之上 | 窗口层序 index 0；像素取样确认可见 |
| `05-global-hotkey.swift` | Carbon 全局热键注册与触发 | `RegisterEventHotKey` 返回 noErr，合成按键后成功触发 |
| `06-keyboard-focus.swift` | 覆盖层是否抢键盘焦点 | 覆盖层存在时 TextEdit 仍正常接收输入 |
| `07-ax-app-coverage.swift` | 各应用（含 Electron 与自绘应用）的 AX 文本可读性 | 飞书/Obsidian 窗口树存在但正文无文本节点 |

# 重要陷阱（实测踩到的）

1. **窗口必须跑在 `NSApplication.run()` 的事件循环里**，只用 `Thread.sleep` 的脚本窗口不会真正上屏，`CGWindowListCopyWindowInfo` 也查不到自己，会得到"覆盖层不可见"的假阴性。
2. **`NSScreen.main` 会在多显示器间漂移**，坐标计算必须锁定具体的 `NSScreen.screens[i]` 或 `CGDisplayBounds(displayID)`。
3. **`−25212` 是 `kAXErrorNoValue`，不是"辅助功能被禁用"**（后者是 `−25211`）。把两者混淆会把"当时没有焦点元素"误判成"该应用不支持无障碍"。
4. **`AXBoundsForRange` 在 web area 上会返回 success 但矩形退化为零**，必须校验矩形非零，或改从 `AXStaticText` 子节点取几何。
5. **ScreenCaptureKit 的 `sourceRect` 以显示器自身坐标为准**，副屏原点为负值时不做换算会抓到空白区域。
