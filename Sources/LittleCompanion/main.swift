#if os(macOS)
import AppKit
import ServiceManagement
import PetCore

let app = NSApplication.shared
app.setActivationPolicy(.accessory) // menu bar only, no Dock icon
let delegate = AppDelegate()
app.delegate = delegate
app.run()

@MainActor final class AppDelegate: NSObject, NSApplicationDelegate, NSMenuDelegate {
    var world: World?
    var statusItem: NSStatusItem?
    let header = NSMenuItem(title: "", action: nil, keyEquivalent: "")
    var garden: Garden?, renaming: RenameWindow?, note: PawNote?
    let adoptItem = NSMenuItem(title: "Adopt a new pet…", action: #selector(adopt), keyEquivalent: "")
    let renameItem = NSMenuItem(title: "Rename…", action: #selector(rename), keyEquivalent: "")
    let petsItem = NSMenuItem(title: "Your pets", action: nil, keyEquivalent: "")
    var loginItem: NSMenuItem?
    let hideItem = NSMenuItem(title: "Hide for an hour", action: #selector(toggleHide), keyEquivalent: "")
    let readOnlyNote = NSMenuItem(title: "Saved by a newer version — not saving", action: nil, keyEquivalent: "")

    func applicationDidFinishLaunching(_ note: Notification) {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        item.button?.title = "🐾"
        item.button?.setAccessibilityLabel("Little Companion")
        let menu = NSMenu()
        menu.delegate = self
        header.isEnabled = false
        menu.addItem(header)
        readOnlyNote.isEnabled = false
        menu.addItem(readOnlyNote)
        renameItem.target = self; adoptItem.target = self
        menu.addItem(renameItem)
        menu.addItem(petsItem)
        menu.addItem(adoptItem)
        hideItem.target = self
        menu.addItem(hideItem)
        menu.addItem(.separator())
        if ProcessInfo.processInfo.environment["LC_DEBUG"] != nil {
            for (title, sel) in [("Test: play with the ball", #selector(testBall)), ("Test: shake the plush", #selector(testPlush)),
                                 ("Test: go to the kennel", #selector(testKennel)), ("Test: zoomies", #selector(testZoomies)),
                                 ("Test: follow the cursor", #selector(testFollow)), ("Test: sit", #selector(testSit)), ("Test: eat", #selector(testEat)), ("Test: drink", #selector(testDrink)), ("Test: groom", #selector(testGroom)),
                                 ("Test: trip", #selector(testTrip)), ("Test: tumble", #selector(testTumble)),
                                 ("Test: busy Mac on/off", #selector(testBusy)),
                                 ("Test (bird): fly to a window", #selector(testFlyToWindow)), ("Test (bird): pretend its window closed", #selector(testWindowClosed)),
                                 ("Test (bird): swing", #selector(testSwing)), ("Test (bird): ring the bell", #selector(testBell)),
                                 ("Test (bird): splash", #selector(testSplash)), ("Test (bird): sleep in the birdhouse", #selector(testHouseSleep)),
                                 ("Test (owl): hunt (eats)", #selector(testHunt)), ("Test (owl): play with the toy mouse", #selector(testToyMouse)), ("Test (owl): hoot", #selector(testHoot)), ("Test (owl): bat the pinecone", #selector(testPinecone)),
                                 ("Test (cat): onto a window", #selector(testCatWindow)),
                                 ("Test (cat): knead", #selector(testKnead)), ("Test (cat): scratch the post", #selector(testScratch)),
                                 ("Test (cat): the feather wand", #selector(testWand)), ("Test (cat): carry a toy up high", #selector(testCarryUp)),
                                 ("Test (cat): a butterfly", #selector(testButterfly)), ("Test (cat): go up high", #selector(testClimb)),
                                 ("Test (cat): into the cubby", #selector(testCubby)), ("Test (cat): snub", #selector(testSnub)),
                                 ("Test (lizard): bask on the rock", #selector(testBask)), ("Test (lizard): lounge on the branch", #selector(testBranch)),
                                 ("Test (lizard): up the wall", #selector(testWall)), ("Test (lizard): onto the glass", #selector(testGlass)),
                                 ("Test (lizard): hunt", #selector(testLizardHunt)), ("Test (lizard): lick a droplet", #selector(testDroplet)),
                                 ("Test (lizard): head bob / fan", #selector(testBob)), ("Test (lizard): shed", #selector(testShed)),
                                 ("Test (lizard): drop its tail", #selector(testTailDrop)), ("Test (lizard): regrowing tail", #selector(testStub))] {
                menu.addItem(withTitle: title, action: sel, keyEquivalent: "").target = self
            }
            menu.addItem(.separator())
        }
        if Bundle.main.bundleURL.pathExtension == "app" {   // only an installed app can open itself at login
            let login = menu.addItem(withTitle: "Open at login", action: #selector(toggleLogin(_:)), keyEquivalent: "")
            login.target = self
            login.state = SMAppService.mainApp.status == .enabled ? .on : .off
            loginItem = login
        }
        menu.addItem(withTitle: "Quit Little Companion", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q")
        item.menu = menu
        statusItem = item

        // At login there may be no screen yet (lid shut, display asleep): the pet arrives when one does.
        NotificationCenter.default.addObserver(forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.startWorld() }
        }
        startWorld()
    }

    /// The pet lives on the menu-bar screen, where the Dock's floor is.
    func startWorld() {
        guard world == nil, garden == nil, let screen = NSScreen.screens.first else { return }
        let newHere = ProcessInfo.processInfo.environment["LC_PET"] == nil && Store.current == nil && !DogSprite.groups.flatMap(\.1).contains { Store.had($0.0) }
        if newHere, let art = Garden.art { openGarden(art, screen, first: true) } else { makeWorld(World(screen: screen)) }
        if !newHere, ProcessInfo.processInfo.environment["LC_GARDEN"] != nil { adopt() }   // testing: see Garden.open
    }
    func makeWorld(_ w: World) {
        world = w
        world?.onStateChange = { [weak self] in self?.refreshDogMenu() }
        refreshDogMenu()
    }

    // MARK: - The garden, names, and the pets you've had

    func openGarden(_ art: GardenArt, _ screen: NSScreen, first: Bool) {
        garden = Garden(app: self, art: art, screen: screen, first: first)
        garden?.open()
        refreshDogMenu()
    }
    @objc func adopt() {
        if let garden { garden.window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        guard let art = Garden.art, let screen = NSScreen.screens.first else { return }
        openGarden(art, screen, first: false)
    }
    /// It's yours now: written down with its name (its usual one if you left it alone) and today's date.
    func keep(_ id: String, name: String) {
        world?.save()   // whoever was here
        Store.befriend(id, name: name.isEmpty || name == DogSprite.usualName(id) ? nil : name, met: Date())
        Store.current = id
    }
    @objc func rename() {
        guard renaming == nil else { renaming?.window.makeKeyAndOrderFront(nil); NSApp.activate(ignoringOtherApps: true); return }
        guard let art = Garden.art else { return }
        let id = DogSprite.dog
        renaming = RenameWindow(art: art, species: DogSprite.species, name: DogSprite.name) { [weak self] name in
            self?.renaming = nil
            guard let name else { return }
            Store.befriend(id, name: name.isEmpty || name == DogSprite.usualName(id) ? nil : name)
            self?.world?.render(); self?.refreshDogMenu()
        }
    }
    func showNote() {
        guard let art = Garden.art, let paw = statusItem?.button?.window?.frame, NSScreen.screens.contains(where: { $0.frame.intersects(paw) }) else { return }
        note = PawNote(art: art, under: paw, login: { SMAppService.mainApp.status == .enabled }, toggle: { [weak self] in self?.switchLogin() }, closed: { [weak self] in self?.note = nil })
    }

    @objc func toggleLogin(_ sender: NSMenuItem) { switchLogin() }
    func switchLogin() {
        do {
            if SMAppService.mainApp.status == .enabled { try SMAppService.mainApp.unregister() } else { try SMAppService.mainApp.register() }
        } catch { NSLog("LittleCompanion: open at login failed: \(error)") }
        loginItem?.state = SMAppService.mainApp.status == .enabled ? .on : .off
    }

    @objc func pickDog(_ sender: NSMenuItem) {
        guard let id = sender.representedObject as? String else { return }
        world?.switchDog(to: id)
        refreshDogMenu()
    }

    /// Out of sight for an hour (screen sharing, a demo); the dog keeps living meanwhile.
    @objc func toggleHide() {
        guard let world else { return }
        if world.isHidden { world.showNow() } else { world.hide(for: 3600) }
        refreshDogMenu()
    }

    func refreshDogMenu() {
        let name = DogSprite.name
        header.title = world == nil || world?.guest == true ? "Little Companion" : name
        let home = world != nil && garden == nil   // not while someone is still being chosen or on the way
        let had = home ? DogSprite.groups.flatMap(\.1).filter { Store.had($0.0) || $0.0 == DogSprite.dog } : []
        let pets = NSMenu()
        for (id, _, kind) in had {
            let item = pets.addItem(withTitle: "\(DogSprite.name(of: id)) — \(kind)", action: #selector(pickDog(_:)), keyEquivalent: "")
            item.target = self; item.representedObject = id; item.state = id == DogSprite.dog ? .on : .off
        }
        petsItem.submenu = pets; petsItem.isHidden = had.count < 2
        renameItem.isHidden = !home || Garden.art == nil; hideItem.isHidden = !home; adoptItem.isHidden = Garden.art == nil
        renameItem.title = "Rename \(name)…"
        hideItem.title = world?.isHidden == true ? "Show \(name) now" : "Hide for an hour"
        readOnlyNote.isHidden = !Store.readOnly.contains(DogSprite.dog)
    }

    func menuWillOpen(_ menu: NSMenu) { refreshDogMenu() }

    func applicationWillTerminate(_ note: Notification) {
        garden?.settleFirst(show: false)   // you'd picked one: it's here next time, by its usual name
        world?.save()
    }

    @objc func testBall() { world?.test(.play, "ball") }
    @objc func testPlush() { world?.test(.play, "plush") }
    @objc func testKennel() { world?.test(.kennel, DogSprite.isBird ? "house" : DogSprite.isCat ? "cubby" : "kennel") }
    @objc func testFlyToWindow() { world?.testFlyToWindow() }
    @objc func testWindowClosed() { world?.testWindowClosed() }
    @objc func testSwing() { world?.test(.swing) }
    @objc func testBell() { world?.test(.bell) }
    @objc func testSplash() { world?.test(.splash, "birdbath") }
    @objc func testHouseSleep() { world?.test(.sleep, "house") }
    @objc func testHunt() { world?.testHunt() }
    @objc func testToyMouse() { world?.test(.hunt, "mouse") }
    @objc func testHoot() { world?.test(.hoot) }
    @objc func testPinecone() { world?.test(.play, "pinecone") }
    @objc func testZoomies() { world?.test(.zoomies) }
    @objc func testFollow() { world?.test(.follow) }
    @objc func testSit() { world?.test(.sit) }
    @objc func testEat() { world?.test(.eat, "food") }
    @objc func testDrink() { world?.test(.drink, "water") }
    @objc func testGroom() { world?.test(.groom) }
    @objc func testTrip() { world?.testFall(tumble: false) }
    @objc func testTumble() { world?.testFall(tumble: true) }
    @objc func testBusy() { world?.forceBusy.toggle() }
    @objc func testCatWindow() { world?.testCatOnWindow() }
    @objc func testKnead() { world?.test(.knead, "top") }
    @objc func testScratch() { world?.test(.scratch) }
    @objc func testWand() { world?.test(.play, "wand") }
    @objc func testCarryUp() { world?.test(.carry, "crinkle") }
    @objc func testButterfly() { world?.test(.hunt) }
    @objc func testClimb() { world?.test(.climb) }
    @objc func testCubby() { world?.test(.sleep, "cubby") }
    @objc func testSnub() { world?.test(.snub) }
    @objc func testBask() { world?.test(.bask, "rock") }
    @objc func testBranch() { world?.test(.climb, "branch") }
    @objc func testWall() { world?.test(.climb, "wall") }
    @objc func testGlass() { world?.test(.climb, "glass") }
    @objc func testLizardHunt() { world?.test(.hunt) }
    @objc func testDroplet() { world?.test(.drink, "drop") }
    @objc func testBob() { world?.test(.bob) }
    @objc func testShed() { world?.brain.withLizard { $0.debugShed() } }
    @objc func testTailDrop() { guard let w = world else { return }; let e = w.environment(); w.brain.withLizard { $0.debugDropTail(env: e) } }
    @objc func testStub() { world?.brain.withLizard { $0.debugStub() } }
}
#else
runWindowsApp()   // Windows/App.swift
#endif
