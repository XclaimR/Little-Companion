import Foundation

/// Everything about a lizard that persists between launches.
public struct LizardState: PetState {
    public var version = DogState.currentVersion
    public var personality: Personality
    public var innate: [Kind: Double]
    public var learned: [String: Double] = [:]  // object id → developed preference (its favourite sleeping spots), -1...1
    public var needs = Needs()
    public var objects: [PetObject] = []
    public var x: Double = 200
    public var facing: Double = 1
    public var activity: Activity
    public var carrying: String?
    public var lastDone: [Act: Double] = [:]
    public var memory: [Memory] = []
    public var time: Double = 0
    public var rng: SplitMix
    public var emote: String?
    public var emoteUntil: Double = 0
    public var twitchUntil: Double = 0
    public var greetBoostUntil: Double = 0
    public var lastIdle: Double = 0
    public var nextInterruptCheck: Double = 0
    public var jumpAt: Double?
    public var jumpLen: Double?
    public var jumpHeight: Double?
    public var nextDream: Double?
    public var attention: Attention?
    public var attentionUntil: Double?
    public var attentionCooldown: Double?
    public var species: Species?
    public var name: String?             // which lizard: zest, rumble, gremlin, disco, duchess
    public var surface: String?          // "grass" (nil), "rock", "branch", "hide", "wall", "glass", "ceiling" (hanging from the screen's top)
    public var y: Double?                // side-on: its feet (on the ceiling too, its body below them); on the wall or glass: the middle of its body (screen points from the top)
    public var heading: Double?          // on the wall or glass: radians from head-up, clockwise
    public var route: [Leg]?             // where it's crawling, leg by leg (each leg on one surface)
    public var turn: String?, turnAt: Double?, turnLen: Double?   // changing surface ("grass>wall", "wall>ceiling", …): since, and for how long
    public var hide: String?             // the hide it's in, or going into
    public var walked: Double?           // points crawled, for the walk frames
    public var cold: Double?             // warmth as a need: 0 warm … 1 cold and sluggish
    public var bond: Double?, bondFloor: Double?   // taming, 0...1: wild at first, tame over days
    public var shedAt: Double?, nextShed: Double?  // shedding: dull, then peeling in patches
    public var tailLostAt: Double?, lastTailDrop: Double?   // it dropped its tail then (regrowing since); the last drop
    public var tailX: Double?, tailAt: Double?    // the dropped tail, wiggling on the grass
    public var frights: [Double]?, clicks: [Double]?   // fast cursor swipes and clicks right by it in the last few seconds
    public var freezeUntil: Double?      // frozen still (a fright, or about to strike)
    public var peekUntil: Double?        // one eye open (clicked while asleep)
    public var lickUntil: Double?        // licking its eye (a gecko) or an air lick toward you
    public var fanUntil: Double?         // Disco's throat fan out
    public var bubbleUntil: Double?      // Rumble's silent "to-KAY!"
    public var prey: Prey?               // a cricket on the grass, or a moth on the wallpaper or the glass (its height above the grass in `h`)
    public var preyGlass: Bool?          // the moth is on the glass
    public var slipUntil: Double?        // slipped a little down the glass (clumsy), gripping again
    public var huntAt: Double?
    public var dropX: Double?, dropY: Double?, dropGlass: Bool?   // a water droplet to lick
    public var lastCursorX: Double?, lastCursorY: Double?, cursorMovedAt: Double?
    public var burstUntil: Double?, pauseUntil: Double?   // getting about in bursts: a quick dash of a few steps, then a dead stop
}

/// One leg of a lizard's way: crawl along `surface` to (x, y).
public struct Leg: Codable, Sendable, Equatable {
    public var surface: String, x: Double, y: Double
    public init(_ surface: String, _ x: Double, _ y: Double) { self.surface = surface; self.x = x; self.y = y }
}

/// The lizards' home, in points (from tools/art/lizard_home.py: pixels × 1.5).
/// shortcut: measured from the art (`EDGE_TOP`, `EDGE_LAMP`, `LAMP_HANG`, the rock's slab); change both together.
public enum LizardHome {
    public static let branchArtTop = 130.5           // the edge branch's art: its top above the grass (its left end at the screen's edge)
    public static let branchH = 111.0                // where toes stand on it, above the grass
    public static let branchSpan = 27.0...105.0      // its level stretch, from the screen's edge
    public static let lamp = (x: 75.0, below: 25.5)  // the dome's clamp: from the screen's edge, and below the branch art's top
    public static let rockTop = 31.5                 // toes on the slab, above the grass
    public static let rockSpan = -24.0...24.0        // along the slab, from the rock's centre
    public static let rockHalf = 54.0
    public static let rockFoot = rockSpan.upperBound + rockTop   // where the climb up its side (45°) starts, from the rock's centre
    public static let crevice = -7.0                 // the crevice under the slab, from the rock's centre
}

/// A lizard's home: the branch from the screen's left edge with the basking dome, the wild rock under the dome, the cork tube,
/// the bromeliad, the half log and the mealworm dish along the grass.
public func lizardHome(minX: Double, maxX: Double) -> [PetObject] {
    var o: [PetObject] = []
    repairLizardHome(&o, minX: minX, maxX: maxX)
    return o
}

/// Everything stays pinned in its place (the screen's edge moves with the Dock).
public func repairLizardHome(_ objects: inout [PetObject], minX: Double, maxX: Double) {
    let edge = minX - 40, rock = edge + LizardHome.lamp.x
    let home: [(String, Kind, Double)] = [("branch", .edgeBranch, edge), ("rock", .rock, rock), ("cork", .cork, rock + 94),
                                          ("bromeliad", .bromeliad, rock + 166), ("log", .log, rock + 236), ("dish", .foodBowl, rock + 290)]
    objects.removeAll { o in !home.contains { $0.1 == o.kind } }
    for (id, kind, x) in home {
        if let i = objects.firstIndex(where: { $0.kind == kind }) { objects[i].x = min(x, maxX) } else { objects.append(PetObject(id: id, kind: kind, x: min(x, maxX))) }
    }
}

/// A lizard's brain: the grass (side-on), the wallpaper behind the windows (its back), the screen's glass in front of them
/// (its belly, never over your front window), its rock, hides and the branch up high, and the top of the screen, where it
/// hangs upside down by its toes. It never jumps: it climbs up and down everything.
public struct LizardBrain: PetBrain {
    public var s: LizardState
    public internal(set) var lastScores: [String] = []
    var calm = false

    public init(seed: UInt64) {
        var rng = SplitMix(seed: seed)
        let p = Personality.random(&rng)
        var innate: [Kind: Double] = [:]
        for k in Kind.allCases { innate[k] = Double.random(in: -0.5...0.8, using: &rng) }
        s = LizardState(personality: p, innate: innate, activity: Activity(act: .idle, target: nil, destX: nil, remaining: 3, started: 0), rng: rng)
        s.species = .lizard; s.cold = 0.5; s.bond = 0.02; s.bondFloor = 0.02
        s.nextShed = Double.random(in: 1...4, using: &s.rng) * 86400
    }
    public init(state: LizardState) { s = state }

    static let walkSpeed = 26.0, crawlSpeed = 20.0, dashSpeed = 120.0
    static let surfaceGap = 30.0     // on the wall or glass, the middle of its body just above the grass (or below the ceiling)
    static let branchGap = 14.0      // and just above the branch, sideways on
    static let glassShare = 0.15     // at most this much of its body over a window

    /// Each lizard's flavour (see docs/lizards-design.md).
    var day: Bool { s.name == "zest" || s.name == "disco" }
    var gecko: Bool { s.name != "disco" }
    var sunLover: Double { s.name == "zest" ? 1.6 : 1 }
    var tame: Double { s.name == "rumble" ? 0.6 : s.name == "duchess" ? 0.8 : 1 }   // how fast it comes round to you
    var regrowDays: Double { s.name == "duchess" ? 21 : 4 }

    public mutating func adoptLizard(_ name: String) {
        s.name = name
        if name == "rumble" { s.personality.independence = max(s.personality.independence, 0.7) }   // feisty
        if name == "duchess" { s.personality.laziness = max(s.personality.laziness, 0.6) }           // regal
        if name == "zest" || name == "disco" { s.personality.energy = max(s.personality.energy, 0.55) }
    }

    /// Day lizards sleep at night and are slow on a cold morning; night lizards sleep by day and wake at dusk.
    static func sleepiness(day: Bool, hour h: Double) -> Double {
        if day {
            let night = h >= 20.5 || h < 6.5 ? 1.0 : 0, dusk = h >= 18.5 && h < 20.5 ? (h - 18.5) / 2 * 0.8 : 0
            return min(1, max(night, dusk, exp(-pow((h - 14) / 1.5, 2)) * 0.3) + 0.05)
        }
        let daytime = h >= 7.5 && h < 17 ? 1.0 : 0, dawn = h >= 5 && h < 7.5 ? (h - 5) / 2.5 * 0.8 : 0
        return min(1, max(daytime, dawn) + 0.05)
    }
    func circ(_ env: Environment) -> Double { Self.sleepiness(day: day, hour: env.hour) }

    func clamp(_ x: Double, _ r: ClosedRange<Double>) -> Double { min(max(x, r.lowerBound), r.upperBound) }
    var edge: Double { object(.edgeBranch)?.x ?? 0 }
    var rockX: Double { object(.rock)?.x ?? 115 }
    var here: String { s.surface ?? "grass" }
    static func flat(_ surface: String) -> Bool { surface == "wall" || surface == "glass" }

    // MARK: - Where it can be

    /// Side-on surfaces: where its toes are.
    func sideY(_ surface: String, _ env: Environment) -> Double {
        switch surface {
        case "rock": env.floorY - min(LizardHome.rockTop, max(0, LizardHome.rockFoot - abs(s.x - rockX)))   // up its side, then level
        case "ceiling": env.topY
        case "branch": env.floorY - LizardHome.branchH
        default: env.floorY
        }
    }
    var branchRange: ClosedRange<Double> { edge + LizardHome.branchSpan.lowerBound ... edge + LizardHome.branchSpan.upperBound }
    func ground(_ env: Environment) -> ClosedRange<Double> { env.minX...env.maxX }
    func hideX(_ id: String) -> Double {
        switch id {
        case "rock": rockX + LizardHome.crevice
        default: s.objects.first { $0.id == id }?.x ?? rockX
        }
    }

    /// How much of its body (a 30 × 60 pt box on the wall or glass) windows cover, and whether the front one does.
    static func cover(_ x: Double, _ y: Double, _ env: Environment) -> (share: Double, front: Bool) {
        let b = Box(x: x - 15, y: y - 30, w: 30, h: 60)
        var area = 0.0, front = false
        for (i, w) in env.windows.enumerated() {
            let ix = max(0, min(b.maxX, w.box.maxX) - max(b.x, w.box.x)), iy = max(0, min(b.maxY, w.box.maxY) - max(b.y, w.box.y))
            area += ix * iy
            if i == 0 && ix * iy > 0 { front = true }
        }
        return (area / (b.w * b.h), front)
    }
    /// It may be here on the glass: hardly over a window, never over your front window, and not while you're busy.
    static func glassOK(_ x: Double, _ y: Double, _ env: Environment) -> Bool {
        guard !env.busyHands && !env.systemBusy else { return false }
        let c = cover(x, y, env)
        return c.share <= glassShare && !c.front
    }
    /// The straight way up the glass from the grass to (x, y) keeps to the glass rules all along.
    static func glassColumnOK(_ x: Double, _ y: Double, _ env: Environment) -> Bool {
        var yy = env.floorY - surfaceGap
        while yy > y { if !glassOK(x, yy, env) { return false }; yy -= 20 }
        return glassOK(x, y, env)
    }

    /// Every step of a straight crawl across the glass keeps to the rules.
    static func glassLineOK(_ x0: Double, _ y0: Double, _ x1: Double, _ y1: Double, _ env: Environment) -> Bool {
        let n = max(1, Int(hypot(x1 - x0, y1 - y0) / 20))
        return (0...n).allSatisfy { i in let k = Double(i) / Double(n); return glassOK(x0 + (x1 - x0) * k, y0 + (y1 - y0) * k, env) }
    }

    /// Somewhere on the wallpaper it can be seen (not behind a window), if it finds one.
    mutating func wallSpot(_ env: Environment) -> (Double, Double) {
        let lo = env.topY + 60, hi = max(lo, env.floorY - 110)
        var best = (rand(env.minX...env.maxX), rand(lo...hi))
        for _ in 0..<16 {
            let p = (rand(env.minX...env.maxX), rand(lo...hi))
            if Self.cover(p.0, p.1, env).share < 0.2 { best = p; break }
        }
        return best
    }
    /// A spot on the glass it can climb straight up to, keeping to the rules (nil: none just now).
    mutating func glassSpot(_ env: Environment) -> (Double, Double)? {
        let lo = max(env.topY + 60, env.floorY - 420), hi = max(lo, env.floorY - 90)
        for _ in 0..<20 {
            let p = (rand(env.minX...env.maxX), rand(lo...hi))
            if Self.glassColumnOK(p.0, p.1, env) { return p }
        }
        return nil
    }

    /// Somewhere along the top of the screen it can be seen hanging (nil: windows are all along it).
    mutating func ceilingSpot(_ env: Environment) -> Double? {
        for _ in 0..<16 {
            let x = rand(env.minX...env.maxX), b = Box(x: x - 30, y: env.topY, w: 60, h: 24)
            if !env.windows.contains(where: { $0.box.x < b.maxX && $0.box.maxX > b.x && $0.box.y < b.maxY && $0.box.maxY > b.y }) { return x }
        }
        return nil
    }

    // MARK: - Getting about

    /// The legs from where it is to `dest`: down to the grass first if it has to (glass and wall only meet through the grass),
    /// up the wall from the back of the grass, onto the glass from the front, the branch and the ceiling by way of the wall.
    mutating func path(to dest: Leg, _ env: Environment) -> [Leg] {
        var legs: [Leg] = []
        let fy = env.floorY, low = fy - Self.surfaceGap, high = env.topY + Self.surfaceGap, y = s.y ?? fy, g = ground(env)
        func side(_ surface: String, _ x: Double) -> Leg { Leg(surface, x, sideY(surface, env)) }
        let hangX = clamp(dest.x + (s.x < dest.x ? -1 : 1) * rand(60...220), g)   // onto the ceiling a little way off, then along it
        switch here {
        case "ceiling":
            if dest.surface == "ceiling" { return [dest] }
            legs.append(Leg("wall", s.x, high))
            if dest.surface == "wall" { return legs + [dest] }
            if dest.surface == "branch" { return legs + [Leg("wall", branchWay(env).wallX, branchWay(env).y)] + ontoBranch(env) + [dest] }
            legs += [Leg("wall", s.x, low), side("grass", s.x)]
        case "wall":
            if dest.surface == "wall" { return [dest] }
            if dest.surface == "ceiling" { return [Leg("wall", hangX, high), dest] }
            if dest.surface == "branch" { return [Leg("wall", branchWay(env).wallX, branchWay(env).y)] + ontoBranch(env) + [dest] }
            legs += [Leg("wall", s.x, low), side("grass", s.x)]
        case "branch":
            if dest.surface == "branch" { return [dest] }
            legs += [side("branch", branchWay(env).tipX), Leg("wall", branchWay(env).tipX, branchWay(env).y), Leg("wall", branchWay(env).wallX, branchWay(env).y)]   // off the tip, onto the wall
            if dest.surface == "wall" { return legs + [dest] }
            if dest.surface == "ceiling" { return legs + [Leg("wall", hangX, high), dest] }
            legs += [Leg("wall", branchWay(env).wallX, low), side("grass", branchWay(env).wallX)]
        case "glass":
            if dest.surface == "glass" && Self.glassLineOK(s.x, y, dest.x, dest.y, env) { return [dest] }   // else down and up again
            legs += [Leg("glass", s.x, low), side("grass", s.x)]
        case "rock":
            if dest.surface == "rock" { return [dest] }
            legs += [Leg("rock", rockX + LizardHome.rockFoot, fy), side("grass", rockX + LizardHome.rockFoot)]
        case "hide":
            if dest.surface == "hide" && s.hide == destHide { return [dest] }
            legs.append(side("grass", s.x))
        default: break
        }
        switch dest.surface {
        case "rock": legs += [side("grass", rockX + LizardHome.rockFoot), dest]   // up its right side: the left one is at the screen's edge
        case "ceiling": legs += [side("grass", hangX), Leg("wall", hangX, low), Leg("wall", hangX, high), dest]
        case "wall", "glass": let x0 = clamp(dest.x, g); legs += [side("grass", x0), Leg(dest.surface, x0, low), dest]
        case "branch": legs += [side("grass", branchWay(env).wallX), Leg("wall", branchWay(env).wallX, low), Leg("wall", branchWay(env).wallX, branchWay(env).y)] + ontoBranch(env) + [dest]
        case "hide": legs += [side("grass", dest.x), dest]
        default: legs.append(dest)
        }
        return legs
    }
    var destHide: String? { s.activity.target }

    /// The way up to the branch: up the wallpaper just right of the rock (clear of it and of the basking dome), then
    /// sideways onto the branch's tip. `y`: the middle of its body on the wall, level with the branch.
    func branchWay(_ env: Environment) -> (wallX: Double, tipX: Double, y: Double) { (rockX + LizardHome.rockHalf + 12, edge + 122, env.floorY - LizardHome.branchH - Self.branchGap) }
    func ontoBranch(_ env: Environment) -> [Leg] { [Leg("wall", branchWay(env).tipX, branchWay(env).y), Leg("branch", branchWay(env).tipX, sideY("branch", env))] }

    mutating func go(_ dest: Leg, _ env: Environment) { s.route = path(to: dest, env) }

    /// Changing surface: turning toward the wall or the glass, rearing up, climbing down, taking hold of the ceiling.
    mutating func changeSurface(to next: Leg, _ env: Environment) {
        let from = here
        var len = 0.7
        switch (from, next.surface) {
        case ("grass", "rock"), ("rock", "grass"):   // just walks on: its side starts level with the grass
            s.surface = next.surface == "rock" ? "rock" : nil; s.y = sideY(next.surface, env); return
        case ("grass", "hide"), ("hide", "grass"): len = 0.4
        case ("wall", "branch"), ("branch", "wall"), ("wall", "ceiling"), ("ceiling", "wall"): len = 0.6
        default: break
        }
        s.turn = "\(from)>\(next.surface)"; s.turnAt = s.time; s.turnLen = calm ? len * 1.5 : len
        s.surface = next.surface == "grass" ? nil : next.surface
        if Self.flat(next.surface) {
            if !Self.flat(from) { s.y = next.y; s.heading = from == "ceiling" ? .pi : from == "branch" ? .pi / 2 : 0 }   // head first
        } else {
            s.y = sideY(next.surface, env); s.heading = nil
            if let on = s.route?.first(where: { abs($0.x - s.x) > 0.5 }) { s.facing = on.x > s.x ? 1 : -1 }   // the way it's going on
        }
        if next.surface == "hide" { s.hide = s.activity.target } else if from == "hide" { s.hide = nil }
    }

    var sluggish: Double { day && (s.cold ?? 0) > 0.45 ? 0.45 : 1 }   // a day lizard on a cold morning, before it has basked

    /// Crawls along its route. false: it's there (or has nowhere to go).
    mutating func travel(_ dt: Double, _ a: inout Activity, _ env: Environment) -> Bool {
        if let t = s.turnAt { if s.time - t < (s.turnLen ?? 0) { return true }; s.turn = nil; s.turnAt = nil; s.turnLen = nil }
        guard var r = s.route, let leg = r.first else { s.route = nil; s.burstUntil = nil; s.pauseUntil = nil; return false }
        if leg.surface != here {
            if leg.surface == "glass", !Self.glassColumnOK(leg.x, r.last(where: { $0.surface == "glass" })?.y ?? leg.y, env) {   // you got busy, or a window came: not now
                s.route = nil; a.remaining = 0; return false
            }
            changeSurface(to: leg, env); return true
        }
        var speed = (a.running == true && !calm ? Self.dashSpeed : Self.flat(here) ? Self.crawlSpeed : Self.walkSpeed) * (a.running == true ? 1 : sluggish)
        // Lizards get about in bursts: a very quick dash of a few steps, then a dead stop. A creep up on a bug, a
        // dash away and Reduce Motion stay steady.
        if !calm && a.running != true && a.phase != "creep" {
            if s.time < (s.pauseUntil ?? 0) { return true }
            if let b = s.burstUntil, s.time >= b {   // the burst is over: freeze a moment (a longer look about, now and then, with a lick of the air)
                s.burstUntil = nil
                let look = rand(0...1) < 0.15
                s.pauseUntil = s.time + (look ? rand(1.0...2.2) : day ? rand(0.2...0.6) : rand(0.35...0.9))
                if look { s.lickUntil = s.time + 0.4 }
                return true
            }
            if s.burstUntil == nil { s.burstUntil = s.time + rand(0.15...0.35) }   // 16-36 pt on the grass; about half that when it's cold
            speed *= 4
        }
        let step = speed * dt
        if Self.flat(here) {
            let y = s.y ?? env.floorY, dx = leg.x - s.x, dy = leg.y - y, d = hypot(dx, dy)
            if d > 0.5 { s.heading = atan2(dx, -dy) }
            if d <= step { s.x = leg.x; s.y = leg.y } else { s.x += dx / d * step; s.y = y + dy / d * step }
            s.walked = (s.walked ?? 0) + min(step, d)
            if d > step { return true }
        } else {
            let dx = leg.x - s.x, step = here == "rock" ? step * 0.7 : step   // slower on the rock, up its side and down
            defer { s.y = sideY(here, env) }
            if abs(dx) > 0.5 { s.facing = dx > 0 ? 1 : -1 }
            s.walked = (s.walked ?? 0) + min(step, abs(dx))
            if abs(dx) > step { s.x += dx > 0 ? step : -step; return true }
            s.x = leg.x
        }
        r.removeFirst()
        s.route = r.isEmpty ? nil : r
        if r.isEmpty { s.burstUntil = nil; s.pauseUntil = nil }
        return !r.isEmpty
    }

    /// On the rock's side: which way it tips (1 clockwise, -1 the other way), 0 on the level.
    var onSlope: Double {
        let d = s.x - rockX
        return here == "rock" && abs(d) > LizardHome.rockSpan.upperBound && abs(d) < LizardHome.rockFoot ? (d > 0 ? 1 : -1) : 0
    }

    // MARK: - Choosing

    var sleepSpots: [String] { ["rock", "cork", "log", "bromeliad", "branch"] }

    mutating func candidates(_ env: Environment) -> [Candidate] {
        let n = s.needs, p = s.personality, circ = circ(env), cold = s.cold ?? 0
        var c: [Candidate] = []
        func f(_ x: Double) -> Double { exp(1.3 * x) }
        let away = env.userIdle > Brain.awayAfter ? 1.5 : 1
        let lively = 1 - 0.85 * circ
        let sleepBase = pow(n.tiredness, 1.5) * (0.4 + circ) * (0.6 + 0.8 * p.laziness) * away * (n.tiredness < 0.2 * (1 - circ) ? 0.05 : 1) * 4
                        + max(0, circ - 0.6) / 0.4 * (0.5 + p.laziness) * 2
        // No fixed bed: each spot by what it has come to like (the preferences engine), so a favourite forms and now and then changes.
        for id in sleepSpots { if let o = s.objects.first(where: { $0.id == id }) { c.append(.init(act: .sleep, target: id, score: sleepBase * 0.6 * f(pref(o)))) } }
        let h = env.hour, dusk = !day && h >= 16.5 && h < 20.5, morning = day && h >= 6 && h < 11
        let warm = pow(cold, 1.5) * 4 * sunLover * (morning || dusk ? 2 : 1) * (circ > 0.85 ? 0.1 : 1)
        c.append(.init(act: .bask, target: "rock", score: warm))
        c.append(.init(act: .bask, target: "branch", score: warm * 0.45 * (calm ? 0.3 : 1)))
        c.append(.init(act: .kennel, target: favouriteHide, score: env.systemBusy ? 8 : 0))
        let hungry = pow(n.hunger, 1.5)
        if s.prey == nil { c.append(.init(act: .hunt, target: nil, score: hungry * 3 * lively * (n.hunger < 0.25 ? 0.05 : 1))) }
        if let dish = object(.foodBowl) {   // the backup: mealworms when it's hungry and no bug has come
            let lastHunt = s.lastDone[.hunt] ?? -1e9
            c.append(.init(act: .eat, target: dish.id, score: n.hunger > 0.6 ? pow(n.hunger, 2) * 2.5 * (s.time - lastHunt < 1800 ? 1 : 0.4) : 0))
        }
        let thirsty = pow(n.thirst, 2) * (n.thirst < 0.25 ? 0.05 : 1) * 4
        c.append(.init(act: .drink, target: "drop", score: thirsty * 0.7))
        c.append(.init(act: .drink, target: "bromeliad", score: thirsty * 0.5))
        let roam = (0.3 + p.curiosity) * (1 - 0.6 * n.tiredness) * lively
        c.append(.init(act: .wander, target: nil, score: 0.3 * roam * (0.5 + p.energy)))
        c.append(.init(act: .climb, target: "wall", score: 0.35 * roam))
        c.append(.init(act: .climb, target: "glass", score: env.busyHands || env.systemBusy ? 0 : 0.25 * roam))
        c.append(.init(act: .climb, target: "branch", score: 0.2 * roam))
        c.append(.init(act: .climb, target: "ceiling", score: 0.25 * roam))
        c.append(.init(act: .bob, target: nil, score: 0.12 * lively * (s.name == "disco" ? 2.5 : 1)))
        c.append(.init(act: .idle, target: nil, score: 0.7 * (0.5 + p.laziness) * (1 - 0.5 * circ)))
        c.append(.init(act: .lookAround, target: nil, score: 0.25 * (0.5 + p.curiosity) * lively))
        applyHistory(&c)
        return c
    }

    /// The hide it likes best (the crevice, the cork tube or the half log).
    var favouriteHide: String {
        ["rock", "cork", "log"].max { a, b in (s.objects.first { $0.id == a }.map(pref) ?? 0) < (s.objects.first { $0.id == b }.map(pref) ?? 0) } ?? "rock"
    }

    // MARK: - Doing things

    mutating func start(_ act: Act, target: String?, _ env: Environment) {
        let span: ClosedRange<Double> = switch act { case .eat: 8...14; case .drink: 4...7; case .idle: 15...60; case .lookAround: 5...10; case .hunt: 40...60; case .climb: 40...150; default: act.duration }
        var a = Activity(act: act, target: target, destX: nil, remaining: rand(span), started: s.time)
        if act == .sleep { a.remaining *= 1 + 1.5 * circ(env) }
        s.activity = a
        s.route = nil; s.burstUntil = nil; s.pauseUntil = nil
        let fy = env.floorY
        var dest: Leg?
        switch act {
        case .sleep, .kennel:
            switch target ?? favouriteHide {
            case "branch": dest = Leg("branch", rand(branchRange), sideY("branch", env))
            case "bromeliad": dest = Leg("grass", (object(.bromeliad)?.x ?? rockX) + rand(-6...6), fy)
            case let id: dest = Leg("hide", hideX(id), fy); s.activity.target = id
            }
        case .bask: dest = target == "branch" ? Leg("branch", rand(branchRange), sideY("branch", env)) : Leg("rock", rockX + rand(-8...8), sideY("rock", env))
        case .eat: if let d = object(.foodBowl) { dest = Leg("grass", d.x + (s.x < d.x ? -30 : 30), fy) }
        case .drink where target == "bromeliad": if let b = object(.bromeliad) { dest = Leg("grass", b.x + (s.x < b.x ? -34 : 34), fy) }
        case .drink:   // a droplet on the wallpaper, or on the glass
            let glass = rand(0...1) < 0.4 ? glassSpot(env) : nil
            let (x, y) = glass ?? wallSpot(env)
            s.dropX = x; s.dropY = y - 36; s.dropGlass = glass != nil
            dest = Leg(glass != nil ? "glass" : "wall", x, y)
        case .hunt:
            if s.prey == nil { spawnPrey(env) }
            if let p = s.prey { dest = preyApproach(p, env) }
        case .wander: dest = Leg("grass", rand(ground(env)), fy)
        case .climb:
            switch target {
            case "glass": if let (x, y) = glassSpot(env) { dest = Leg("glass", x, y) } else { s.activity.remaining = 0 }
            case "branch": dest = Leg("branch", rand(branchRange), sideY("branch", env))
            case "ceiling": if let x = ceilingSpot(env) { dest = Leg("ceiling", x, env.topY) } else { s.activity.remaining = 0 }
            default: let (x, y) = wallSpot(env); dest = Leg("wall", x, y)
            }
        default: break
        }
        if let dest { go(dest, env) }
        if s.route == nil { arrive(env) }
    }

    /// A bug turns up: a cricket hopping on the grass, or (if it's up on the wall, or now and then) a moth on the wallpaper,
    /// or on the glass (drawn to the screen's light).
    mutating func spawnPrey(_ env: Environment) {
        let side: Double = rand(0...1) < 0.5 ? -1 : 1
        s.preyGlass = nil
        if here == "wall" || here == "glass" || rand(0...1) < 0.35 {
            let glass = here != "wall" && !calm && rand(0...1) < 0.4 ? glassSpot(env) : nil
            let (x, y) = glass ?? wallSpot(env)
            s.prey = Prey(kind: .moth, x: x, vx: 0, h: env.floorY - y + 30, nextTurn: s.time + rand(2...4))
            s.preyGlass = glass != nil
        } else {
            s.prey = Prey(kind: .cricket, x: clamp(s.x + side * rand(120...240), ground(env)), vx: 0, nextTurn: s.time + rand(1.5...3))
        }
        s.huntAt = s.time
    }

    /// Where it creeps to: just behind a cricket (side-on), or just under a moth.
    func preyApproach(_ p: Prey, _ env: Environment, close: Bool = false) -> Leg {
        if p.kind == .moth { return Leg(s.preyGlass == true ? "glass" : "wall", p.x, env.floorY - p.h + (close ? 26 : 46)) }
        return Leg("grass", clamp(p.x + (s.x < p.x ? -1 : 1) * (close ? 22 : 40), ground(env)), env.floorY)
    }

    /// Freeze, creep in close, then the tongue (a lunge on the glass): a catch, or a miss and the bug gets away
    /// (a clumsy lizard on the glass bumps its nose).
    mutating func huntTick(_ a: inout Activity, _ env: Environment) {
        guard let p = s.prey else { a.remaining = 0; return }
        guard s.time >= (s.freezeUntil ?? 0) else { return }
        switch a.phase {
        case "freeze"?:
            let target = preyApproach(p, env, close: true)
            if target.surface != here { a.remaining = 0; return }
            s.route = [target]; a.phase = "creep"
        case "creep"?:
            if s.route != nil { return }
            if p.kind == .cricket { s.facing = p.x >= s.x ? 1 : -1 } else { s.heading = 0 }
            a.phase = "flick"; s.huntAt = s.time; s.lickUntil = s.time + 0.5
            if rand(0...1) < 0.25 + 0.3 * s.personality.clumsy {
                s.prey?.nextTurn = -1   // it's off: hops away, or flutters up
                if here == "glass" && !calm && s.personality.clumsy > 0.5 { setEmote("!", 1) }   // bumped its nose on the glass
            } else { s.prey?.caught = true; s.needs.hunger = max(0, s.needs.hunger - 0.4) }
        case "flick"?:
            guard s.time - (s.huntAt ?? 0) > 0.7 else { return }
            if p.caught { s.prey = nil; s.lastDone[.hunt] = s.time }
            a.remaining = 0
        default: break
        }
    }

    /// At the end of its route.
    mutating func arrive(_ env: Environment) {
        var a = s.activity
        switch a.act {
        case .eat: if let d = object(.foodBowl) { s.facing = d.x >= s.x ? 1 : -1 }
        case .drink where a.target == "bromeliad": if let b = object(.bromeliad) { s.facing = b.x >= s.x ? 1 : -1 }
        case .drink: s.heading = 0
        case .hunt where a.phase == nil: a.phase = "freeze"; s.huntAt = s.time; s.freezeUntil = s.time + rand(1...2.2)   // spotted it: freezes
        case .bob: if s.name == "disco" { s.fanUntil = s.time + a.remaining }
        default: break
        }
        if Self.flat(here), a.act != .hunt { s.heading = s.heading.map { abs($0) > .pi / 2 ? .pi : 0 } ?? 0 }   // settles head-up (or head-down)
        s.activity = a
    }

    mutating func perform(_ dt: Double, _ env: Environment) {
        var a = s.activity
        switch a.act {
        case .eat: s.needs.hunger -= dt / 12; if s.needs.hunger <= 0 { a.remaining = 0 }
        case .drink: s.needs.thirst -= dt / 5; if s.needs.thirst <= 0 { a.remaining = 0; s.dropX = nil }
        case .bask: s.cold = max(0, (s.cold ?? 0) - dt / 200); if (s.cold ?? 0) <= 0 { a.remaining = min(a.remaining, 20) }
        case .sleep: if s.needs.tiredness <= 0.02 && circ(env) < 0.6 { a.remaining = 0 }
        case .lookAround: if !Self.flat(here), rand(0...1) < dt * 0.3 { s.facing = -s.facing }
        case .hunt: huntTick(&a, env)
        default: break
        }
        s.activity = a
        s.needs.clamp()
    }

    // MARK: - The tick

    public mutating func update(dt: Double, env: Environment) {
        s.time += dt
        calm = env.reduceMotion
        let circ = circ(env)
        if s.lastIdle > Brain.awayAfter && env.userIdle < 5 { welcomeBack(env: env) }
        s.lastIdle = env.userIdle
        evolveNeeds(dt, circ: circ)
        decayPreferences(dt)
        if s.activity.act != .bask { s.cold = min(1, (s.cold ?? 0) + dt / (2.5 * 3600) * (day && circ > 0.6 ? 0.4 : 1)) }
        updateBond(dt, env)
        updatePrey(dt, env)
        shedTick()
        if let l = s.tailLostAt, s.time - l > regrowDays * 86400 { s.tailLostAt = nil }
        if let t = s.tailAt, s.time - t > 14 { s.tailAt = nil; s.tailX = nil }
        if s.emote != nil && s.time > s.emoteUntil { s.emote = nil }
        if s.name == "rumble", circ < 0.4, s.activity.act != .sleep, s.turnAt == nil, rand(0...1) < dt / 1800 { s.bubbleUntil = s.time + 2.5 }
        attentionTick(dt, env)
        if !Self.flat(here), here != "hide", s.turnAt == nil { s.y = sideY(here, env) }   // the Dock or taskbar may have moved the floor
        guard s.time >= (s.freezeUntil ?? 0) || s.activity.act == .hunt else { return }   // frozen still

        if here == "glass", s.turn == nil, s.activity.phase != "off" || s.route == nil, !Self.glassOK(s.x, s.y ?? env.floorY, env) { offTheGlass(env) }   // a window moved under it, or you got busy
        if here == "glass", s.route == nil, s.activity.act == .idle, !calm, rand(0...1) < dt * 0.004 * s.personality.clumsy,
           Self.glassOK(s.x, (s.y ?? 0) + 12, env), (s.y ?? 0) + 12 < env.floorY - Self.surfaceGap {   // slips a little, and grips again
            s.y = (s.y ?? 0) + 12; s.slipUntil = s.time + 0.6
        }

        if s.time >= s.nextInterruptCheck {
            s.nextInterruptCheck = s.time + 3
            if shouldInterrupt() {   // an urgent need: straight to the dish or the bromeliad's cup, rather than dozing off again
                let n = s.needs
                finish()
                if n.thirst >= n.hunger && n.thirst > 0.85 { start(.drink, target: "bromeliad", env) }
                else if n.hunger > 0.85 { start(.eat, target: object(.foodBowl)?.id, env) } else { decide(env) }
                return
            }
            if env.systemBusy && s.activity.act != .kennel && s.hide == nil { finish(); start(.kennel, target: favouriteHide, env); return }
        }
        if s.route != nil || s.turnAt != nil {
            var a = s.activity
            let going = travel(dt, &a, env)
            s.activity = a
            if !going { arrive(env) }
            return
        }
        s.activity.remaining -= dt
        perform(dt, env)
        if s.activity.remaining <= 0 { end(env) }
    }

    /// Off the glass now: a step sideways to where it may be, else straight down and off.
    mutating func offTheGlass(_ env: Environment) {
        let y = s.y ?? env.floorY, again = s.activity.phase == "off"
        finish()
        s.activity = Activity(act: .wander, target: nil, destX: nil, remaining: 2, started: s.time); s.activity.phase = "off"
        s.activity.running = !calm   // quickly, out of your way (under Reduce Motion at a crawl)
        if !again, !env.busyHands && !env.systemBusy, let dx = [40.0, -40, 80, -80, 140, -140].first(where: { ground(env).contains(s.x + $0) && Self.glassOK(s.x + $0, y, env) }) {
            s.route = [Leg("glass", s.x + dx, y)]; return
        }
        let x = clamp(s.x, ground(env))
        s.route = [Leg("glass", x, env.floorY - Self.surfaceGap), Leg("grass", x, env.floorY)]
    }

    mutating func end(_ env: Environment) {
        let a = s.activity
        if a.act == .hunt, s.prey?.caught == false { s.prey?.nextTurn = -1 }
        // A night lizard waking in its hide at dusk peeks out a while first.
        if (a.act == .sleep || a.act == .kennel), here == "hide", a.phase == nil, !day, (16.5..<20.5).contains(env.hour) {
            finish()
            s.activity = Activity(act: .react, target: s.hide, destX: nil, remaining: rand(30...90), started: s.time); s.activity.phase = "peek"
            return
        }
        if a.phase == "scuttle" { finish(); dash(away: true, env); return }
        finish(); decide(env)
    }

    mutating func finish() {
        let a = s.activity
        s.lastDone[a.act] = s.time
        if a.act == .drink && a.target == "drop" { s.dropX = nil; s.dropY = nil }
        remember(a, learn(a))
    }

    /// A short dash (or, under Reduce Motion, a slow crawl) away from the cursor, on whatever it's on.
    mutating func dash(away: Bool, _ env: Environment) {
        let cx = s.lastCursorX ?? s.x, cy = s.lastCursorY ?? (s.y ?? env.floorY)
        s.activity = Activity(act: .wander, target: nil, destX: nil, remaining: 1, started: s.time)
        s.activity.running = !calm
        s.route = nil
        if Self.flat(here) {
            let y = s.y ?? env.floorY, d = max(1, hypot(s.x - cx, y - cy)), k = rand(60...110) / d
            var nx = clamp(s.x + (s.x - cx) * k, ground(env)), ny = clamp(y + (y - cy) * k, (env.topY + 40)...(env.floorY - Self.surfaceGap))
            if here == "glass" && !Self.glassOK(nx, ny, env) { nx = s.x; ny = env.floorY - Self.surfaceGap }
            s.route = [Leg(here, nx, ny)]
        } else if here == "grass" || here == "ceiling" {
            s.route = [Leg(here, clamp(s.x + (s.x >= cx ? 1 : -1) * rand(60...120), ground(env)), sideY(here, env))]
        }
    }

    // MARK: - You

    /// Fast cursor swipes right by it make it freeze or dash; a still cursor close by gets a slow look, and from a tame
    /// lizard a lick toward it. It never follows the cursor.
    mutating func attentionTick(_ dt: Double, _ env: Environment) {
        var speed = 0.0
        if let cx = env.cursorX, let cy = env.cursorY {
            let d = hypot(cx - (s.lastCursorX ?? cx), cy - (s.lastCursorY ?? cy))
            if d > 0.4 { s.cursorMovedAt = s.time }
            speed = d / max(dt, 0.01)
        }
        s.lastCursorX = env.cursorX; s.lastCursorY = env.cursorY
        if let u = s.attentionUntil, s.time > u { s.attention = nil; s.attentionUntil = nil }
        guard let cx = env.cursorX, let cy = env.cursorY, here != "hide", s.activity.act != .sleep, s.turnAt == nil else { return }
        let my = Self.flat(here) ? (s.y ?? env.floorY) : (s.y ?? env.floorY) + (here == "ceiling" ? 18 : -18)
        let near = hypot(cx - s.x, cy - my)
        s.frights = (s.frights ?? []).filter { s.time - $0 < 5 }
        if near < 160 && speed > 700 {
            if s.frights?.last.map({ s.time - $0 > 0.25 }) ?? true { s.frights!.append(s.time) }   // one swipe, not every tick of it
            if checkTailDrop(env) { return }
            guard s.time >= (s.freezeUntil ?? 0), s.activity.running != true else { return }
            let wary = (s.bond ?? 0) < 0.35
            if !calm && (wary ? rand(0...1) < 0.5 : rand(0...1) < 0.15) { finish(); dash(away: true, env) }
            else { s.freezeUntil = s.time + rand(1.5...3) }
            return
        }
        if near < 130, s.time - (s.cursorMovedAt ?? -1e9) > 1.2, s.attention == nil, s.time >= (s.attentionCooldown ?? 0) {
            s.attentionCooldown = s.time + rand(8...25)
            s.attention = .head; s.attentionUntil = s.time + rand(2...4)
            if !Self.flat(here) { s.facing = cx >= s.x ? 1 : -1 }
            if (s.bond ?? 0) > 0.6 && rand(0...1) < 0.5 { s.lickUntil = s.time + 0.7 }   // a tame one licks toward it
        }
    }

    /// It takes a lot: several fast swipes right by it and a click within a few seconds, while it's already nervous.
    /// A tame lizard almost never drops it; at most once every few weeks.
    mutating func checkTailDrop(_ env: Environment) -> Bool {
        let swipes = (s.frights ?? []).filter { s.time - $0 < 5 }.count, clicks = (s.clicks ?? []).filter { s.time - $0 < 5 }.count
        let nervous = (s.bond ?? 0) < 0.3
        guard swipes >= 3, clicks >= 1, s.tailLostAt == nil, s.time - (s.lastTailDrop ?? -1e9) > 21 * 86400,
              nervous || rand(0...1) < 0.03, here != "hide" else { return false }
        s.tailLostAt = s.time; s.lastTailDrop = s.time
        s.tailX = s.x - (Self.flat(here) ? 0 : s.facing * 24); s.tailAt = s.time
        s.frights = []; s.clicks = []; s.freezeUntil = nil
        finish()
        start(.kennel, target: favouriteHide, env)   // dashes to its hide and sulks there
        s.activity.running = !calm; s.activity.phase = "sulk"; s.activity.remaining = rand(300...900)
        return true
    }

    /// A click: asleep → one eye opens, a gecko licks its eye, back to sleep; tame → a head turn and an air lick (Disco flashes
    /// his fan); wary → it freezes, then scuttles off.
    public mutating func poke(env: Environment) {
        guard s.turnAt == nil else { return }
        s.clicks = ((s.clicks ?? []) + [s.time]).filter { s.time - $0 < 5 }
        let a = s.activity
        if a.act == .sleep || (a.act == .kennel && here == "hide") || a.phase == "peek" {
            s.peekUntil = s.time + 1.0; s.lickUntil = s.time + (gecko ? 1.9 : 1.4); return
        }
        if checkTailDrop(env) { return }
        if [.eat, .drink].contains(a.act) || a.running == true { return }
        let bond = s.bond ?? 0
        if bond >= 0.5 && s.needs.hunger < 0.9 {
            s.bond = min(1, bond + 0.01)
            s.attention = .head; s.attentionUntil = s.time + 2
            if !Self.flat(here), let cx = env.cursorX { s.facing = cx >= s.x ? 1 : -1 }
            s.lickUntil = s.time + 0.8
            if s.name == "disco" { s.fanUntil = s.time + 2.5 }
        } else {
            s.frights = (s.frights ?? []) + [s.time]
            finish(); s.route = nil
            s.activity = Activity(act: .react, target: nil, destX: nil, remaining: 0.05, started: s.time); s.activity.phase = "scuttle"
            s.freezeUntil = s.time + 1
        }
    }

    /// Tamed by time near you while you're at the Mac; fades slowly while you're away (never below its floor).
    mutating func updateBond(_ dt: Double, _ env: Environment) {
        var bond = s.bond ?? 0.02
        let y = s.y ?? env.floorY
        if env.userIdle < 30, let cx = env.cursorX, let cy = env.cursorY, hypot(cx - s.x, cy - y) < 350, (s.frights ?? []).isEmpty {
            bond += dt / (30 * 3600) * tame
        } else if env.userIdle > Brain.awayAfter { bond -= dt / (6 * 86400) }
        bond = min(1, max(s.bondFloor ?? 0.02, bond))
        s.bond = bond; s.bondFloor = max(s.bondFloor ?? 0.02, 0.5 * bond)
    }

    /// A cricket hops about the grass now and then (and away, if missed); a moth sits, flutters its wings, and flies off.
    mutating func updatePrey(_ dt: Double, _ env: Environment) {
        guard var p = s.prey else { return }
        if p.caught { p.x = s.x + (Self.flat(here) ? 0 : s.facing * 26) }
        else if p.nextTurn < 0 {   // off it goes
            if p.kind == .moth { p.h += 60 * dt; p.x += 20 * dt } else { p.x += (p.x >= s.x ? 1 : -1) * 90 * dt; p.h = abs(sin(s.time * 9)) * 10 }
            if p.h > env.floorY || p.x < env.minX - 60 || p.x > env.maxX + 60 || s.activity.act != .hunt && rand(0...1) < dt / 3 { s.prey = nil; return }
        } else if p.kind == .cricket, s.time >= p.nextTurn, s.activity.phase != "flick" {
            let still = s.activity.phase == "creep" || s.activity.phase == "freeze"
            if !still || rand(0...1) < 0.2 { p.x = clamp(p.x + (rand(0...1) < 0.5 ? -1 : 1) * rand(14...30), ground(env)) }
            p.nextTurn = s.time + rand(1.5...3.5)
        }
        s.prey = p
    }

    /// Every few days it sheds: dull for most of a day, then peeling in patches for a few hours.
    mutating func shedTick() {
        if s.time >= (s.nextShed ?? .infinity) { s.shedAt = s.time; s.nextShed = s.time + rand(3...6) * 86400 }
        if let t = s.shedAt, s.time - t > 22 * 3600 { s.shedAt = nil }
    }
    var shedStage: String? { s.shedAt.map { s.time - $0 < 16 * 3600 ? "dull" : "peel" } }
    var tailStage: String {
        guard let l = s.tailLostAt else { return "full" }
        return s.time - l < 12 * 3600 ? "none" : "stub"
    }

    public mutating func welcomeBack(env: Environment) { s.greetBoostUntil = s.time + 120 }

    /// App relaunch: asleep in its favourite hide.
    public mutating func resume(afterOffline secs: Double) {
        driftNeeds(secs)
        s.route = nil; s.turn = nil; s.turnAt = nil; s.prey = nil; s.dropX = nil; s.tailX = nil; s.tailAt = nil; s.freezeUntil = nil
        s.cold = min(1, max(0, s.cold ?? 0) + max(0, secs) / (2.5 * 3600))   // secs < 0: the clock was moved back
        let h = favouriteHide
        s.surface = "hide"; s.hide = h; s.x = hideX(h); s.y = nil; s.heading = nil
        s.activity = Activity(act: .sleep, target: h, destX: nil, remaining: rand(20...90), started: s.time)
    }

    public mutating func debugStart(_ act: Act, target: String?, env: Environment) {
        calm = env.reduceMotion
        s.freezeUntil = nil; s.turn = nil; s.turnAt = nil
        if act == .eat { s.needs.hunger = max(s.needs.hunger, 0.7) }
        if act == .drink { s.needs.thirst = max(s.needs.thirst, 0.7) }
        if act == .sleep { s.needs.tiredness = max(s.needs.tiredness, 0.6) }
        if act == .bask { s.cold = max(s.cold ?? 0, 0.7) }
        if act == .hunt { s.needs.hunger = max(s.needs.hunger, 0.6); s.prey = nil }
        finish(); start(act, target: target, env)
    }

    /// Testing: start shedding now, or drop its tail now.
    public mutating func debugShed() { s.shedAt = s.time }
    public mutating func debugDropTail(env: Environment) {
        s.lastTailDrop = nil; s.tailLostAt = nil; s.bond = 0.1; s.bondFloor = 0.02
        s.frights = [s.time, s.time, s.time]; s.clicks = [s.time]
        _ = checkTailDrop(env)
    }
    /// Testing: the tail regrowing (half a day after it dropped).
    public mutating func debugStub() { s.tailLostAt = s.time - 13 * 3600; s.lastTailDrop = s.tailLostAt }

    // MARK: - What it looks like

    public var pose: Pose {
        let a = s.activity
        var p = Pose(x: s.x, facing: s.facing, anim: .stand, carrying: nil, emote: s.emote, twitch: false)
        p.y = s.y; p.act = a.act; p.attention = s.attention
        p.lookX = s.lastCursorX; p.lookY = s.lastCursorY
        p.heading = s.heading ?? 0; p.glass = here == "glass" || s.turn == "glass>grass"
        p.hang = here == "ceiling"; p.slope = onSlope * .pi / 4
        p.tail = tailStage; p.shed = shedStage; p.lamp = a.act == .bask
        p.bubble = s.time < (s.bubbleUntil ?? 0)
        p.walkPhase = s.walked ?? 0
        if let t = s.tailAt, let x = s.tailX { p.droppedX = x; p.droppedSince = s.time - t }
        let lick = s.time < (s.lickUntil ?? 0), view = here == "wall" ? "back" : here == "glass" ? "belly" : "side"
        func tongue() -> LizardLook { view == "back" ? .backTongue : view == "belly" ? .bellyTongue : .tongue }
        func still() -> LizardLook { view == "back" ? .back : view == "belly" ? .belly : .stand }
        if let kind = s.turn, let at = s.turnAt, let len = s.turnLen {
            let t = (s.time - at) / max(len, 0.01)
            p.anim = .walk
            switch kind {
            // Its toes stay on the grass, branch or ceiling until it has hold of the wall or glass (and the other way round).
            case "grass>wall", "grass>glass":
                if t < 0.5 { p.liz = kind == "grass>wall" ? .rearBack : .rearBelly; p.y = (s.y ?? 0) + Self.surfaceGap } else { p.liz = kind == "grass>wall" ? .backTurn : .bellyTurn }
            case "wall>grass", "glass>grass":   // down head first
                if t < 0.5 { p.liz = kind == "wall>grass" ? .backTurn : .bellyTurn; p.heading = .pi; p.y = (s.y ?? 0) - Self.surfaceGap } else { p.liz = .land }
            case "wall>branch": if t < 0.5 { p.liz = .backTurn; p.heading = -.pi / 2; p.y = (s.y ?? 0) - Self.branchGap } else { p.liz = .stand }
            case "branch>wall": if t < 0.5 { p.liz = .stand; p.y = (s.y ?? 0) + Self.branchGap } else { p.liz = .backTurn }
            case "wall>ceiling": if t < 0.5 { p.liz = .backTurn; p.hang = false; p.y = (s.y ?? 0) + Self.surfaceGap } else { p.liz = .stand }
            case "ceiling>wall": if t < 0.5 { p.liz = .stand; p.hang = true; p.y = (s.y ?? 0) - Self.surfaceGap } else { p.liz = .backTurn }
            case "grass>hide": p.liz = t < 0.6 ? .walk : .hidden; p.hide = s.hide
            case "hide>grass": p.liz = .peek; p.hide = s.hide
            default: p.liz = .stand
            }
            return p
        }
        if here == "hide" {
            p.hide = s.hide
            p.liz = s.time < (s.peekUntil ?? 0) || a.phase == "peek" ? .peek : lick ? .lick : .hidden
            p.anim = .sleep; p.hidden = p.liz == .hidden
            return p
        }
        if s.route != nil {
            p.anim = .walk
            if s.time < (s.pauseUntil ?? 0) { p.liz = lick ? tongue() : still(); return p }   // stopped dead between bursts
            p.liz = view == "back" ? .backWalk : view == "belly" ? .bellyWalk : .walk
            return p
        }
        if s.time < (s.slipUntil ?? 0) && view == "belly" { p.liz = .bellySlip; return p }
        if s.time < (s.freezeUntil ?? 0) { p.liz = view == "side" ? .stalk : still(); return p }
        if s.time < (s.fanUntil ?? 0) && view == "side" { p.liz = .fan; return p }
        switch a.act {
        case .sleep:
            p.anim = .sleep; p.emote = "z"
            p.liz = s.time < (s.peekUntil ?? 0) ? .peek : lick && gecko ? .lick : view == "side" ? .sleep : still()
            if view == "side" && lick && !gecko { p.liz = .lick }   // Disco's blink
        case .bask: p.liz = view == "side" ? .bask : still()
        case .eat: p.liz = Int(s.time / 1.4) % 2 == 0 ? .tongue : .stand
        case .drink: p.liz = Int(s.time / 0.9) % 2 == 0 ? tongue() : still()
        case .hunt:
            switch a.phase {
            case "flick"?: p.liz = view == "belly" && !calm ? .bellyLunge : tongue()
            default: p.liz = view == "side" ? .stalk : still()
            }
        case .bob: p.liz = view == "side" ? (s.name == "disco" ? .fan : .bob) : still()
        default: p.liz = lick ? tongue() : still()
        }
        return p
    }
}
