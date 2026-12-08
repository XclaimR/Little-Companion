import AppKit
import PetCore
import QuartzCore

/// A cat on the desktop: its frames, its tree (the cubby front drawn over it inside, the feather wand swinging),
/// today's box in front of and behind it, its bowls and toys. Idle loops (a tail curl, a slow blink, the tail poking out
/// of the box) play in short bouts: every change on screen costs the window server, so most of the time nothing moves.
extension World {
    var catTreeX: CGFloat { CGFloat(brain.objects.first { $0.kind == .catTree }?.x ?? Double(minX)) }
    var catName: String { DogSprite.dog.prefix(1).uppercased() + DogSprite.dog.dropFirst() }

    func catInterval(_ p: Pose, else base: TimeInterval) -> TimeInterval {
        if p.jump != nil || brain.flight != nil || brain.toss != nil || p.landed != nil { return 1.0 / 30 }   // leaps, falls, a toy knocked off
        if brain.prey != nil || p.purr || p.act == .stalk || brain.objects.contains(where: { $0.vx != nil }) { return 1.0 / 20 }
        if p.wobble || brain.perch?.hasPrefix("w:") == true { return 1.0 / 15 }   // on a window that may be dragged
        let t = CACurrentMediaTime()
        switch p.cat {
        case .knead?, .scratch?, .flick?, .greet?, .eat?, .drink?, .groom?, .swish?, .frontBlink?, .swat?, .bellySwat?: return 1.0 / 10
        case .curl?: if t.truncatingRemainder(dividingBy: 9) < 2.9 { return 1.0 / 10 }   // only while a tail curl plays (see catFrame)
        case .front?: if t.truncatingRemainder(dividingBy: 8) < 2.0 { return 1.0 / 10 }  // ...or a slow blink
        default: break
        }
        if p.boxMoment == .tail || brain.cat.map({ $0.s.time - ($0.s.wandAt ?? -1e9) < 1.6 }) == true { return 1.0 / 8 }
        return base
    }

    func catFrame(_ p: Pose, _ t: Double) -> DogSprite.Cat {
        let two = { (a: DogSprite.Cat, b: DogSprite.Cat, hz: Double) in Int(t * hz) % 2 == 0 ? a : b }
        switch p.cat ?? .stand {
        case .stand: return .stand
        case .walk: return Int(p.x / 10) % 2 == 0 ? .walkA : .walkB
        case .run: return Int(p.x / 16) % 2 == 0 ? .runA : .runB
        case .sit: return .sit
        case .loaf: return .loaf
        case .sleep: return .sleep
        case .crouch: return .crouch
        case .stretch: return .stretch
        case .knead: return two(.knead1, .knead2, 3)
        case .groom: return t.truncatingRemainder(dividingBy: 3) < 2 ? .groom : .sit   // licks a paw, looks up
        case .belly: return .belly
        case .bellySwat: return .bellySwat
        case .scratch: return two(.scratch1, .scratch2, 4)
        case .puff: return .puff
        case .flick: return two(.flick1, .flick2, 5)
        case .leap: return .leap
        case .pounce: return .pounce
        case .climb: return .climb
        case .hang: return .hang
        case .fall: return .fall
        case .twist: return .belly   // twisting round in the air
        case .splat: return .splat
        case .swat: return .swat
        case .cup: return .cup
        case .snub: return .snub
        case .front: return slowBlink(t.truncatingRemainder(dividingBy: 8))   // now and then a slow blink at you
        case .frontBlink: return slowBlink(t.truncatingRemainder(dividingBy: 2.4))
        case .curl:   // the tail tip lifts and settles, in a bout every few seconds
            return t.truncatingRemainder(dividingBy: 9) < 2.7 ? [DogSprite.Cat.curl1, .curl2, .curl3, .curl2][Int(t / 0.45) % 4] : .curl1
        case .swish: return [DogSprite.Cat.swish1, .swish2, .swish3, .swish2][Int(t / 0.35) % 4]
        case .greet: return two(.greet1, .greet2, 6)
        case .eat: return two(.eatA, .eatB, 2.4 * p.pace)
        case .drink: return two(.drinkA, .drinkB, 4 * p.pace)
        case .alert: return .alert
        case .peek: return .peek
        case .carry:
            let crinkle = brain.objects.first { $0.id == p.carrying }?.kind == .crinkle
            return Int(p.x / 10) % 2 == 0 ? (crinkle ? .carryCrinkleA : .carryYarnA) : (crinkle ? .carryCrinkleB : .carryYarnB)
        }
    }

    /// `k` seconds into a slow blink: open, half, shut a moment, half, open (open again from 1.8 s on).
    func slowBlink(_ k: Double) -> DogSprite.Cat {
        k < 0.6 ? .front : k < 0.9 ? .frontBlink : k < 1.5 ? .frontShut : k < 1.8 ? .frontBlink : .front
    }

    func renderCat(_ p: Pose) {
        let t = CACurrentMediaTime()
        let box = brain.cat?.s.box
        var feetX = CGFloat(p.x), feetY = CGFloat(p.y ?? Double(floorY)), facing = p.facing
        if let m = p.boxMoment, let box {   // in its box: sunk in so just the moment shows over the rim (offsets from tools/art/cat_home.py)
            if m == .tipped { facing = 1 }
            else if m != .tail && m != .squeezed, let lx = p.lookX { facing = lx >= box.x ? 1 : -1 }   // its eyes follow you
            let (dx, up): (CGFloat, CGFloat) = switch m {
            case .peek: (-4, 4); case .paws: (-4, 6); case .popUp: (-4, 15); case .squeezed: (1, 2); case .tipped: (-1, 3); case .tail: (0, 0)
            }
            feetX = CGFloat(box.x) + dx * CGFloat(facing) * pp; feetY = floorY - up * pp
        }
        let lift = p.jump.map { CGFloat(4 * $0 * (1 - $0) * p.jumpHeight) } ?? 0
        var jitter: CGFloat = 0
        if p.purr && t.truncatingRemainder(dividingBy: 2) < 0.5 { jitter = Int(t * 14) % 2 == 0 ? 0 : 0.5 }   // a silent prrr: a tiny shiver, in bursts
        if p.wobble && p.act == .stalk { jitter = Int(t * 8) % 2 == 0 ? -1 : 1 }                              // the rump wiggle
        let size = DogSprite.size
        let r = CGRect(x: feetX + jitter - size.width / 2, y: feetY - size.height + DogSprite.footRows * pp - lift, width: size.width, height: size.height)
        lastPose = p; lastRect = r
        var frame = catFrame(p, t)
        if t < blinkUntil { frame = frame == .stand ? .standBlink : frame == .sit ? .blink : frame == .front ? .frontBlink : frame }
        frameIndex = frame.rawValue
        let origin = CGPoint(x: r.minX.rounded(), y: (screenH - r.maxY).rounded())

        CATransaction.begin()
        CATransaction.setDisableActions(true)
        if dogLayer.isHidden { dogLayer.isHidden = false }
        if origin != dogOrigin { dogOrigin = origin; dogLayer.position = origin }
        let key = "\(frameIndex)\(facing)"
        if key != spriteKey { spriteKey = key; dogLayer.contents = DogSprite.image(frameIndex, facing: CGFloat(facing)) }
        let rawEmote = p.emote ?? ""
        let snoozing = rawEmote == "z"
        if zzzLayer.isHidden == snoozing { zzzLayer.isHidden = !snoozing }
        if snoozing {
            zzzLayer.position = p.boxMoment == .tail && box != nil ? CGPoint(x: CGFloat(box!.x) - 8 * pp, y: screenH - (floorY - 26 * pp))
                                                                   : CGPoint(x: r.midX + CGFloat(facing) * 16, y: screenH - (r.minY + 22 * pp))
        }
        let emote = snoozing ? "" : rawEmote
        if emote != emoteText { emoteText = emote; emoteLayer.string = emote }
        if !emote.isEmpty { emoteLayer.position = CGPoint(x: r.midX + CGFloat(facing) * 10, y: screenH - (r.minY + 5 * pp) + 12) }
        renderCatHome(p, t: t, feet: CGPoint(x: feetX, y: feetY))
        renderPrey(t: t)
        CATransaction.commit()
        updateHitTest()
    }

    /// A layer for one piece of the cat's home, made the first time it's needed.
    func catLayer(_ key: String, anchor: CGPoint = .zero) -> CALayer {
        if let l = catLayers[key] { return l }
        let l = CALayer()
        l.anchorPoint = anchor; l.magnificationFilter = .nearest
        panel.contentView!.layer!.addSublayer(l)
        catLayers[key] = l
        return l
    }

    func show(_ l: CALayer, art: String, at pos: CGPoint, z: CGFloat) {
        let (img, size) = ObjectSprite.image(id: art, kind: art)
        if l.contents as! CGImage? !== img { l.contents = img; l.bounds = CGRect(origin: .zero, size: size) }
        let p = CGPoint(x: pos.x.rounded(), y: pos.y.rounded())
        if l.position != p { l.position = p }
        if l.zPosition != z { l.zPosition = z }
        if l.isHidden { l.isHidden = false }
    }

    func hide(_ key: String) { if let l = catLayers[key], !l.isHidden { l.isHidden = true } }

    func renderCatHome(_ p: Pose, t: Double, feet: CGPoint) {
        let cs = brain.cat?.s
        let root = panel.contentView!.layer!
        let ids = Set(brain.objects.map(\.id))
        for (id, l) in objectLayers where !ids.contains(id) { l.removeFromSuperlayer(); objectLayers[id] = nil }
        let food = brain.foodLeft
        let boxStyle = cs?.box?.style ?? .big
        for o in brain.objects {
            let art: String = switch o.kind {
            case .catTree: "catTree"
            case .foodBowl: food > 0.66 ? "catBowl" : food > 0.2 ? "catBowlHalf" : "catBowlEmpty"
            case .waterBowl: "catWater"
            case .yarn: ["yarn", "yarn1", "yarn2"][Int(o.x / (Double.pi * 15 / 3)) % 3]   // turns as it rolls (15 pt across)
            case .crinkle: (o.vx != nil && Int(t * 6) % 2 == 0) || (t + o.x / 50).truncatingRemainder(dividingBy: 5) < 0.2 ? "crinkle1" : "crinkle"   // a glint now and then
            case .box: boxStyle == .small ? "boxSmallBack" : boxStyle == .tipped ? "boxTipped" : "boxBack"
            default: o.kind.rawValue
            }
            let l = objectLayers[o.id] ?? {
                let l = CALayer(); l.anchorPoint = .zero; l.magnificationFilter = .nearest
                root.addSublayer(l); objectLayers[o.id] = l
                return l
            }()
            let (img, size) = ObjectSprite.image(id: art, kind: art)
            if objectArt[o.id] != art { objectArt[o.id] = art; l.contents = img; l.bounds = CGRect(origin: .zero, size: size) }
            let held = o.id == p.carrying   // drawn into its carry frames
            if l.isHidden != held { l.isHidden = held }
            var bottom = CGFloat(o.y ?? Double(floorY))
            if let toss = brain.toss, toss.id == o.id { bottom = CGFloat(toss.y(brain.time - toss.at, floorY: Double(floorY))) }   // knocked off: falling, bouncing
            let pos = CGPoint(x: (CGFloat(o.x) - size.width / 2).rounded(), y: (screenH - bottom).rounded())
            if l.position != pos { l.position = pos }
            let z: CGFloat = o.kind == .catTree ? -1 : o.kind == .box ? -0.5 : 0
            if l.zPosition != z { l.zPosition = z }
            let fading = cs?.fadeIn == o.id ? Float(min(1, max(0, (brain.time - (cs?.fadeAt ?? 0)) / 0.6))) : 1   // a toy appearing up high
            if l.opacity != fading { l.opacity = fading }
        }
        // the tree's cubby front: over the cat while it's inside, so it shows only through the round hole
        if let tree = brain.objects.first(where: { $0.kind == .catTree }), let l = objectLayers[tree.id] {
            show(catLayer("cubby"), art: "catCubbyFront", at: l.position, z: p.inKennel ? 1.5 : -0.95)
            // the feather wand, swinging after a swat
            let since = brain.time - (cs?.wandAt ?? -1e9)
            let art = since < 1.6 ? (Int(since * 4) % 2 == 0 ? "wandA" : "wandC") : "wandB"
            show(catLayer("wand", anchor: CGPoint(x: 0.5, y: 1)), art: art, at: CGPoint(x: catTreeX + CGFloat(CatTree.wand.dx), y: screenH - floorY + CGFloat(CatTree.wand.top)), z: -0.9)
        }
        // the box's front wall (in front of a cat inside it), the tail poking out, paws over the rim
        if let box = cs?.box, let back = objectLayers["box"] {
            let front = boxStyle == .small ? "boxSmallFront" : boxStyle == .tipped ? "boxTippedFront" : "boxFront"
            show(catLayer("boxFront"), art: front, at: back.position, z: p.boxMoment != nil ? 1.5 : -0.4)
            let bx = CGFloat(box.x)
            if p.boxMoment == .tail {
                let wiggling = t.truncatingRemainder(dividingBy: 3) < 1.2
                show(catLayer("tail"), art: "tail\(catName)" + (wiggling && Int(t / 0.4) % 2 == 1 ? "B" : "A"), at: CGPoint(x: bx - 8 * pp, y: screenH - (floorY - 21 * pp)), z: 1.2)
            } else { hide("tail") }
            if p.boxMoment == .paws { show(catLayer("paws"), art: "paws\(catName)", at: CGPoint(x: bx - 4 * pp, y: screenH - (floorY - 20 * pp)), z: 1.6) } else { hide("paws") }
        } else { hide("boxFront"); hide("tail"); hide("paws") }
        // a yarn ball's strand trailing behind it while it rolls
        if let yarn = brain.objects.first(where: { $0.kind == .yarn }), let v = yarn.vx, yarn.y == nil {
            let (_, ys) = ObjectSprite.image(id: "yarn", kind: "yarn"), (_, ts) = ObjectSprite.image(id: "yarnTrail", kind: "yarnTrail")
            let x = v > 0 ? CGFloat(yarn.x) - ys.width / 2 - ts.width + 3 : CGFloat(yarn.x) + ys.width / 2 - 3
            show(catLayer("trail"), art: "yarnTrail", at: CGPoint(x: x, y: screenH - floorY), z: -0.1)
        } else { hide("trail") }
        // a puff of dust where it landed after a fall
        if let l = p.landed, l < 0.7 {
            let (_, ds) = ObjectSprite.image(id: "dustA", kind: "dustA")
            show(catLayer("dust"), art: l < 0.35 ? "dustA" : "dustB", at: CGPoint(x: feet.x - ds.width / 2, y: screenH - floorY), z: 1.1)
        } else { hide("dust") }
    }

    // MARK: - Debug menu

    func testCatOnWindow() { let e = environment(); brain.withCat { $0.debugCatOnWindow(env: e) }; render() }
    /// LC_DEMO: the cat tour's steps, about 20 s apart — the post, the wand, kneading, the three boxes, asleep in one,
    /// a butterfly, yarn, a toy carried up high, zoomies, a meal, grooming, two clicks, a snub, the cubby, a fall off a window.
    func catTour(_ step: Int) {
        switch step {
        case 0: test(.scratch)
        case 1: test(.play, "wand")
        case 2: test(.knead, "top")
        case 3: testBox(.big)
        case 4: testBox(.small)
        case 5: testBox(.tipped)
        case 6: test(.sleep, "box")
        case 7: test(.hunt)
        case 8: test(.play, "yarn")
        case 9: test(.carry, "crinkle")
        case 10: test(.zoomies)
        case 11: test(.eat, "food")
        case 12: test(.groom)
        case 13, 14: if step == 13 { petContent() }; brain.poke(env: environment()); render()   // a slow blink or a belly roll, then a swat
        case 15: test(.snub)
        case 16: test(.sleep, "cubby")
        case 17: testCatOnWindow()
        case 18: testWindowClosed()
        default: test(.climb)
        }
    }

    /// Tour: a fed, rested cat that likes you, so a click gets a slow blink or a belly roll.
    func petContent() { brain.withCat { $0.s.bond = 0.9; $0.s.needs.hunger = 0; $0.s.needs.thirst = 0; $0.s.needs.tiredness = 0.1; $0.s.needs.boredom = 0 } }
    func testBox(_ style: CatBox.Style) { let e = environment(); brain.withCat { $0.debugBox(style, env: e) }; render() }
}
