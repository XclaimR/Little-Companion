import Foundation

/// Everything about a cat that persists between launches.
public struct CatState: PetState {
    public var version = DogState.currentVersion
    public var personality: Personality
    public var innate: [Kind: Double]          // true hidden taste, -1...1
    public var learned: [String: Double] = [:] // object id (or "floor") → developed preference, -1...1
    public var needs = Needs()
    public var objects: [PetObject] = []
    public var x: Double = 200
    public var facing: Double = 1
    public var activity: Activity
    public var carrying: String?
    public var lastDone: [Act: Double] = [:]
    public var memory: [Memory] = []
    public var time: Double = 0                 // simulated seconds since adoption
    public var rng: SplitMix
    public var emote: String?
    public var emoteUntil: Double = 0
    public var twitchUntil: Double = 0
    public var greetBoostUntil: Double = 0
    public var lastIdle: Double = 0
    public var nextInterruptCheck: Double = 0
    public var jumpAt: Double?            // a jump in progress started at this time
    public var jumpLen: Double?
    public var jumpHeight: Double?
    public var attention: Attention?      // how it is reacting to the cursor
    public var attentionUntil: Double?
    public var attentionCooldown: Double?
    public var lastCursorX: Double?
    public var busyRetreat: Bool?       // went into the kennel because the Mac was busy
    public var nextRoll: Double?        // when the ball it's playing with next rolls away
    public var kickAt: Double?          // paw raised: it bats the ball at this time
    public var nextDream: Double?       // when the next dream (twitching) starts while asleep
    public var species: Species?        // nil: a dog (every save before birds)
    public var y: Double?               // feet, in screen points from the top (perched: follows its perch)
    public var perch: String?           // "floor", "b0"…"b3" (branches), "swing", "bell", "house", "w:<window id>"
    public var perchDX: Double?         // on a window: how far along its top edge from the left
    public var flight: Flight?          // in the air
    public var rideSince: Double?, rideLast: Double?   // riding a window being dragged: since, and last moved
    public var coveredSince: Double?    // its window's top edge has been covered by another window since
    public var wobbleUntil: Double?     // balancing (a wobbly landing, or riding a moving window)
    public var huntAt: Double?          // an owl: when it settled to stare (the hunt runs on from there)
    public var toss: Toss?              // a toy flung (an owl's mouse) or dropped (a parrot's ball) from a perch: it's falling
    public var prey: Prey?              // the beetle or moth a hungry owl is after
    public var name: String?            // which cat: its flavour of personality (miso, inky, clover, earl)
    public var bond: Double?            // earned affection, 0...1: grows with time near you, fades while you're away
    public var bondFloor: Double?       // it never fades below this (a share of the best it has been)
    public var route: [String]?         // perches still to leap to on the way somewhere
    public var goalX: Double?           // where along the last perch it's going
    public var box: CatBox?             // today's cardboard box, while it's out
    public var nextBoxAt: Double?       // when the next box turns up
    public var landAt: Double?          // landed from a fall at this time
    public var splat: Bool?             // ...flat on its belly (clumsy), rather than on its feet
    public var hangUntil: Double?       // came up short on a jump: hanging on to the edge until then
    public var peekUntil: Double?       // one eye open (clicked while asleep)
    public var purrUntil: Double?       // purring (a tiny silent shiver)
    public var snubPending: Bool?       // you were away a long time: it'll turn its back when you're back
    public var stalkX: Double?          // stalking: where the cursor was when it started (it never follows far)
    public var lastCursorY: Double?
    public var cursorMovedAt: Double?   // the cursor last moved at this time
    public var swatUntil: Double?       // a playful swat (belly-up, clicked again)
    public var fadeIn: String?, fadeAt: Double?   // a toy that has just appeared up on a window top
    public var wandAt: Double?          // the feather wand was last batted at this time (it swings)
    public var tail: String?, tailUntil: Double?  // a tail mood for a moment: "puff" (startled), "flick" (annoyed)
    var airborne: Bool { flight != nil }
}

/// Today's cardboard box: where it sits on the floor, what kind it is, and until when it's out.
public struct CatBox: Codable, Sendable, Equatable {
    public enum Style: String, Codable, Sendable { case big, small, tipped }
    public var x: Double
    public var style: Style
    public var until: Double
    public var visited = false
}

/// The cat tree's stand heights and spots, in points from the tree's centre and up from the floor.
/// shortcut: measured from tools/art/cat_home.py (`TREE`, pixels × 1.5); change both together.
public enum CatTree {
    public static let roof = Tree.Ledge(from: -46.5, to: 12, h: 61.5)    // the cubby's roof: the first step up
    public static let top = Tree.Ledge(from: -7.5, to: 40.5, h: 135)     // the cushion on the top perch
    public static let cubby = (dx: -19.5, h: 10.5)                       // inside the cubby (it shows through the round hole)
    public static let post = 54.0                                         // where it stands, facing left, to scratch the post
    public static let wand = (dx: -9.0, top: 121.5, len: 45.0)          // the feather wand, hanging from under the perch
}

/// A cat's home: its tree at the left end of the floor (where a dog's kennel sits), small dishes beside it, two toys.
public func catHome(minX: Double, maxX: Double) -> [PetObject] {
    var o: [PetObject] = []
    repairCatHome(&o, minX: minX, maxX: maxX)
    return o
}

/// The tree and dishes stay pinned; the toys stay wherever they were batted to (back on the floor, inside the range).
public func repairCatHome(_ objects: inout [PetObject], minX: Double, maxX: Double) {
    let tx = minX + 10
    let home: [(String, Kind, Double)] = [("cattree", .catTree, tx), ("food", .foodBowl, tx + 78), ("water", .waterBowl, tx + 104),
                                          ("yarn", .yarn, minX + (maxX - minX) * 0.42), ("crinkle", .crinkle, minX + (maxX - minX) * 0.68)]
    for (id, kind, x) in home where !objects.contains(where: { $0.kind == kind }) { objects.append(PetObject(id: id, kind: kind, x: x)) }
    objects.removeAll { $0.kind == .box }   // a box only exists while it's out (the brain puts it back)
    for i in objects.indices {
        if let (_, kind, x) = home.first(where: { $0.1 == objects[i].kind }), !kind.isCatToy { objects[i].x = x; continue }
        objects[i].x = min(max(objects[i].x, tx + 140), maxX); objects[i].y = nil; objects[i].vx = nil
    }
}

/// A cat's brain: floor, its tree, its box and window tops, reached by leaps a cat could make.
public struct CatBrain: PetBrain {
    public var s: CatState
    public internal(set) var lastScores: [String] = []
    var calm = false

    public init(seed: UInt64) {
        var rng = SplitMix(seed: seed)
        let p = Personality.random(&rng)
        var innate: [Kind: Double] = [:]
        for k in Kind.allCases { innate[k] = Double.random(in: -0.5...0.8, using: &rng) }
        s = CatState(personality: p, innate: innate, activity: Activity(act: .idle, target: nil, destX: nil, remaining: 3, started: 0), rng: rng)
        s.species = .cat; s.perch = "floor"
    }

    public init(state: CatState) { s = state }

    mutating func finish() {
        let a = s.activity
        s.lastDone[a.act] = s.time
        if a.act == .carry || a.act == .play, let c = s.carrying {
            s.carrying = nil
            if s.perch != "floor", s.toss == nil, let y = s.y {   // not on the floor: it drops, rather than appearing down there
                s.toss = Toss(id: c, x0: s.x + s.facing * 22, y0: y - 20, vx: 0, at: s.time, bounce: 0.45)
            }
        }
        remember(a, learn(a))
    }
    /// How far up it leaps in one go, how far down it jumps, and the widest gap it clears (points).
    static let catUp = 80.0, catDrop = 300.0, catGap = 220.0
    static let leapSpeed = 380.0, climbSpeed = 60.0
    var catTreeX: Double { object(.catTree)?.x ?? 60 }

    /// Each cat's flavour on top of its rolled personality (see docs/cats-design.md).
    struct Flavor { var food = 1.0, warm = 1.0, mischief = 1.0, chatty = 1.0, grumpy = 1.0 }
    var flavor: Flavor {
        switch s.name {
        case "miso": Flavor(food: 1.6, warm: 2)               // food-motivated, warms up fast
        case "inky": Flavor(mischief: 2.2)                     // zoomies, cursor hunting, knocking things off
        case "clover": Flavor(warm: 0.45, grumpy: 2)           // independent, slow to warm up, walks off
        case "earl": Flavor(warm: 1.3, chatty: 3)              // chatty and clingy
        default: Flavor()
        }
    }

    /// A new cat arrives: its name sets its flavour, nudging the rolled traits its way.
    public mutating func adoptCat(_ name: String) {
        s.name = name; s.bond = 0.05; s.bondFloor = 0.05
        var p = s.personality
        switch name {
        case "miso": p.affection = max(p.affection, 0.5)
        case "inky": p.playfulness = max(p.playfulness, 0.7); p.energy = max(p.energy, 0.6); p.curiosity = max(p.curiosity, 0.6)
        case "clover": p.independence = max(p.independence, 0.75); p.affection = min(p.affection, 0.45)
        case "earl": p.affection = max(p.affection, 0.75); p.independence = min(p.independence, 0.35)
        default: break
        }
        s.personality = p
        s.nextBoxAt = s.time + rand(1800...(4 * 3600))   // the first box turns up on its first day
    }

    /// A cat's day: lots of naps by day (most after lunch), lively at dawn and dusk, a little restless late at night.
    static func catSleepiness(hour h: Double) -> Double {
        let day = exp(-pow((h - 13) / 2.6, 2)) * 0.8
        let late = h >= 0.5 && h < 4.5 ? 0.6 : 0
        let lively = (h >= 5 && h < 8) || (h >= 17.5 && h < 22)
        return min(1, max(day, late) + (lively ? 0 : 0.12))
    }
    /// Night zoomies: likeliest late in the evening, a little at dawn.
    static func zoomHour(_ h: Double) -> Double { h >= 21 ? 1 : h >= 4.5 && h < 7 ? 0.6 : 0.08 }

    func clamp(_ x: Double, _ r: ClosedRange<Double>) -> Double { min(max(x, r.lowerBound), r.upperBound) }

    // MARK: - Where it can be

    /// The surface of a perch (screen y), or nil for a window that has gone.
    func catY(_ perch: String, _ env: Environment) -> Double? {
        switch perch {
        case "floor", "box": return env.floorY
        case "roof": return env.floorY - CatTree.roof.h
        case "top": return env.floorY - CatTree.top.h
        case "cubby": return env.floorY - CatTree.cubby.h
        default: return windowID(perch).flatMap { id in env.windows.first { $0.id == id }?.box.y }
        }
    }

    /// How far it can walk along a perch.
    func catRange(_ perch: String, _ env: Environment) -> ClosedRange<Double>? {
        switch perch {
        case "floor": return env.minX...env.maxX
        case "roof": return catTreeX + CatTree.roof.from ... catTreeX + CatTree.roof.to
        case "top": return catTreeX + CatTree.top.from ... catTreeX + CatTree.top.to
        case "cubby": let x = catTreeX + CatTree.cubby.dx; return x...x
        case "box": return s.box.map { $0.x...$0.x }
        default: return windowRange(perch, env)
        }
    }

    /// Floor, tree and the window tops it could stand on.
    func catNodes(_ env: Environment) -> [String] { ["floor", "roof", "top"] + perchableWindows(env).map { "w:\($0.win.id)" } }

    /// One leap from one perch to another: up at most `catUp`, down at most `catDrop`, across a gap of at most `catGap`.
    /// Its cubby and its box are hopped into from the floor. Under Reduce Motion it only steps up and down its tree.
    func canLeap(_ from: String, _ to: String, _ env: Environment) -> Bool {
        if from == to { return false }
        if ["cubby", "box"].contains(from) || ["cubby", "box"].contains(to) { return (from == "floor" || to == "floor") && catRange(to, env) != nil }
        guard let y0 = catY(from, env), let y1 = catY(to, env), let r0 = catRange(from, env), let r1 = catRange(to, env) else { return false }
        let rise = y0 - y1
        if calm { return Set(["floor", "roof", "top"]).isSuperset(of: [from, to]) && abs(rise) < Self.catUp }
        guard rise <= Self.catUp, -rise <= Self.catDrop else { return false }
        return max(0, r1.lowerBound - r0.upperBound, r0.lowerBound - r1.upperBound) <= Self.catGap
    }

    /// Now and then it climbs up the side edge of a short window that stands on the floor (≤ 200 pt tall), instead of leaping.
    func sideClimbable(_ from: String, _ to: String, _ env: Environment) -> Bool {
        guard !calm, from == "floor", let id = windowID(to), let w = env.windows.first(where: { $0.id == id }) else { return false }
        return w.box.maxY >= env.floorY - 30 && env.floorY - w.box.y <= 200 && catRange(to, env) != nil
    }

    /// The fewest leaps from where it is to `goal` (nil: out of reach). `side`: a side-edge climb may be one of them.
    func catRoute(to goal: String, _ env: Environment, side: Bool = false) -> [String]? {
        let here = s.perch ?? "floor"
        if here == goal { return [] }
        var nodes = catNodes(env)
        for extra in [goal, here] where !nodes.contains(extra) { nodes.append(extra) }
        var prev: [String: String] = [here: here], queue = [here]
        while !queue.isEmpty {
            let u = queue.removeFirst()
            if u == goal { break }
            for v in nodes where prev[v] == nil && (canLeap(u, v, env) || (side && sideClimbable(u, v, env))) { prev[v] = u; queue.append(v) }
        }
        guard prev[goal] != nil else { return nil }
        var path = [goal], cur = goal
        while let p = prev[cur], p != cur { path.insert(p, at: 0); cur = p }
        return Array(path.dropFirst())
    }

    // MARK: - Getting about

    /// Sets off for `perch` (at `x` along it, or wherever it lands). false: out of reach from here.
    mutating func catGo(_ perch: String, x: Double?, _ a: inout Activity, _ env: Environment, side: Bool = false) -> Bool {
        guard let path = catRoute(to: perch, env, side: side) else { return false }
        s.route = path; s.goalX = x
        catStep(&a, env)
        return true
    }

    /// The next bit of the way: walk to where it'll take off, leap, or (on the last perch) walk to the spot.
    /// false: it's there.
    @discardableResult mutating func catStep(_ a: inout Activity, _ env: Environment) -> Bool {
        let here = s.perch ?? "floor"
        guard let r = catRange(here, env) else { s.route = nil; s.goalX = nil; return false }
        if let next = s.route?.first {
            guard let rn = catRange(next, env), canLeap(here, next, env) || sideClimbable(here, next, env) else {   // the way changed (a window moved)
                let goal = s.route?.last, gx = s.goalX
                s.route = nil; s.goalX = nil
                if let goal, let path = catRoute(to: goal, env), !path.isEmpty { s.route = path; s.goalX = gx; return catStep(&a, env) }
                a.remaining = 0   // no way there any more: it gives up, rather than doing it where it stands
                return true
            }
            let last = s.route!.count == 1
            if !canLeap(here, next, env), let id = windowID(next), let w = env.windows.first(where: { $0.id == id }) {   // up the side edge
                let left = w.box.x - 16 >= env.minX, edge = left ? w.box.x - 16 : w.box.maxX + 16
                if abs(edge - s.x) > 2 { a.destX = edge; return true }
                s.route!.removeFirst()
                s.facing = left ? 1 : -1
                s.flight = Flight(kind: .climb, x0: s.x, y0: s.y ?? env.floorY, x1: s.x, y1: w.box.y, vx: 0, vy: 0, start: s.time,
                                  len: max(1, ((s.y ?? env.floorY) - w.box.y) / Self.climbSpeed), to: "pull:" + next, dx: left ? rn.lowerBound - w.box.x : rn.upperBound - w.box.x)
                s.perch = nil
                return true
            }
            let land = last ? clamp(s.goalX ?? s.x, rn) : clamp(s.x, rn)
            let off = clamp(land, r)
            if abs(off - s.x) > 2 { a.destX = off; return true }
            s.route!.removeFirst()
            if last { s.goalX = nil }
            catLeap(next, x: land, env)
            return true
        }
        s.route = nil
        if let gx = s.goalX {
            s.goalX = nil
            let x = clamp(gx, r)
            if abs(x - s.x) > 2 { a.destX = x; return true }
        }
        return false
    }

    /// A leap onto another perch (in and out of the cubby it climbs; under Reduce Motion it steps).
    /// Clumsy cats now and then come up short on a jump up, and hang on to the edge.
    mutating func catLeap(_ to: String, x: Double, _ env: Environment) {
        let y0 = s.y ?? env.floorY, y1 = catY(to, env) ?? env.floorY
        let dist = hypot(x - s.x, y1 - y0)
        let dx = windowID(to).flatMap { id in env.windows.first { $0.id == id } }.map { x - $0.box.x }
        if calm || to == "cubby" || s.perch == "cubby" {
            s.flight = Flight(kind: .climb, x0: s.x, y0: y0, x1: x, y1: y1, vx: 0, vy: 0, start: s.time, len: max(0.5, dist / 45), to: to, dx: dx)
        } else {
            let short = y1 < y0 - 20 && rand(0...1) < 0.12 * s.personality.clumsy
            s.flight = Flight(kind: .fly, x0: s.x, y0: y0, x1: x, y1: y1 + (short ? 22 : 0), vx: (s.x + x) / 2, vy: min(y0, y1) - 18 - dist * 0.15,
                              start: s.time + 0.25, len: max(0.35, dist / Self.leapSpeed + 0.15), to: short ? "hang:" + to : to, dx: dx)
        }
        if abs(x - s.x) > 2 { s.facing = x > s.x ? 1 : -1 }
        s.perch = nil; s.perchDX = nil; s.rideSince = nil; s.rideLast = nil; s.coveredSince = nil
    }

    /// The ground went from under it (its window closed or minimised), or it let go: it drops to the floor.
    mutating func catFall(_ env: Environment, startled: Bool = true) {
        let y0 = s.y ?? env.floorY, drop = max(0, env.floorY - y0)
        s.perch = nil; s.perchDX = nil; s.route = nil; s.goalX = nil; s.rideSince = nil; s.rideLast = nil; s.coveredSince = nil; s.hangUntil = nil
        if startled { s.tail = "puff"; s.tailUntil = s.time + 2 }
        finish()
        s.activity = Activity(act: .react, target: nil, destX: nil, remaining: 60, started: s.time)
        s.activity.phase = "falling"
        s.flight = Flight(kind: .fall, x0: s.x, y0: y0, x1: s.x + s.facing * min(30, drop * 0.1), y1: env.floorY, vx: s.x, vy: y0,
                          start: s.time, len: max(0.25, sqrt(2 * drop / Toss.g)), to: "floor")
    }

    /// Off this window and down again: by leaps if it can, else down the window's side edge (and a hop at the bottom).
    mutating func catGetDown(_ env: Environment) {
        s.rideSince = nil; s.rideLast = nil; s.coveredSince = nil
        finish()
        var a = Activity(act: .wander, target: nil, destX: nil, remaining: 1, started: s.time)
        if !calm, catGo("floor", x: nil, &a, env) { s.activity = a; return }
        guard let id = windowID(s.perch), let w = env.windows.first(where: { $0.id == id }) else { s.activity = a; catFall(env, startled: false); return }
        let left = w.box.x - 16 >= env.minX
        let ex = left ? w.box.x - 16 : w.box.maxX + 16, bottom = min(env.floorY, w.box.maxY)
        a.phase = "climbDown"; s.activity = a
        s.facing = left ? 1 : -1   // facing the window's edge, backing down it
        s.flight = Flight(kind: .climb, x0: s.x, y0: w.box.y, x1: ex, y1: bottom, vx: 0, vy: 0, start: s.time,
                          len: max(1, (bottom - w.box.y) / Self.climbSpeed), to: bottom >= env.floorY - 2 ? "floor" : "drop")
        s.perch = nil; s.perchDX = nil
    }

    mutating func catFlightTick(_ env: Environment) {
        guard var f = s.flight else { return }
        let hang = f.to.hasPrefix("hang:"), target = hang ? String(f.to.dropFirst(5)) : f.to
        if let id = windowID(target) {   // landing on a window that may move, or go
            if let w = env.windows.first(where: { $0.id == id }) { f.x1 = w.box.x + (f.dx ?? 0); f.y1 = w.box.y + (hang ? 22 : 0); s.flight = f }
            else { s.flight = nil; catFall(env); return }
        }
        let t = (s.time - f.start) / f.len
        if t < 0 { return }   // crouched, about to spring
        if t >= 1 { catLand(f, env); return }
        switch f.kind {
        case .fly: (s.x, s.y) = bezier(f, t)
        case .fall: s.x = f.x0 + (f.x1 - f.x0) * t; s.y = f.y0 + (f.y1 - f.y0) * t * t
        default: s.x = f.x0 + (f.x1 - f.x0) * t; s.y = f.y0 + (f.y1 - f.y0) * t
        }
    }

    mutating func catLand(_ f: Flight, _ env: Environment) {
        s.flight = nil
        s.x = f.x1; s.y = f.y1
        if f.to.hasPrefix("hang:") {   // hanging on by its front paws, back legs scrabbling
            s.hangUntil = s.time + 1.4
            s.route = [String(f.to.dropFirst(5))] + (s.route ?? [])
            return
        }
        if f.to.hasPrefix("pull:") {   // at the top of the side edge: pulls itself up and hops onto the top
            let to = String(f.to.dropFirst(5))
            s.perch = "air"
            if let id = windowID(to), let w = env.windows.first(where: { $0.id == id }) { catLeap(to, x: w.box.x + (f.dx ?? 0), env) }
            else { catFall(env) }
            return
        }
        if f.to == "drop" {   // at the bottom of a window's side: hop down the rest
            s.perch = "air"
            if env.floorY - f.y1 <= Self.catDrop && !calm { catLeap("floor", x: s.x - s.facing * 20, env) }
            else { s.flight = Flight(kind: .climb, x0: s.x, y0: f.y1, x1: s.x, y1: env.floorY, vx: 0, vy: 0, start: s.time, len: max(1, (env.floorY - f.y1) / Self.climbSpeed), to: "floor") }
            return
        }
        s.perch = f.to; s.perchDX = f.dx
        if f.kind == .fall {   // graceful cats twist and land on their feet; clumsy ones splat
            s.landAt = s.time
            s.splat = env.floorY - f.y0 > 60 && rand(0...1) < 0.8 * s.personality.clumsy
            s.activity.phase = "landed"; s.activity.remaining = s.splat == true ? 2 : 0.8
            return
        }
        if f.kind == .fly && f.to != "box" { s.wobbleUntil = s.time + 0.25 }   // soaking up the landing (not into its box)
        var a = s.activity
        if !catStep(&a, env) { catArrive(&a, env) }
        s.activity = a
    }

    /// Keeps it on its perch and reacts to its window moving, vanishing or being covered. false: it's leaving.
    mutating func catPerchTick(_ dt: Double, _ env: Environment) -> Bool {
        let perch = s.perch ?? "floor"
        guard let id = windowID(perch) else {
            s.y = catY(perch, env) ?? env.floorY
            if let r = catRange(perch, env), s.activity.destX == nil { s.x = clamp(s.x, r) }
            return true
        }
        guard let w = env.windows.first(where: { $0.id == id }) else { catFall(env); return false }   // closed or minimised: it falls
        let nx = w.box.x + (s.perchDX ?? s.x - w.box.x), ny = w.box.y
        let moved = hypot(nx - s.x, ny - (s.y ?? ny))
        s.x = nx; s.y = ny
        if moved > 0.5 {   // dragged: it crouches and holds on; grumpy cats hop off
            if s.rideSince == nil { s.rideSince = s.time }
            s.rideLast = s.time; s.wobbleUntil = s.time + 0.4
            let grumpy = s.personality.independence * flavor.grumpy > 0.9
            if (grumpy && s.time - s.rideSince! > 0.6) || nx < env.minX - 20 || nx > env.maxX + 20 || ny < env.topY + 40 { catGetDown(env); return false }
        } else if let last = s.rideLast, s.time - last > 0.6 { s.rideSince = nil; s.rideLast = nil }
        let covered = env.windows.prefix { $0.id != id }.contains { $0.box.contains(s.x, ny - 14) }
        if covered {
            s.coveredSince = s.coveredSince ?? s.time
            if s.time - s.coveredSince! > 4 { catGetDown(env); return false }
        } else { s.coveredSince = nil }
        if w.box.y - env.topY < 40 || (calm && s.activity.phase != "climbDown") { catGetDown(env); return false }   // no room, or Reduce Motion: down calmly
        return true
    }

    // MARK: - Choosing

    mutating func candidates(_ env: Environment) -> [Candidate] {
        let n = s.needs, p = s.personality, circ = Self.catSleepiness(hour: env.hour), fl = flavor
        var c: [Candidate] = []
        func f(_ x: Double) -> Double { exp(1.3 * x) }
        let away = env.userIdle > Brain.awayAfter ? 1.8 : 1
        let lively = 1 - 0.85 * circ, calmish = 1 - 0.5 * circ
        let sleepBase = pow(n.tiredness, 1.5) * (0.4 + circ) * (0.6 + 0.8 * p.laziness) * away * (n.tiredness < 0.2 * (1 - circ) ? 0.05 : 1) * 4
                        + max(0, circ - 0.6) / 0.4 * (0.5 + p.laziness)
        let tree = object(.catTree)
        c.append(.init(act: .sleep, target: "top", score: sleepBase * 1.3 * f(tree.map { pref($0) } ?? 0)))
        c.append(.init(act: .sleep, target: "cubby", score: sleepBase * 0.6 * (0.5 + p.independence)))
        c.append(.init(act: .sleep, target: nil, score: sleepBase * 0.5 * f(floorPref)))
        if let b = s.box {
            c.append(.init(act: .box, target: "box", score: b.visited ? 0.25 * (0.4 + p.curiosity) * calmish : 6))   // a new box is always investigated
            c.append(.init(act: .sleep, target: "box", score: sleepBase * 0.9))
        }
        c.append(.init(act: .kennel, target: "cubby", score: env.systemBusy ? 8 : 0.04 * (0.3 + p.independence) * (0.3 + n.tiredness)))
        if let bowl = object(.foodBowl) { c.append(.init(act: .eat, target: bowl.id, score: pow(n.hunger, 2) * 5 * fl.food * (n.hunger < 0.2 ? 0.05 : 1))) }
        if let bowl = object(.waterBowl) { c.append(.init(act: .drink, target: bowl.id, score: pow(n.thirst, 2) * 5 * (n.thirst < 0.25 ? 0.05 : 1))) }
        let fun = (0.3 + n.boredom) * (0.3 + p.playfulness) * (1 - 0.8 * n.tiredness) * lively
        for toy in s.objects where toy.kind.isCatToy {
            c.append(.init(act: .play, target: toy.id, score: 0.35 * fun * f(pref(toy))))
            if !calm { c.append(.init(act: .carry, target: toy.id, score: 0.05 * fun * fl.mischief * f(pref(toy)))) }   // up somewhere high with it
        }
        if tree != nil {
            c.append(.init(act: .play, target: "wand", score: 0.25 * fun))
            c.append(.init(act: .scratch, target: nil, score: 0.18 * (0.5 + p.energy) * (s.time - (s.lastDone[.sleep] ?? -1e9) < 60 ? 3 : 1) * calmish))
            c.append(.init(act: .knead, target: "top", score: 0.08 * (0.3 + p.affection) * calmish))
        }
        c.append(.init(act: .climb, target: nil, score: 0.15 * (0.3 + p.curiosity) * (1 - 0.7 * n.tiredness) * lively * (calm ? 0.3 : 1)))
        c.append(.init(act: .zoomies, target: nil, score: calm ? 0 : 0.9 * p.energy * pow(1 - n.tiredness, 2) * (0.3 + n.boredom) * fl.mischief * Self.zoomHour(env.hour)))
        if !calm && s.prey == nil { c.append(.init(act: .hunt, target: nil, score: 0.1 * (0.4 + p.playfulness) * (1 - n.tiredness) * lively)) }
        c.append(.init(act: .groom, target: nil, score: 0.45 * calmish))
        c.append(.init(act: .idle, target: nil, score: 0.6 * (0.5 + p.laziness) * calmish))
        c.append(.init(act: .sit, target: nil, score: 0.35 * calmish))
        c.append(.init(act: .lookAround, target: nil, score: 0.25 * (0.5 + p.curiosity) * lively))
        c.append(.init(act: .wander, target: nil, score: 0.35 * (0.4 + p.energy) * (1 - 0.6 * n.tiredness) * lively))
        c.append(.init(act: .stretch, target: nil, score: s.time - (s.lastDone[.sleep] ?? -1e9) < 20 ? 4 : 0.1))
        if env.cursorX != nil, env.userIdle < 60 {   // earned affection: sits near you, kneads, comes to say hello
            let bond = s.bond ?? 0
            c.append(.init(act: .sit, target: "you", score: 0.5 * bond * bond * fl.chatty.squareRoot() * (0.5 + p.affection) * calmish))
            if bond > 0.55 { c.append(.init(act: .knead, target: "you", score: 0.15 * bond * calmish)) }
            if s.time < s.greetBoostUntil { c.append(.init(act: .greet, target: nil, score: 1.5 * (0.2 + bond) * (0.3 + p.affection))) }
        }
        if fl.food > 1, let bowl = object(.foodBowl), foodLeft < 0.2, n.hunger > 0.3 { c.append(.init(act: .idle, target: bowl.id, score: 0.6)) }   // hovers by an empty bowl
        applyHistory(&c)
        return c
    }

    // MARK: - Doing things

    mutating func start(_ act: Act, target: String?, _ env: Environment) {
        let span: ClosedRange<Double> = switch act { case .eat: 6...12; case .drink: 4...8; case .idle: 20...90; case .lookAround: 5...12; case .hunt: 25...40; default: act.duration }
        var a = Activity(act: act, target: target, destX: nil, remaining: rand(span), started: s.time)
        if act == .sleep { a.remaining *= 1 + 1.5 * Self.catSleepiness(hour: env.hour) }
        s.route = nil; s.goalX = nil; s.kickAt = nil
        let here = s.perch ?? "floor"
        let o = target.flatMap { id in s.objects.first { $0.id == id } }
        var go: (String, Double?)?, sideOK = false
        switch act {
        case .eat, .drink: if let o { go = ("floor", o.x + (s.x < o.x ? -24 : 24)) }
        case .idle where o != nil: if let o { go = ("floor", o.x + (s.x < o.x ? -30 : 30)) }   // sitting by the empty bowl
        case .scratch: go = ("floor", catTreeX + CatTree.post)
        case .sleep where target == "top", .knead where target == "top": go = ("top", catTreeX + 16)
        case .sleep where target == "cubby", .kennel: go = ("cubby", nil)
        case .sleep where target == "box", .box: if s.box != nil { go = ("box", nil) }
        case .sleep: go = ("floor", rand(env.minX...env.maxX))
        case .play where target == "wand": go = ("roof", catTreeX + CatTree.wand.dx - 28)
        case .play, .carry: if let o { go = ("floor", o.x + (s.x < o.x ? -26 : 26)) }
        case .sit where target == "you", .knead where target == "you", .greet:
            if let cx = env.cursorX { go = ("floor", cx + (s.x < cx ? -50 : 50)) }
            a.running = act == .greet && s.time < s.greetBoostUntil && !calm
        case .wander: go = ("floor", rand(env.minX...env.maxX))
        case .zoomies: go = ("floor", rand(env.minX...env.maxX)); a.running = true
        case .hunt: go = ("floor", nil)
        case .climb:
            let spots = catNodes(env).filter { $0 != here && $0 != "floor" && $0 != "roof" }
            if spots.isEmpty { a.remaining = 0; break }
            let pick = spots[Int.random(in: spots.indices, using: &s.rng)]
            let side = rand(0...1) < 0.2   // now and then up a short window's side edge
            if catRoute(to: pick, env, side: side) == nil {   // out of reach: sits below it, staring up, tail twitching, then gives up
                a.phase = "stare"; a.remaining = rand(8...14)
                if let r = catRange(pick, env) { go = ("floor", rand(r)) }
            } else { go = (pick, catRange(pick, env).map { rand($0) }); sideOK = side }
        default: break
        }
        if let (perch, x) = go {
            if perch == here, let r = catRange(here, env) {
                if let x, abs(clamp(x, r) - s.x) > 2 { a.destX = clamp(x, r) }
            } else if !catGo(perch, x: x, &a, env, side: sideOK) {
                if windowID(here) != nil { catGetDown(env); return }   // it can't get there from up here: down first
                a.remaining = 0
            }
        }
        if act == .stalk { s.stalkX = env.cursorX }
        if a.destX == nil && s.flight == nil && (s.route ?? []).isEmpty { catArrive(&a, env) }
        s.activity = a
    }

    /// At the spot.
    mutating func catArrive(_ a: inout Activity, _ env: Environment) {
        if let o = s.objects.first(where: { $0.id == a.target }), a.act != .sleep { s.facing = o.x >= s.x ? 1 : -1 }
        switch a.act {
        case .scratch: s.facing = -1
        case .kennel: a.kennel = .inside
        case .box: if var b = s.box { b.visited = true; s.box = b }
        case .play where a.target == "wand": s.facing = 1
        case .sit where a.target == "you", .greet, .knead where a.target == "you":
            if let cx = env.cursorX { s.facing = cx >= s.x ? 1 : -1 }
            a.front = a.act != .knead
            if (s.bond ?? 0) > 0.4 || a.act == .greet { s.purrUntil = s.time + a.remaining }
            if a.act == .greet || rand(0...1) < 0.2 * flavor.chatty { setEmote("mrrp", 1.5) }
        case .knead: s.purrUntil = s.time + a.remaining
        case .hunt:
            if s.prey == nil, a.phase == nil {   // a butterfly flutters by
                let side: Double = rand(0...1) < 0.5 ? -1 : 1
                s.prey = Prey(kind: .butterfly, x: clamp(s.x + side * rand(60...110), env.minX...env.maxX), vx: -side * 18, h: 36, nextTurn: s.time + rand(1.5...3))
                s.huntAt = s.time; a.total = 0
            }
        case .zoomies where a.remaining > 0: a.destX = rand(env.minX...env.maxX)
        case .carry:
            switch a.phase {
            case nil:   // picks it up, then off up somewhere high with it
                s.carrying = a.target; a.phase = "up"
                let high = catNodes(env).filter { windowID($0) != nil || $0 == "top" }.filter { catRoute(to: $0, env) != nil }
                let spot = high.first(where: { windowID($0) != nil }) ?? high.first
                if let spot, catGo(spot, x: catRange(spot, env).map { rand($0) }, &a, env) { return }
                a.phase = "trot"; a.destX = rand(env.minX...env.maxX)   // nowhere to go up: trots about with it
            case "up"?: putDownUpHigh(&a)
            case "trot"?: s.carrying = nil; a.remaining = 0
            default: break
            }
        case .climb where a.phase == nil:   // up high: settles in a while; sometimes a toy turns up with it to play with
            a.remaining = rand(40...180)
            if windowID(s.perch) != nil, rand(0...1) < 0.3 * flavor.mischief,
               let i = s.objects.firstIndex(where: { $0.kind.isCatToy && $0.y == nil && abs($0.x - s.x) > 100 }) {
                s.objects[i].x = s.x + s.facing * 22; s.objects[i].y = s.y; s.objects[i].vx = nil
                s.fadeIn = s.objects[i].id; s.fadeAt = s.time
                a.target = s.objects[i].id; a.phase = "bat:3"; a.remaining = 1.5
            }
        default: break
        }
    }

    /// Up high with the toy it carried: down it goes beside it, to be batted along and knocked off.
    mutating func putDownUpHigh(_ a: inout Activity) {
        guard let id = s.carrying, let i = s.objects.firstIndex(where: { $0.id == id }) else { a.remaining = 0; return }
        s.carrying = nil
        s.objects[i].x = s.x + s.facing * 22; s.objects[i].y = s.y; s.objects[i].vx = nil
        a.phase = "bat:2"; a.remaining = 1.5
    }

    mutating func catPerform(_ a: inout Activity, _ dt: Double, _ env: Environment) {
        switch a.act {
        case .eat: s.needs.hunger -= dt / 10; if s.needs.hunger <= 0 { a.remaining = 0 }
        case .drink: s.needs.thirst -= dt / 6; if s.needs.thirst <= 0 { a.remaining = 0 }
        case .sleep:
            if s.needs.tiredness <= 0.02 && Self.catSleepiness(hour: env.hour) < 0.6 { a.remaining = 0 }
            dreamTick()
        case .kennel: if s.needs.tiredness > 0.3 { dreamTick() }
        case .lookAround: if rand(0...1) < dt * 0.5 { s.facing = -s.facing }
        case .play where a.target == "wand":   // swats at the feather wand; it swings
            s.needs.boredom -= dt / 40
            if s.time >= (s.nextRoll ?? 0) {
                s.nextRoll = s.time + rand(1.2...2.6); s.wandAt = s.time
                if rand(0...1) < 0.4 { jump(height: 14, length: 0.35) } else { s.swatUntil = s.time + 0.45 }
            }
        case .play:   // bats the toy, chases it, pounces
            s.needs.boredom -= dt / 40
            guard let id = a.target, let i = s.objects.firstIndex(where: { $0.id == id }), s.objects[i].y == nil else { a.remaining = 0; break }
            let tx = s.objects[i].x, side = tx + (s.x < tx ? -24 : 24)
            if s.objects[i].vx != nil { break }
            if abs(s.x - side) > 3 { a.destX = clamp(side, env.minX...env.maxX); a.running = !calm && abs(side - s.x) > 50 }
            else if s.jumpAt == nil, s.time >= (s.nextRoll ?? 0) {
                if s.kickAt == nil { s.kickAt = s.time + 0.3 }
                else if s.time >= s.kickAt! {
                    s.kickAt = nil; s.nextRoll = s.time + rand(2...4.5)
                    let dir: Double = tx >= s.x ? 1 : -1, dist = rand(30...110)
                    s.objects[i].vx = dir * (2 * Brain.ballFriction * dist).squareRoot()
                    if rand(0...1) < 0.35 { jump(height: 16, length: 0.4) }   // a pounce after it
                }
            }
        case .carry, .climb:
            if let ph = a.phase, ph.hasPrefix("bat:"), a.remaining <= 0, let id = a.target, let i = s.objects.firstIndex(where: { $0.id == id }) {
                let left = (Int(ph.dropFirst(4)) ?? 1) - 1
                let r = catRange(s.perch ?? "floor", env) ?? s.x...s.x
                if left > 0 && clamp(s.objects[i].x + s.facing * 12, r) == s.objects[i].x + s.facing * 12 {   // a pat along the edge
                    s.objects[i].x += s.facing * 12; a.destX = s.objects[i].x - s.facing * 22
                    s.swatUntil = s.time + 0.4; a.phase = "bat:\(left)"; a.remaining = rand(1.2...2.2)
                } else {   // ...and off it goes: it watches it fall and bounce
                    s.swatUntil = s.time + 0.4
                    s.toss = Toss(id: id, x0: s.objects[i].x, y0: s.objects[i].y ?? env.floorY, vx: s.facing * 70, at: s.time, bounce: 0.45)
                    s.objects[i].y = nil
                    a.phase = "watch"; a.remaining = 2.5
                }
            }
        case .hunt: huntTick(&a, env)
        case .stalk: stalkTick(&a, env)
        case .box:
            let near = env.cursorX.map { cx in env.cursorY.map { hypot(cx - s.x, $0 - env.floorY) < 160 } ?? false } ?? false
            if a.phase == "pop" { if s.time - (s.huntAt ?? 0) > 1.4 { a.phase = nil } }
            else if near, s.time - (s.cursorMovedAt ?? -1e9) < 0.3, s.time >= (s.nextRoll ?? 0) { a.phase = "pop"; s.huntAt = s.time; s.nextRoll = s.time + 20 }
            else if rand(0...1) < dt / 25 { a.phase = a.phase == "paws" || mood < 0.55 ? nil : "paws" }
        case .groom, .knead, .sit, .idle, .snub: break
        default: break
        }
        s.needs.clamp()
    }

    /// Butterfly: watches it, then swats and leaps at it. Mostly misses; sometimes catches it, cups it, peeks, and it flutters off unharmed.
    mutating func huntTick(_ a: inout Activity, _ env: Environment) {
        guard var p = s.prey else { a.remaining = 0; return }
        defer { s.prey = p }
        let t = s.time - (s.huntAt ?? s.time)
        s.needs.boredom -= 0.2 / 40; s.needs.clamp()
        switch a.phase {
        case "cup"?: if t > 2.6 { a.phase = "peek"; s.huntAt = s.time }
        case "peek"?: if t > 1.4 { p.caught = false; p.nextTurn = -1; p.vx = s.facing * 30; a.phase = "watch"; s.huntAt = s.time; a.remaining = 2.5 }
        case "watch"?: break
        default:
            s.facing = p.x >= s.x ? 1 : -1
            guard t > 2, s.jumpAt == nil, s.time >= (s.nextRoll ?? 0) else { break }
            s.nextRoll = s.time + rand(1.2...2.6)
            if abs(p.x - s.x) > 45 { a.destX = clamp(p.x - s.facing * 30, env.minX...env.maxX); break }
            a.total = (a.total ?? 0) + 1
            if p.h > 40 { jump(height: 30, length: 0.5) } else { s.swatUntil = s.time + 0.5 }
            if rand(0...1) < 0.18 { a.phase = "cup"; s.huntAt = s.time; p.caught = true; a.remaining = 10 }
            else if (a.total ?? 0) >= 6 { p.nextTurn = -1; a.phase = "watch"; s.huntAt = s.time; a.remaining = 2.5 }   // it got away
        }
    }

    /// Your cursor, moving slowly near it: creeps up, wiggles its rump, pounces — landing just short.
    /// Gives up if the cursor stops or wanders off; never follows it across the screen.
    mutating func stalkTick(_ a: inout Activity, _ env: Environment) {
        guard let cx = env.cursorX, let sx = s.stalkX, abs(cx - sx) < 250,
              a.phase == "pounce" || s.time - (s.cursorMovedAt ?? -1e9) < 1.5 else { a.remaining = 0; a.destX = nil; return }
        let dir: Double = cx >= s.x ? 1 : -1
        switch a.phase {
        case "wiggle"?:
            if s.time - (s.huntAt ?? s.time) > 1.1 {
                a.phase = "pounce"; jump(height: 20, length: 0.45)
                a.destX = clamp(cx - dir * 24, env.minX...env.maxX); a.running = true; a.remaining = 1.2
            }
        case "pounce"?: break
        default:
            if abs(cx - s.x) > 70 { a.destX = clamp(cx - dir * 60, env.minX...env.maxX) }
            else { a.destX = nil; a.phase = "wiggle"; s.huntAt = s.time; s.facing = dir }
        }
    }

    /// Notices the cursor: glances at it, and — when playful — stalks it if it moves slowly nearby (a few times an hour at most).
    mutating func catAttention(_ dt: Double, _ env: Environment) {
        let y = s.y ?? env.floorY
        var speed = 0.0
        if let cx = env.cursorX, let cy = env.cursorY {
            let d = hypot(cx - (s.lastCursorX ?? cx), cy - (s.lastCursorY ?? cy))
            if d > 0.4 { s.cursorMovedAt = s.time }   // even a slow creep counts
            speed = d / max(dt, 0.01)
        }
        s.lastCursorX = env.cursorX; s.lastCursorY = env.cursorY
        let near = env.cursorX.map { cx in env.cursorY.map { hypot(cx - s.x, $0 - (y - 24)) } ?? 1e9 } ?? 1e9
        if let until = s.attentionUntil, s.time > until || near > 220 { s.attention = nil; s.attentionUntil = nil }
        let a = s.activity.act
        guard s.flight == nil, s.time - (s.cursorMovedAt ?? -1e9) < 0.3, [.idle, .sit, .lookAround, .wander, .groom].contains(a) else { return }
        let p = s.personality
        if !calm, near < 150, speed > 5, speed < 300, s.perch == "floor", s.needs.tiredness < 0.7,
           s.time - (s.lastDone[.stalk] ?? -1e9) > 900 / flavor.mischief,
           rand(0...1) < dt * 0.25 * p.playfulness * flavor.mischief * mood {
            finish(); start(.stalk, target: nil, env); return
        }
        if near < 200, s.attention == nil, s.time >= (s.attentionCooldown ?? 0) {
            s.attentionCooldown = s.time + rand(10...30)
            s.attention = .head; s.attentionUntil = s.time + rand(1.5...4)
        }
    }

    // MARK: - The tick

    public mutating func update(dt: Double, env: Environment) {
        defer { if let c = s.carrying, let i = s.objects.firstIndex(where: { $0.id == c }) { s.objects[i].x = s.x + s.facing * 22; s.objects[i].y = nil; s.objects[i].vx = nil } }
        s.time += dt
        calm = env.reduceMotion
        let circ = Self.catSleepiness(hour: env.hour)
        if s.lastIdle > Brain.awayAfter && env.userIdle < 5 { welcomeBack(env: env) }
        s.lastIdle = env.userIdle
        evolveNeeds(dt, circ: circ)
        s.needs.hunger += dt / (5 * 3600) * 0.8 * flavor.food   // small, frequent meals
        s.needs.clamp()
        decayPreferences(dt)
        updateBond(dt, env)
        updateBoxAndToys(dt, env)
        if s.emote != nil && s.time > s.emoteUntil { s.emote = nil }
        if let at = s.jumpAt, s.time - at >= (s.jumpLen ?? 0) + Brain.jumpLand { s.jumpAt = nil }
        if let tu = s.tailUntil, s.time > tu { s.tail = nil; s.tailUntil = nil }
        catAttention(dt, env)

        if s.flight != nil { catFlightTick(env); return }   // leaping, climbing or falling: nothing else until it lands
        if let h = s.hangUntil {   // hanging on to an edge: pulls itself up, or drops
            guard s.time >= h else { return }
            s.hangUntil = nil
            let to = s.route?.first ?? "floor"
            if rand(0...1) < 0.65, let y1 = catY(to, env) {
                s.route?.removeFirst()
                s.flight = Flight(kind: .climb, x0: s.x, y0: s.y ?? y1, x1: s.x + s.facing * 6, y1: y1, vx: 0, vy: 0, start: s.time, len: 0.6, to: to,
                                  dx: windowID(to).flatMap { id in env.windows.first { $0.id == id } }.map { s.x + s.facing * 6 - $0.box.x })
            } else { catFall(env, startled: false) }
            return
        }
        guard catPerchTick(dt, env) else { return }

        if s.time >= s.nextInterruptCheck {
            s.nextInterruptCheck = s.time + 3
            if shouldInterrupt() && s.activity.act != .snub { finish(); decide(env); return }
            let act = s.activity.act
            if env.systemBusy && s.perch != "cubby" && ![.eat, .drink, .kennel].contains(act) && s.activity.phase != "falling" {   // the Mac's busy: into its cubby
                finish(); start(.kennel, target: "cubby", env); s.busyRetreat = true; return
            }
        }
        var a = s.activity
        if a.act == .kennel && s.perch == "cubby" {
            if env.systemBusy { a.remaining = max(a.remaining, 30) }
            else if s.busyRetreat == true { a.remaining = min(a.remaining, rand(20...90)); s.busyRetreat = nil }
        }
        if let dest = a.destX {
            let step = (a.running == true && !calm && a.act != .zoomies ? Act.runSpeed : a.act.speed) * dt, d = dest - s.x
            if abs(d) <= step { s.x = dest; a.destX = nil; if !catStep(&a, env) { catArrive(&a, env) } }
            else { s.x += d > 0 ? step : -step; s.facing = d > 0 ? 1 : -1 }
            if let id = windowID(s.perch), let w = env.windows.first(where: { $0.id == id }) { s.perchDX = s.x - w.box.x }
            if [.zoomies, .stalk, .play, .hunt].contains(a.act) { a.remaining -= dt }
            if a.act == .stalk || a.act == .hunt { if a.act == .stalk { stalkTick(&a, env) } else { huntTick(&a, env) } }
        } else if let r = s.route, !r.isEmpty {   // still on its way (a leap was put off): carry on
            catStep(&a, env)
        } else {
            a.remaining -= dt
            catPerform(&a, dt, env)
        }
        s.activity = a
        let rolling = a.act == .play && s.objects.contains { $0.id == a.target && $0.vx != nil }
        guard s.flight == nil, a.remaining <= 0, a.destX == nil || [.zoomies, .stalk, .play, .hunt].contains(a.act), !rolling,
              (s.route ?? []).isEmpty || a.destX != nil else { return }
        catEnd(env)
    }

    mutating func catEnd(_ env: Environment) {
        let a = s.activity
        if a.phase == "landed" {   // after a fall: a "meant to do that" groom, or (after a splat) a scramble off
            let splat = s.splat == true
            finish(); s.splat = nil
            if splat { start(.wander, target: nil, env); s.activity.running = !calm; s.activity.destX = clamp(s.x + s.facing * rand(60...120), env.minX...env.maxX) }
            else { start(.groom, target: nil, env); s.activity.phase = "smug"; s.activity.remaining = rand(3...5) }
            return
        }
        if a.phase == "flick" {   // annoyed: walks off, away from you
            let away: Double = env.cursorX.map { $0 > s.x ? -1 : 1 } ?? -s.facing
            finish(); start(.wander, target: nil, env)
            s.route = nil; s.activity.destX = clamp(s.x + away * rand(120...220), (catRange(s.perch ?? "floor", env) ?? env.minX...env.maxX))
            return
        }
        if a.act == .hunt, var p = s.prey { p.caught = false; p.nextTurn = -1; s.prey = p }   // it flutters off
        if a.phase == "watch" && (a.act == .carry || a.act == .climb) {   // knocked its toy off: once it's down, hops down after it
            if s.toss != nil { s.activity.remaining = 0.3; return }
            finish(); catGetDown(env); return
        }
        finish(); decide(env)
    }

    /// Earned affection: grows with time spent near you while you're at the Mac, fades slowly while you're away (never below its floor).
    mutating func updateBond(_ dt: Double, _ env: Environment) {
        var bond = s.bond ?? 0.05
        if env.userIdle < 30, let cx = env.cursorX, let cy = env.cursorY, hypot(cx - s.x, cy - (s.y ?? env.floorY)) < 350 {
            bond += dt / (20 * 3600) * flavor.warm
        } else if env.userIdle > Brain.awayAfter { bond -= dt / (4 * 86400) }
        bond = min(1, max(s.bondFloor ?? 0.05, bond))
        s.bond = bond
        s.bondFloor = max(s.bondFloor ?? 0.05, 0.4 * bond)
    }

    /// The box turns up every day or two for a few hours; batted toys roll; toys knocked off fall and bounce;
    /// a butterfly flutters about (and away).
    mutating func updateBoxAndToys(_ dt: Double, _ env: Environment) {
        if s.box == nil, s.time >= (s.nextBoxAt ?? 0) {
            let lo = catTreeX + 170, hi = max(lo, env.maxX - 60)
            let r = rand(0...1)
            s.box = CatBox(x: rand(lo...hi), style: r < 0.5 ? .big : r < 0.75 ? .small : .tipped, until: s.time + rand((2 * 3600)...(5 * 3600)))
            s.objects.removeAll { $0.kind == .box }
            s.objects.append(PetObject(id: "box", kind: .box, x: s.box!.x, addedAt: s.time))
        } else if let b = s.box, s.time > b.until + (b.visited ? 0 : 8 * 3600), s.perch != "box" {   // it stays until the cat has had a look
            s.box = nil; s.objects.removeAll { $0.kind == .box }
            s.nextBoxAt = s.time + rand((24 * 3600)...(48 * 3600))
        }
        for i in s.objects.indices where s.objects[i].y == nil { if let v = s.objects[i].vx { roll(i, v, dt, env) } }
        if let t = s.toss, let i = s.objects.firstIndex(where: { $0.id == t.id }) {
            let e = s.time - t.at, T = t.duration(floorY: env.floorY)
            s.objects[i].x = clamp(t.x0 + t.vx * min(e, T), env.minX...env.maxX)
            if e >= T { s.toss = nil }
        }
        // a toy left up high (its cat went off) tumbles down
        let batting = s.activity.phase.map { $0.hasPrefix("bat:") } == true
        for i in s.objects.indices where s.objects[i].y != nil && !batting && s.toss == nil {
            s.toss = Toss(id: s.objects[i].id, x0: s.objects[i].x, y0: s.objects[i].y!, vx: 0, at: s.time, bounce: 0.45)
            s.objects[i].y = nil
        }
        if var p = s.prey {
            if p.caught { p.x = s.x + s.facing * 20; p.h = 4 }
            else {
                p.x += p.vx * dt
                if p.nextTurn < 0 { p.h += 40 * dt }   // fluttering off, up and away
                else {
                    p.h = 30 + 14 * sin(s.time * 2.3)
                    let lo = max(env.minX, s.x - 180), hi = min(env.maxX, s.x + 180)
                    if p.x < lo || p.x > hi || s.time >= p.nextTurn { p.vx = -p.vx * (p.x < lo || p.x > hi ? 1 : rand(0.7...1.3)); p.nextTurn = s.time + rand(1.5...3); p.x = clamp(p.x, lo...max(lo, hi)) }
                }
            }
            s.prey = p.h > 300 ? nil : p
        }
    }

    // MARK: - You

    /// A click: content → a slow blink or a belly roll (click again → a playful swat); grumpy → ear flick, tail lash, walks off;
    /// asleep → one eye opens, and closes again.
    public mutating func poke(env: Environment) {
        guard s.flight == nil, s.hangUntil == nil else { return }
        let a = s.activity
        if a.act == .snub { s.tail = "flick"; s.tailUntil = s.time + 1.5; return }   // still cross with you
        if a.act == .sleep || (a.act == .kennel && s.perch == "cubby") { s.peekUntil = s.time + 1.6; return }
        if a.act == .react && a.phase == "belly" { s.swatUntil = s.time + 0.6; return }
        if [.eat, .drink].contains(a.act) || a.phase == "falling" || a.phase == "landed" { return }
        let bond = s.bond ?? 0
        let content = mood > 0.45 && rand(0...1) < 0.25 + 0.6 * bond + 0.2 * s.personality.affection - 0.25 * (flavor.grumpy - 1)
        finish()
        s.route = nil; s.goalX = nil
        if content {
            s.bond = min(1, bond + 0.01)
            if rand(0...1) < 0.2 * flavor.chatty { setEmote("mrrp", 1.5) }
            if bond > 0.45 && rand(0...1) < 0.5 && s.perch == "floor" {
                s.activity = Activity(act: .react, target: nil, destX: nil, remaining: rand(4...6), started: s.time); s.activity.phase = "belly"
            } else {
                s.activity = Activity(act: .sit, target: nil, destX: nil, remaining: rand(3...5), started: s.time); s.activity.front = true; s.activity.phase = "blink"
            }
            s.purrUntil = s.time + s.activity.remaining
        } else {
            s.tail = "flick"; s.tailUntil = s.time + 1.6
            s.activity = Activity(act: .react, target: nil, destX: nil, remaining: 1.2, started: s.time); s.activity.phase = "flick"
        }
    }

    /// You're back. After a long absence it turns its back on you for a minute ("where were you"), then forgives you;
    /// otherwise it may come over to say hello, tail up.
    public mutating func welcomeBack(env: Environment) {
        s.greetBoostUntil = s.time + 180
        guard s.flight == nil, s.hangUntil == nil, ![.eat, .drink, .react].contains(s.activity.act) else { return }
        if s.activity.act == .sleep && s.needs.tiredness > 0.55 { return }
        if s.snubPending == true || s.lastIdle > 6 * 3600 {
            s.snubPending = nil
            finish(); s.route = nil
            s.activity = Activity(act: .snub, target: nil, destX: nil, remaining: rand(50...70), started: s.time)
            return
        }
        if rand(0...1) < 0.3 * flavor.chatty { setEmote("mrrp", 1.5) }
    }

    /// App relaunch: it's on its tree, asleep; after a long time away it'll snub you when you're back.
    public mutating func resume(afterOffline secs: Double) { driftNeeds(secs); catResume(secs) }

    public mutating func debugStart(_ act: Act, target: String?, env: Environment) {
        calm = env.reduceMotion
        s.attention = nil
        if act == .eat { s.needs.hunger = max(s.needs.hunger, 0.7) }
        if act == .drink { s.needs.thirst = max(s.needs.thirst, 0.7) }
        if act == .sleep { s.needs.tiredness = max(s.needs.tiredness, 0.6) }
        finish(); start(act, target: target, env)
    }

    mutating func catResume(_ secs: Double) {
        s.flight = nil; s.route = nil; s.goalX = nil; s.hangUntil = nil; s.carrying = nil; s.toss = nil; s.prey = nil
        for i in s.objects.indices { s.objects[i].y = nil; s.objects[i].vx = nil }
        s.perch = "top"; s.y = nil; s.x = catTreeX + 16
        s.activity = Activity(act: .sleep, target: "top", destX: nil, remaining: rand(20...90), started: s.time)
        if secs > 12 * 3600 { s.snubPending = true }
    }

    public var pose: Pose {
        let a = s.activity
        var p = Pose(x: s.x, facing: s.facing, anim: .stand, carrying: s.carrying, emote: s.emote, twitch: s.time < s.twitchUntil)
        p.y = s.y; p.act = a.act; p.attention = s.attention
        p.lookX = s.lastCursorX; p.lookY = s.lastCursorY
        p.purr = s.time < (s.purrUntil ?? 0)
        p.inKennel = s.perch == "cubby" || (s.flight?.to == "cubby")
        if let l = s.landAt, s.time - l < 2 { p.landed = s.time - l }
        if let f = s.flight {
            let t = (s.time - f.start) / f.len
            switch f.kind {
            case .fall: p.cat = s.personality.clumsy < 0.5 && t < 0.45 ? .twist : .fall
            case .climb: p.cat = abs(f.x1 - f.x0) > abs(f.y1 - f.y0) ? .walk : .climb
            default: p.cat = t < 0 ? .crouch : t > 0.85 ? .pounce : .leap
            }
            return p
        }
        if s.hangUntil != nil { p.cat = .hang; return p }
        if let at = s.jumpAt, let len = s.jumpLen, len > 0, s.time >= at, s.time <= at + len { p.jump = (s.time - at) / len; p.jumpHeight = s.jumpHeight ?? 0 }
        let swat = s.time < (s.swatUntil ?? 0)
        if a.destX != nil {
            p.anim = .walk
            p.cat = s.carrying != nil ? .carry : a.act == .stalk && a.phase != "pounce" ? .crouch : (a.running == true || a.act == .zoomies) && !calm ? .run : .walk
            if p.jump != nil { p.cat = .leap }
            return p
        }
        if p.jump != nil { p.cat = .leap; return p }
        if s.time < (s.wobbleUntil ?? 0) { p.cat = s.rideSince != nil ? .crouch : .pounce; return p }   // holding on to a dragged window, or soaking up a landing
        if let tail = s.tail, [Act.idle, .sit, .lookAround, .wander, .react, .snub].contains(a.act) || a.phase == "falling" {
            p.cat = tail == "puff" ? .puff : .flick; if a.act != .snub { return p }
        }
        switch a.act {
        case .sleep:
            p.anim = .sleep; p.emote = "z"
            p.cat = s.time < (s.peekUntil ?? 0) ? .peek : .sleep
            if s.perch == "box" { p.boxMoment = .tail }
        case .kennel: p.cat = s.time < (s.peekUntil ?? 0) ? .peek : s.needs.tiredness > 0.3 ? .sleep : .loaf; if p.cat == .sleep { p.anim = .sleep }
        case .eat: p.cat = .eat
        case .drink: p.cat = .drink
        case .groom: p.cat = .groom
        case .knead: p.cat = .knead
        case .scratch: p.cat = .scratch
        case .stretch: p.cat = .stretch
        case .snub: p.cat = .snub
        case .play where a.target == "wand": p.cat = swat ? .swat : .alert
        case .play: p.cat = s.kickAt != nil || swat ? .crouch : .swish
        case .carry, .climb:
            if a.phase == "stare" { p.cat = s.time.truncatingRemainder(dividingBy: 4) < 2 ? .alert : .swish }
            else if let ph = a.phase, ph.hasPrefix("bat:") { p.cat = swat ? .swat : .crouch }
            else if a.phase == "watch" { p.cat = .alert }
            else { p.cat = (s.personality.laziness > 0.5) == (Int(s.time / 40) % 2 == 0) ? .loaf : .sit }
        case .hunt:
            switch a.phase { case "cup"?, "peek"?: p.cat = .cup; case "watch"?: p.cat = .alert; default: p.cat = swat ? .swat : .swish }
        case .stalk: p.cat = .crouch; p.wobble = a.phase == "wiggle"   // the rump wiggle
        case .box:
            let style = s.box?.style ?? .big
            p.boxMoment = style == .small ? .squeezed : style == .tipped ? .tipped : a.phase == "pop" ? .popUp : a.phase == "paws" ? .paws : .peek
            p.cat = p.boxMoment == .popUp ? .alert : p.boxMoment == .squeezed || p.boxMoment == .tipped ? .loaf : .sit
        case .react:
            switch a.phase {
            case "belly"?: p.cat = swat ? .bellySwat : .belly
            case "flick"?: p.cat = .flick
            case "landed"?: p.cat = s.splat == true ? .splat : (p.landed ?? 1) < 0.5 ? .crouch : .stand
            default: p.cat = .puff
            }
        case .greet: p.cat = .greet; p.front = false
        case .sit where a.front == true: p.cat = a.phase == "blink" || ((s.bond ?? 0) > 0.5 && s.time.truncatingRemainder(dividingBy: 7) < 0.9) ? .frontBlink : .front; p.front = true
        case .sit, .idle, .lookAround:
            if s.attention == .head { p.cat = .swish }
            else if a.act == .idle && (s.personality.laziness > 0.5) == (Int(s.time / 50) % 2 == 0) { p.cat = .loaf }
            else { p.cat = mood > 0.6 ? .curl : .sit }
        case .zoomies: p.cat = .run
        default: p.cat = .stand
        }
        return p
    }

    // MARK: - Testing hooks

    /// Debug menu: put the cat on a window top now (the lowest one it may stand on), to try dragging and closing it.
    public mutating func debugCatOnWindow(env: Environment) {
        guard let (w, xs) = perchableWindows(env).max(by: { $0.win.box.y < $1.win.box.y }) else { return }
        finish(); s.flight = nil; s.route = nil; s.hangUntil = nil
        s.perch = "w:\(w.id)"; s.x = xs[xs.count / 2]; s.perchDX = s.x - w.box.x; s.y = w.box.y
        s.activity = Activity(act: .climb, target: nil, destX: nil, remaining: 60, started: s.time)
    }

    /// Debug menu: behave as if the window it's on was just closed (it falls).
    public mutating func debugWindowClosed(env: Environment) {
        guard s.flight == nil, windowID(s.perch) != nil else { return }
        catFall(env)
    }

    /// Debug menu: the box turns up now (big, small or tipped), and the cat goes to investigate.
    public mutating func debugBox(_ style: CatBox.Style, env: Environment) {
        s.nextBoxAt = s.time; s.box = nil
        updateBoxAndToys(0, env)
        s.box?.style = style
        finish(); start(.box, target: "box", env)
    }
}
