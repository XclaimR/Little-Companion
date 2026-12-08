import AppKit
import PetCore
import QuartzCore

/// A lizard on the desktop: side-on on the grass, its back on the wallpaper (behind the windows), its belly on the glass
/// (a panel in front of the windows, only while it's there). Its home: the branch from the screen's edge with the basking
/// dome clipped under it, the wild rock below, the cork tube, the bromeliad, the half log and the mealworm dish.
extension World {
    /// The world for a lizard: a bird's (windows, the whole screen's cursor) plus whether your hands are busy.
    func lizardEnvironment(cursor c: CGPoint, idle: Double) -> Environment {
        var e = birdEnvironment(cursor: c, idle: idle, hour: clockHour)
        let typing = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: .keyDown) < 4   // needs no permission
        let full = e.windows.first.map { $0.box.w >= Double(screenW) - 1 && $0.box.h >= Double(screenH) - 1 } ?? false
        e.busyHands = typing || full
        if brain.lizard?.s.surface == "glass" || brain.lizard?.s.route?.contains(where: { $0.surface == "glass" }) == true { windowsAt = 0 }   // on the glass: re-read the windows each tick
        return e
    }

    func lizardInterval(_ p: Pose, else base: TimeInterval) -> TimeInterval {
        if p.anim == .walk || p.glass { return 1.0 / 20 }
        if p.droppedX != nil || brain.prey != nil { return 1.0 / 12 }
        switch p.liz {
        case .tongue?, .backTongue?, .bellyTongue?, .lick?, .fan?, .bob?, .peek?, .bellySlip?, .bellyLunge?: return 1.0 / 10
        default: break
        }
        if p.bubble { return 1.0 / 4 }
        return p.hidden ? 1.0 : base
    }

    // MARK: - Frames

    func lizardFrame(_ p: Pose, _ t: Double) -> DogSprite.Lizard {
        let stub = p.tail != "full"
        let k = Int(p.walkPhase / 5) & 3   // one walk frame per 5 pt crawled
        func two(_ a: DogSprite.Lizard, _ b: DogSprite.Lizard, _ hz: Double) -> DogSprite.Lizard { Int(t * hz) % 2 == 0 ? a : b }
        switch p.liz ?? .stand {
        case .stand: return p.tail == "none" ? .tailless : stub ? .stub : p.shed == "dull" ? .shedDull : p.shed == "peel" ? .shedPeel : .stand
        case .walk: return DogSprite.Lizard(rawValue: (stub ? DogSprite.Lizard.stubWalk0.rawValue : DogSprite.Lizard.walk0.rawValue) + k)!
        case .stalk: return .stalk
        case .bask: return .bask
        case .sleep: return .sleep
        case .peek: return .peek
        case .lick: return two(.lick1, .lick2, 5)
        case .tongue: return two(.tongue1, .tongue2, 8)
        case .bob: return two(.bobUp, .bobDown, 3)
        case .fan: return two(.fan1, .fan2, 2.5)
        case .land: return .land
        case .rearBack: return .rearBack
        case .rearBelly: return .rearBelly
        case .back: return stub ? .backStub : p.shed == "peel" ? .backShedPeel : .back
        case .backWalk: return DogSprite.Lizard(rawValue: (stub ? DogSprite.Lizard.backStubWalk0.rawValue : DogSprite.Lizard.backWalk0.rawValue) + k)!
        case .backTongue: return two(.backTongue, .back, 8)
        case .backTurn: return .backTurn
        case .belly: return stub ? .bellyStub : .belly
        case .bellyWalk: return DogSprite.Lizard(rawValue: (stub ? DogSprite.Lizard.bellyStubWalk0.rawValue : DogSprite.Lizard.bellyWalk0.rawValue) + k)!
        case .bellyTongue: return two(.bellyTongue, .belly, 8)
        case .bellySlip: return .bellySlip
        case .bellyLunge: return .bellyLunge
        case .bellyTurn: return .bellyTurn
        case .hidden: return .peek
        }
    }

    /// Frames with no regrowing-tail art of their own (basking, asleep, the tongue…) lose their tail past the stub:
    /// art columns left of `side` (side-on, facing right) or rows below `top` (back and belly, head up) are cleared.
    func lizardImage(_ f: DogSprite.Lizard, facing: Double, tail: String, peek: Bool) -> CGImage {
        let own: Set<DogSprite.Lizard> = [.tailless, .stub, .backStub, .bellyStub, .stubWalk0, .stubWalk1, .stubWalk2, .stubWalk3,
                                          .backStubWalk0, .backStubWalk1, .backStubWalk2, .backStubWalk3, .bellyStubWalk0, .bellyStubWalk1, .bellyStubWalk2, .bellyStubWalk3]
        var clearLeft = 0, clearBelow = 48
        if peek { clearLeft = 26 }   // only its head out of the hide
        else if tail != "full" && !own.contains(f) {
            switch f {
            case .back, .backWalk0, .backWalk1, .backWalk2, .backWalk3, .backTongue, .backTurn, .backShedPeel,
                 .belly, .bellyWalk0, .bellyWalk1, .bellyWalk2, .bellyWalk3, .bellyTongue, .bellySlip, .bellyLunge, .bellyTurn: clearBelow = tail == "none" ? 30 : 33
            default: clearLeft = tail == "none" ? 14 : 10
            }
        }
        let src = DogSprite.image(f.rawValue, facing: 1)
        if clearLeft == 0 && clearBelow == 48 { return DogSprite.image(f.rawValue, facing: facing) }
        let key = "\(f.rawValue)|\(clearLeft)|\(clearBelow)|\(facing)"
        if let img = lizardCache[key] { return img }
        let c = CGContext(data: nil, width: 48, height: 48, bitsPerComponent: 8, bytesPerRow: 0,
                          space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        if facing < 0 { c.translateBy(x: 48, y: 0); c.scaleBy(x: -1, y: 1) }
        c.clip(to: CGRect(x: clearLeft, y: 48 - clearBelow, width: 48 - clearLeft, height: clearBelow))   // CG's origin is bottom-left
        c.draw(src, in: CGRect(x: 0, y: 0, width: 48, height: 48))
        let img = c.makeImage()!
        lizardCache[key] = img
        return img
    }

    // MARK: - Drawing

    func renderLizard(_ p: Pose) {
        let t = CACurrentMediaTime()
        let pp = DogSprite.pointsPerPixel, size = DogSprite.size
        let flat = p.liz.map { $0.view != "side" } ?? false
        let y = CGFloat(p.y ?? Double(floorY))
        let r = flat ? CGRect(x: CGFloat(p.x) - size.width / 2, y: y - size.height / 2, width: size.width, height: size.height)
                     : CGRect(x: CGFloat(p.x) - size.width / 2, y: y - size.height + DogSprite.footRows * pp, width: size.width, height: size.height)
        lastPose = p; lastRect = r
        let frame = lizardFrame(p, t)
        frameIndex = frame.rawValue
        let facing = flat ? 1.0 : p.facing
        let peek = p.liz == .peek && p.hide != nil
        let shown = p.liz != .hidden

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        let ls = brain.lizard?.s
        let mothOnGlass = brain.prey.map { $0.kind == .moth && !$0.caught } == true && ls?.preyGlass == true
        if p.glass || mothOnGlass || (ls?.dropX != nil && ls?.dropGlass == true) { showGlass() } else { leaveGlass() }
        let root = p.glass ? glassPanel!.contentView!.layer! : panel.contentView!.layer!
        for l in [dogLayer, emoteLayer, zzzLayer] where l.superlayer !== root { root.addSublayer(l) }
        if dogLayer.isHidden == shown { dogLayer.isHidden = !shown }
        let origin = CGPoint(x: r.minX.rounded(), y: (screenH - r.maxY).rounded())
        if origin != dogOrigin { dogOrigin = origin; dogLayer.position = origin }
        // On the wall or glass its head points where it crawls, in eighths of a turn (CA turns anticlockwise).
        let tilt = flat ? -CGFloat((p.heading / (.pi / 4)).rounded() * (.pi / 4)) : 0
        if tilt != dogTilt {
            dogTilt = tilt
            let c = CGPoint(x: dogLayer.bounds.midX, y: dogLayer.bounds.midY)
            dogLayer.setAffineTransform(CGAffineTransform(translationX: c.x, y: c.y).rotated(by: tilt).translatedBy(x: -c.x, y: -c.y))
        }
        let key = "\(frame.rawValue)\(facing)\(p.tail)\(peek)"
        if key != spriteKey { spriteKey = key; dogLayer.contents = lizardImage(frame, facing: facing, tail: p.tail, peek: peek) }
        // On the wall it's behind the rock and branch; asleep in the bromeliad, behind its leaves; peeking, in front of its hide.
        let z: CGFloat = p.liz?.view == "back" || (p.act == .sleep && p.hide == nil && brain.activity.target == "bromeliad") ? -0.5 : 1
        if dogLayer.zPosition != z { dogLayer.zPosition = z }
        let snoozing = p.emote == "z" && shown
        if zzzLayer.isHidden == snoozing { zzzLayer.isHidden = !snoozing }
        if snoozing { zzzLayer.position = CGPoint(x: r.midX + CGFloat(facing) * 14, y: screenH - (r.minY + 30 * pp)) }
        let emote = snoozing ? "" : (p.emote ?? "")
        if emote != emoteText { emoteText = emote; emoteLayer.string = emote }
        if !emote.isEmpty { emoteLayer.position = CGPoint(x: r.midX + CGFloat(facing) * 18, y: screenH - (r.minY + 18 * pp) + 12) }
        renderLizardHome(p, t: t, body: r)
        CATransaction.commit()
        updateHitTest()
    }

    /// The panel in front of the windows: made the first time it's needed (the lizard, a moth or a droplet on the glass),
    /// put away when nothing is there.
    func showGlass() {
        let g = glassPanel ?? {
            let g = DesktopPanel(frame: screenFrame, onTop: true)
            let view = ClickView(frame: NSRect(origin: .zero, size: screenFrame.size))
            view.wantsLayer = true
            view.onClick = { [weak self] _ in guard let self else { return }; self.brain.poke(env: self.environment()); self.render() }
            g.contentView = view
            glassPanel = g
            return g
        }()
        if !g.isVisible { g.orderFrontRegardless() }   // shown without taking focus
    }

    /// Back behind the windows: the lizard's layers on the desktop panel, the glass panel put away.
    func leaveGlass() {
        let root = panel.contentView!.layer!
        for l in [dogLayer, emoteLayer, zzzLayer] where l.superlayer !== root { root.addSublayer(l) }
        if let g = glassPanel, g.isVisible { g.orderOut(nil); g.ignoresMouseEvents = true }
    }

    /// A layer for a piece of the lizard's home (on the glass panel when `glass`).
    func lizPiece(_ key: String, glass: Bool = false) -> CALayer {
        let l = catLayer(key)
        l.anchorPoint = CGPoint(x: 0.5, y: 0)   // bottom-centre on its spot
        let root = glass ? glassPanel?.contentView?.layer : panel.contentView!.layer!
        if let root, l.superlayer !== root { root.addSublayer(l) }
        return l
    }

    func place(_ l: CALayer, art: String, bottomCentre p: CGPoint, z: CGFloat, opacity: Float = 1) {
        let (img, size) = ObjectSprite.image(id: art, kind: art)
        if l.contents as! CGImage? !== img { l.contents = img; l.bounds = CGRect(origin: .zero, size: size) }
        let pos = CGPoint(x: p.x.rounded(), y: (screenH - p.y).rounded())
        if l.position != pos { l.position = pos }
        if l.zPosition != z { l.zPosition = z }
        if l.opacity != opacity { l.opacity = opacity }
        if l.isHidden { l.isHidden = false }
    }

    func renderLizardHome(_ p: Pose, t: Double, body: CGRect) {
        let s = brain.lizard?.s
        let pp = DogSprite.pointsPerPixel
        for o in brain.objects {
            switch o.kind {
            case .edgeBranch:   // in mid-air from the screen's edge; the dome clipped under it, warming the rock below
                let top = floorY - CGFloat(LizardHome.branchArtTop)
                let (_, bs) = ObjectSprite.image(id: "lizEdgeBranch", kind: "lizEdgeBranch")
                place(lizPiece("branch"), art: "lizEdgeBranch", bottomCentre: CGPoint(x: CGFloat(o.x) + bs.width / 2, y: top + bs.height), z: -0.2)
                let (_, ls) = ObjectSprite.image(id: "lizLampOn", kind: "lizLampOn")
                let lx = CGFloat(o.x + LizardHome.lamp.x), ly = top + CGFloat(LizardHome.lamp.below) - 1 * pp
                place(lizPiece("lamp"), art: p.lamp ? "lizLampOn" : "lizLampOff", bottomCentre: CGPoint(x: lx - 10 * pp + ls.width / 2, y: ly + ls.height), z: -0.1)
            case .rock: place(lizPiece("rock"), art: p.lamp ? "lizRockWarm" : "lizRock", bottomCentre: CGPoint(x: CGFloat(o.x), y: floorY), z: 0)
            case .cork: place(lizPiece("cork"), art: "lizCork", bottomCentre: CGPoint(x: CGFloat(o.x), y: floorY), z: 0)
            case .log: place(lizPiece("log"), art: "lizLog", bottomCentre: CGPoint(x: CGFloat(o.x), y: floorY), z: 0)
            case .bromeliad: place(lizPiece("bromeliad"), art: "lizBromeliad", bottomCentre: CGPoint(x: CGFloat(o.x), y: floorY), z: 0)
            case .foodBowl: place(lizPiece("dish"), art: "lizDish", bottomCentre: CGPoint(x: CGFloat(o.x), y: floorY), z: 0)
            default: break
            }
        }
        // Rumble's silent "to-KAY!"
        if p.bubble && p.liz != .hidden { place(lizPiece("bubble", glass: p.glass), art: "lizBubble", bottomCentre: CGPoint(x: body.midX + CGFloat(p.facing) * 30, y: body.minY + 14 * pp), z: 2) }
        else { hide("bubble") }
        // a water droplet to lick
        if let s, let dx = s.dropX, let dy = s.dropY {
            let glass = s.dropGlass == true
            place(lizPiece("drop", glass: glass), art: brain.activity.act == .drink && brain.activity.remaining < 2 ? "lizDropS" : "lizDropL", bottomCentre: CGPoint(x: CGFloat(dx), y: CGFloat(dy)), z: 0.5)
        } else { hide("drop") }
        // a cricket hopping, or a moth (on the wallpaper, or on the glass)
        if let prey = brain.prey, !prey.caught {
            let moth = prey.kind == .moth
            let glass = moth && s?.preyGlass == true
            let art = moth ? (Int(t * 6) % 2 == 0 ? "lizMoth0" : "lizMoth1") : (prey.h > 1 || Int(t * 3) % 4 == 0 ? "lizCricket1" : "lizCricket0")
            place(lizPiece("prey", glass: glass), art: art, bottomCentre: CGPoint(x: CGFloat(prey.x), y: floorY - CGFloat(prey.h)), z: 0.6)
        } else { hide("prey") }
        // its dropped tail, wiggling on the grass ~10 s, then fading
        if let x = p.droppedX {
            let l = lizPiece("tail")
            let calm = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
            let f: DogSprite.Lizard = !calm && p.droppedSince < 10 && Int(t * 7) % 2 == 0 ? .tailDrop1 : .tailDrop0
            let img = DogSprite.image(f.rawValue, facing: p.facing)
            if l.contents as! CGImage? !== img { l.contents = img; l.bounds = CGRect(origin: .zero, size: DogSprite.size) }
            l.anchorPoint = CGPoint(x: 0.5, y: 0)
            let pos = CGPoint(x: CGFloat(x).rounded(), y: (screenH - floorY - DogSprite.footRows * pp).rounded())
            if l.position != pos { l.position = pos }
            l.zPosition = 0.9
            let fade = Float(max(0, min(1, (12 - p.droppedSince) / 2)))
            if l.opacity != fade { l.opacity = fade }
            if l.isHidden { l.isHidden = false }
        } else { hide("tail") }
    }

    // MARK: - Debug

    /// LC_DEMO: the lizard tour's steps — basking, the branch, up the wall, onto the glass, a hunt, a droplet, a head bob,
    /// a click, shedding, the tail drop and the regrowing stub.
    func lizardTour(_ step: Int) {
        let e = environment()
        switch step {
        case 0: test(.bask, "rock")
        case 1: test(.climb, "branch")
        case 2: test(.climb, "wall")
        case 3: test(.climb, "glass")
        case 4: test(.hunt)
        case 5: test(.drink, "drop")
        case 6: test(.bob)
        case 7: brain.withLizard { $0.s.bond = 0.9 }; brain.poke(env: e)   // tame: a look and an air lick
        case 8: brain.withLizard { $0.debugShed() }; test(.idle)
        case 9: brain.withLizard { $0.debugDropTail(env: e) }
        case 10: brain.withLizard { $0.debugStub() }; test(.wander)
        default: test(.sleep, "cork")
        }
        render()
    }
}
