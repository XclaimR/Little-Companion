import Foundation
import Testing
@testable import PetCore

private func env(_ wins: [Win] = [], hour: Double = 11, cursor: (Double, Double)? = nil, idle: Double = 0, calm: Bool = false, busy: Bool = false) -> Environment {
    var e = Environment(minX: 40, maxX: 1400, hour: hour, userIdle: idle, cursorX: cursor?.0, reduceMotion: calm)
    e.floorY = 830; e.topY = 25; e.windows = wins; e.cursorY = cursor?.1; e.busyHands = busy
    return e
}
/// Your editor (in front) and a browser behind it.
private let editor = Win(id: 1, box: Box(x: 500, y: 120, w: 700, h: 600))
private let browser = Win(id: 2, box: Box(x: 300, y: 60, w: 900, h: 720))

private func lizard(_ name: String = "zest", seed: UInt64 = 3) -> LizardBrain {
    var b = LizardBrain(seed: seed)
    b.s.objects = lizardHome(minX: 40, maxX: 1400)
    b.adoptLizard(name)
    b.s.x = 1300
    b.s.activity = Activity(act: .idle, target: nil, destX: nil, remaining: 600, started: 0)
    b.s.nextInterruptCheck = 1e9
    b.s.needs = Needs(hunger: 0.1, thirst: 0.1, tiredness: 0.1, boredom: 0.1)
    return b
}

/// Runs it until `until` holds (or `secs` pass).
private func run(_ b: inout LizardBrain, _ e: Environment, secs: Double, dt: Double = 0.1, until: (LizardBrain) -> Bool = { _ in false }) {
    var t = 0.0
    while t < secs { b.update(dt: dt, env: e); t += dt; if until(b) { return } }
}

@Test(arguments: [1, 2, 3, 4, 5] as [UInt64])
func aLizardsDayHoldsInvariants(seed: UInt64) {
    let name = ["zest", "rumble", "gremlin", "disco", "duchess"][Int(seed - 1)]
    let r = simulateLizard(seed: seed, name: name, hours: 24)
    #expect(r.failures.isEmpty, "\(name): \(r.failures.prefix(5))")   // includes the glass rules, day/night sleep, wall↔glass only via the grass, never a jump
    #expect(r.windowVisits > 0 && r.flights > 0)
}

@Test func underReduceMotionItNeverDashes() {
    let r = simulateLizard(seed: 6, name: "disco", hours: 24, reduceMotion: true)
    #expect(r.failures.isEmpty, "\(r.failures.prefix(5))")
}

@Test func wallAndGlassMeetOnlyThroughTheGrass() {
    var b = lizard()
    b.s.surface = "wall"; b.s.x = 300; b.s.y = 500; b.s.heading = 0
    let legs = b.path(to: Leg("glass", 250, 600), env())
    #expect(legs.map(\.surface) == ["wall", "grass", "grass", "glass", "glass"])   // down the wall, along the grass, up the glass
    var up = lizard()
    let branch = up.path(to: Leg("branch", 60, 830 - LizardHome.branchH), env())
    #expect(branch.map(\.surface) == ["grass", "wall", "wall", "wall", "branch", "branch"])   // the branch by way of the wallpaper...
    let rock = up.s.objects.first { $0.kind == .rock }!.x
    #expect(branch.filter { $0.surface == "wall" && $0.y > 830 - LizardHome.branchH }.allSatisfy { $0.x > rock + LizardHome.rockHalf })   // ...up beside the rock, never through it or the dome
    #expect(branch[3].y == branch[2].y && branch[4].x == branch[3].x)   // and sideways onto the branch's tip
}

@Test func onTheGlassItKeepsOffWindowsAndNeverCoversTheFrontOne() {
    let e = env([editor, browser])
    #expect(LizardBrain.glassOK(1300, 500, e))      // clear of both
    #expect(!LizardBrain.glassOK(600, 500, e))      // over the editor, your front window
    #expect(!LizardBrain.glassOK(1201, 500, e))     // its body just over the editor's edge: the front one, never
    #expect(LizardBrain.glassOK(289, 500, e))       // a sliver over the browser behind (≤ 15%)
    #expect(!LizardBrain.glassOK(310, 500, e))      // more than that
    #expect(!LizardBrain.glassOK(1300, 500, env([editor], busy: true)))   // and never while you type
    var b = lizard()
    for _ in 0..<30 { if let (x, y) = b.glassSpot(e) { #expect(LizardBrain.glassColumnOK(x, y, e)) } }
}

@Test func itGetsOffTheGlassWhenAWindowComesOrYouGetBusy() {
    var b = lizard()
    b.s.surface = "glass"; b.s.x = 1300; b.s.y = 500; b.s.heading = 0
    let moved = Win(id: 1, box: Box(x: 1100, y: 120, w: 700, h: 600))   // you dragged your editor under it
    run(&b, env([moved]), secs: 10, until: { $0.s.surface == nil })
    #expect(b.s.surface == nil)                       // off the glass (a step aside wasn't enough: it ran down)
    var c = lizard()
    c.s.surface = "glass"; c.s.x = 1300; c.s.y = 500; c.s.heading = 0
    run(&c, env(busy: true), secs: 10, until: { $0.s.surface == nil })
    #expect(c.s.surface == nil)
}

/// The furthest the middle of its body moves in one tick, all the way to where it's going.
private func biggestStep(_ b: inout LizardBrain, _ e: Environment, secs: Double) -> Double {
    func mid(_ p: Pose) -> (Double, Double) { (p.x, (p.y ?? e.floorY) + (p.liz!.view != "side" ? 0 : p.hang ? 14 : -14)) }
    var last = mid(b.pose), most = 0.0
    run(&b, e, secs: secs, dt: 0.05, until: { let m = mid($0.pose); most = max(most, hypot(m.0 - last.0, m.1 - last.1)); last = m; return $0.s.route == nil && $0.s.turn == nil })
    return most
}

@Test(arguments: [false, true]) func itClimbsEverywhereAndNeverJumps(calm: Bool) {
    let e = env(calm: calm)
    for (act, target) in [(Act.bask, "rock"), (.climb, "branch"), (.climb, "ceiling"), (.climb, "wall"), (.bask, "rock"), (.climb, "ceiling"), (.climb, "branch"), (.climb, "ceiling"), (.climb, "glass"), (.bask, "rock")] {
        var b = lizard()
        b.s.cold = 0
        for step in [("rock", "rock"), (target, target)] {   // from the rock, there
            b.debugStart(step.0 == "rock" ? .bask : act, target: step.1, env: e)
            let most = biggestStep(&b, e, secs: 400)
            #expect(b.s.route == nil && b.here == step.0, "to the \(step.0)")
            #expect(most < 20, "jumped \(most) pt on the way to the \(step.0)")
        }
        b.debugStart(.wander, target: nil, env: e)           // and down again
        #expect(biggestStep(&b, e, secs: 400) < 20)
        #expect(b.here == "grass")
    }
    var g = lizard()                                         // off the glass, when you get busy: it runs down
    g.s.surface = "glass"; g.s.x = 1300; g.s.y = 500; g.s.heading = 0
    let busy = env(calm: calm, busy: true)
    g.update(dt: 0.05, env: busy)
    #expect(biggestStep(&g, busy, secs: 60) < 20 && g.here == "grass")
}

@Test func itHangsFromTheTopOfTheScreenWhereYouCanSeeIt() {
    var b = lizard()
    b.debugStart(.climb, target: "ceiling", env: env([editor]))
    #expect(b.s.route?.map(\.surface) == ["grass", "wall", "wall", "ceiling"])   // up the wallpaper, and over
    run(&b, env([editor]), secs: 400, until: { $0.s.route == nil })
    #expect(b.s.surface == "ceiling" && b.s.y == 25 && b.pose.hang && !b.pose.glass && b.pose.liz?.view == "side")
    let wide = Win(id: 3, box: Box(x: 0, y: 25, w: 900, h: 700))
    for _ in 0..<50 { if let x = b.ceilingSpot(env([wide])) { #expect(x >= 930) } }   // not behind a window
    #expect(b.ceilingSpot(env([Win(id: 3, box: Box(x: 0, y: 25, w: 1440, h: 700))])) == nil)
}

@Test func noFixedBedAFavouriteSleepingSpotForms() {
    var b = lizard("rumble")
    for k in [Kind.rock, .cork, .log, .bromeliad, .edgeBranch] { b.s.innate[k] = -0.3 }
    b.s.innate[.cork] = 0.8
    b.s.time = 60 * 86400
    for i in 0..<60 {   // two months of daytime naps, wherever it fancied
        let spot = b.sleepSpots[i % 5]
        b.s.activity = Activity(act: .sleep, target: spot, destX: nil, remaining: 0, started: b.s.time)
        b.finish()
    }
    let cork = b.pref(b.s.objects.first { $0.id == "cork" }!)
    for id in ["rock", "log", "bromeliad", "branch"] { #expect(cork > b.pref(b.s.objects.first { $0.id == id }!)) }
    var picks: [String: Int] = [:], naps = 0
    for _ in 0..<400 {   // sleepy at noon: where does it choose to sleep?
        b.s.needs.tiredness = 0.9; b.s.route = nil; b.s.surface = nil; b.s.x = 600; b.s.memory = []; b.s.lastDone = [:]
        b.s.activity = Activity(act: .idle, target: nil, destX: nil, remaining: 1, started: b.s.time)
        b.decide(env(hour: 12))
        if b.s.activity.act == .sleep { naps += 1; picks[b.s.activity.target!, default: 0] += 1 }
    }
    #expect(picks["cork", default: 0] > naps / 2)     // its favourite, mostly...
    #expect(picks.count > 1)                          // ...but now and then somewhere else
}

@Test func aNightLizardSleepsByDayAndPeeksOutAtDusk() {
    #expect(LizardBrain.sleepiness(day: false, hour: 12) > 0.9 && LizardBrain.sleepiness(day: false, hour: 23) < 0.2)
    #expect(LizardBrain.sleepiness(day: true, hour: 12) < 0.4 && LizardBrain.sleepiness(day: true, hour: 23) > 0.9)
    var b = lizard("gremlin")
    b.s.surface = "hide"; b.s.hide = "cork"; b.s.x = b.hideX("cork")
    b.s.activity = Activity(act: .sleep, target: "cork", destX: nil, remaining: 0.05, started: 0)
    run(&b, env(hour: 18), secs: 0.2)
    #expect(b.s.activity.phase == "peek" && b.pose.liz == .peek && b.pose.hide == "cork")
}

@Test func clickedAsleepOneEyeOpensThenAGeckoLicksItsEye() {
    var b = lizard("duchess")
    b.s.surface = "branch"; b.s.y = 830 - LizardHome.branchH; b.s.x = 60
    b.s.activity = Activity(act: .sleep, target: "branch", destX: nil, remaining: 3000, started: 0)
    b.poke(env: env())
    #expect(b.pose.liz == .peek)
    run(&b, env(), secs: 1.2)
    #expect(b.pose.liz == .lick)
    run(&b, env(), secs: 1)
    #expect(b.pose.liz == .sleep && b.s.activity.act == .sleep)
}

@Test func tameItLicksAtYouWaryItFreezesThenScuttles() {
    var tame = lizard("disco")
    tame.s.bond = 0.8
    tame.poke(env: env(cursor: (1320, 800)))
    #expect(tame.pose.liz == .fan)                    // Disco flashes his throat fan
    var wary = lizard("rumble")
    wary.poke(env: env(cursor: (1320, 800)))
    #expect(wary.pose.liz == .stalk)                  // frozen
    run(&wary, env(cursor: (1320, 800)), secs: 1.3)
    #expect(wary.s.route != nil && wary.s.x < 1300)   // ...then off, away from you
}

@Test func itTakesALotToDropItsTailAndItRegrows() {
    var b = lizard("zest")
    b.s.frights = [0, 0.5, 1]; b.s.clicks = []
    var dropped = b.checkTailDrop(env())
    #expect(!dropped)                                 // swipes alone: no
    b.s.clicks = [b.s.time]
    dropped = b.checkTailDrop(env())
    #expect(dropped)                                  // swipes and a click while it's nervous
    #expect(b.pose.tail == "none" && b.s.activity.act == .kennel && b.s.activity.phase == "sulk")
    #expect(b.pose.droppedX != nil)                   // wiggling on the grass
    b.s.frights = [b.s.time, b.s.time, b.s.time]; b.s.clicks = [b.s.time]; b.s.tailLostAt = nil
    dropped = b.checkTailDrop(env())
    #expect(!dropped)                                 // not again for weeks
    b.s.tailLostAt = b.s.time
    b.s.time += 13 * 3600
    #expect(b.pose.tail == "stub")
    b.update(dt: 4 * 86400, env: env(hour: 3))
    #expect(b.pose.tail == "full")
    var d = lizard("duchess")
    d.s.tailLostAt = 0; d.s.time = 5 * 86400
    #expect(d.pose.tail == "stub")                    // Duchess takes about three weeks
    var tame = lizard("zest", seed: 11)
    tame.s.bond = 0.9; tame.s.bondFloor = 0.5
    var drops = 0
    for _ in 0..<200 { tame.s.frights = [tame.s.time, tame.s.time, tame.s.time]; tame.s.clicks = [tame.s.time]; if tame.checkTailDrop(env()) { drops += 1; tame.s.lastTailDrop = -1e9; tame.s.tailLostAt = nil } }
    #expect(drops < 20)                               // a tame lizard almost never does
}

@Test func aColdDayLizardIsSluggishUntilItHasBasked() {
    var b = lizard("zest")
    b.s.cold = 0.9
    #expect(b.sluggish < 1)
    let c = b.candidates(env(hour: 8)).first { $0.act == .bask && $0.target == "rock" }!
    #expect(c.score > 3)
    b.debugStart(.bask, target: "rock", env: env(hour: 8))
    run(&b, env(hour: 8), secs: 600, until: { $0.s.route == nil && $0.s.activity.act == .bask })
    #expect(b.s.surface == "rock" && b.pose.lamp && b.pose.liz == .bask)
    run(&b, env(hour: 8), secs: 200)
    #expect((b.s.cold ?? 1) < 0.2 && b.sluggish == 1)
}

@Test func fastSwipesMakeItFreezeAndAStillCursorGetsALook() {
    var b = lizard("gremlin")
    b.s.bond = 0.7
    var e = env(cursor: (1330, 790))
    b.update(dt: 0.05, env: e)
    e.cursorX = 1200; b.update(dt: 0.05, env: e)       // 130 pt in 50 ms
    #expect(b.s.time < (b.s.freezeUntil ?? 0) || b.s.activity.running == true)
    var c = lizard("gremlin")
    c.s.bond = 0.7; c.s.attentionCooldown = 0
    run(&c, env(cursor: (1340, 800)), secs: 1.5)
    #expect(c.s.attention == .head)                   // a slow look; it never follows
    #expect(c.s.route == nil && abs(c.s.x - 1300) < 1)
}

@Test func itHuntsACricketOnTheGrass() {
    var b = lizard("zest")
    b.debugStart(.hunt, target: nil, env: env())
    b.s.prey = Prey(kind: .cricket, x: 1100, vx: 0, nextTurn: 1e9); b.s.preyGlass = nil
    b.s.route = b.path(to: b.preyApproach(b.s.prey!, env()), env())
    var sawStalk = false, sawTongue = false
    run(&b, env(), secs: 60, until: { sawStalk = sawStalk || $0.pose.liz == .stalk; sawTongue = sawTongue || $0.pose.liz == .tongue; return $0.s.activity.act != .hunt })
    #expect(sawStalk && sawTongue)
}

@Test func itGetsAboutInBurstsThenStopsDead() {
    var b = lizard("disco")
    b.s.cold = 0
    b.debugStart(.wander, target: nil, env: env())
    b.s.route = [Leg("grass", 400, 830)]
    var moving = 0, still = 0, lastX = b.s.x, switches = 0, wasMoving = true
    for _ in 0..<200 {   // 20 s
        b.update(dt: 0.1, env: env())
        let m = abs(b.s.x - lastX) > 0.01; lastX = b.s.x
        if b.s.route == nil { break }
        if m { moving += 1 } else { still += 1; #expect(b.pose.liz != .walk) }
        if m != wasMoving { switches += 1 }; wasMoving = m
    }
    #expect(moving > 0 && still > 0 && switches >= 6)   // dash, freeze, dash, freeze…
    for (cold, longest) in [(0.0, 42.0), (0.9, 21.0)] {   // small bursts: a few steps each, fewer when it's cold
        var c = lizard("disco")
        c.debugStart(.wander, target: nil, env: env())
        c.s.cold = cold; c.s.route = [Leg("grass", 400, 830)]
        var bursts: [Double] = [], from = c.s.x, at = c.s.x
        for _ in 0..<1000 {   // 20 s
            c.update(dt: 0.02, env: env())
            if c.s.route == nil { break }
            if c.s.x == at { if from != at { bursts.append(abs(at - from)); from = at } } else { at = c.s.x }
        }
        #expect(bursts.count > 12 && bursts.allSatisfy { (5...longest).contains($0) }, "\(cold): \(bursts)")
    }
    var calm = lizard("disco")
    calm.s.cold = 0
    calm.debugStart(.wander, target: nil, env: env(calm: true))
    calm.s.route = [Leg("grass", 400, 830)]
    lastX = calm.s.x
    for _ in 0..<50 { calm.update(dt: 0.1, env: env(calm: true)); #expect(abs(calm.s.x - lastX) > 0.01); lastX = calm.s.x }   // Reduce Motion: a slow, steady crawl
}

@Test func whenTheDockMovesItStaysOnTheGrassRockOrBranch() {
    for (surface, x) in [(nil, 700.0), ("rock", nil), ("branch", nil), ("ceiling", 700)] as [(String?, Double?)] {
        var b = lizard()
        b.s.surface = surface
        b.s.x = x ?? (surface == "rock" ? b.rockX - 19 : b.branchRange.lowerBound + 5)
        b.s.y = b.sideY(surface ?? "grass", env())
        var moved = env(); moved.floorY = 780
        b.update(dt: 0.1, env: moved)
        #expect(b.s.y == b.sideY(surface ?? "grass", moved))
    }
}

@Test func whenAWindowComesUnderItItStepsAsideAtOnce() {
    let w = Win(id: 1, box: Box(x: 300, y: 100, w: 700, h: 600))
    for seed in 1...20 as ClosedRange<UInt64> {
        var b = LizardBrain(seed: seed)
        b.s.objects = lizardHome(minX: 40, maxX: 1360); b.adoptLizard("duchess")
        var e = env(); e.windows = [w]
        b.debugStart(.idle, target: nil, env: e)
        b.s.surface = "glass"; b.s.x = 920; b.s.y = 400; b.s.heading = 0; b.s.route = nil
        for _ in 0..<30 { b.update(dt: 0.1, env: e) }
        #expect(LizardBrain.cover(b.s.x, b.s.y ?? 0, e).share <= LizardBrain.glassShare, "seed \(seed): still at \(b.s.x), \(b.s.y ?? 0)")
    }
}
