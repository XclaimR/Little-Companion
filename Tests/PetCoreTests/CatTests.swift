import Foundation
import Testing
@testable import PetCore

private func env(_ wins: [Win] = [], hour: Double = 11, cursor: (Double, Double)? = nil, idle: Double = 0, calm: Bool = false) -> Environment {
    var e = Environment(minX: 40, maxX: 1400, hour: hour, userIdle: idle, cursorX: cursor?.0, reduceMotion: calm)
    e.floorY = 830; e.topY = 25; e.windows = wins; e.cursorY = cursor?.1
    return e
}
/// A short window standing on the floor by the tree (a stepping stone), and a tall one out of reach.
private let low = Win(id: 2, box: Box(x: 150, y: 710, w: 400, h: 120))
private let tall = Win(id: 5, box: Box(x: 700, y: 200, w: 500, h: 300))

private func cat(_ name: String = "miso", seed: UInt64 = 3) -> CatBrain {
    var b = CatBrain(seed: seed)
    b.s.objects = catHome(minX: 40, maxX: 1400)
    b.adoptCat(name)
    b.s.nextBoxAt = 1e12   // no box unless a test asks for one
    b.s.x = 600; b.s.perch = "floor"
    b.s.activity = Activity(act: .idle, target: nil, destX: nil, remaining: 600, started: 0)
    b.s.nextInterruptCheck = 1e9
    return b
}

/// A cat sitting on `w`'s top edge.
private func onWindow(_ w: Win, _ name: String = "miso") -> CatBrain {
    var b = cat(name)
    b.s.perch = "w:\(w.id)"; b.s.perchDX = 250; b.s.x = w.box.x + 250; b.s.y = w.box.y
    return b
}

@Test(arguments: [1, 2, 3, 4] as [UInt64])
func aCatsDayHoldsInvariants(seed: UInt64) {
    let r = simulateCat(seed: seed, name: ["miso", "inky", "clover", "earl"][Int(seed) % 4], hours: 24)
    #expect(r.failures.isEmpty, "\(r.failures.prefix(5))")
    #expect(r.windowVisits > 0 && r.jumps > 0)
}

@Test func underReduceMotionItOnlyStepsUpAndDownItsTree() {
    let r = simulateCat(seed: 5, name: "inky", hours: 24, reduceMotion: true)
    #expect(r.failures.isEmpty, "\(r.failures.prefix(5))")   // includes: no leaps, never onto a window
    #expect(r.windowVisits == 0 && r.jumps == 0 && (r.actTime[.zoomies] ?? 0) == 0)
}

@Test func itReachesHighPlacesOnlyByCatSizedLeaps() {
    let b = cat()
    #expect(b.catRoute(to: "top", env()) == ["roof", "top"])            // two hops up its tree
    #expect(b.catRoute(to: "w:2", env([low]))?.last == "w:2")           // the low window, off the tree's roof
    #expect(b.catRoute(to: "w:5", env([low, tall])) == nil)             // the tall one is out of reach
    var up = onWindow(tall)
    #expect(up.catRoute(to: "floor", env([tall])) == nil)              // 630 pt down: too far to jump
    up.catGetDown(env([tall]))
    #expect(up.s.flight?.kind == .climb && up.pose.cat == .climb)      // so it climbs down the side edge
}

@Test func outOfReachItSitsBelowStaringUpThenGivesUp() {
    var b = cat("inky", seed: 9)
    var e = env([tall])
    e.windows = [tall]
    var stared = false
    for _ in 0..<40 {   // it picks a high spot at random: the tree's top, or the tall window it can't reach
        b.debugStart(.climb, target: nil, env: e)
        if b.s.activity.phase == "stare" { stared = true; break }
    }
    #expect(stared)
    for _ in 0..<(30 * 5) { b.update(dt: 0.2, env: e); if b.s.activity.phase != "stare" { break } }
    #expect(b.s.activity.phase != "stare" && b.s.perch != "w:5")
}

@Test func whenItsWindowClosesItFallsAndLandsOnItsFeetOrSplats() {
    var graceful = onWindow(low), clumsy = onWindow(low)
    graceful.s.personality.clumsiness = 0.05
    clumsy.s.personality.clumsiness = 0.99
    var looks: [CatLook] = [], splats = 0, smug = false
    for b in [graceful, clumsy] {
        var b = b
        b.s.perchDX = 250; b.s.y = 400; b.s.x = 400
        b.s.perch = "w:9"
        let high = Win(id: 9, box: Box(x: 150, y: 400, w: 600, h: 300))
        b.update(dt: 0.1, env: env([high]))
        b.update(dt: 0.1, env: env([]))   // closed (or minimised): the ground goes
        #expect(b.s.flight?.kind == .fall)
        for _ in 0..<60 {
            b.update(dt: 0.05, env: env([]))
            if let c = b.pose.cat, looks.last != c { looks.append(c) }
            if b.s.splat == true { splats += 1 }
        }
        #expect(b.s.perch == "floor" && b.s.y == 830)
        for _ in 0..<40 {
            b.update(dt: 0.1, env: env([]))
            if b.s.personality.clumsy < 0.5 && b.s.activity.act == .groom && b.s.activity.phase == "smug" { smug = true }   // meant to do that
        }
    }
    #expect(looks.contains(.twist) && looks.contains(.splat) && splats > 0 && smug)
}

@Test func onADraggedWindowItCrouchesAndHoldsOnButGrumpyCatsHopOff() {
    for (name, holds) in [("earl", true), ("clover", false)] {
        var b = onWindow(low, name)
        var w = Win(id: 2, box: Box(x: 150, y: 600, w: 400, h: 230))
        b.s.y = 600
        b.update(dt: 0.1, env: env([w]))
        for _ in 0..<15 { w.box.x += 4; b.update(dt: 0.1, env: env([w])) }
        if holds { #expect(b.s.perch == "w:2" && b.pose.cat == .crouch) } else { #expect(b.s.perch != "w:2") }
    }
}

@Test func theBoxMoments() {
    for (style, moment) in [(CatBox.Style.big, BoxMoment.peek), (.small, .squeezed), (.tipped, .tipped)] {
        var b = cat()
        let e = env()
        b.debugBox(style, env: e)
        #expect(b.s.objects.contains { $0.kind == .box })
        for _ in 0..<300 { b.update(dt: 0.1, env: e); if b.s.perch == "box" && b.s.flight == nil { break } }
        #expect(b.s.perch == "box" && b.s.activity.act == .box)
        b.update(dt: 0.1, env: e)
        #expect(b.pose.boxMoment == moment || (style == .big && b.pose.boxMoment == .paws))
        if style == .big {   // you move nearby: up it pops
            let bx = b.s.box!.x
            b.s.nextRoll = 0
            b.update(dt: 0.1, env: env(cursor: (bx + 60, 780)))
            b.update(dt: 0.1, env: env(cursor: (bx + 70, 785)))
            #expect(b.pose.boxMoment == .popUp)
            // asleep in it: only the tail pokes out
            b.debugStart(.sleep, target: "box", env: e)
            b.update(dt: 0.1, env: e)
            #expect(b.pose.boxMoment == .tail && b.pose.cat == .sleep)
        }
    }
}

@Test func itStalksASlowCursorAndPouncesShortButNeverChasesItAcross() {
    var b = cat("inky")
    b.s.needs = Needs(hunger: 0, thirst: 0, tiredness: 0, boredom: 0.5)
    var stalked = false, pounced = false, minGap = 1e9
    var cx = 690.0
    for i in 0..<600 {   // the cursor creeps along just above the floor, slowly
        cx += 0.6
        b.update(dt: 0.1, env: env(cursor: (cx, 800)))
        if b.s.activity.act == .stalk {
            stalked = true
            if b.s.activity.phase == "pounce" { pounced = true; minGap = min(minGap, abs(b.s.x - cx)) }
        }
        if i == 599 { break }
    }
    #expect(stalked && pounced && minGap >= 15)   // lands just short
    // the cursor stops: it gives up
    let still = b.s.x + 120
    b.debugStart(.stalk, target: nil, env: env(cursor: (still, 800)))
    for _ in 0..<30 { b.update(dt: 0.1, env: env(cursor: (still, 800))) }
    #expect(b.s.activity.act != .stalk)
    // the cursor races away: it doesn't follow
    b.debugStart(.stalk, target: nil, env: env(cursor: (b.s.x + 120, 800)))
    var far = b.s.x + 120
    for _ in 0..<30 { far += 40; b.update(dt: 0.1, env: env(cursor: (min(far, 1390), 800))) }
    #expect(b.s.activity.act != .stalk)
}

@Test func affectionIsEarnedOverDaysAndMisoWarmsUpFasterThanClover() {
    var miso = cat("miso"), clover = cat("clover")
    for _ in 0..<(3 * 3600) {   // three hours of you working nearby
        miso.updateBond(1, env(cursor: (miso.s.x + 100, 700)))
        clover.updateBond(1, env(cursor: (clover.s.x + 100, 700)))
    }
    #expect((miso.s.bond ?? 0) > (clover.s.bond ?? 0) * 2.5 && (miso.s.bond ?? 0) < 0.6)   // days, not hours
    let before = miso.s.bond!
    for _ in 0..<(2 * 86400 / 60) { miso.updateBond(60, env(idle: 4000)) }   // away two days
    #expect(miso.s.bond! < before && miso.s.bond! >= 0.4 * before - 1e-9)   // fades, never below its floor
}

@Test func afterALongAbsenceItSnubsYouThenForgives() {
    var b = cat("earl")
    b.resume(afterOffline: 13 * 3600)
    b.s.needs.tiredness = 0.1
    b.s.lastIdle = 3600
    b.update(dt: 0.2, env: env(cursor: (300, 500), idle: 0))
    #expect(b.s.activity.act == .snub && b.pose.cat == .snub)
    b.poke(env: env())
    #expect(b.s.activity.act == .snub)   // still cross: a tail flick
    for _ in 0..<(80 * 5) { b.update(dt: 0.2, env: env(cursor: (300, 500))) }
    #expect(b.s.activity.act != .snub)
}

@Test func clicksAContentCatBlinksOrRollsOverAndASleepingOneOpensAnEye() {
    var asleep = cat()
    asleep.s.activity = Activity(act: .sleep, target: nil, destX: nil, remaining: 600, started: 0)
    asleep.poke(env: env())
    #expect(asleep.s.activity.act == .sleep && asleep.pose.cat == .peek)
    var content = cat("earl")
    content.s.bond = 0.9
    content.s.needs = Needs(hunger: 0, thirst: 0, tiredness: 0, boredom: 0)
    var looks = Set<CatLook>()
    for _ in 0..<30 {
        content.s.activity = Activity(act: .idle, target: nil, destX: nil, remaining: 60, started: content.s.time)
        content.poke(env: env())
        if let c = content.pose.cat { looks.insert(c) }
        if content.s.activity.phase == "belly" { content.poke(env: env()); if let c = content.pose.cat { looks.insert(c) } }
    }
    #expect(looks.contains(.frontBlink) && looks.contains(.belly) && looks.contains(.bellySwat))
    var grumpy = cat("clover")
    grumpy.s.bond = 0.05
    grumpy.s.needs = Needs(hunger: 0.9, thirst: 0.9, tiredness: 0.5, boredom: 0.9)
    grumpy.poke(env: env())
    #expect(grumpy.pose.cat == .flick)
}

@Test func itCarriesAToyUpHighAndKnocksItOff() {
    var b = cat("inky", seed: 4)
    let e = env([low])
    b.s.objects[b.s.objects.firstIndex { $0.id == "crinkle" }!].x = 300
    b.debugStart(.carry, target: "crinkle", env: e)
    var wentUp = false, tossed = false, bounced = false, lastY: Double? = nil, fell = false
    for _ in 0..<3000 {
        b.update(dt: 0.05, env: e)
        if b.s.perch == "w:2" && b.s.carrying == nil && b.s.objects.first(where: { $0.id == "crinkle" })?.y != nil { wentUp = true }
        if let t = b.s.toss {
            tossed = true
            let y = t.y(b.s.time - t.at, floorY: e.floorY)
            if let ly = lastY { if y > ly + 0.5 { fell = true } else if fell && y < ly - 0.5 { bounced = true } }
            lastY = y
        }
        if tossed && b.s.toss == nil && b.s.activity.act != .carry { break }
    }
    #expect(wentUp && tossed && bounced)
    #expect(b.s.objects.first { $0.id == "crinkle" }?.y == nil)   // back on the floor
}

@Test func itHuntsButterfliesMostlyMissingAndLetsCatchesGo() {
    var caught = 0, flewOff = 0
    for seed in 1...12 as ClosedRange<UInt64> {
        var b = cat("inky", seed: seed)
        b.debugStart(.hunt, target: nil, env: env())
        var cupped = false
        for _ in 0..<(60 * 10) {
            b.update(dt: 0.1, env: env())
            if b.s.activity.act == .hunt && b.s.activity.phase == "cup" { cupped = true }
            if b.s.prey == nil { flewOff += 1; break }
        }
        if cupped { caught += 1 }
        #expect(b.s.prey == nil || b.s.prey?.caught == false)   // never kept
    }
    #expect(caught > 0 && caught < 12 && flewOff == 12)
}

@Test func aCatRoundTripsThroughJSON() throws {
    var b = cat("clover")
    b.debugBox(.tipped, env: env())
    for _ in 0..<50 { b.update(dt: 0.2, env: env([low])) }
    let data = try JSONEncoder().encode(b.s)
    let back = try JSONDecoder().decode(CatState.self, from: data)
    #expect(back == b.s && back.species == .cat && back.name == "clover")
}

@Test func theFourCatsLiveDifferently() {
    func total(_ name: String, _ f: (SimReport) -> Double) -> Double { (1...4 as ClosedRange<UInt64>).map { f(simulateCat(seed: $0 * 7, name: name, hours: 24)) }.reduce(0, +) }
    #expect(total("inky") { Double($0.windowVisits) + ($0.actTime[.zoomies] ?? 0) / 10 } > total("clover") { Double($0.windowVisits) + ($0.actTime[.zoomies] ?? 0) / 10 })
    #expect(total("miso") { Double($0.interactions["eat:food"] ?? 0) } > total("clover") { Double($0.interactions["eat:food"] ?? 0) })
}

/// On its way down to its bowl, its window is dragged up out of jumping range: it gives up, it doesn't eat up there.
@Test func whenItsWayDownGoesItNeverEatsOnTheWindow() {
    var b = onWindow(low)
    var w = low
    b.debugStart(.eat, target: "food", env: env([w]))
    #expect(b.s.route == ["floor"])
    var ateUpThere = false
    for i in 0..<300 {
        if i == 2 { w.box.y = 300 }   // dragged up: now 530 pt above the floor
        b.update(dt: 0.1, env: env([w]))
        if b.s.activity.act == .eat && b.s.activity.destX == nil && b.s.perch == "w:2" { ateUpThere = true }
    }
    #expect(!ateUpThere)
}

/// Interrupted while carrying a toy on a window top: the toy falls from there (no jump to the floor).
@Test func aToyItWasCarryingFallsWhenItsInterrupted() {
    var b = onWindow(low, "inky")
    b.s.activity = Activity(act: .carry, target: "crinkle", destX: nil, remaining: 5, started: 0)
    b.s.activity.phase = "up"; b.s.carrying = "crinkle"
    b.update(dt: 0.1, env: env([low]))
    b.poke(env: env([low]))
    #expect(b.s.carrying == nil && b.s.toss?.id == "crinkle" && (b.s.toss?.y0 ?? 830) < 830)
}
