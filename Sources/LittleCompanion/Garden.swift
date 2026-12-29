#if os(macOS)
import AppKit
import QuartzCore
import ServiceManagement
import PetCore

/// The garden window: choose a pet, name it, and it goes home over the real desktop (docs/onboarding-design.md).
/// What happens in it is `GardenScene`'s; this is the window, the keyboard, and the desktop outside it.
@MainActor final class Garden: NSObject, NSWindowDelegate {
    /// The garden's pictures; nil (and the pet simply arrives) if the app was put together without them.
    static let art: GardenArt? = {
        guard let img = picture("garden"), let url = resource("garden", "json"), let json = try? Data(contentsOf: url) else { NSLog("LittleCompanion: the garden's art is missing"); return nil }
        var px = [UInt8](repeating: 0, count: img.width * img.height * 4)
        let drawn = px.withUnsafeMutableBytes { b in
            CGContext(data: b.baseAddress, width: img.width, height: img.height, bitsPerComponent: 8, bytesPerRow: img.width * 4, space: img.colorSpace ?? CGColorSpace(name: CGColorSpace.sRGB)!,
                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue).map { $0.draw(img, in: CGRect(x: 0, y: 0, width: img.width, height: img.height)) } != nil
        }
        do { return drawn ? try GardenArt(json: json, pixels: px) : nil } catch { NSLog("LittleCompanion: the garden's art is damaged: \(error)"); return nil }
    }()
    static func image(_ p: (px: [UInt8], w: Int, h: Int), opaque: Bool = false) -> CGImage {
        CGImage(width: p.w, height: p.h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: p.w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                bitmapInfo: CGBitmapInfo(rawValue: (opaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue),
                provider: CGDataProvider(data: Data(p.px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
    static var dusk: Bool { let h = Calendar.current.component(.hour, from: Date()); return h < 7 || h >= 18 }

    let app: AppDelegate, art: GardenArt, scene: GardenScene, view: PixelView, window: NSWindow
    /// Nobody lives here yet: whatever happens, someone comes home.
    let first: Bool
    var timer: Timer?, frozen = false, landed = false, lastPointer = CGPoint.zero
    /// The pet on its way home, in front of every window.
    let road: NSPanel, traveller = CALayer(), leaver = CALayer()
    /// The one who lived here, on its way out.
    var leaving: Journey?
    private let awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "the garden is open")   // no naps between frames

    init(app: AppDelegate, art: GardenArt, screen: NSScreen, first: Bool) {
        self.app = app; self.art = art; self.first = first
        let all = DogSprite.groups.flatMap(\.1).map(\.0)
        scene = GardenScene(art: art, dusk: Self.dusk, still: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
                            had: first ? [] : Set(all.filter(Store.had)), here: first ? nil : DogSprite.dog, usual: DogSprite.name(of:))
        view = PixelView(GardenArt.W, GardenArt.H)
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        road = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        super.init()
        window.title = "Little Companion"; window.isReleasedWhenClosed = false; window.collectionBehavior = .moveToActiveSpace
        window.delegate = self; window.contentView = view
        let v = screen.visibleFrame; window.setFrameOrigin(NSPoint(x: v.midX - window.frame.width / 2, y: v.midY - window.frame.height / 2 + v.height * 0.08))
        road.isOpaque = false; road.backgroundColor = .clear; road.hasShadow = false; road.ignoresMouseEvents = true; road.hidesOnDeactivate = false; road.isReleasedWhenClosed = false
        road.level = NSWindow.Level(NSWindow.Level.floating.rawValue + 1); road.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let sky = NSView(); sky.wantsLayer = true; road.contentView = sky
        road.animationBehavior = .none
        for l in [leaver, traveller] { l.magnificationFilter = .nearest; l.anchorPoint = .zero; sky.layer!.addSublayer(l) }

        view.picture = { [scene] in scene.draw(typeset: typeset) }
        view.onClick = { [weak self] p in self?.click(p) }
        view.onText = { [scene] in scene.name = $0 }
        view.onReturn = { [weak self] in self?.bring() }
        view.onEscape = { [weak self] in self?.leave() }
        view.onKey = { [weak self] in self?.key($0) }
        view.things = { [weak self] in self?.things() ?? [] }
    }

    func open() {
        road.orderFrontRegardless()   // empty until someone sets out: opening it then would show a gap
        window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view); NSApp.activate(ignoringOtherApps: true)
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        RunLoop.main.add(t, forMode: .common); timer = t
        // LC_GARDEN=moth plays itself with that pet; LC_GARDEN=moth:Luna names it too (testing the real screen).
        guard let play = ProcessInfo.processInfo.environment["LC_GARDEN"]?.split(separator: ":").map(String.init), let id = play.first else { return }
        scene.invite(id)
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { [self] in if let p = scene.pets.first(where: { $0.name == id }) { scene.choose(p); chosen() } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 7) { [self] in if play.count > 1 { view.type(play[1]); scene.name = tidyName(play[1]) } }
        DispatchQueue.main.asyncAfter(deadline: .now() + 9) { [self] in bring() }
    }

    // MARK: - Choosing and naming

    func click(_ p: CGPoint) {
        guard !frozen else { return }
        switch scene.click(p) {
        case .nothing: break
        case .chosen: chosen()
        case .again: again()
        case .bring: bring()
        case .skip: leave()
        }
    }
    func chosen() {
        let id = scene.pets[0].name
        view.type(scene.name)
        guard first, let screen = NSScreen.screens.first else { return }   // with a pet at home already, home changes only once you bring the new one
        if app.world == nil { app.makeWorld(World(screen: screen, guest: id)) }
        app.world?.visit(id, guest: true, from: place())
        app.world?.fade(to: 1, 2)
    }
    func again() {
        view.stopTyping()
        if first { app.world?.fade(to: 0, 0.5) }
    }
    func bring() {
        guard scene.stage == .naming, !frozen else { return }
        frozen = true
        let id = scene.pets[0].name, name = scene.name.trimmingCharacters(in: .whitespaces)
        view.stopTyping()
        guard let world = app.world else { frozen = false; return }
        if world.isHidden { world.showNow() }
        if !first {   // the one who was here makes way, and its home after it; its life is saved
            let p = world.brain.pose
            if !scene.still, !p.hidden, !p.inKennel, !world.away {
                world.save()
                leaving = Journey(leaving: DogSprite.dog, art: art, x: p.x / 1.5, y: (p.y ?? Double(world.floorY)) / 1.5, floor: world.floorY / 1.5, width: world.screenFrame.width / 1.5)
                draw(leaving!, leaver, world); world.away = true
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.4) { world.fade(to: 0, 0.4) }   // once it has jumped off
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + (first ? 0 : 0.85)) { [self] in
            app.keep(id, name: name)
            world.visit(id, guest: false, from: place())
            world.fade(to: 1, first ? 0.3 : 0.8)
            scene.place = place(); scene.bring()
        }
    }

    /// Skip, Esc or closing the window. The first time, someone always comes home; later, nothing changes.
    func leave() {
        guard !frozen else { if scene.stage == .leaving { window.orderOut(nil) }; return }   // on its way already: only the window goes
        settleFirst(show: true)
        done()
    }
    /// The first time: the pet you'd picked (or Ollie) is yours, by its usual name.
    func settleFirst(show: Bool) {
        guard first, !frozen, show || scene.stage == .naming, let screen = NSScreen.screens.first else { return }
        let id = scene.stage == .naming ? scene.pets[0].name : "ollie"
        app.keep(id, name: "")
        if app.world == nil { app.makeWorld(World(screen: screen, guest: id)) }
        guard let world = app.world else { return }
        world.visit(id, guest: false, from: place()); world.tagLater = false; world.land()
        if show { world.fade(to: 1, 1); world.lower(after: 20); app.showNote() }
    }
    func windowShouldClose(_ w: NSWindow) -> Bool { leave(); return false }

    func key(_ e: NSEvent) {
        guard scene.stage == .garden, !frozen else { return }
        let row = scene.pets.sorted { $0.hit.midX < $1.hit.midX }.map(\.name), at = scene.focus.flatMap(row.firstIndex)
        switch e.keyCode {
        case 123: scene.focus = row[((at ?? row.count) - 1 + row.count) % row.count]
        case 124: scene.focus = row[((at ?? -1) + 1) % row.count]
        case 36, 49, 76: if let f = scene.focus, let p = scene.pets.first(where: { $0.name == f }) { scene.choose(p); chosen() }
        default: break
        }
    }
    /// What VoiceOver finds: the pets, by what they are, and the buttons.
    func things() -> [PixelView.Thing] {
        func button(_ r: [Int], _ label: String) -> PixelView.Thing {
            let r = CGRect(x: r[0], y: r[1], width: r[2], height: r[3])
            return .init(label: label, rect: r) { [weak self] in self?.click(CGPoint(x: r.midX, y: r.midY)) }
        }
        let d = art.data
        switch scene.stage {
        case .garden:
            return scene.pets.map { p in
                .init(label: DogSprite.groups.flatMap(\.1).first { $0.0 == p.name }?.2 ?? p.info.species, rect: p.hit) { [weak self] in self?.scene.choose(p); self?.chosen() }
            } + [button(d.others, "Show me others"), button(d.skip, "Skip")]
        case .naming: return [button(d.again, "Choose again"), button(d.bring, "Bring them home")]
        case .leaving: return []
        }
    }

    // MARK: - The way home

    /// Where the window, the floor and the home are, in art pixels from the screen's top left.
    func place() -> GardenPlace {
        var p = GardenPlace()
        guard let world = app.world else { return p }
        let s = world.screenFrame, c = window.convertToScreen(view.frame)
        p.x = (c.minX - s.minX) / 1.5; p.y = (s.maxY - c.maxY) / 1.5; p.bar = (window.frame.height - view.frame.height) / 1.5
        p.floor = world.floorY / 1.5; p.home = world.homeX / 1.5
        return p
    }

    func tick() {
        scene.still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let p = view.convert(window.mouseLocationOutsideOfEventStream, from: nil), here = CGPoint(x: p.x / 1.5, y: p.y / 1.5)
        if here != lastPointer { lastPointer = here; scene.focus = nil }
        scene.pointer = view.bounds.contains(p) && !frozen ? here : nil
        scene.step(1 / 30)
        if window.isVisible { view.needsDisplay = true }
        guard let world = app.world else { return }
        if let l = leaving { l.step(1 / 30, still: false); if l.home { leaving = nil; leaver.isHidden = true } else { draw(l, leaver, world) } }
        guard let j = scene.journey else { return }
        if !landed { draw(j, traveller, world) }
        if j.home, !landed {   // from here on it's the real one
            landed = true
            CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }   // one goes as the other comes, in the same frame
            world.land(); traveller.isHidden = true
        }
        if scene.shut, window.isVisible { window.orderOut(nil) }
        if landed, leaving == nil, scene.shut || !window.isVisible {
            world.tagLater = false; world.render(); world.lower(after: 20)
            if first { app.showNote() }
            done()
        }
    }
    func draw(_ j: Journey, _ layer: CALayer, _ world: World) {
        let im = j.pet.image, key = "\(j.pet.frame)\(j.pet.left)\(j.turned)"
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        if key != layer.name, let p = art.picture(j.pet.name + "/" + j.pet.frame, left: j.pet.left, turned: j.turned) { layer.name = key; layer.contents = Self.image(p) }
        let top = j.at.1 - Double(j.turned ? im[2] : j.pet.spot[2])
        layer.frame = CGRect(x: (j.at.0 - Double(im[1] / 2)).rounded() * 1.5, y: world.screenH - (top.rounded() + Double(im[2])) * 1.5, width: Double(im[1]) * 1.5, height: Double(im[2]) * 1.5)
        layer.opacity = scene.still ? Float(min(1, j.seconds)) : 1
        if !road.isVisible { road.setFrame(world.screenFrame, display: false); road.orderFrontRegardless() }
    }

    func done() {
        timer?.invalidate(); timer = nil
        window.delegate = nil; window.orderOut(nil); road.orderOut(nil)
        ProcessInfo.processInfo.endActivity(awake)
        app.garden = nil; app.refreshDogMenu()
    }
}

extension World {
    var homeX: Double { brain.objects.first { [.kennel, .tree, .oak, .catTree, .rock].contains($0.kind) }?.x ?? Double(minX) }

    /// Its home is put up, in front of your windows, for a pet still in the garden.
    func visit(_ id: String, guest: Bool, from window: GardenPlace) {
        if DogSprite.dog != id { save(); self.guest = guest; swapIn(id) } else { self.guest = guest }
        away = true; tagLater = true
        var p = window; p.floor = floorY / 1.5; p.home = homeX / 1.5
        let at = Journey.landing(DogSprite.species, p)
        brain.arrive(x: at.0 * 1.5, up: (p.floor - at.1) * 1.5, facing: DogSprite.species == "dog" && p.home < p.x ? -1 : 1, floorY: Double(floorY))
        panel.level = .floating
        if !isHidden { panel.orderFrontRegardless() }
        render()
        save()
    }
    /// It's home: it lives by itself from here.
    func land() {
        away = false; last = CACurrentMediaTime()
        render(); tickTimer?.invalidate(); tick(); save()
    }
    func fade(to alpha: CGFloat, _ secs: TimeInterval) {
        NSAnimationContext.runAnimationGroup { $0.duration = secs; panel.animator().alphaValue = alpha }
    }
    /// Back behind your windows, where it lives; faded across if one of them is in front of it.
    func lower(after secs: TimeInterval) {
        DispatchQueue.main.asyncAfter(deadline: .now() + secs) { [self] in
            guard !away, !onTop, panel.level == .floating else { return }
            let home = CGRect(x: homeX - 60, y: floorY - 150, width: 120, height: 150).union(lastRect)
            guard otherWindowRects().contains(where: { $0.intersects(home) }) else { panel.level = DesktopPanel.desktop; return }
            fade(to: 0, 0.4)
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) { [self] in panel.level = away ? .floating : DesktopPanel.desktop; fade(to: 1, 0.4) }
        }
    }
}

// MARK: - The tag by itself

/// **Rename…**: just the tag.
@MainActor final class RenameWindow: NSObject, NSWindowDelegate {
    let window: NSWindow, view: PixelView; var name: String, onDone: (String?) -> Void, timer: Timer?
    init(art: GardenArt, species: String, name: String, done: @escaping (String?) -> Void) {
        let back = "rename-" + (Garden.dusk ? "dusk" : "day"), size = art.data.images[back]!
        self.name = name; onDone = done
        view = PixelView(size[1], size[2])
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable], backing: .buffered, defer: false)
        super.init()
        window.title = "Rename"; window.isReleasedWhenClosed = false; window.collectionBehavior = .moveToActiveSpace; window.delegate = self; window.contentView = view; window.center()
        let base = art.picture(back)!.px, r = art.data.done, button = CGRect(x: r[0], y: r[1], width: r[2], height: r[3])
        view.picture = { [weak self] in
            var px = base
            art.stampTag(species, self?.name ?? "", caret: Int(CACurrentMediaTime() * 2) % 2 == 0, on: &px, width: size[1], at: art.data.renameTag, typeset: typeset)
            return px
        }
        view.onText = { [weak self] in self?.name = $0 }
        view.onReturn = { [weak self] in self?.close(keep: true) }
        view.onEscape = { [weak self] in self?.close(keep: false) }
        view.onClick = { [weak self] in if button.contains($0) { self?.close(keep: true) } }
        view.things = { [weak self] in [.init(label: "Done", rect: button) { self?.close(keep: true) }] }
        window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); view.type(name)
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.view.needsDisplay = true } }   // the caret
        RunLoop.main.add(t, forMode: .common); timer = t
    }
    func close(keep: Bool) {
        timer?.invalidate(); timer = nil; window.delegate = nil; window.orderOut(nil)
        onDone(keep ? name.trimmingCharacters(in: .whitespaces) : nil)
    }
    func windowShouldClose(_ w: NSWindow) -> Bool { close(keep: false); return false }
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
        DispatchQueue.main.asyncAfter(deadline: .now() + 15) { [weak self] in if self?.panel.isVisible == true { close() } }
    }
}

// MARK: - Pictures you can click and type on

/// A view that shows a picture of art pixels at the pets' own size, and passes on clicks (in art pixels), keys and typing.
@MainActor final class PixelView: NSView, NSTextFieldDelegate {
    struct Thing { let label: String, rect: CGRect, press: () -> Void }
    let w: Int, h: Int
    var picture: () -> [UInt8] = { [] }, clear = false
    var onClick: (CGPoint) -> Void = { _ in }, onText: (String) -> Void = { _ in }, onReturn: () -> Void = {}, onEscape: () -> Void = {}, onKey: (NSEvent) -> Void = { _ in }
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
    override func keyDown(with e: NSEvent) { if e.keyCode == 53 { onEscape() } else { onKey(e) } }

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
