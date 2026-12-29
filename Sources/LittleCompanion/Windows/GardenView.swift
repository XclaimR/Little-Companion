#if os(Windows)
import Foundation
import PetCanvas
import PetCore
import WinSDK

// Windows' part of the garden: its window, typing, and the note over the paw. The Mac's is GardenWindow.swift.

extension Garden {
    /// A picture's pixels: red, green, blue, alpha.
    static func pixels(_ img: CGImage) -> [UInt8] {
        var px = [UInt8](); px.reserveCapacity(img.pixels.count * 4)
        for p in img.pixels { px.append(UInt8(p >> 16 & 255)); px.append(UInt8(p >> 8 & 255)); px.append(UInt8(p & 255)); px.append(UInt8(p >> 24)) }
        return px
    }
    static func image(_ p: (px: [UInt8], w: Int, h: Int)) -> CGImage { CGImage(width: p.w, height: p.h, pixels: argb(p.px)) }
    static func argb(_ px: [UInt8]) -> [UInt32] {
        stride(from: 0, to: px.count, by: 4).map { UInt32(px[$0 + 3]) << 24 | UInt32(px[$0]) << 16 | UInt32(px[$0 + 1]) << 8 | UInt32(px[$0 + 2]) }
    }
}

/// A picture of art pixels you can click and type on, in a `PixelWindow`. The same names as the Mac's.
@MainActor final class PixelView {
    struct Thing { let label: String, rect: CGRect, press: () -> Void }
    enum Key { case left, right, pick }
    let w: Int, h: Int
    var picture: () -> [UInt8] = { [] }
    var onClick: (CGPoint) -> Void = { _ in }, onText: (String) -> Void = { _ in }, onReturn: () -> Void = {}, onEscape: () -> Void = {}, onKey: (Key) -> Void = { _ in }
    /// The buttons, for a screen reader. shortcut: Windows' own (Narrator) can't find them yet, add UI Automation when someone needs it.
    var things: () -> [Thing] = { [] }
    var needsDisplay = false { didSet { if needsDisplay { redraw(); needsDisplay = false } } }
    fileprivate var redraw: () -> Void = {}
    /// What's typed so far; nil when nothing is being typed.
    private var typed: String?, half: UInt16?
    init(_ w: Int, _ h: Int) { self.w = w; self.h = h }

    func type(_ s: String) { typed = s; half = nil }
    func stopTyping() { typed = nil }
    /// One UTF-16 unit from the keyboard, or from Windows' own typing window for Chinese, Japanese and so on.
    fileprivate func char(_ c: UInt16) {
        guard var s = typed else { if c == 32 { onKey(.pick) }; return }
        switch c {
        case 8: _ = s.popLast()
        case 127: s = ""   // Ctrl+Backspace
        case 0..<32: return
        case 0xD800..<0xDC00: half = c; return
        default: s += String(decoding: (half.map { [$0] } ?? []) + [c], as: UTF16.self); half = nil
        }
        s = tidyName(s); typed = s; onText(s)
    }
    fileprivate func key(_ k: Int32) {
        switch k {
        case VK_ESCAPE: onEscape()
        case VK_RETURN: if typed != nil { onReturn() } else { onKey(.pick) }
        case VK_LEFT: onKey(.left)
        case VK_RIGHT: onKey(.right)
        default: break
        }
    }
}

/// An ordinary window showing one picture of art pixels.
@MainActor final class PixelWindow {
    private static var all: [Int: PixelWindow] = [:], registered = false
    private static let style = DWORD(bitPattern: Int32(WS_CAPTION | WS_SYSMENU))
    private let view: PixelView, k: Int32   // device pixels per art pixel
    private var h: HWND?
    var onClose: () -> Void = {}

    init(_ view: PixelView, _ title: String, minimises: Bool) {
        self.view = view; k = Int32((Display.scale * 1.5).rounded())
        if !Self.registered {
            Self.registered = true
            "LCGarden".wide.withUnsafeBufferPointer { n in
                var c = WNDCLASSW()
                c.lpfnWndProc = { h, message, w, l in
                    let id = Int(bitPattern: h)
                    if let answer = MainActor.assumeIsolated({ PixelWindow.all[id]?.hear(message, w, l) }) { return answer }
                    return DefWindowProcW(h, message, w, l)
                }
                c.hInstance = GetModuleHandleW(nil)
                c.lpszClassName = n.baseAddress
                c.hCursor = LoadCursorW(nil, UnsafePointer(bitPattern: 32512))   // IDC_ARROW
                c.hIcon = Tray.icon
                RegisterClassW(&c)
            }
        }
        let style = Self.style | (minimises ? DWORD(WS_MINIMIZEBOX) : 0)
        var r = RECT(left: 0, top: 0, right: LONG(Int32(view.w) * k), bottom: LONG(Int32(view.h) * k))
        AdjustWindowRectExForDpi(&r, style, false, 0, GetDpiForSystem())
        h = CreateWindowExW(0, "LCGarden".wide, title.wide, style, 0, 0, r.right - r.left, r.bottom - r.top, nil, nil, GetModuleHandleW(nil), nil)
        if let h { Self.all[Int(bitPattern: h)] = self }
        view.redraw = { [weak self] in InvalidateRect(self?.h, nil, false) }
    }

    /// `c`: where its middle goes, in points from the bottom left of the main display.
    func place(_ c: CGPoint) {
        guard let screen = NSScreen.screens.first else { return }
        var r = RECT(); GetWindowRect(h, &r)
        let s = Display.scale, x = Int32(c.x * s) - (r.right - r.left) / 2, y = Int32((screen.frame.height - c.y) * s) - (r.bottom - r.top) / 2
        SetWindowPos(h, nil, x, max(0, y), 0, 0, UINT(SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE))
    }
    func show() { ShowWindow(h, IsIconic(h) ? SW_RESTORE : SW_SHOW); SetForegroundWindow(h) }
    func hide() { ShowWindow(h, SW_HIDE) }
    func close() {
        guard let h else { return }
        self.h = nil; Self.all[Int(bitPattern: h)] = nil
        DestroyWindow(h)
    }
    var here: Bool { true }
    var isVisible: Bool { IsWindowVisible(h) }
    /// The picture's place on the screen in points, y up, and the height of the title bar over it.
    var content: CGRect {
        var p = POINT(x: 0, y: 0); ClientToScreen(h, &p)
        let s = Display.scale, w = Double(Int32(view.w) * k) / s, high = Double(Int32(view.h) * k) / s
        return CGRect(x: Double(p.x) / s, y: (NSScreen.screens.first?.frame.height ?? 0) - Double(p.y) / s - high, width: w, height: high)
    }
    var bar: Double {
        var p = POINT(x: 0, y: 0), r = RECT(); ClientToScreen(h, &p)
        guard DwmGetWindowAttribute(h, DWORD(DWMWA_EXTENDED_FRAME_BOUNDS.rawValue), &r, DWORD(MemoryLayout<RECT>.size)) == S_OK || GetWindowRect(h, &r) else { return 0 }
        return Double(p.y - r.top) / Display.scale
    }
    /// The cursor, in art pixels; nil when it's elsewhere.
    var pointer: CGPoint? {
        var p = POINT()
        guard GetCursorPos(&p), ScreenToClient(h, &p) else { return nil }
        let x = Double(p.x) / Double(k), y = Double(p.y) / Double(k)
        return x >= 0 && y >= 0 && x < Double(view.w) && y < Double(view.h) ? CGPoint(x: x, y: y) : nil
    }

    private func hear(_ message: UINT, _ w: WPARAM, _ l: LPARAM) -> LRESULT? {
        switch Int32(message) {
        case WM_CLOSE: onClose(); return 0
        case WM_LBUTTONUP:
            let x = Int16(truncatingIfNeeded: l), y = Int16(truncatingIfNeeded: l >> 16)
            view.onClick(CGPoint(x: Double(x) / Double(k), y: Double(y) / Double(k))); return 0
        case WM_KEYDOWN: view.key(Int32(truncatingIfNeeded: w)); return 0
        case WM_CHAR: view.char(UInt16(truncatingIfNeeded: w)); return 0
        case WM_ERASEBKGND: return 1
        case WM_PAINT: paint(); return 0
        // While you drag it Windows runs a loop of its own: keep everyone moving.
        case WM_ENTERSIZEMOVE: SetTimer(h, 1, 33, nil); return 0
        case WM_EXITSIZEMOVE: KillTimer(h, 1); return 0
        case WM_TIMER: runTimers(); return 0
        default: return nil
        }
    }
    private func paint() {
        var ps = PAINTSTRUCT()
        guard let dc = BeginPaint(h, &ps) else { return }
        defer { EndPaint(h, &ps) }
        let px = Garden.argb(view.picture())
        guard px.count == view.w * view.h else { return }
        var info = BITMAPINFO()
        info.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
        info.bmiHeader.biWidth = LONG(view.w); info.bmiHeader.biHeight = LONG(-view.h)   // rows from the top
        info.bmiHeader.biPlanes = 1; info.bmiHeader.biBitCount = 32; info.bmiHeader.biCompression = DWORD(BI_RGB)
        SetStretchBltMode(dc, COLORONCOLOR)   // whole art pixels, no blur
        StretchDIBits(dc, 0, 0, Int32(view.w) * k, Int32(view.h) * k, 0, 0, Int32(view.w), Int32(view.h), px, &info, UINT(DIB_RGB_COLORS), DWORD(SRCCOPY))
    }
}

/// The note over the taskbar, pointing down at the paw. Not a Windows notification: those chime, pile up, and stay away in Do Not Disturb.
@MainActor final class PawNote {
    private let panel: DesktopPanel, layer = CALayer()
    private var open = true, closed: () -> Void
    /// `paw`: the middle of the paw, in points from the left. `login`: whether it opens at login now; `toggle` changes that.
    init(art: GardenArt, over paw: Double, screen: NSScreen, login: @escaping () -> Bool, toggle: @escaping () -> Void, closed: @escaping () -> Void) {
        self.closed = closed
        let size = art.data.images["note-windows"]!, w = Double(size[1]) * 1.5, h = Double(size[2]) * 1.5, t = art.data.tickWindows
        panel = DesktopPanel(frame: screen.frame, onTop: true)
        let view = ClickView(frame: screen.frame); panel.contentView = view
        let x = min(max(paw - (Double(art.data.notePointWindows) + 0.5) * 1.5, screen.frame.minX + 4), screen.frame.maxX - w - 4), y = screen.visibleFrame.minY + 2
        layer.anchorPoint = .zero; layer.frame = CGRect(x: x, y: y, width: w, height: h); view.layer!.addSublayer(layer)
        func draw() { layer.contents = art.picture(login() ? "note-windows-ticked" : "note-windows").map(Garden.image); CATransaction.commit() }
        view.onClick = { [weak self] p in
            let a = CGPoint(x: (p.x - x) / 1.5, y: (y + h - p.y) / 1.5)
            if CGRect(x: t[0], y: t[1], width: t[2], height: t[3]).contains(a) { toggle(); draw() } else { self?.close() }
        }
        draw()
        panel.clickArea = CGRect(x: x, y: screen.frame.height - y - h, width: w, height: h)
        panel.orderFrontRegardless()
        later(15) { [weak self] in self?.close() }
    }
    func close() {
        guard open else { return }
        open = false; panel.close(); closed()
    }
}

/// A name in a real font, for the tag: letters the pixel lettering doesn't have.
func typeset(_ s: String) -> (Set<Dot>, Int) {
    var size = 21, img: CGImage?
    repeat { size -= 1; img = drawText(s, size, nil) } while (img?.width ?? 0) > 86 && size > 8
    guard let img else { return ([], Dot.mid) }
    let x0 = Dot.mid - img.width / 2, y0 = Dot.base - Int((Double(img.height) * 0.8).rounded()); var pts = Set<Dot>()   // Segoe UI's letters stand 0.8 of the way down their line
    for y in 0..<img.height { for x in 0..<img.width where img.pixels[y * img.width + x] >> 24 > 110 { pts.insert(Dot(x: min(max(x0 + x, 6), 96), y: y0 + y)) } }
    return (pts, x0 + img.width - 2)
}
#endif
