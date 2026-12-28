// The window behind onboarding_try.py. A try-out, not app code.
import AppKit

struct Step: Decodable { let frames: [String]; let each: Double; let n: Int; let to: Double?; var length: Double { each * Double(n) } }
struct Beat: Decodable { let frame: String, secs: Double
    init(from d: Decoder) throws { var c = try d.unkeyedContainer(); frame = try c.decode(String.self); secs = try c.decode(Double.self) } }
struct Info: Decodable { let species: String; let intro, loop: [Beat] }
struct Move: Decodable { let frames: [String]; let each, speed: Double, out: [Double], land: String }
struct Garden: Decodable {
    let images: [String: [Int]], pets: [String: Info], quiet: [String], flies: [[Int]], ball: [Int], spots: [String: [Int]], idle: [String: String]
    let wait: [String: [String: [Step]]], plain: [[[UInt8]]], shade: [[UInt8]], others, skip, again, bring, tag, front: [Int]
    let glyphs: [String: [Int]], move: [String: Move]
}
setvbuf(stdout, nil, _IONBF, 0)
let dir = CommandLine.arguments[1], W = 320, H = 192
let data = try! JSONDecoder().decode(Garden.self, from: Data(contentsOf: URL(fileURLWithPath: dir + "/garden.json")))
let blob = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: dir + "/garden.bin")))

final class Pet {
    enum Mode { case rest, act(String), happy, home, come, going, coming }
    let name: String, info: Info; var spot: [Int], front = false, y = 0.0, fromY = 0.0
    var mode = Mode.rest, t = 0.0, x = 0.0, left = false, frame: String, next = Double.random(in: 0.5...5), last = "", from = 0.0
    var busy: Bool { switch mode { case .act(let a): !data.quiet.contains(a); case .home: true; default: false } }
    var turns: Bool { info.species != "bird" && info.species != "owl" }
    init(_ n: String) { name = n; info = data.pets[n]!; spot = data.spots[info.species]!; frame = data.idle[info.species]! }

    var idle: String { front && info.species == "dog" ? "11" : data.idle[info.species]! }   // the dog faces you while you name it
    var move: Move { data.move[info.species]! }
    var takeoff: String { info.species == "owl" ? "15" : "13" }
    func come(_ toFront: Bool) {   // from wherever it is, to the front of the garden or back to its spot
        let f = toFront ? data.front : data.spots[info.species]!; from = Double(spot[0] - f[0]) + x; fromY = Double(spot[1] - f[1]) + y
        let inAir = if case .come = mode, info.species == "cat" { y != 0 && t > 0.25 } else { false }
        spot = [f[0], f[1], spot[2]]; front = toFront; mode = .come; t = inAir ? 0.25 : 0; x = from; y = fromY
    }
    /// How far below its spot's height it stands: 0 but for the lizard, which goes down either side of its rock.
    var side: Double {
        guard info.species == "lizard" else { return 0 }
        let at = Double(spot[0]) + x, top = data.spots["lizard"]!
        return Double(top[1] - spot[1]) + min(Double(data.front[1] - top[1]), max(0, 24 - at, at - 68))
    }
    /// Out of the garden, or into it, by its own way: along the fence, over the lawn, off the rock, through the air.
    func go() { mode = .going; from = x; fromY = y; t = -.random(in: 0...0.5) }
    func enter(within s: Double) { x = move.out[0]; y = move.out[1]; back(within: s) }
    func back(within s: Double) { mode = .coming; from = x; fromY = y; t = -.random(in: 0...s) }   // from wherever it had got to
    var gone: Bool { if case .going = mode { abs(x - move.out[0]) < 0.01 } else { false } }
    var passing: Bool { switch mode { case .going, .coming, .come: true; default: false } }

    func step(_ dt: Double, pointed: Bool, room: Bool, still: Bool, ballFree: Bool, nudge: () -> Void) {
        t += dt
        switch mode {
        case .come:
            left = from > 0
            func arc(_ k: Double, _ h: Double) { x = from * (1 - k); y = fromY * (1 - k) - 4 * h * k * (1 - k) }
            var done = still
            switch info.species {
            case "cat":   // gathers itself, leaps, lands low
                arc(min(1, max(0, t - 0.25) / 0.5), 22); done = done || t > (left ? 1.2 : 1)
                frame = t > 1 ? "0" : t < 0.25 || t > 0.75 ? "6" : t < (fromY < 0 ? 0.42 : 0.62) ? "18" : "19"
            case "dog", "lizard":   // on foot all the way, the lizard down or up the side of its rock
                let secs = abs(from) / move.speed, k = min(1, t / max(0.01, secs)); x = from * (1 - k); y = side; done = done || t > secs + (left ? 0.2 : 0)
                frame = k == 1 ? "0" : move.frames[Int(t / move.each) % move.frames.count]   // stands a moment before it turns round
            default:
                let k = min(1, t / max(0.7, hypot(from, fromY) / 110)); arc(k, 10); done = done || k == 1
                frame = t < 0.15 ? takeoff : k > 0.8 ? move.land : move.frames[Int(t / move.each) % move.frames.count]
            }
            if done { x = 0; y = 0; rest() }
            return
        case .going, .coming:
            guard t > 0 else { if from == 0 { frame = idle; left = false }; return }
            let to = passingOut ? move.out : [0, 0], dx = to[0] - from, dy = to[1] - fromY, secs = hypot(dx, dy) / move.speed, k = min(1, t / max(0.01, secs))
            x = from + dx * k; y = fromY + dy * k; left = dx < 0
            if info.species == "lizard" { y = side }
            if turns, left, !passingOut, k == 1, t < secs + 0.2 { frame = "0"; return }   // stands a moment before it turns round
            frame = !passingOut && k > 0.8 && !turns ? move.land : passingOut && !turns && t < 0.15 ? takeoff : move.frames[Int(t / move.each) % move.frames.count]
            if k == 1, !passingOut { x = 0; y = 0; rest() }
            return
        default: break
        }
        if pointed { if case .happy = mode {} else { mode = .happy; t = 0 } }
        else if case .happy = mode { mode = x == 0 ? .rest : .home; t = 0; from = x; next = .random(in: 2...5) }
        switch mode {
        case .happy:
            var u = t
            for b in info.intro { if u < b.secs { frame = b.frame; return }; u -= b.secs }
            u = u.truncatingRemainder(dividingBy: info.loop.reduce(0) { $0 + $1.secs })
            for b in info.loop { frame = b.frame; if u < b.secs { return }; u -= b.secs }
        case .home:   // walks back to its spot from wherever it was made happy
            let walk = data.wait[info.species]!.values.joined().first { $0.to != nil }!
            let speed = abs(walk.to!) / walk.length, gone = min(abs(from), speed * t)
            x = from - (from < 0 ? -gone : gone); left = turns && from > 0
            frame = walk.frames[Int(t / walk.each) % walk.frames.count]
            if gone >= abs(from) { x = 0; rest() }
        case .act(let a):
            var u = t, at = 0.0
            for (i, s) in data.wait[info.species]![a]!.enumerated() {
                if u < s.length {
                    frame = front && info.species == "dog" && a == "blink" ? "83" : s.frames[Int(u / s.each) % s.frames.count]
                    x = at + ((s.to ?? at) - at) * u / s.length
                    left = turns && (s.to.map { $0 < at } ?? false)
                    if a == "ball", i == 3, ballFree { nudge() }
                    return
                }
                u -= s.length; at = s.to ?? at
            }
            x = 0; rest()
        case .come, .going, .coming: break
        case .rest:
            frame = idle; left = false
            guard t > next else { return }
            let acts = data.wait[info.species]!.keys.filter { $0 != "blink" && $0 != last && ($0 != "ball" || ballFree) && (room || data.quiet.contains($0))
                && !(front && data.wait[info.species]![$0]!.contains { $0.to != nil }) }   // while you name it, only things it can do on the spot
            let blinks = data.wait[info.species]!["blink"] != nil   // lizards don't
            guard let a = still || acts.isEmpty || blinks && Double.random(in: 0..<1) < 0.35 ? (blinks ? "blink" : nil) : acts.randomElement() else { t = 0; return }
            if a != "blink" { last = a }
            mode = .act(a); t = 0
        }
    }
    private var passingOut: Bool { if case .going = mode { true } else { false } }
    func rest() { mode = .rest; t = 0; next = .random(in: 1.5...5); frame = idle; left = false }

    var image: [Int] { data.images[name + "/" + frame]! }
    var origin: (Int, Int) { (spot[0] + Int(x.rounded()) - image[1] / 2, spot[1] - spot[2] + Int(y.rounded())) }
    func box(_ im: [Int]) -> CGRect {   // what is drawn of a frame, where the pet stands now
        var x0 = 99, x1 = 0, y0 = 99, y1 = 0
        for j in 0..<im[2] { for i in 0..<im[1] where blob[im[0] + (j * im[1] + i) * 4 + 3] > 0 { let m = left ? im[1] - 1 - i : i; x0 = min(x0, m); x1 = max(x1, m); y0 = min(y0, j); y1 = max(y1, j) } }
        let o = origin; return CGRect(x: o.0 + x0, y: o.1 + y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
    var hit: CGRect { box(image).union(box(data.images[name + "/" + idle]!)).insetBy(dx: -3, dy: -3) }
}

/// Where things are on the screen, in art pixels from its top left: the garden's corner, its title bar, the floor, the middle of the home.
struct Place { var x = 330.0, y = 110.0, bar = 19.0, floor = 560.0, home = 720.0 }

/// The way home: out of the window by its own way (docs/onboarding-design.md, step 3), over the desktop, and then it stays there.
final class Journey {
    struct Leg { var secs: Double, frames: [String], each = 0.1, to: (Double, Double), left = false, turned = false, up: Double? = nil, loop = false }
    static let g = 900.0
    let pet: Pet, start: (Double, Double); var legs: [Leg] = [], t = 0.0, settled = 0.0, at: (Double, Double), turned = false
    var total: Double { legs.reduce(0) { $0 + $1.secs } }

    init(_ p: Pet, _ s: Place, still: Bool) {
        pet = p; let dir = s.home > s.x + 160 ? 1.0 : -1.0, left = dir < 0
        start = (s.x + Double(p.spot[0]) + p.x, s.y + Double(p.spot[1]) + p.y); at = start; var here = start
        func stay(_ f: [String], _ secs: Double, each: Double = 0.1) { legs.append(Leg(secs: secs, frames: f, each: each, to: here, left: left)) }
        func go(_ x: Double, _ y: Double, _ f: [String], _ each: Double, _ speed: Double, turned: Bool = false) {
            legs.append(Leg(secs: max(0.01, hypot(x - here.0, y - here.1) / speed), frames: f, each: each, to: (x, y), left: x == here.0 ? left : x < here.0, turned: turned)); here = (x, y)
        }
        func hop(_ x: Double, _ y: Double, _ f: [String], over h: Double) {   // up, down, and reaching for the ground
            let v = sqrt(2 * Self.g * (here.1 - min(here.1, y) + h)), secs = (v + sqrt(max(0, v * v + 2 * Self.g * (y - here.1)))) / Self.g
            legs.append(Leg(secs: secs, frames: f, to: (x, y), left: x == here.0 ? left : x < here.0, up: v)); here = (x, y)
        }
        let m = p.move, side = s.x + 160 + dir * 160   // the edge of the window nearest home
        switch p.info.species {
        case _ where still: here = (s.home, s.floor)
        case "dog":
            go(side - dir * 90, here.1, m.frames, m.each, m.speed); stay(["71"], 0.2)
            hop(side - dir * 10, s.floor, ["72", "73"], over: 14)
            if p.name == "mochi" { stay(["74"], 0.25); stay(["75"], 0.35); stay(["76"], 0.9) } else { stay(["71"], 0.25) }   // a clumsy one stumbles
            stay(["0"], 0.2); stay(["13", "14"], 0.8); stay(["0"], 0.3)
            go(s.home - dir * 56, s.floor, m.frames, m.each, m.speed)
        case "cat":
            stay(["6"], 0.3); hop(s.x + 118, s.y + 98, ["18", "19"], over: 10); stay(["6"], 0.3)
            hop(s.x + 160 + dir * 50, s.y - s.bar, ["18", "19"], over: 10); stay(["6"], 0.2)
            go(side - dir * 14, here.1, ["53", "54", "55", "56"], 0.08, 38); stay(["lookDown1", "lookDown2"], 1.4, each: 0.35)
            hop(side + dir * 18, s.floor, ["59", "24", "19"], over: 5); stay(["6"], 0.35)
            go(s.home - dir * 62, s.floor, m.frames, m.each, m.speed); stay(["6"], 0.25)
            hop(s.home - 12, s.floor - 41, ["18", "19"], over: 10); stay(["6"], 0.3); hop(s.home + 11, s.floor - 90, ["18", "19"], over: 8); stay(["6"], 0.2)
        case "bird":
            stay(["13"], 0.2); go(side + dir * 16, s.y + 70, m.frames, m.each, 120)
            legs.append(Leg(secs: 0.95, frames: ["15"] + (1...7).map { "loop\($0)" }, to: here, left: left, loop: true))
            go(s.home - 21 - dir * 12, s.floor - 56, m.frames, m.each, 120); go(s.home - 21, s.floor - 44, ["18"], 0.1, 50)
        case "owl":
            stay(["15"], 0.25); go(side, s.y + 50, m.frames, m.each, 100)
            go(s.home - 23 - dir * 10, s.floor - 70, ["19"], 0.1, 90); go(s.home - 23, s.floor - 60, ["20"], 0.1, 45)
        default:   // over the window's bottom edge and head first down the wallpaper
            let edge = s.y + 192; go(here.0 + dir * 32, edge - 1, m.frames, m.each, m.speed)
            for (i, d) in [14.0, 24, 34, 41].enumerated() { here.1 = edge + d; legs.append(Leg(secs: 0.28, frames: ["over\(i + 1)"], to: here, turned: true)) }
            if s.floor > here.1 { go(here.0, s.floor, ["21", "22", "23", "24"], 0.1, 60, turned: true) }
            here.1 = s.floor; go(s.home - dir * 40, s.floor, m.frames, m.each, m.speed)
            go(s.home - dir * 18, s.floor - 21, m.frames, m.each, m.speed); go(s.home, s.floor - 21, m.frames, m.each, m.speed)
        }
        if still { here = p.info.species == "dog" ? (s.home - dir * 56, s.floor) : p.info.species == "cat" ? (s.home + 11, s.floor - 90) : p.info.species == "bird" ? (s.home - 21, s.floor - 44) : p.info.species == "owl" ? (s.home - 23, s.floor - 60) : (s.home, s.floor - 21) }
        end = here; step(0, still: still)
    }
    var end = (0.0, 0.0)
    var outside: Bool { t > total }

    func step(_ dt: Double, still: Bool) {
        t += dt; var u = t, from = start
        for l in legs {
            if u < l.secs {
                let k = u / l.secs; turned = l.turned; pet.left = l.left
                if l.loop {
                    let a = 2 * .pi * k; at = (from.0 + (l.left ? -26 : 26) * sin(a), from.1 - 26 * (1 - cos(a))); pet.frame = l.frames[Int(k * 8)]
                } else if let v = l.up {
                    at = (from.0 + (l.to.0 - from.0) * k, from.1 - v * u + Self.g * u * u / 2)
                    pet.frame = u < v / Self.g ? l.frames[0] : l.frames.count > 2 && l.secs - u > 0.15 ? l.frames[1] : l.frames.last!
                } else {
                    at = l.turned && l.frames.count == 1 ? l.to : (from.0 + (l.to.0 - from.0) * k, from.1 + (l.to.1 - from.1) * k); pet.frame = l.frames[Int(u / l.each) % l.frames.count]
                }
                return
            }
            u -= l.secs; from = l.to
        }
        if settled == 0 { turned = false; at = end; pet.x = 0; pet.y = 0; pet.front = true; pet.rest() }   // home: from here it does its own small things, on the spot
        settled += max(dt, 0.001); pet.step(dt, pointed: false, room: true, still: still, ballFree: false) {}
    }
}

final class World {
    var pets: [Pet] = [], clock = 0.0, ballAt: Double?, dusk: Bool, pointer: CGPoint?, still = false
    var looks: [String: [String]] = [:]
    enum Stage { case garden, naming, leaving }
    var stage = Stage.garden, waiting: [Pet] = [], name = "", left = 0.0
    /// What a click there does. True when it's Skip.
    func click(_ p: CGPoint) -> Bool {
        func on(_ r: [Int]) -> Bool { CGRect(x: r[0], y: r[1], width: r[2], height: r[3]).contains(p) }
        switch stage {
        case .garden:
            if on(data.skip) { return true }
            if on(data.others) { others() } else if let q = pets.first(where: { $0.hit.contains(p) }) { choose(q) }
        case .naming: if on(data.again) { chooseAgain() } else if on(data.bring) { bring() }
        case .leaving: break
        }
        return false
    }
    func choose(_ p: Pet) {   // the others wander off while you name it
        next = []; again = false; stage = .naming; waiting = pets; name = p.name.capitalized; ballAt = nil
        let rest = still ? [] : pets.filter { $0 !== p }; pets = [p] + rest
        for q in rest { if case .going = q.mode {} else { q.go() } }
        p.come(true)
    }
    func chooseAgain() {   // it goes back to its spot, and the others come back too
        let p = pets[0]; stage = .garden; pets = waiting; waiting = []
        for q in pets { if still { q.x = 0; q.y = 0; q.front = false; q.spot = data.spots[q.info.species]!; q.rest() } else if q === p { q.come(false) } else { q.back(within: 0.4) } }
    }
    var place = Place(), journey: Journey?
    func bring() { guard stage == .naming else { return }; stage = .leaving; left = clock; journey = Journey(pets.removeFirst(), place, still: still) }
    var shut: Bool { stage == .leaving && clock - left > 6 }   // long enough to read; then the window closes behind it and the tag goes up
    var next: [Pet] = [], again = false   // who's waiting outside; "Show me others" clicked once more meanwhile
    init(dusk: Bool, still: Bool = false) { self.dusk = dusk; self.still = still; arrive() }
    func arrive() { pets = pick(); next = []; if !still { pets.forEach { $0.enter(within: 1) } } }
    func others() {
        if still { pets = pick() } else if pets.contains(where: \.passing) { again = true } else { next = pick(); pets.forEach { $0.go() } }
    }
    func pick() -> [Pet] {   // one of each, a different one every time, all 22 within five looks
        let now = (pets + waiting).map(\.name)
        return ["cat", "lizard", "dog", "bird", "owl"].map { s in
            if looks[s, default: []].isEmpty {
                looks[s] = data.pets.filter { $0.value.species == s }.map(\.key).shuffled()
                if now.contains(looks[s]!.last!) { looks[s]!.reverse() }
            }
            return Pet(looks[s]!.removeLast())
        }
    }
    var pointed: Pet? { pointer.flatMap { p in pets.first { $0.hit.contains(p) } } }
    var ballX: Int {
        guard let b = ballAt else { return 0 }
        let t = clock - b
        return Int((t < 0.7 ? 33 * t / 0.7 * (1.4 - 0.4 * t / 0.7) : 33 * pow(1 - min(1, (t - 0.7) / 3.2), 2)).rounded())
    }
    func step(_ dt: Double) {
        clock += dt
        if let j = journey { j.step(dt, still: still); if j.settled > 20, shut { journey = nil; waiting = []; stage = .garden; arrive() } }   // here it starts again
        if let b = ballAt, clock - b > 3.9 { ballAt = nil }
        for (i, n) in next.enumerated() where pets[i].gone { pets[i] = n; n.enter(within: 0.3) }
        if !pets.contains(where: \.passing) { next = []; if again { again = false; others() } }
        let p = pointed
        for q in pets { q.step(dt, pointed: q === p, room: pets.filter(\.busy).count < 2, still: still, ballFree: ballAt == nil) { ballAt = clock } }
    }
    func draw() -> CGImage {
        let bg = data.images[(stage == .garden ? "" : stage == .naming ? "naming-" : "leaving-") + (dusk ? "dusk" : "day")]![0]; var px = Array(blob[bg..<bg + W * H * 4])
        func paste(_ im: [Int], _ x: Int, _ y: Int, flip: Bool = false) {
            for j in 0..<im[2] { for i in 0..<im[1] {
                let s = im[0] + (j * im[1] + (flip ? im[1] - 1 - i : i)) * 4, a = x + i, b = y + j
                if blob[s + 3] > 0, a >= 0, a < W, b >= 0, b < H { for c in 0..<3 { px[(b * W + a) * 4 + c] = blob[s + c] } }
            } }
        }
        let plain = data.plain[dusk ? 1 : 0], z = data.shade[dusk ? 1 : 0]
        func shadow(_ x: Int, _ y: Int, _ rx: Double, _ ry: Double) {   // only on bare grass, so tufts stay in front
            for j in y - Int(ry)...y + Int(ry) { for i in x - Int(rx)...x + Int(rx) where i >= 0 && i < W && pow(Double(i - x) / rx, 2) + pow(Double(j - y) / ry, 2) <= 1 {
                let o = (j * W + i) * 4; if plain.contains(Array(px[o..<o + 3])) { for c in 0..<3 { px[o + c] = z[c] } }
            } }
        }
        if stage == .naming, let p = pets.first {   // on the lawn, whoever it is
            if p.y == 0 { shadow(p.spot[0] - (p.turns ? 2 : 0) + Int(p.x.rounded()), 158, p.turns ? 18 : 8, 2.2) }
        }
        do { for p in pets where p.info.species == "dog" && !p.front { shadow(p.spot[0] - 4 + Int(p.x.rounded()), 158, 21, 2.2) } }
        if stage != .naming {
        shadow(208 + ballX, 160, 6, 1.4)
        paste(data.images[dusk ? "ball-dusk" : "ball-day"]!, data.ball[0] + ballX, data.ball[1])
        }
        if stage == .naming {
            for p in pets.dropFirst() + (pets[0].passing ? [pets[0]] : []) { let o = p.origin; paste(p.image, o.0, o.1, flip: p.left) }   // leaving behind the tag
            paste(data.images["tag-" + pets[0].info.species]!, data.tag[0], data.tag[1])
            func dot(_ x: Int, _ y: Int, _ c: [UInt8]) { for i in 0..<3 { px[((data.tag[1] + y) * W + data.tag[0] + x) * 4 + i] = c[i] } }
            let (pts, end) = letters(name)
            for p in pts where !pts.contains(Dot(x: p.x + 1, y: p.y + 1)) { dot(p.x + 1, p.y + 1, [0xF2, 0xDC, 0xA0]) }   // stamped in: dark, with a lit edge
            for p in pts { dot(p.x, p.y, [0x5A, 0x34, 0x20]) }
            if Int(clock * 2) % 2 == 0 { for y in 61..<78 { dot(min(end + 1, 95), y, [0x5A, 0x34, 0x20]) } }
        }
        for p in stage == .naming ? pets.prefix(1).filter({ !$0.passing }) : pets { let o = p.origin; paste(p.image, o.0, o.1, flip: p.left) }
        if dusk { for (i, f) in data.flies.enumerated() where stage != .naming || f[0] < data.tag[0] { paste(data.images["fly\((f[2] + (still ? 0 : Int(clock * 1.25) + i)) % 3)"]!, f[0] - 1, f[1] - 1) } }
        return CGImage(width: W, height: H, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

struct Dot: Hashable { let x, y: Int }
/// The name as dots on the tag, and where it ends: the pixel lettering, or a real font when it has no such letter.
func letters(_ s: String) -> (Set<Dot>, Int) {
    var pts = Set<Dot>(); let mid = 52, base = 76
    if s.allSatisfy({ data.glyphs[String($0)] != nil }) {
        let cols = s.flatMap { data.glyphs[String($0)]! + [0] }, big = (cols.count - 1) * 2 <= 76 ? 2 : 1, x0 = mid - cols.count * big / 2
        for (x, bits) in cols.enumerated() { for y in 0..<9 where bits >> y & 1 == 1 { for a in 0..<big { for b in 0..<big { pts.insert(Dot(x: x0 + x * big + a, y: base - 7 * big + y * big + b)) } } } }
        return (pts, x0 + cols.count * big)
    }
    var size = 17.0, line: CTLine, w = 0.0
    repeat {
        size -= 1
        line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: NSColor.white]))
        w = CTLineGetTypographicBounds(line, nil, nil, nil)
    } while w > 84 && size > 6
    let W = 96, H = 32, c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    c.textPosition = CGPoint(x: 2, y: 10); CTLineDraw(line, c)
    let g = c.data!.assumingMemoryBound(to: UInt8.self), x0 = mid - Int(w / 2) - 2
    for y in 0..<H { for x in 0..<W where g[y * W + x] > 110 { pts.insert(Dot(x: min(max(x0 + x, 6), 96), y: base + y - (H - 10))) } }
    return (pts, x0 + 2 + Int(w))
}
/// Up to 14 characters, any language, no emoji.
func tidy(_ s: String) -> String {
    String(s.filter { c in !c.isNewline && !c.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.properties.isEmoji && $0.value > 0x2000 } }.prefix(14))
}

final class View: NSView, NSTextFieldDelegate {
    let desk = Desk()
    let world: World, field = NSTextField(frame: CGRect(x: 280, y: 160, width: 100, height: 22))   // unseen: it gives the tag proper typing, in any language
    init(_ w: World) { world = w; super.init(frame: CGRect(x: 0, y: 0, width: 480, height: 288)); field.alphaValue = 0; field.delegate = self; addSubview(field) }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }   // the first click counts, even when another app is in front
    override func hitTest(_ p: NSPoint) -> NSView? { frame.contains(p) ? self : nil }   // clicks are ours, never the unseen field's
    func controlTextDidChange(_ n: Notification) {
        if let e = field.currentEditor() as? NSTextView, e.hasMarkedText() { return }   // halfway through a character
        let s = tidy(field.stringValue); if s != field.stringValue { field.stringValue = s }
        world.name = s
    }
    func control(_ c: NSControl, textView: NSTextView, doCommandBy s: Selector) -> Bool {
        if s == #selector(NSResponder.insertNewline(_:)) { world.bring(); follow(); return true }
        if s == #selector(NSResponder.cancelOperation(_:)) { NSApp.terminate(nil); return true }
        return s == #selector(NSResponder.insertTab(_:))
    }
    func follow() {   // the keyboard goes where the step needs it
        if world.stage == .naming { field.stringValue = world.name; window!.makeFirstResponder(field); field.currentEditor()?.selectedRange = NSRange(location: (world.name as NSString).length, length: 0) }
        else { window!.makeFirstResponder(self) }
    }
    func tick() {
        world.still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let p = convert(window!.mouseLocationOutsideOfEventStream, from: nil)
        world.pointer = bounds.contains(p) ? CGPoint(x: p.x / 1.5, y: p.y / 1.5) : nil
        if world.stage != .leaving, let s = window!.screen {   // where the garden is now; its home stays where it first showed
            let c = window!.convertToScreen(frame), top = s.frame.maxY
            world.place.x = (c.minX - s.frame.minX) / 1.5; world.place.y = (top - c.maxY) / 1.5; world.place.bar = (window!.frame.height - frame.height) / 1.5
            if desk.alpha == 0 {
                desk.panel.setFrame(s.frame, display: false); world.place.floor = (top - s.visibleFrame.minY) / 1.5
                let r = world.place.x + 400; world.place.home = r + 40 < s.frame.width / 1.5 ? r : max(40, world.place.x - 80)
            }
        }
        world.step(1 / 30); needsDisplay = true; desk.show(world, 1 / 30)
        if world.shut { if window!.isVisible { window!.orderOut(nil) } } else if !window!.isVisible { window!.orderFrontRegardless(); follow() }   // back again, without taking the keyboard
    }
    override func draw(_ r: NSRect) {
        let c = NSGraphicsContext.current!.cgContext; c.interpolationQuality = .none
        c.translateBy(x: 0, y: bounds.height); c.scaleBy(x: 1, y: -1); c.draw(world.draw(), in: bounds)
    }
    override func mouseUp(with e: NSEvent) {
        let q = convert(e.locationInWindow, from: nil), was = world.stage
        if world.click(CGPoint(x: q.x / 1.5, y: q.y / 1.5)) { NSApp.terminate(nil) } else if world.stage != was { follow() }
    }
    override func keyDown(with e: NSEvent) {
        if e.keyCode == 53 { NSApp.terminate(nil) } else if e.charactersIgnoringModifiers?.lowercased() == "d" { world.dusk.toggle() }
    }
}

/// A picture of its own, for the desktop.
func sprite(_ im: [Int], left: Bool = false, turned: Bool = false) -> CGImage {
    let w = im[1], h = im[2]; var px = [UInt8](repeating: 0, count: w * h * 4)
    for j in 0..<h { for i in 0..<w { let s = im[0] + ((turned ? h - 1 - j : j) * w + (left != turned ? w - 1 - i : i)) * 4, o = (j * w + i) * 4; for c in 0..<4 { px[o + c] = blob[s + c] } } }
    return CGImage(width: w, height: h, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: w * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedLast.rawValue),
                   provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
}
/// The home and the pet on the way to it, drawn over the real desktop. Clicks go straight through.
final class Desk {
    let panel = NSPanel(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false), home = CALayer(), pet = CALayer()
    var species = "", alpha = 0.0
    init() {
        panel.isOpaque = false; panel.backgroundColor = .clear; panel.hasShadow = false; panel.ignoresMouseEvents = true; panel.level = .floating; panel.hidesOnDeactivate = false
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary]; let v = NSView(); v.wantsLayer = true; panel.contentView = v
        for l in [home, pet] { l.magnificationFilter = .nearest; l.anchorPoint = .zero; v.layer!.addSublayer(l) }
    }
    func show(_ w: World, _ dt: Double) {
        if w.stage == .naming, let s = w.pets.first?.info.species, s != species { species = s; alpha = 0 }
        alpha = min(1, max(0, alpha + (w.stage == .garden ? -dt : dt / 2)))
        guard alpha > 0, !species.isEmpty else { species = ""; panel.orderOut(nil); return }
        CATransaction.begin(); CATransaction.setDisableActions(true); defer { CATransaction.commit() }
        func put(_ l: CALayer, _ im: CGImage, _ x: Double, _ top: Double) {
            l.contents = im; l.frame = CGRect(x: x.rounded() * 1.5, y: panel.frame.height - (top.rounded() + Double(im.height)) * 1.5, width: Double(im.width) * 1.5, height: Double(im.height) * 1.5)
        }
        let h = data.images[(w.shut && (w.journey?.outside ?? false) ? "home-" : "bare-") + species]!
        put(home, sprite(h), w.place.home - Double(h[1]) / 2, w.place.floor - Double(h[2])); home.opacity = Float(alpha)
        pet.isHidden = w.journey == nil
        if let j = w.journey { let im = j.pet.image; put(pet, sprite(im, left: j.pet.left, turned: j.turned), j.at.0 - Double(im[1] / 2), j.at.1 - Double(j.turned ? im[2] : j.pet.spot[2])); pet.opacity = w.still ? Float(min(1, j.t)) : 1 }
        if !panel.isVisible { panel.orderFrontRegardless() }
    }
}

func save(_ w: World, _ path: String) { try! NSBitmapImageRep(cgImage: w.draw()).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)) }

if CommandLine.arguments.contains("--check") {
    let w = World(dusk: false); var seen = Set(w.pets.map(\.name)), mid = 0, shot = false, moved = 0.0
    for _ in 0..<4 { w.others(); for _ in 0..<30 * 9 { w.step(1 / 30) }; precondition(!w.pets.contains(where: \.passing), "still coming or going after 9 s"); seen.formUnion(w.pets.map(\.name)) }
    precondition(seen.count == 22, "five looks must show all 22")
    var hold = 0, old: [String: Double] = [:]
    for i in 0..<30 * 600 {
        w.pointer = nil
        if hold > 0, let p = w.pets.first(where: { if case .happy = $0.mode { true } else { false } }) { hold -= 1; w.pointer = CGPoint(x: p.hit.midX, y: p.hit.midY) }
        else if hold > 0 { hold = 0 }
        else if i % 200 == 0, let p = w.pets.first(where: { abs($0.x) > 5 }) ?? w.pets.randomElement() { w.pointer = CGPoint(x: p.hit.midX, y: p.hit.midY); hold = 75; if abs(p.x) > 5 { mid += 1 } }
        w.step(1 / 30)
        precondition(w.pets.filter(\.busy).count <= 3)   // two by choice, and one more walking home after you pointed at it
        for p in w.pets { moved = max(moved, abs(p.x - old[p.name, default: p.x])); old[p.name] = p.x }
        if !shot, hold == 30, let c = w.pets.first, abs(c.x) > 15, case .happy = c.mode { save(w, dir + "/mid-stroll.png"); shot = true }
    }
    precondition(moved < 1, "a pet jumped \(moved) px in one frame")
    w.pointer = nil; for _ in 0..<30 * 20 { w.still = true; w.step(1 / 30) }
    precondition(w.pets.allSatisfy { $0.x == 0 }, "someone never went home")
    print("ok: 22 pets seen, pointed at \(mid) mid-walk, biggest move \(moved) px a frame, picture \(shot)")

    // Real mouse and key events through a real (unshown) window: choose every pet, name it, bring it home.
    _ = NSApplication.shared
    let v = View(World(dusk: false)), win = NSWindow(contentRect: v.frame, styleMask: [.titled], backing: .buffered, defer: false); win.contentView = v
    win.setFrameOrigin(NSPoint(x: -3000, y: 0)); win.orderBack(nil)   // out of sight, but shown: a hidden window drops clicks
    func click(_ x: Double, _ y: Double) {
        for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] { win.sendEvent(NSEvent.mouseEvent(with: t, location: CGPoint(x: x * 1.5, y: 288 - y * 1.5), modifierFlags: [], timestamp: 0, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!) }
    }
    func click(_ r: [Int]) { click(Double(r[0]) + Double(r[2]) / 2, Double(r[1]) + Double(r[3]) / 2) }
    var at: [String: (Double, Double)] = [:]
    func watch() {   // nobody jumps, and nobody appears or vanishes in sight
        let now = Dictionary(uniqueKeysWithValues: v.world.pets.map { ($0.name, (Double($0.spot[0]) + $0.x, Double($0.spot[1]) + $0.y)) })
        func unseen(_ p: (Double, Double)) -> Bool { p.0 < -20 || p.0 > 340 || p.1 < -20 }
        for (n, p) in now { if let o = at[n] { precondition(hypot(p.0 - o.0, p.1 - o.1) < 12 || unseen(p) && unseen(o), "\(n) jumped from \(o) to \(p)") } else { precondition(unseen(p), "\(n) appeared at \(p)") } }
        for (n, o) in at where now[n] == nil && n != v.world.journey?.pet.name { precondition(unseen(o), "\(n) vanished at \(o)") }
        at = now
    }
    func run(_ s: Double) { watch(); for _ in 0..<Int(s * 30) { v.world.step(1 / 30); watch() } }
    var done = Set<String>()
    for look in 0..<5 {
        for i in 0..<5 {
            run(look + i == 0 ? 6 : 3); let p = v.world.pets[i], n = p.name; click(p.hit.midX, p.hit.midY)
            precondition(v.world.stage == .naming && v.world.pets[0].name == n, "clicking \(n) did nothing"); done.insert(n)
            precondition(win.firstResponder === v.field.currentEditor(), "can't type")
            run(0.3); if look == 0 { save(v.world, dir + "/come-\(p.info.species).png") }
            run(20); precondition(v.world.pets[0].x == 0 && v.world.pets[0].y == 0)
            if look == 0 {
                (v.field.currentEditor() as! NSTextView).insertText(["", " \u{1F43E}é", " the Marvellous", "", " 3"][i], replacementRange: NSRange(location: NSNotFound, length: 0))
                precondition(v.world.name.count <= 14 && !v.world.name.contains("\u{1F43E}"), v.world.name)
                if i == 3 { v.world.name = "मोती"; v.world.dusk = true }
                save(v.world, dir + "/naming-\(p.info.species).png"); v.world.dusk = false
            }
            click(data.again); precondition(v.world.stage == .garden && v.world.pets.map(\.name).contains(n) && v.world.pets.count == 5)
        }
        run(1); let q = v.world.pets[look]; click(q.hit.midX, q.hit.midY); run(1); click(data.bring); precondition(v.world.stage == .leaving, "Bring them home did nothing")
        run(0.8); save(v.world, dir + "/leaving-\(look).png"); at = [:]; for _ in 0..<30 * 90 where v.world.stage != .garden { v.world.step(1 / 30) }; at = [:]; run(4); precondition(v.world.stage == .garden && v.world.pets.count == 5 && !v.world.pets.contains(where: \.passing))
    }
    let before = v.world.pets.map(\.name); click(data.others)
    for i in 0..<12 { run(0.4); save(v.world, dir + String(format: "/swap-%02d.png", i)) }
    run(5); precondition(before != v.world.pets.map(\.name), "Show me others did nothing")
    for wait in [0.1, 0.4, 0.9, 1.6, 6] {   // changing your mind at any moment, even halfway through a swap
        for p in 0..<5 {
            run(6); if p == 3 { click(data.others); run(wait) }
            let q = v.world.pets[p]; guard (10...310).contains(q.hit.midX), (10...160).contains(q.hit.midY) else { continue }
            v.world.choose(q); v.follow()
            func film(_ a: String) { if wait == 6 { for i in 0..<10 { run(0.15); save(v.world, dir + "/\(a)-\(q.info.species)-\(i).png") } } }
            film("front")
            run(wait); click(data.again); precondition(v.world.stage == .garden)
            film("back")
            run(6); precondition(v.world.pets.allSatisfy { !$0.passing && !$0.front && $0.y == 0 }, "someone didn't get back")
        }
    }
    // Everyone's way home, to either side: no jumps, and it ends at its home. One of each is filmed.
    var filmed = Set<String>()
    for n in data.pets.keys.sorted() { for home in [720.0, 250] {
        let p = Pet(n); p.come(true); for _ in 0..<150 { p.step(1 / 30, pointed: false, room: false, still: true, ballFree: false) {} }
        let j = Journey(p, Place(home: home), still: false); var was = j.at, turned = false, i = 0
        let film = home == 720 && filmed.insert(n == "mochi" ? n : p.info.species).inserted
        while j.settled == 0 {
            _ = p.image; j.step(1 / 30, still: false); precondition(hypot(j.at.0 - was.0, j.at.1 - was.1) < 34 || turned != j.turned, "\(n) jumped \(was) \(j.at) \(p.frame)"); was = j.at; turned = j.turned
            if film, i % 6 == 0 { let c = CGContext(data: nil, width: 560, height: 520, bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
                func put(_ im: CGImage, _ x: Double, _ y: Double) { c.draw(im, in: CGRect(x: x.rounded() - 260, y: 580 - y.rounded() - Double(im.height), width: Double(im.width), height: Double(im.height))) }
                c.setFillColor(CGColor(red: 0.85, green: 0.8, blue: 0.74, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 560, height: 520)); c.setFillColor(CGColor(gray: 0.2, alpha: 1)); c.fill(CGRect(x: 0, y: 0, width: 560, height: 20))
                c.setFillColor(CGColor(gray: 0.95, alpha: 1)); c.fill(CGRect(x: 70, y: 580 - 110, width: 320, height: 19))
                v.world.stage = .leaving; v.world.pets = []; put(v.world.draw(), 330, 110); let h = data.images["home-" + p.info.species]!; put(sprite(h), 720 - Double(h[1]) / 2, 560 - Double(h[2]))
                put(sprite(p.image, left: p.left, turned: j.turned), j.at.0 - Double(p.image[1] / 2), j.at.1 - Double(j.turned ? p.image[2] : p.spot[2]))
                try! NSBitmapImageRep(cgImage: c.makeImage()!).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: dir + "/home-\(n == "mochi" ? n : p.info.species)-\(String(format: "%03d", i / 6)).png")) }
            i += 1; precondition(i < 30 * 40, "\(n) never got home")
        }
        for _ in 0..<300 { j.step(1 / 30, still: false); _ = p.image }
        precondition(j.at == j.end && j.t > 3)
    } }
    precondition(done.count == 22); print("ok: clicked, named and brought home; all \(done.count) can be chosen")
    exit(0)
}

final class App: NSObject, NSApplicationDelegate, NSWindowDelegate {
    func windowWillClose(_ n: Notification) { NSApp.terminate(nil) }
    var window: NSWindow!, view: View!
    let awake = ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep, reason: "the pet is moving")   // no naps between frames
    func applicationDidFinishLaunching(_ n: Notification) {
        let h = Calendar.current.component(.hour, from: Date()); view = View(World(dusk: h < 7 || h >= 18, still: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Garden try-out"; window.delegate = self; window.isReleasedWhenClosed = false; window.collectionBehavior = .moveToActiveSpace; window.contentView = view; window.center(); window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view); NSApp.activate(ignoringOtherApps: true)
        RunLoop.main.add(Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.view.tick() }, forMode: .common)
        demo()
    }
    /// --demo [name]: plays itself once with that pet (or the first), to check the real screen without a mouse.
    func demo() {
        guard CommandLine.arguments.contains("--demo") else { return }
        var i = 0
        if let n = CommandLine.arguments.last, let info = data.pets[n] { i = view.world.pets.firstIndex { $0.info.species == info.species }!; let p = Pet(n); p.enter(within: 0); view.world.pets[i] = p }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) { self.view.world.choose(self.view.world.pets[i]); self.view.follow() }
        DispatchQueue.main.asyncAfter(deadline: .now() + 7) { self.view.world.bring(); self.view.follow() }
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { false }   // the garden closes while the pet goes home; windowWillClose quits
}
let app = NSApplication.shared, delegate = App(); app.setActivationPolicy(.regular); app.delegate = delegate; app.run()
