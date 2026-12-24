// Window list, capture, text recognition and input for tools/ui.py.
import AppKit
import CoreGraphics
import Vision

func fail(_ s: String) -> Never { FileHandle.standardError.write((s + "\n").data(using: .utf8)!); exit(1) }
func out(_ o: Any) { print(String(data: try! JSONSerialization.data(withJSONObject: o), encoding: .utf8)!) }
let a = CommandLine.arguments
guard a.count > 1 else { fail("usage: uihelper windows|ocr|click|move|key|front") }
let src = CGEventSource(stateID: .hidSystemState)
func mouse(_ t: CGEventType, _ p: CGPoint) {
    CGEvent(mouseEventSource: src, mouseType: t, mouseCursorPosition: p, mouseButton: .left)!.post(tap: .cghidEventTap)
}
switch a[1] {
case "windows":  // on-screen windows owned by Wine, front to back
    let l = CGWindowListCopyWindowInfo([.optionOnScreenOnly], kCGNullWindowID) as! [[String: Any]]
    out(l.compactMap { w -> [String: Any]? in
        guard (w[kCGWindowOwnerName as String] as? String ?? "").lowercased().hasPrefix("wine")
              || (w[kCGWindowOwnerName as String] as? String ?? "").lowercased().contains(".exe") else { return nil }
        let b = CGRect(dictionaryRepresentation: w[kCGWindowBounds as String] as! CFDictionary)!
        return ["id": w[kCGWindowNumber as String]!, "pid": w[kCGWindowOwnerPID as String]!, "title": w[kCGWindowName as String] ?? "",
                "x": b.minX, "y": b.minY, "w": b.width, "h": b.height]
    })
case "ocr":  // image path -> text with boxes as fractions of the image, origin top left
    guard a.count > 2, let img = NSImage(contentsOfFile: a[2])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fail("cannot read image") }
    let r = VNRecognizeTextRequest(); r.recognitionLevel = .accurate; r.usesLanguageCorrection = false
    try! VNImageRequestHandler(cgImage: img).perform([r])
    out((r.results ?? []).compactMap { o -> [String: Any]? in
        guard let t = o.topCandidates(1).first else { return nil }
        let b = o.boundingBox
        return ["text": t.string, "conf": t.confidence, "x": b.minX, "y": 1 - b.maxY, "w": b.width, "h": b.height]
    })
case "pixel":  // image path, x and y as fractions -> r g b (0-255)
    guard a.count > 4, let img = NSImage(contentsOfFile: a[2])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fail("cannot read image") }
    let rep = NSBitmapImageRep(cgImage: img)
    let c = rep.colorAt(x: Int(Double(a[3])! * Double(img.width - 1)), y: Int(Double(a[4])! * Double(img.height - 1)))!.usingColorSpace(.sRGB)!
    print(Int(c.redComponent * 255), Int(c.greenComponent * 255), Int(c.blueComponent * 255))
case "move", "click":
    guard a.count > 3, let x = Double(a[2]), let y = Double(a[3]) else { fail("need x y") }
    let p = CGPoint(x: x, y: y)
    mouse(.mouseMoved, p); usleep(150_000)
    if a[1] == "click" { mouse(.leftMouseDown, p); usleep(80_000); mouse(.leftMouseUp, p) }
case "key":  // key code, seconds held
    guard a.count > 2, let k = UInt16(a[2]) else { fail("need key code") }
    CGEvent(keyboardEventSource: src, virtualKey: k, keyDown: true)!.post(tap: .cghidEventTap)
    usleep(UInt32((a.count > 3 ? Double(a[3])! : 0.08) * 1_000_000))
    CGEvent(keyboardEventSource: src, virtualKey: k, keyDown: false)!.post(tap: .cghidEventTap)
case "front":
    guard a.count > 2, let pid = Int32(a[2]) else { fail("need pid") }
    let r = AXUIElementSetAttributeValue(AXUIElementCreateApplication(pid), kAXFrontmostAttribute as CFString, kCFBooleanTrue)
    if r != .success { _ = NSRunningApplication(processIdentifier: pid)?.activate(options: [.activateAllWindows]) }
    print(r == .success)
case "active": print(NSWorkspace.shared.frontmostApplication?.processIdentifier ?? 0)
default: fail("unknown command")
}
