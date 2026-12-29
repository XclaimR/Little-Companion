#if os(Windows)
import Foundation
import PetCanvas
import WinSDK

/// A see-through window over the whole main display, just above the desktop icons and below every other window.
/// Clicks, touches and focus always go straight through it. A second window, invisible and just the size of the pet, catches clicks on it.
@MainActor final class DesktopPanel {
    private static var all: [DesktopPanel] = []
    private static var registered = false
    private var window: HWND?, catcher: HWND?
    private var dc: HDC?, bitmap: HBITMAP?, canvas: Canvas?
    private var frame: CGRect, visible = false, frames: Timer?
    var isVisible: Bool { visible }
    /// Just above the desktop, in front of every window, or in front of that.
    enum Depth: Int { case desktop, front, over }
    var depth: Depth { didSet { if depth != oldValue { settle() } } }
    private var alpha = 1.0, fading: Timer?
    var contentView: ClickView? { didSet { contentView?.layer?.bounds.size = frame.size } }

    init(frame: CGRect, onTop: Bool) {
        self.frame = frame; depth = onTop ? .front : .desktop
        if !Self.registered {
            Self.registered = true
            Self.register("LCPet", { h, message, w, l in
                // Only a window that's on screen hears that the display's scaling changed.
                if message == UINT(WM_DPICHANGED) { MainActor.assumeIsolated { Tray.screenChanged() }; return 0 }
                return DefWindowProcW(h, message, w, l)
            })
            Self.register("LCPetClick", { h, message, w, l in
                switch Int32(message) {
                case WM_MOUSEACTIVATE: return LRESULT(MA_NOACTIVATE)   // the app you're working in keeps the focus
                case WM_LBUTTONDOWN:
                    let id = Int(bitPattern: h)
                    MainActor.assumeIsolated {
                        let p = DesktopPanel.all.first { $0.catcher.map { Int(bitPattern: $0) } == id }
                        p?.contentView?.onClick?(NSEvent.mouseLocation)
                    }
                    return 0
                default: return DefWindowProcW(h, message, w, l)
                }
            })
            // Explorer also moves the desktop and the taskbar around in its own time (at sign-in, or a while after the desktop comes to the front).
            Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { _ in MainActor.assumeIsolated { DesktopPanel.settleAll() } }.tolerance = 1
            CATransaction.onCommit = { MainActor.assumeIsolated { for p in DesktopPanel.all { p.draw() } } }
        }
        Self.all.append(self)
    }

    private static func register(_ name: String, _ proc: @escaping WNDPROC) {
        name.wide.withUnsafeBufferPointer { n in
            var c = WNDCLASSW()
            c.lpfnWndProc = proc
            c.hInstance = GetModuleHandleW(nil)
            c.lpszClassName = n.baseAddress
            c.hCursor = LoadCursorW(nil, UnsafePointer(bitPattern: 32512))   // IDC_ARROW
            RegisterClassW(&c)
        }
    }

    private func make(_ name: String, _ style: Int32) -> HWND? {
        CreateWindowExW(DWORD(WS_EX_LAYERED | WS_EX_TOOLWINDOW | WS_EX_NOACTIVATE | style), name.wide, "Little Companion".wide, DWORD(bitPattern: Int32(truncatingIfNeeded: WS_POPUP)),
                        0, 0, 1, 1, nil, nil, GetModuleHandleW(nil), nil)
    }

    /// The windows and a bitmap the size of the display. Again after the display changes, or if Explorer took the windows with it.
    private func build() {
        if window == nil || !IsWindow(window) {
            window = make("LCPet", WS_EX_TRANSPARENT)
            catcher = make("LCPetClick", 0)
            SetLayeredWindowAttributes(catcher, 0, 1, DWORD(LWA_ALPHA))   // as good as invisible, but it still gets clicks
        }
        let w = Int((frame.width * Display.scale).rounded()), h = Int((frame.height * Display.scale).rounded())
        if let dc { DeleteDC(dc) }
        if let bitmap { DeleteObject(bitmap) }
        canvas = nil; dc = nil; bitmap = nil
        var info = BITMAPINFO()
        info.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
        info.bmiHeader.biWidth = LONG(w); info.bmiHeader.biHeight = LONG(-h)   // rows from the top
        info.bmiHeader.biPlanes = 1; info.bmiHeader.biBitCount = 32; info.bmiHeader.biCompression = DWORD(BI_RGB)
        var bits: UnsafeMutableRawPointer?
        guard let b = CreateDIBSection(nil, &info, UINT(DIB_RGB_COLORS), &bits, nil, 0), let bits else { return }
        bitmap = b; dc = CreateCompatibleDC(nil)
        SelectObject(dc, b)
        canvas = Canvas(width: w, height: h, scale: Display.scale, pixels: bits.bindMemory(to: UInt32.self, capacity: w * h))
    }

    func setFrame(_ f: CGRect, display: Bool) {
        frame = f
        contentView?.layer?.bounds.size = f.size
        build()
        if visible { orderFrontRegardless() }
    }

    func showHere() { orderFrontRegardless() }   // Spaces are a Mac thing
    func orderFrontRegardless() {
        if canvas == nil || !IsWindow(window) { build() }
        visible = true
        draw(all: true)
        ShowWindow(window, SW_SHOWNOACTIVATE)
        settle()
        placeCatcher()
    }

    func orderOut(_: Any?) {
        visible = false
        ShowWindow(window, SW_HIDE); ShowWindow(catcher, SW_HIDE)
    }

    /// For good: its windows and its bitmap go.
    func close() {
        orderOut(nil)
        Self.all.removeAll { $0 === self }
        frames?.invalidate(); frames = nil; fading?.invalidate(); fading = nil
        DestroyWindow(window); DestroyWindow(catcher); window = nil; catcher = nil
        if let dc { DeleteDC(dc) }
        if let bitmap { DeleteObject(bitmap) }
        canvas = nil; dc = nil; bitmap = nil
    }

    func fade(to end: Double, _ secs: Double) {
        fading?.invalidate(); fading = nil
        let start = alpha, began = CACurrentMediaTime()
        guard secs > 0, start != end else { alpha = end; repaint(); return }
        fading = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let k = min(1, (CACurrentMediaTime() - began) / secs)
                self.alpha = start + (end - start) * k; self.repaint()
                if k == 1 { self.fading?.invalidate(); self.fading = nil }
            }
        }
    }
    private func repaint() { if visible, let canvas { push(nil, canvas) } }

    /// Below every window but above the desktop, which Win+D and clicks on it can bring in front of us.
    func settle() {
        guard visible, let window, let catcher else { return }
        let flags = UINT(SWP_NOMOVE | SWP_NOSIZE | SWP_NOACTIVATE | SWP_NOOWNERZORDER)
        if depth != .desktop { for w in [window, catcher] { SetWindowPos(w, HWND(bitPattern: -1), 0, 0, 0, 0, flags) } }   // HWND_TOPMOST
        else {
            for w in [window, catcher] where DWORD(truncatingIfNeeded: GetWindowLongPtrW(w, GWL_EXSTYLE)) & DWORD(WS_EX_TOPMOST) != 0 { SetWindowPos(w, HWND(bitPattern: -2), 0, 0, 0, 0, flags) }   // HWND_NOTOPMOST
            // The desktop is one of a few windows: go just above whichever is the highest of them.
            var desktop = GetWindow(window, UINT(GW_HWNDFIRST))
            while let w = desktop {
                var name = [WCHAR](repeating: 0, count: 16)
                GetClassNameW(w, &name, 16)
                if IsWindowVisible(w), ["Progman", "WorkerW"].contains(String(wide: name)) { break }
                desktop = GetWindow(w, UINT(GW_HWNDNEXT))
            }
            let above = desktop.flatMap { GetWindow($0, UINT(GW_HWNDPREV)) }
            if above == window { return }
            SetWindowPos(window, desktop == nil ? HWND(bitPattern: 1) : above, 0, 0, 0, 0, flags)   // 1: HWND_BOTTOM
            SetWindowPos(catcher, GetWindow(window, UINT(GW_HWNDPREV)) ?? HWND(bitPattern: 0), 0, 0, 0, 0, flags)
        }
    }
    static func settleAll() { for p in all.sorted(by: { $0.depth.rawValue < $1.depth.rawValue }) { p.settle() } }   // the last one put in front stays in front
    /// Explorer restarted: its new desktop is in front of us, and our windows may have gone.
    static func rebuildAll() { for p in all where p.visible { p.orderFrontRegardless() } }

    /// Where clicks are caught (points from the top left): the pet, or nowhere.
    /// Moving a window is the dearest part of a frame, so it follows a walking pet in steps of a few points.
    var clickArea: CGRect? {
        didSet {
            if let a = clickArea, let b = caught, a.size == b.size, abs(a.minX - b.minX) < 8, abs(a.minY - b.minY) < 8 { return }
            if clickArea != caught { placeCatcher() }
        }
    }
    private var caught: CGRect?   // where the catcher is
    private func placeCatcher() {
        guard let catcher else { return }
        caught = clickArea
        guard visible, let a = clickArea else { ShowWindow(catcher, SW_HIDE); return }
        let k = Display.scale
        SetWindowPos(catcher, nil, Int32(a.minX * k), Int32(a.minY * k), Int32(a.width * k), Int32(a.height * k), UINT(SWP_NOACTIVATE | SWP_NOZORDER | SWP_NOOWNERZORDER | SWP_NOREDRAW | SWP_NOCOPYBITS | SWP_NOSENDCHANGING | (IsWindowVisible(catcher) ? 0 : SWP_SHOWWINDOW)))
    }

    /// Puts what changed on screen. Runs itself again while an animation (the z's) is playing.
    private func draw(all whole: Bool = false) {
        guard visible, let canvas, let root = contentView?.layer else { return }
        let (dirty, animating) = canvas.update(root)
        if animating && frames == nil {
            frames = Timer.scheduledTimer(withTimeInterval: 1.0 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.draw() } }
        } else if !animating { frames?.invalidate(); frames = nil }
        if whole { push(nil, canvas) } else { for r in dirty { push(RECT(left: LONG(r.x0), top: LONG(r.y0), right: LONG(r.x1), bottom: LONG(r.y1)), canvas) } }
    }

    private func push(_ part: RECT?, _ canvas: Canvas) {
        var origin = POINT(x: 0, y: 0), size = SIZE(cx: LONG(canvas.width), cy: LONG(canvas.height)), from = POINT(x: 0, y: 0)
        var blend = BLENDFUNCTION(BlendOp: BYTE(AC_SRC_OVER), BlendFlags: 0, SourceConstantAlpha: BYTE((alpha * 255).rounded()), AlphaFormat: BYTE(AC_SRC_ALPHA))
        var dirty = part ?? RECT(left: 0, top: 0, right: size.cx, bottom: size.cy)
        withUnsafePointer(to: &origin) { origin in withUnsafePointer(to: &size) { size in withUnsafePointer(to: &from) { from in
            withUnsafePointer(to: &blend) { blend in withUnsafePointer(to: &dirty) { dirty in
                var info = UPDATELAYEREDWINDOWINFO()
                info.cbSize = DWORD(MemoryLayout<UPDATELAYEREDWINDOWINFO>.size)
                info.pptDst = origin; info.psize = size
                info.hdcSrc = dc; info.pptSrc = from
                info.pblend = blend; info.dwFlags = DWORD(ULW_ALPHA)
                info.prcDirty = part == nil ? nil : dirty
                UpdateLayeredWindowIndirect(window, &info)
            } }
        } } }
    }
}

/// Holds the layers and hears about clicks on the pet.
@MainActor final class ClickView {
    var onClick: ((CGPoint) -> Void)?
    var wantsLayer = true, frame: CGRect
    let layer: CALayer? = CALayer()
    init(frame: CGRect) { self.frame = frame; layer?.anchorPoint = .zero }
}
#endif
