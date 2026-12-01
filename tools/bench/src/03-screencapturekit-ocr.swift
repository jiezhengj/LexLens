import Cocoa
import ScreenCaptureKit
import Vision
let sem = DispatchSemaphore(value: 0)
func ocr(_ img: CGImage) -> Double {
    let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.recognitionLanguages = ["zh-Hans"]; r.usesLanguageCorrection = true
    let h = VNImageRequestHandler(cgImage: img, options: [:])
    let t = DispatchTime.now(); try? h.perform([r])
    return Double(DispatchTime.now().uptimeNanoseconds - t.uptimeNanoseconds)/1_000_000
}
Task {
    do {
        let c = try await SCShareableContent.excludingDesktopWindows(false, onScreenWindowsOnly: true)
        guard let d = c.displays.first else { sem.signal(); return }
        let f = SCContentFilter(display: d, excludingWindows: [])
        // sub-region capture
        let cfg = SCStreamConfiguration()
        cfg.sourceRect = CGRect(x: 100, y: 100, width: 900, height: 420)
        cfg.width = 900; cfg.height = 420
        cfg.showsCursor = false
        for i in 1...4 {
            let t = DispatchTime.now()
            let img = try await SCScreenshotManager.captureImage(contentFilter: f, configuration: cfg)
            let ms = Double(DispatchTime.now().uptimeNanoseconds - t.uptimeNanoseconds)/1_000_000
            let o = ocr(img)
            print(String(format: "capture#%d subregion: %.1f ms | OCR: %.1f ms | %dx%d", i, ms, o, img.width, img.height))
        }
        // cold-start measurement of Vision in a fresh request type (Korean) to see model load again
        let r2 = VNRecognizeTextRequest(); r2.recognitionLevel = .accurate; r2.recognitionLanguages = ["ko-KR"]
        let cfg2 = SCStreamConfiguration(); cfg2.width = 600; cfg2.height = 300
        let img2 = try await SCScreenshotManager.captureImage(contentFilter: f, configuration: cfg2)
        let t2 = DispatchTime.now()
        try VNImageRequestHandler(cgImage: img2, options: [:]).perform([r2])
        print(String(format: "fresh-language (ko) first OCR: %.0f ms", Double(DispatchTime.now().uptimeNanoseconds - t2.uptimeNanoseconds)/1_000_000))
    } catch { print("ERR:", error) }
    sem.signal()
}
_ = sem.wait(timeout: .now() + 180)
