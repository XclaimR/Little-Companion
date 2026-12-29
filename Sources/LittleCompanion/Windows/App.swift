#if os(Windows)
import Foundation
import PetCanvas
import PetCore
import WinSDK

/// Runs until you quit from the paw in the notification area.
@MainActor func runWindowsApp() {
    CreateMutexW(nil, false, (ProcessInfo.processInfo.environment["LC_SAVES"] == nil ? "LittleCompanion" : "LittleCompanionTest").wide)   // a test run can live beside your own
    if GetLastError() == DWORD(ERROR_ALREADY_EXISTS) { return }   // one pet at a time, and one writer of its save
    SetProcessDpiAwarenessContext(DPI_AWARENESS_CONTEXT_PER_MONITOR_AWARE_V2)
    CATextLayer.rasterize = drawText
    Tray.start()

    var message = MSG()
    while true {
        while PeekMessageW(&message, nil, 0, 0, UINT(PM_REMOVE)) {
            if message.message == UINT(WM_QUIT) { return }
            TranslateMessage(&message)
            DispatchMessageW(&message)
        }
        let next = runTimers()
        MsgWaitForMultipleObjects(0, nil, false, next, DWORD(QS_ALLINPUT))
    }
}

/// Fires the timers that are due. Returns the milliseconds until the next one.
@MainActor @discardableResult func runTimers() -> DWORD {
    guard let next = RunLoop.main.limitDate(forMode: .default) else { return INFINITE }
    return DWORD(min(60_000, max(1, (next.timeIntervalSinceNow * 1000).rounded(.up))))   // 1: a due timer can take Windows a moment, don't spin
}

/// The paw in the notification area and its menu, and the hidden window that hears from Windows.
@MainActor enum Tray {
    static var window: HWND?
    static let app = AppDelegate()
    static var world: World? { app.world }
    static var icon: HICON?
    static let clicked = UINT(WM_APP) + 1
    static let explorerStarted = RegisterWindowMessageW("TaskbarCreated".wide)
    static let runKey = "Software\\Microsoft\\Windows\\CurrentVersion\\Run", appName = "Little Companion"

    static func start() {
        "LCTray".wide.withUnsafeBufferPointer { name in
            var c = WNDCLASSW()
            c.lpfnWndProc = { h, message, w, l in
                if let answer = MainActor.assumeIsolated({ Tray.hear(message, w, l) }) { return answer }
                return DefWindowProcW(h, message, w, l)
            }
            c.hInstance = GetModuleHandleW(nil)
            c.lpszClassName = name.baseAddress
            RegisterClassW(&c)
        }
        // An ordinary window that's never shown: a message-only one wouldn't hear about displays, power or Explorer.
        window = CreateWindowExW(DWORD(WS_EX_TOOLWINDOW), "LCTray".wide, appName.wide, DWORD(bitPattern: Int32(truncatingIfNeeded: WS_POPUP)), 0, 0, 0, 0, nil, nil, GetModuleHandleW(nil), nil)
        icon = pawIcon()
        guard !NSScreen.screens.isEmpty else { return }
        notify(UINT(NIM_ADD))
        app.startWorld()

        var display = GUID(Data1: 0x6fe6_9556, Data2: 0x704a, Data3: 0x47a0, Data4: (0x8f, 0x24, 0xc2, 0x8d, 0x93, 0x6f, 0xda, 0x47))   // GUID_CONSOLE_DISPLAY_STATE
        RegisterPowerSettingNotification(window, &display, DWORD(DEVICE_NOTIFY_WINDOW_HANDLE))
        // The desktop comes in front of the pet when it's clicked or shown (Win+D): put the pet back on it.
        SetWinEventHook(DWORD(EVENT_SYSTEM_FOREGROUND), DWORD(EVENT_SYSTEM_FOREGROUND), nil, { _, _, _, _, _, _, _ in
            MainActor.assumeIsolated { DesktopPanel.settleAll() }
        }, 0, 0, DWORD(WINEVENT_OUTOFCONTEXT))
        if opensAtLogin { setOpensAtLogin(true) }   // the folder may have been moved since
    }

    /// Messages from Windows; nil for the ones it should handle itself.
    static func hear(_ message: UINT, _ w: WPARAM, _ l: LPARAM) -> LRESULT? {
        let power = NSWorkspace.shared.notificationCenter
        switch Int32(message) {
        case Int32(clicked):
            if [WM_LBUTTONUP, WM_RBUTTONUP].contains(Int32(truncatingIfNeeded: l & 0xFFFF)) { showMenu() }
            return 0
        case WM_TIMER: runTimers(); return 0   // while the menu is open: the pet carries on
        case WM_COMMAND: choose(Int(w & 0xFFFF)); return 0
        case WM_DISPLAYCHANGE: screenChanged()
        case WM_SETTINGCHANGE where w == WPARAM(SPI_SETWORKAREA): screenChanged()   // the taskbar moved or grew
        case WM_POWERBROADCAST:
            switch Int32(truncatingIfNeeded: w) {
            case PBT_APMSUSPEND: power.post(name: NSWorkspace.willSleepNotification, object: nil)
            case PBT_APMRESUMEAUTOMATIC: power.post(name: NSWorkspace.didWakeNotification, object: nil)
            case PBT_POWERSETTINGCHANGE:   // the only one we asked for: the display went off (0), on (1) or dim (2)
                let off = UnsafePointer<POWERBROADCAST_SETTING>(bitPattern: Int(l))?.pointee.Data == 0
                power.post(name: off ? NSWorkspace.screensDidSleepNotification : NSWorkspace.screensDidWakeNotification, object: nil)
            default: break
            }
            return 1
        case WM_ENDSESSION where w != 0: app.quitting()   // signing out or shutting down
        default:
            if message == explorerStarted { notify(UINT(NIM_ADD)); DesktopPanel.rebuildAll() }
        }
        return nil
    }

    static func screenChanged() { Display.known = nil; NotificationCenter.default.post(name: NSApplication.didChangeScreenParametersNotification, object: nil) }

    static func notify(_ what: UINT) {
        var d = NOTIFYICONDATAW()
        d.cbSize = DWORD(MemoryLayout<NOTIFYICONDATAW>.size)
        d.hWnd = window; d.uID = 1; d.uFlags = UINT(NIF_ICON | NIF_MESSAGE | NIF_TIP)
        d.uCallbackMessage = clicked; d.hIcon = icon
        withUnsafeMutableBytes(of: &d.szTip) { tip in appName.wide.withUnsafeBytes { tip.copyMemory(from: $0) } }
        Shell_NotifyIconW(DWORD(what), &d)
    }

    static func showMenu() {
        guard let menu = CreatePopupMenu() else { return }
        defer { DestroyMenu(menu) }   // and its submenus
        func add(_ to: HMENU, _ title: String, _ id: Int, on: Bool = true, tick: Bool = false) {
            AppendMenuW(to, UINT(MF_STRING | (on ? 0 : MF_GRAYED) | (tick ? MF_CHECKED : 0)), UINT_PTR(id), title.wide)
        }
        func submenu(_ to: HMENU, _ title: String, _ m: HMENU) { AppendMenuW(to, UINT(MF_POPUP), UINT_PTR(UInt(bitPattern: m)), title.wide) }
        let pets = app.yourPets, name = DogSprite.name   // nobody yet, while someone is still being chosen or on the way
        add(menu, world == nil || world?.guest == true ? appName : name, 0, on: false)
        if Store.readOnly.contains(DogSprite.dog) { add(menu, "Can’t open this pet’s save — not saving", 0, on: false) }
        if !pets.isEmpty, Garden.art != nil { add(menu, "Rename \(name)…", 5) }
        if pets.count > 1, let list = CreatePopupMenu() {
            for (i, pet) in pets.enumerated() { add(list, pet.title, 100 + i, tick: pet.id == DogSprite.dog) }
            submenu(menu, "Your pets", list)
        }
        if Garden.art != nil { add(menu, "Adopt a new pet…", 4) }
        if let world, !pets.isEmpty { add(menu, world.isHidden ? "Show \(name) now" : "Hide for an hour", 1) }
        AppendMenuW(menu, UINT(MF_SEPARATOR), 0, nil)
        add(menu, "Open at login", 2, tick: opensAtLogin)
        add(menu, "Quit Little Companion", 3)

        var p = POINT()
        GetCursorPos(&p)
        SetForegroundWindow(window)   // you clicked the paw: without this the menu won't close when you click elsewhere
        SetTimer(window, 1, 50, nil)
        TrackPopupMenu(menu, UINT(TPM_RIGHTBUTTON), p.x, p.y, 0, window, nil)   // the choice arrives as WM_COMMAND
        KillTimer(window, 1)
    }

    static func choose(_ id: Int) {
        let pets = app.yourPets
        switch id {
        case 1: guard let world else { return }; if world.isHidden { world.showNow() } else { world.hide(for: 3600) }
        case 2: setOpensAtLogin(!opensAtLogin)
        case 3:
            app.quitting()
            notify(UINT(NIM_DELETE))
            PostQuitMessage(0)
        case 4: app.openAdopt()
        case 5: app.openRename()
        case 100..<(100 + pets.count): world?.switchDog(to: pets[id - 100].id)
        default: break
        }
    }

    // Open at login: the usual per-user list, which Settings › Apps › Startup shows too.
    static var opensAtLogin: Bool { RegGetValueW(HKEY_CURRENT_USER, runKey.wide, appName.wide, DWORD(RRF_RT_REG_SZ), nil, nil, nil) == ERROR_SUCCESS }
    static func setOpensAtLogin(_ on: Bool) {
        guard on else { RegDeleteKeyValueW(HKEY_CURRENT_USER, runKey.wide, appName.wide); return }
        var path = [WCHAR](repeating: 0, count: 32768)
        guard GetModuleFileNameW(nil, &path, DWORD(path.count)) > 0 else { return }
        let command = "\"\(String(wide: path))\"".wide
        RegSetKeyValueW(HKEY_CURRENT_USER, runKey.wide, appName.wide, DWORD(REG_SZ), command, DWORD(command.count * MemoryLayout<WCHAR>.size))
    }

    /// The middle of the paw in points from the left; the corner by the clock if Windows won't say.
    static var pawX: Double {
        var id = NOTIFYICONIDENTIFIER(), r = RECT()
        id.cbSize = DWORD(MemoryLayout<NOTIFYICONIDENTIFIER>.size); id.hWnd = window; id.uID = 1
        return Shell_NotifyIconGetRect(&id, &r) == S_OK && r.right > r.left ? Double(r.left + r.right) / 2 / Display.scale : .greatestFiniteMagnitude
    }

    /// 🐾 in white with a dark edge, for light and dark taskbars.
    static func pawIcon() -> HICON? {
        let paw = ["................",
                   "....##....##....",
                   "...####..####...",
                   "...####..####...",
                   "...####..####...",
                   ".##.##....##.##.",
                   "####........####",
                   "####..####..####",
                   ".##..######..##.",
                   "....########....",
                   "...##########...",
                   "..############..",
                   "..############..",
                   "..#####..#####..",
                   "...###....###...",
                   "................"].map { Array($0.utf8).map { $0 == 35 } }
        func at(_ x: Int, _ y: Int) -> Bool { (0..<16).contains(x) && (0..<16).contains(y) && paw[y][x] }
        var pixels = [UInt32](repeating: 0, count: 32 * 32)
        for y in 0..<32 { for x in 0..<32 {
            let near = (-1...1).contains { dy in (-1...1).contains { dx in at((x + dx) >> 1, (y + dy) >> 1) } }
            pixels[y * 32 + x] = at(x >> 1, y >> 1) ? 0xFFFF_FFFF : near ? 0xFF30_2A3A : 0
        } }
        let colour = CreateBitmap(32, 32, 1, 32, pixels), mask = CreateBitmap(32, 32, 1, 1, [UInt8](repeating: 0, count: 128))
        defer { DeleteObject(colour); DeleteObject(mask) }
        var info = ICONINFO(fIcon: true, xHotspot: 0, yHotspot: 0, hbmMask: mask, hbmColor: colour)
        return CreateIconIndirect(&info)
    }
}

/// What the garden asks of the app; most of it is shared, in Garden.swift.
@MainActor final class AppDelegate {
    var world: World?, garden: Garden?, renaming: RenameWindow?, note: PawNote?
    func refreshDogMenu() { Tray.notify(UINT(NIM_MODIFY)) }   // the menu is made afresh each time it opens
    func showNote() {
        guard let art = Garden.art, let screen = NSScreen.screens.first else { return }
        note = PawNote(art: art, over: Tray.pawX, screen: screen, login: { Tray.opensAtLogin }, toggle: { Tray.setOpensAtLogin(!Tray.opensAtLogin) }, closed: { [weak self] in self?.note = nil })
    }
}

/// White text on nothing, for CATextLayer. Segoe UI borrows ♥ and other symbols from the fonts that have them.
func drawText(_ text: String, _ pixels: Int, _ font: NSFont?) -> CGImage? {
    guard let dc = CreateCompatibleDC(nil) else { return nil }
    defer { DeleteDC(dc) }
    let f = CreateFontW(Int32(-pixels), 0, 0, 0, font?.weight == .heavy ? 900 : 400, 0, 0, 0, DWORD(DEFAULT_CHARSET), DWORD(OUT_DEFAULT_PRECIS), DWORD(CLIP_DEFAULT_PRECIS),
                        DWORD(ANTIALIASED_QUALITY), DWORD(DEFAULT_PITCH), (font?.mono == true ? "Consolas" : "Segoe UI").wide)
    let oldFont = SelectObject(dc, f)
    defer { SelectObject(dc, oldFont); DeleteObject(f) }
    var r = RECT()
    DrawTextW(dc, text.wide, -1, &r, UINT(DT_CALCRECT | DT_NOPREFIX))
    guard r.right > 0, r.bottom > 0 else { return nil }
    r.right += 2   // room for overhang
    let w = Int(r.right), h = Int(r.bottom)
    var info = BITMAPINFO()
    info.bmiHeader.biSize = DWORD(MemoryLayout<BITMAPINFOHEADER>.size)
    info.bmiHeader.biWidth = r.right; info.bmiHeader.biHeight = -r.bottom
    info.bmiHeader.biPlanes = 1; info.bmiHeader.biBitCount = 32; info.bmiHeader.biCompression = DWORD(BI_RGB)
    var bits: UnsafeMutableRawPointer?
    guard let bitmap = CreateDIBSection(dc, &info, UINT(DIB_RGB_COLORS), &bits, nil, 0), let bits else { return nil }
    let oldBitmap = SelectObject(dc, bitmap)
    defer { SelectObject(dc, oldBitmap); DeleteObject(bitmap) }
    SetTextColor(dc, 0xFFFFFF); SetBkMode(dc, TRANSPARENT)
    DrawTextW(dc, text.wide, -1, &r, UINT(DT_NOPREFIX))
    GdiFlush()
    let drawn = UnsafeBufferPointer(start: bits.assumingMemoryBound(to: UInt32.self), count: w * h)
    return CGImage(width: w, height: h, pixels: drawn.map { ($0 & 0xFF) * 0x01010101 })
}
#endif
