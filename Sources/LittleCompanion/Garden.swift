import Foundation
#if os(macOS)
import AppKit
import QuartzCore
#else
import PetCanvas
#endif
import PetCore

/// The garden window: choose a pet, name it, and it goes home over the real desktop (docs/onboarding-design.md).
/// What happens in it is `GardenScene`'s; this joins it to the window and the desktop, on a Mac and on Windows.
/// `PixelWindow`, `PixelView`, `PawNote` and `typeset` are each system's own: GardenWindow.swift, Windows/GardenView.swift.
@MainActor final class Garden {
    /// The garden's pictures; nil (and the pet simply arrives) if the app was put together without them.
    static let art: GardenArt? = {
        guard let img = picture("garden"), let url = resource("garden", "json"), let json = try? Data(contentsOf: url) else { NSLog("LittleCompanion: the garden's art is missing"); return nil }
        do { return try GardenArt(json: json, pixels: pixels(img)) } catch { NSLog("LittleCompanion: the garden's art is damaged: \(error)"); return nil }
    }()
    static var dusk: Bool { let h = Calendar.current.component(.hour, from: Date()); return h < 7 || h >= 18 }

    let app: AppDelegate, art: GardenArt, scene: GardenScene, view: PixelView, window: PixelWindow
    /// Nobody lives here yet: whatever happens, someone comes home.
    let first: Bool
    var timer: Timer?, frozen = false, landed = false, lastPointer: CGPoint?
    /// The pet on its way home, in front of every window.
    let road: DesktopPanel, traveller = CALayer(), leaver = CALayer()
    /// The one who lived here, on its way out.
    var leaving: Journey?
    private var roadFrame: CGRect, last = CACurrentMediaTime(), owed = 0.0
    #if os(macOS)
    private let awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "the garden is open")   // no naps between frames
    #endif

    init(app: AppDelegate, art: GardenArt, screen: NSScreen, first: Bool) {
        self.app = app; self.art = art; self.first = first
        let all = DogSprite.groups.flatMap(\.1).map(\.0)
        scene = GardenScene(art: art, dusk: Self.dusk, still: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion,
                            had: first ? [] : Set(all.filter(Store.had)), here: first ? nil : DogSprite.dog, usual: DogSprite.name(of:))
        view = PixelView(GardenArt.W, GardenArt.H)
        window = PixelWindow(view, "Little Companion", minimises: true)
        road = DesktopPanel(frame: screen.frame, onTop: true); road.depth = .over; roadFrame = screen.frame
        let v = screen.visibleFrame; window.place(CGPoint(x: v.midX, y: v.midY + v.height * 0.08))
        let sky = ClickView(frame: CGRect(origin: .zero, size: screen.frame.size)); sky.wantsLayer = true; road.contentView = sky
        for l in [leaver, traveller] { l.magnificationFilter = .nearest; l.anchorPoint = .zero; sky.layer!.addSublayer(l) }

        window.onClose = { [weak self] in self?.leave() }
        view.picture = { [scene] in scene.draw(typeset: typeset) }
        view.onClick = { [weak self] p in self?.click(p) }
        view.onText = { [scene] in scene.name = $0 }
        view.onReturn = { [weak self] in self?.bring() }
        view.onEscape = { [weak self] in self?.leave() }
        view.onKey = { [weak self] in self?.key($0) }
        view.things = { [weak self] in self?.things() ?? [] }
    }

    func open() {
        window.show()
        road.showHere()   // empty until someone sets out: opening it then would show a gap. After the window, to be on its Space
        let t = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.tick() } }
        RunLoop.main.add(t, forMode: .common); timer = t
        // LC_GARDEN=moth plays itself with that pet; LC_GARDEN=moth:Luna names it too (testing the real screen).
        guard let play = ProcessInfo.processInfo.environment["LC_GARDEN"]?.split(separator: ":").map(String.init), let id = play.first else { return }
        scene.invite(id)
        later(4) { [self] in if let p = scene.pets.first(where: { $0.name == id }) { scene.choose(p); chosen() } }
        later(7) { [self] in if play.count > 1 { view.type(play[1]); scene.name = tidyName(play[1]) } }
        later(9) { [self] in bring() }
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
        if app.world == nil { app.makeWorld(World(screen: screen, guest: id)); app.world?.panel.fade(to: 0, 0) }
        app.world?.visit(id, guest: true, from: place(), front: window.here)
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
        if window.here { road.showHere() }   // the garden may have been on its way to its Space when it opened
        guard let world = app.world else { frozen = false; return }
        if world.isHidden { world.showNow() }
        if !first {   // the one who was here makes way, and its home after it; its life is saved
            let p = world.brain.pose
            if !scene.still, !p.hidden, !p.inKennel, !world.away {
                world.save()
                leaving = Journey(leaving: DogSprite.dog, art: art, x: p.x / 1.5, y: (p.y ?? Double(world.floorY)) / 1.5, floor: world.floorY / 1.5, width: world.screenFrame.width / 1.5)
                draw(leaving!, leaver, world); world.away = true
            }
            later(0.4) { world.fade(to: 0, 0.4) }   // once it has jumped off
        }
        later((first ? 0 : 0.85)) { [self] in
            app.keep(id, name: name)
            world.visit(id, guest: false, from: place(), front: window.here)
            world.fade(to: 1, first ? 0.3 : 0.8)
            scene.place = place(); scene.bring()
        }
    }

    /// Skip, Esc or closing the window. The first time, someone always comes home; later, nothing changes.
    func leave() {
        guard !frozen else { if scene.stage == .leaving { window.hide() }; return }   // on its way already: only the window goes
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
        world.visit(id, guest: false, from: place(), front: window.here); world.tagLater = false; world.land()
        if show { world.fade(to: 1, 1); world.lower(after: 20); app.showNote() }
    }

    func key(_ k: PixelView.Key) {
        guard scene.stage == .garden, !frozen else { return }
        let row = scene.pets.sorted { $0.hit.midX < $1.hit.midX }.map(\.name), at = scene.focus.flatMap(row.firstIndex)
        switch k {
        case .left: scene.focus = row[((at ?? row.count) - 1 + row.count) % row.count]
        case .right: scene.focus = row[((at ?? -1) + 1) % row.count]
        case .pick: if let f = scene.focus, let p = scene.pets.first(where: { $0.name == f }) { scene.choose(p); chosen() }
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
        let s = world.screenFrame, c = window.content
        p.x = (c.minX - s.minX) / 1.5; p.y = (s.maxY - c.maxY) / 1.5; p.bar = window.bar / 1.5
        p.floor = world.floorY / 1.5; p.home = world.homeX / 1.5
        return p
    }

    func tick() {
        scene.still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let here = window.pointer
        if here != lastPointer { lastPointer = here; scene.focus = nil }
        scene.pointer = frozen ? nil : here
        let now = CACurrentMediaTime(); owed = min(owed + now - last, 0.25); last = now   // Windows' timers are coarse: keep to the clock
        while owed >= 1 / 30 { owed -= 1 / 30; step() }
    }
    func step() {
        guard timer != nil else { return }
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
        if scene.shut, window.isVisible { window.hide() }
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
        if roadFrame != world.screenFrame { roadFrame = world.screenFrame; road.setFrame(roadFrame, display: false) }   // the display changed on the way
    }

    func done() {
        timer?.invalidate(); timer = nil
        window.close(); road.close()
        #if os(macOS)
        ProcessInfo.processInfo.endActivity(awake)
        #endif
        app.garden = nil; app.refreshDogMenu()
    }
}

extension World {
    var homeX: Double { brain.objects.first { [.kennel, .tree, .oak, .catTree, .rock].contains($0.kind) }?.x ?? Double(minX) }

    /// Its home is put up, in front of your windows if you're where the garden is, for a pet still in the garden.
    func visit(_ id: String, guest: Bool, from window: GardenPlace, front: Bool) {
        if DogSprite.dog != id { save(); self.guest = guest; swapIn(id) } else { self.guest = guest }
        away = true; tagLater = true
        var p = window; p.floor = floorY / 1.5; p.home = homeX / 1.5
        let at = Journey.landing(DogSprite.species, p)
        brain.arrive(x: at.0 * 1.5, up: (p.floor - at.1) * 1.5, facing: DogSprite.species == "dog" && p.home < p.x ? -1 : 1, floorY: Double(floorY))
        panel.depth = front ? .front : .desktop   // never in front of an app on another Space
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
        panel.fade(to: alpha, secs)
    }
    /// Back behind your windows, where it lives; faded across if one of them is in front of it.
    func lower(after secs: TimeInterval) {
        later(secs) { [self] in
            guard !away, !onTop, panel.depth == .front else { return }
            let home = CGRect(x: homeX - 60, y: floorY - 150, width: 120, height: 150).union(lastRect)
            guard otherWindowRects().contains(where: { $0.intersects(home) }) else { panel.depth = .desktop; return }
            fade(to: 0, 0.4)
            later(0.45) { [self] in panel.depth = away ? .front : .desktop; fade(to: 1, 0.4) }
        }
    }
}

// MARK: - The tag by itself

/// **Rename…**: just the tag.
@MainActor final class RenameWindow {
    let window: PixelWindow, view: PixelView; var name: String, onDone: (String?) -> Void, timer: Timer?
    init(art: GardenArt, species: String, name: String, done: @escaping (String?) -> Void) {
        let back = "rename-" + (Garden.dusk ? "dusk" : "day"), size = art.data.images[back]!
        self.name = name; onDone = done
        view = PixelView(size[1], size[2])
        window = PixelWindow(view, "Rename", minimises: false)
        if let v = NSScreen.screens.first?.visibleFrame { window.place(CGPoint(x: v.midX, y: v.midY + v.height * 0.08)) }
        window.onClose = { [weak self] in self?.close(keep: false) }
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
        window.show(); view.type(name)
        let t = Timer(timeInterval: 0.25, repeats: true) { [weak self] _ in MainActor.assumeIsolated { self?.view.needsDisplay = true } }   // the caret
        RunLoop.main.add(t, forMode: .common); timer = t
    }
    func close(keep: Bool) {
        timer?.invalidate(); timer = nil; window.close()
        onDone(keep ? name.trimmingCharacters(in: .whitespaces) : nil)
    }
}

// MARK: - What both apps do with it

extension AppDelegate {
    /// The pet lives on the menu-bar screen (the one with the taskbar), where the floor is. Someone new gets the garden first.
    func startWorld() {
        guard world == nil, garden == nil, let screen = NSScreen.screens.first else { return }
        let env = ProcessInfo.processInfo.environment
        let newHere = env["LC_PET"] == nil && Store.current == nil && !DogSprite.groups.flatMap(\.1).contains { Store.had($0.0) }
        if newHere, let art = Garden.art { openGarden(art, screen, first: true) } else { makeWorld(World(screen: screen)) }
        if !newHere, env["LC_GARDEN"] != nil { openAdopt() }   // testing: see Garden.open
    }
    func makeWorld(_ w: World) {
        world = w
        w.onStateChange = { [weak self] in self?.refreshDogMenu() }
        refreshDogMenu()
    }
    func openGarden(_ art: GardenArt, _ screen: NSScreen, first: Bool) {
        garden = Garden(app: self, art: art, screen: screen, first: first)
        garden?.open()
        refreshDogMenu()
    }
    func openAdopt() {
        if let garden { garden.window.show(); return }
        guard let art = Garden.art, let screen = NSScreen.screens.first else { return }
        openGarden(art, screen, first: false)
    }
    /// It's yours now: written down with its name (its usual one if you left it alone) and today's date.
    func keep(_ id: String, name: String) {
        world?.save()   // whoever was here
        Store.befriend(id, name: name.isEmpty || name == DogSprite.usualName(id) ? nil : name, met: Date())
        Store.current = id
    }
    func openRename() {
        if let renaming { renaming.window.show(); return }
        guard let art = Garden.art else { return }
        let id = DogSprite.dog
        renaming = RenameWindow(art: art, species: DogSprite.species, name: DogSprite.name) { [weak self] name in
            self?.renaming = nil
            guard let name else { return }
            Store.befriend(id, name: name.isEmpty || name == DogSprite.usualName(id) ? nil : name)
            self?.world?.render(); self?.refreshDogMenu()
        }
    }
    /// The pets you've had, and what they are, for the menu; empty while someone is still being chosen or on the way.
    var yourPets: [(id: String, title: String)] {
        guard world != nil, garden == nil else { return [] }
        return DogSprite.groups.flatMap(\.1).filter { Store.had($0.0) || $0.0 == DogSprite.dog }.map { ($0.0, "\(DogSprite.name(of: $0.0)) — \($0.2)") }
    }
    /// If you'd picked one but not brought it home yet, it's here next time, by its usual name.
    func quitting() {
        garden?.settleFirst(show: false)
        world?.save()
    }
}

/// Runs it after `secs`, in the main run loop: Windows' message loop doesn't serve the main queue.
@MainActor func later(_ secs: Double, _ run: @escaping @MainActor () -> Void) {
    RunLoop.main.add(Timer(fire: Date(timeIntervalSinceNow: secs), interval: 0, repeats: false) { _ in MainActor.assumeIsolated { run() } }, forMode: .common)
}
