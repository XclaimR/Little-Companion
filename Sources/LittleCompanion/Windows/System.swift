#if os(Windows)
import Foundation
import PetCanvas
import PetCore
import WinSDK

// The few things World asks macOS for, answered by Windows under the same names, so World and the views are shared.
// World works in points, y up, like the Mac: `Display.scale` device pixels each.

/// The main display, where the pet lives (the one with the taskbar, like the Mac's menu-bar screen).
struct NSScreen {
    var frame: CGRect, visibleFrame: CGRect

    static var screens: [NSScreen] {
        var info = MONITORINFO()
        info.cbSize = DWORD(MemoryLayout<MONITORINFO>.size)
        guard GetMonitorInfoW(MonitorFromPoint(POINT(x: 0, y: 0), DWORD(MONITOR_DEFAULTTOPRIMARY)), &info) else { return [] }
        let all = info.rcMonitor, work = info.rcWork, k = Display.scale
        func points(_ r: RECT) -> CGRect {
            CGRect(x: Double(r.left) / k, y: Double(all.bottom - r.bottom) / k, width: Double(r.right - r.left) / k, height: Double(r.bottom - r.top) / k)
        }
        return [NSScreen(frame: points(all), visibleFrame: points(work))]
    }
}

enum Display {
    /// Device pixels per point. An art pixel is 1.5 points and must be a whole number of device pixels: 2 at 100 %, 3 at 150 %, 4 at 200 %.
    /// That also makes a pet the same share of the screen as on a Mac.
    /// Asked for several times a tick, so it's remembered until the display changes.
    static var scale: Double {
        if let known { return known }
        var dpi: UINT = 96, y: UINT = 96
        GetDpiForMonitor(MonitorFromPoint(POINT(x: 0, y: 0), DWORD(MONITOR_DEFAULTTOPRIMARY)), MDT_EFFECTIVE_DPI, &dpi, &y)
        let scale = max(1, (2 * Double(dpi) / 96).rounded()) / Double(DogSprite.pointsPerPixel)
        known = scale
        return scale
    }
    nonisolated(unsafe) static var known: Double?
}

struct NSEvent {
    enum Mask { case mouseMoved }
    /// The cursor in points from the bottom left of the main display.
    static var mouseLocation: CGPoint {
        var p = POINT()
        guard GetCursorPos(&p), let screen = NSScreen.screens.first else { return CGPoint(x: -1e6, y: -1e6) }   // no desktop to ask (locked): nowhere near
        return CGPoint(x: Double(p.x) / Display.scale, y: screen.frame.height - Double(p.y) / Display.scale)
    }
    // Clicks need no mouse tracking here: see DesktopPanel.clickArea.
    static func addGlobalMonitorForEvents(matching: Mask, handler: (NSEvent) -> Void) {}
    static func addLocalMonitorForEvents(matching: Mask, handler: (NSEvent) -> NSEvent?) {}
}

enum CGEventType { case any, keyDown; init?(rawValue: UInt32) { self = .any } }
@MainActor private var typing = (input: DWORD(0), cursor: POINT(), at: -1e6)
enum CGEventSource {
    enum State { case combinedSessionState }
    /// Seconds since any keyboard or mouse input. Windows doesn't say which kind, so input with the cursor still counts as typing.
    @MainActor static func secondsSinceLastEventType(_: State, eventType: CGEventType) -> Double {
        var info = LASTINPUTINFO()
        info.cbSize = UINT(MemoryLayout<LASTINPUTINFO>.size)
        guard GetLastInputInfo(&info) else { return 0 }
        guard eventType == .keyDown else { return Double(GetTickCount() &- info.dwTime) / 1000 }
        var p = POINT()
        GetCursorPos(&p)
        if info.dwTime != typing.input, p.x == typing.cursor.x, p.y == typing.cursor.y { typing.at = CACurrentMediaTime() }
        typing.input = info.dwTime; typing.cursor = p
        return CACurrentMediaTime() - typing.at
    }
}

enum NSApplication { static let didChangeScreenParametersNotification = Notification.Name("LCScreenChanged") }

@MainActor final class NSWorkspace {
    static let shared = NSWorkspace()
    let notificationCenter = NotificationCenter()
    nonisolated static let willSleepNotification = Notification.Name("LCWillSleep"), didWakeNotification = Notification.Name("LCDidWake"),
        screensDidSleepNotification = Notification.Name("LCScreensDidSleep"), screensDidWakeNotification = Notification.Name("LCScreensDidWake"),
        // never sent: locking turns the display off soon after, which is
        sessionDidResignActiveNotification = Notification.Name("LCLocked"), sessionDidBecomeActiveNotification = Notification.Name("LCUnlocked")

    /// Settings › Accessibility › Visual effects › Animation effects, turned off.
    var accessibilityDisplayShouldReduceMotion: Bool {
        var on = WindowsBool(true)
        return SystemParametersInfoW(UINT(SPI_GETCLIENTAREAANIMATION), 0, &on, 0) && !on.boolValue
    }
}

extension ProcessInfo {
    /// Battery saver is on.
    var isLowPowerModeEnabled: Bool {
        var s = SYSTEM_POWER_STATUS()
        return GetSystemPowerStatus(&s) && s.SystemStatusFlag == 1
    }
}

@MainActor private var cpu = (at: -1.0, idle: UInt64(0), total: UInt64(0), busy: 0.0)

/// Windows has no load average: how busy the processors were, smoothed over about a minute, × their number.
@MainActor func getloadavg(_ out: UnsafeMutablePointer<Double>, _ n: Int32) -> Int32 {
    let now = CACurrentMediaTime()
    if now - cpu.at >= 5 {
        var i = FILETIME(), k = FILETIME(), u = FILETIME()
        guard GetSystemTimes(&i, &k, &u) else { return -1 }
        func ticks(_ f: FILETIME) -> UInt64 { UInt64(f.dwHighDateTime) << 32 | UInt64(f.dwLowDateTime) }
        let idle = ticks(i), total = ticks(k) + ticks(u)   // kernel time includes idle time
        if cpu.at >= 0, total > cpu.total {
            let keep = exp(-(now - cpu.at) / 60)
            cpu.busy = cpu.busy * keep + (1 - Double(idle - cpu.idle) / Double(total - cpu.total)) * (1 - keep)
        }
        cpu.at = now; cpu.idle = idle; cpu.total = total
    }
    out[0] = cpu.busy * Double(ProcessInfo.processInfo.activeProcessorCount)
    return 1
}

/// Other apps' ordinary windows, front to back, in points from the top left. Needs no permission.
func otherWindowRects() -> [CGRect] { otherWindows().map(\.rect) }

func otherWindows() -> [(id: Int, rect: CGRect)] {
    var handles: [HWND] = []
    withUnsafeMutablePointer(to: &handles) { list in
        _ = EnumWindows({ h, p in
            if let h { UnsafeMutablePointer<[HWND]>(bitPattern: Int(p))!.pointee.append(h) }
            return true
        }, LPARAM(Int(bitPattern: list)))
    }
    let me = GetCurrentProcessId(), k = Display.scale
    return handles.compactMap { h in
        guard IsWindowVisible(h), !IsIconic(h) else { return nil }
        var pid: DWORD = 0
        GetWindowThreadProcessId(h, &pid)
        guard pid != me else { return nil }
        // not the taskbar, tooltips, overlays or other apps' click-through windows
        let style = DWORD(truncatingIfNeeded: GetWindowLongPtrW(h, GWL_EXSTYLE))
        guard style & DWORD(WS_EX_TOOLWINDOW | WS_EX_TRANSPARENT | WS_EX_NOACTIVATE) == 0 else { return nil }
        var name = [WCHAR](repeating: 0, count: 64)
        GetClassNameW(h, &name, 64)
        guard !["Progman", "WorkerW", "Shell_TrayWnd", "Shell_SecondaryTrayWnd"].contains(String(wide: name)) else { return nil }
        var cloaked: DWORD = 0   // on another virtual desktop, or a suspended Store app
        DwmGetWindowAttribute(h, DWORD(DWMWA_CLOAKED.rawValue), &cloaked, DWORD(MemoryLayout<DWORD>.size))
        guard cloaked == 0 else { return nil }
        var alpha: BYTE = 255, flags: DWORD = 0
        if style & DWORD(WS_EX_LAYERED) != 0, GetLayeredWindowAttributes(h, nil, &alpha, &flags), flags & DWORD(LWA_ALPHA) != 0, alpha == 0 { return nil }
        var r = RECT()   // what you see, without the invisible resize border
        guard DwmGetWindowAttribute(h, DWORD(DWMWA_EXTENDED_FRAME_BOUNDS.rawValue), &r, DWORD(MemoryLayout<RECT>.size)) == S_OK || GetWindowRect(h, &r) else { return nil }
        let box = CGRect(x: Double(r.left) / k, y: Double(r.top) / k, width: Double(r.right - r.left) / k, height: Double(r.bottom - r.top) / k)
        return box.width >= 80 && box.height >= 40 ? (Int(bitPattern: h), box) : nil
    }
}

/// Whether a window still exists (minimised or on another virtual desktop counts); false once it's closed.
func windowExists(_ id: Int) -> Bool { IsWindow(HWND(bitPattern: id)) }

extension String {
    var wide: [WCHAR] { Array(utf16) + [0] }
    /// Up to the terminating zero.
    init(wide: [WCHAR]) { self.init(decoding: wide.prefix { $0 != 0 }, as: UTF16.self) }
}
#endif
