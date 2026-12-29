#if os(macOS)
import AppKit
import QuartzCore
import PetCore

// The Mac's part of the garden: its window, typing, and the note under the paw. Windows' is Windows/GardenView.swift.

extension Garden {
    /// A picture's pixels: red, green, blue, alpha.
    static func pixels(_ img: CGImage) -> [UInt8] {
        var px = [UInt8](repeating: 0, count: img.width * img.height * 4)
        px.withUnsafeMutableBytes { b in
            CGContext(data: b.baseAddress, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4, space: img.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue).map { $0.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height)) }
        }
        return px
    }
    static func image(_ p: (px: [UInt8], w: Int, h: Int), opaque: Bool = false) -> CGImage {
        CGImage(width: p.w, height: p.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: p.w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGBitmapInfo(rawValue: (opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue),
                provider: CGDataProvider(data: Data(p.px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

/// An ordinary window showing one picture of art pixels.
@MainActor final class PixelWindow: NSObject, NSWindowDelegate {
    private let window: NSWindow, view: PixelView
    var onClose: () -> Void = {}
    init(_ view: PixelView, _ title: String, minimises: Bool) {
        self.view = view
        window = NSWindow(contentRect: view.frame, styleMask: minimises ? [.titled, .closable, .miniaturizable] : [.titled, .closable], backing: .buffered, defer: false)
        super.init()
        window.title = title; window.isReleasedWhenClosed = false; window.collectionBehavior = minimises ? [.managed, .fullScreenNone] : .moveToActiveSpace   // the garden opens on the desktop, even from a full-screen app
        window.delegate = self; window.contentView = view
    }
    func place(_ c: CGPoint) { window.setFrameOrigin(NSPoint(x: c.x - window.frame.width / 2, y: c.y - window.frame.height / 2)) }
    func show() { window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true) }
    func hide() { window.orderOut(nil) }
    func close() { window.delegate = nil; hide() }
    /// You're on the desktop it's on (not a full-screen app, or another Space).
    var here: Bool { window.isOnActiveSpace }
    var isVisible: Bool { window.isVisible }
    /// The picture's place on the screen, and the height of the title bar over it.
    var content: CGRect { window.convertToScreen(view.frame) }
    var bar: Double { window.frame.height - view.frame.height }
    /// The cursor, in art pixels; nil when it's elsewhere.
    var pointer: CGPoint? {
        let p = view.convert(window.mouseLocationOutsideOfEventStream, from: nil)
        return view.bounds.contains(p) ? CGPoint(x: p.x / 1.5, y: p.y / 1.5) : nil
    }
    func windowShouldClose(_ w: NSWindow) -> Bool { onClose(); return false }
}

// MARK: - The note beside the paw

@MainActor final class PawNote {
    let panel: NSPanel, view: PixelView
    /// Under `button`, pointing at it. `login`: whether it opens at login now; `toggle` changes that.
    init(art: GardenArt, under button: NSRect, login: @escaping () -> Bool, toggle: @escaping () -> Void, closed: @escaping () -> Void) {
        let size = art.data.images["note"]!, t = art.data.tick, box = CGRect(x: t[0], y: t[1], width: t[2], height: t[3])
        view = PixelView(size[1], size[2]); view.clear = true
        panel = NSPanel(contentRect: view.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.level = .statusBar; panel.hidesOnDeactivate = false; panel.isReleasedWhenClosed = false; panel.contentView = view
        panel.setFrameOrigin(NSPoint(x: button.midX - (Double(art.data.notePoint) + 0.5) * 1.5, y: button.minY - view.frame.height))
        view.picture = { art.picture(login() ? "note-ticked" : "note")!.px }
        let close = { [weak self] in self?.panel.orderOut(nil); closed() }
        view.onClick = { [weak self] in if box.contains($0) { toggle(); self?.view.needsDisplay = true } else { close() } }
        view.things = { [weak self] in [.init(label: "Change, hide or say goodbye here.", rect: CGRect(x: 0, y: 0, width: size[1], height: t[1]), press: close),
                                       .init(label: "Open at login, " + (login() ? "on" : "off"), rect: box) { toggle(); self?.view.needsDisplay = true }] }
        panel.orderFrontRegardless()
        later(15) { [weak self] in if self?.panel.isVisible == true { close() } }
    }
}

// MARK: - Pictures you can click and type on

/// A view that shows a picture of art pixels at the pets' own size, and passes on clicks (in art pixels), keys and typing.
@MainActor final class PixelView: NSView, NSTextFieldDelegate {
    struct Thing { let label: String, rect: CGRect, press: () -> Void }
    let w: Int, h: Int
    var picture: () -> [UInt8] = { [] }, clear = false
    enum Key { case left, right, pick }
    var onClick: (CGPoint) -> Void = { _ in }, onText: (String) -> Void = { _ in }, onReturn: () -> Void = {}, onEscape: () -> Void = {}, onKey: (Key) -> Void = { _ in }
    var things: () -> [Thing] = { [] }
    /// Unseen: it gives the tag proper typing, in any language.
    private let field: NSTextField
    init(_ w: Int, _ h: Int) {
        self.w = w; self.h = h; field = NSTextField(frame: CGRect(x: Double(w) * 0.6, y: Double(h) * 0.8, width: 100, height: 22))
        super.init(frame: CGRect(x: 0, y: 0, width: Double(w) * 1.5, height: Double(h) * 1.5))
        field.alphaValue = 0; field.delegate = self; field.isHidden = true; field.setAccessibilityLabel("Their name"); addSubview(field)
    }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }   // the first click counts, even when another app is in front
    override func hitTest(_ p: NSPoint) -> NSView? { frame.contains(p) ? self : nil }   // clicks are ours, never the unseen field's
    override func draw(_ r: NSRect) {
        let c = NSGraphicsContext.current!.cgContext; c.interpolationQuality = .none
        c.translateBy(x: 0, y: bounds.height); c.scaleBy(x: 1, y: -1); c.draw(Garden.image((picture(), w, h), opaque: !clear), in: bounds)
    }
    override func mouseUp(with e: NSEvent) { let p = convert(e.locationInWindow, from: nil); onClick(CGPoint(x: p.x / 1.5, y: p.y / 1.5)) }
    override func keyDown(with e: NSEvent) {
        switch e.keyCode {
        case 53: onEscape()
        case 123: onKey(.left)
        case 124: onKey(.right)
        case 36, 49, 76: onKey(.pick)
        default: break
        }
    }

    func type(_ s: String) {
        field.isHidden = false; field.stringValue = s; window?.makeFirstResponder(field)
        field.currentEditor()?.selectedRange = NSRange(location: (s as NSString).length, length: 0)
    }
    func stopTyping() { window?.makeFirstResponder(self); field.isHidden = true }
    func controlTextDidChange(_ n: Notification) {
        if let e = field.currentEditor() as? NSTextView, e.hasMarkedText() { return }   // halfway through a character
        let s = tidyName(field.stringValue); if s != field.stringValue { field.stringValue = s }
        onText(s)
    }
    func control(_ c: NSControl, textView: NSTextView, doCommandBy s: Selector) -> Bool {
        switch s {
        case #selector(NSResponder.insertNewline(_:)): onReturn(); return true
        case #selector(NSResponder.cancelOperation(_:)): onEscape(); return true
        default: return s == #selector(NSResponder.insertTab(_:)) || s == #selector(NSResponder.insertBacktab(_:))
        }
    }

    private final class Press: NSAccessibilityElement {
        var act: () -> Void = {}
        override func accessibilityPerformPress() -> Bool { act(); return true }
    }
    override func isAccessibilityElement() -> Bool { false }
    override func accessibilityChildren() -> [Any]? {
        things().map { t in
            let e = Press(), r = CGRect(x: t.rect.minX * 1.5, y: t.rect.minY * 1.5, width: t.rect.width * 1.5, height: t.rect.height * 1.5)
            e.act = t.press; e.setAccessibilityRole(.button); e.setAccessibilityLabel(t.label); e.setAccessibilityParent(self)
            e.setAccessibilityFrame(window?.convertToScreen(convert(r, to: nil)) ?? .zero)
            return e
        } + (field.isHidden ? [] : [field])
    }
}

/// A name in a real font, for the tag: letters the pixel lettering doesn't have.
func typeset(_ s: String) -> (Set<Dot>, Int) {
    var size = 17.0, line: CTLine, w = 0.0, pts = Set<Dot>()
    repeat {
        size -= 1
        line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: NSColor.white]))
        w = CTLineGetTypographicBounds(line, nil, nil, nil)
    } while w > 84 && size > 6
    let W = 96, H = 32
    guard let c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue) else { return ([], Dot.mid) }
    c.textPosition = CGPoint(x: 2, y: 10); CTLineDraw(line, c)
    let g = c.data!.assumingMemoryBound(to: UInt8.self), x0 = Dot.mid - Int(w / 2) - 2
    for y in 0..<H { for x in 0..<W where g[y * W + x] > 110 { pts.insert(Dot(x: min(max(x0 + x, 6), 96), y: Dot.base + y - (H - 10))) } }
    return (pts, x0 + 2 + Int(w))
}
#endif
