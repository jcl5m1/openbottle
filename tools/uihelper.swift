// Window list, capture, text recognition and input for tools/ui.py.
import AppKit
import CoreGraphics
import Vision

func fail(_ s: String) -> Never { FileHandle.standardError.write((s + "\n").data(using: .utf8)!); exit(1) }
func out(_ o: Any) { print(String(data: try! JSONSerialization.data(withJSONObject: o), encoding: .utf8)!) }
let a = CommandLine.arguments
guard a.count > 1 else { fail("usage: uihelper windows|ocr|pixel|click|move|drag|scroll|key|front|active") }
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
    if a.count > 3, a[3] == "cpu", let stages = try? r.supportedComputeStageDevices {  // keeps clear of the GPU and Neural Engine
        for (stage, devices) in stages {
            if let cpu = devices.first(where: { if case .cpu = $0 { return true } else { return false } }) { r.setComputeDevice(cpu, for: stage) }
        }
    }
    do { try VNImageRequestHandler(cgImage: img).perform([r]) } catch { fail("text recognition: \(error)") }
    out((r.results ?? []).compactMap { o -> [String: Any]? in
        guard let t = o.topCandidates(1).first else { return nil }
        let b = o.boundingBox
        return ["text": t.string, "conf": t.confidence, "x": b.minX, "y": 1 - b.maxY, "w": b.width, "h": b.height]
    })
case "crop":  // image path, output path, x y w h as fractions, scale
    guard a.count > 8, let img = NSImage(contentsOfFile: a[2])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fail("cannot read image") }
    let f = a[4...8].map { Double($0)! }, W = Double(img.width), H = Double(img.height)
    let part = img.cropping(to: CGRect(x: (f[0] * W).rounded(), y: (f[1] * H).rounded(), width: (f[2] * W).rounded(), height: (f[3] * H).rounded()))!
    let cw = Int(Double(part.width) * f[4]), ch = Int(Double(part.height) * f[4])
    let cc = CGContext(data: nil, width: cw, height: ch, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    cc.interpolationQuality = .high
    cc.draw(part, in: CGRect(x: 0, y: 0, width: cw, height: ch))
    try! NSBitmapImageRep(cgImage: cc.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
case "mask":  // image path, output path: near-white text becomes black on white, for reading menus over scenery
    guard a.count > 3, let img = NSImage(contentsOfFile: a[2])?.cgImage(forProposedRect: nil, context: nil, hints: nil) else { fail("cannot read image") }
    let w = img.width, h = img.height
    var px = [UInt8](repeating: 0, count: w * h * 4)
    let ctx = CGContext(data: &px, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                        bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    ctx.draw(img, in: CGRect(x: 0, y: 0, width: w, height: h))
    for i in stride(from: 0, to: px.count, by: 4) {
        let v: UInt8 = 255 - UInt8(max(0, min(255, (Int(min(px[i], px[i + 1], px[i + 2])) - 170) * 4)))
        px[i] = v; px[i + 1] = v; px[i + 2] = v
    }
    let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: a[3]))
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
case "drag":  // x y dx dy: hold the right button and move (turns the camera in most games)
    guard a.count > 5, let x = Double(a[2]), let y = Double(a[3]), let dx = Double(a[4]), let dy = Double(a[5]) else { fail("need x y dx dy") }
    let n = 40.0
    func right(_ t: CGEventType, _ i: Double) {
        let e = CGEvent(mouseEventSource: src, mouseType: t, mouseCursorPosition: CGPoint(x: x + dx * i / n, y: y + dy * i / n), mouseButton: .right)!
        if t == .rightMouseDragged {
            e.setIntegerValueField(.mouseEventDeltaX, value: Int64(dx / n)); e.setIntegerValueField(.mouseEventDeltaY, value: Int64(dy / n))
        }
        e.post(tap: .cghidEventTap); usleep(20_000)
    }
    mouse(.mouseMoved, CGPoint(x: x, y: y)); usleep(100_000)
    right(.rightMouseDown, 0); usleep(80_000)
    for i in 1...Int(n) { right(.rightMouseDragged, Double(i)) }
    right(.rightMouseUp, n)
case "scroll":  // notches, positive is up
    guard a.count > 2, let n = Int32(a[2]) else { fail("need notches") }
    for _ in 0..<abs(n) {
        CGEvent(scrollWheelEvent2Source: src, units: .line, wheelCount: 1, wheel1: n > 0 ? 1 : -1, wheel2: 0, wheel3: 0)!.post(tap: .cghidEventTap)
        usleep(60_000)
    }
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
