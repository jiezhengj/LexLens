import Cocoa
import ApplicationServices
func attr(_ el: AXUIElement, _ n: String) -> (AXError, CFTypeRef?) {
    var v: CFTypeRef?; let e = AXUIElementCopyAttributeValue(el, n as CFString, &v); return (e, v)
}
// read-only walk: count text-bearing nodes WITHOUT activating or typing into any app
func walk(_ el: AXUIElement, _ depth: Int, _ maxDepth: Int, _ stats: inout (Int, Int, Int, Int)) {
    guard depth <= maxDepth, stats.0 < 4000 else { return }
    stats.0 += 1
    let val = (attr(el, kAXValueAttribute as String).1 as? String) ?? ""
    let role = (attr(el, kAXRoleAttribute as String).1 as? String) ?? ""
    if !val.isEmpty { stats.1 += 1; stats.2 += val.count }
    if role == "AXTextArea" || role == "AXTextField" || role == "AXWebArea" || role == "AXStaticText" { stats.3 += 1 }
    if let kids = attr(el, kAXChildrenAttribute as String).1 as? [AXUIElement] {
        for k in kids.prefix(60) { walk(k, depth+1, maxDepth, &stats) }
    }
}
for (name, bid) in [("TextEdit","com.apple.TextEdit"), ("Safari","com.apple.Safari"), ("Notes","com.apple.Notes"),
                    ("Chrome","com.google.Chrome"), ("飞书","com.electron.lark"), ("微信","com.tencent.xinWeChat"),
                    ("Obsidian","md.obsidian"), ("企业微信","com.tencent.wecom"), ("钉钉","com.alibaba.dingtalkmac")] {
    guard let a = NSWorkspace.shared.runningApplications.first(where: { $0.bundleIdentifier == bid }) else {
        print(String(format: "%-10@ not running", name as NSString)); continue
    }
    let app = AXUIElementCreateApplication(a.processIdentifier)
    let (we, w) = attr(app, kAXWindowsAttribute as String)
    let wins = (w as? [AXUIElement]) ?? []
    var stats = (0, 0, 0, 0)
    for win in wins.prefix(3) { walk(win, 0, 8, &stats) }
    print(String(format: "%-10@ windows=%-2d err=%-6d nodes=%-5d textNodes=%-4d totalChars=%-6d textRoles=%d",
                 name as NSString, wins.count, we.rawValue, stats.0, stats.1, stats.2, stats.3))
}
