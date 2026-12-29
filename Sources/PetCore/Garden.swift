import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

public struct GardenStep: Decodable, Sendable { let frames: [String]; let each: Double; let n: Int; let to: Double?; var length: Double { each * Double(n) } }
public struct GardenBeat: Decodable, Sendable { let frame: String, secs: Double
    public init(from d: Decoder) throws { var c = try d.unkeyedContainer(); frame = try c.decode(String.self); secs = try c.decode(Double.self) } }
public struct GardenInfo: Decodable, Sendable { public let species: String; let intro, loop: [GardenBeat] }
public struct GardenMove: Decodable, Sendable { let frames: [String]; let each, speed: Double, out: [Double], land: String }
public struct GardenData: Decodable, Sendable {
    public let images: [String: [Int]], pets: [String: GardenInfo], quiet: [String], flies: [[Int]], ball: [Int], spots: [String: [Int]], idle: [String: String]
    public let wait: [String: [String: [GardenStep]]], plain: [[[UInt8]]], shade: [[UInt8]], others, skip, again, bring, done, tag, renameTag, front, tick, tickWindows: [Int], notePoint, notePointWindows: Int, hang: [String: [Int]]
    public let glyphs: [String: [Int]], move: [String: GardenMove]
}

/// The garden's pictures and how everyone in it moves (`garden.json`, `garden.png`, written by tools/art/onboarding_bundle.py).
public final class GardenArt: Sendable {
    public static let W = 320, H = 192
    public let data: GardenData
    /// Every picture's pixels end to end: red, green, blue, alpha. `data.images` says where each starts, and its width and height.
    public let px: [UInt8]
    public init(json: Data, pixels: [UInt8]) throws {
        data = try JSONDecoder().decode(GardenData.self, from: json); px = pixels
        for (n, i) in data.images where i.count != 3 || i[0] + i[1] * i[2] * 4 > px.count { throw CocoaError(.coderInvalidValue, userInfo: [NSDebugDescriptionErrorKey: "garden.png ends before \(n)"]) }
    }
    /// One picture's pixels, facing left or turned head-down if asked.
    public func picture(_ name: String, left: Bool = false, turned: Bool = false) -> (px: [UInt8], w: Int, h: Int)? {
        guard let im = data.images[name] else { return nil }
        let w = im[1], h = im[2]; var out = [UInt8](repeating: 0, count: w * h * 4)
        for j in 0..<h { for i in 0..<w {
            let s = im[0] + ((turned ? h - 1 - j : j) * w + (left != turned ? w - 1 - i : i)) * 4, o = (j * w + i) * 4
            for c in 0..<4 { out[o + c] = px[s + c] }
        } }
        return (out, w, h)
    }

    /// The tag with a name stamped into it, on a picture `w` wide, its top left at `at`.
    public func stampTag(_ species: String, _ name: String, caret: Bool, on px: inout [UInt8], width w: Int, at: [Int], typeset: (String) -> (Set<Dot>, Int)) {
        paste(data.images["tag-" + species]!, at[0], at[1], on: &px, width: w)
        func dot(_ x: Int, _ y: Int, _ c: [UInt8]) { for i in 0..<3 { px[((at[1] + y) * w + at[0] + x) * 4 + i] = c[i] } }
        let (pts, end) = pixelLetters(name) ?? typeset(name)
        for p in pts where !pts.contains(Dot(x: p.x + 1, y: p.y + 1)) { dot(p.x + 1, p.y + 1, [0xF2, 0xDC, 0xA0]) }   // stamped in: dark, with a lit edge
        for p in pts { dot(p.x, p.y, [0x5A, 0x34, 0x20]) }
        if caret { for y in 61..<78 { dot(min(end + 1, 95), y, [0x5A, 0x34, 0x20]) } }
    }
    func paste(_ im: [Int], _ x: Int, _ y: Int, flip: Bool = false, on out: inout [UInt8], width w: Int) {
        let h = out.count / 4 / w
        for j in 0..<im[2] { for i in 0..<im[1] {
            let s = im[0] + (j * im[1] + (flip ? im[1] - 1 - i : i)) * 4, a = x + i, b = y + j
            if px[s + 3] > 0, a >= 0, a < w, b >= 0, b < h { for c in 0..<3 { out[(b * w + a) * 4 + c] = px[s + c] } }
        } }
    }
    /// A name as dots on the tag, and where it ends, in the pixel lettering; nil when it has no such letter.
    func pixelLetters(_ s: String) -> (Set<Dot>, Int)? {
        guard s.allSatisfy({ data.glyphs[String($0)] != nil }) else { return nil }
        var pts = Set<Dot>()
        let cols = s.flatMap { data.glyphs[String($0)]! + [0] }, big = (cols.count - 1) * 2 <= 76 ? 2 : 1, x0 = Dot.mid - cols.count * big / 2
        for (x, bits) in cols.enumerated() { for y in 0..<9 where bits >> y & 1 == 1 { for a in 0..<big { for b in 0..<big { pts.insert(Dot(x: x0 + x * big + a, y: Dot.base - 7 * big + y * big + b)) } } } }
        return (pts, x0 + cols.count * big)
    }
}

/// A dot of a letter, in the tag's own pixels.
public struct Dot: Hashable, Sendable {
    /// The middle of the line the name is stamped on, and its baseline.
    public static let mid = 52, base = 76
    public let x, y: Int
    public init(x: Int, y: Int) { self.x = x; self.y = y }
}
/// Up to 14 characters, any language, no emoji.
public func tidyName(_ s: String) -> String {
    String(s.filter { c in !c.isNewline && !c.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.properties.isEmoji && $0.value > 0x2000 } }.prefix(14))
}

/// One of the pets in the garden: what it does while it waits, when you point at it, and how it comes and goes.
public final class GardenPet {
    public enum Mode { case rest, act(String), happy, home, come, going, coming }
    public let name: String, info: GardenInfo; let art: GardenArt; public internal(set) var spot: [Int], front = false, y = 0.0; var fromY = 0.0
    public internal(set) var mode = Mode.rest, x = 0.0, left = false, frame: String
    var t = 0.0, next = Double.random(in: 0.5...5), last = "", from = 0.0
    var busy: Bool { switch mode { case .act(let a): !art.data.quiet.contains(a); case .home: true; default: false } }
    var turns: Bool { info.species != "bird" && info.species != "owl" }
    init(_ n: String, _ a: GardenArt) { name = n; art = a; info = art.data.pets[n]!; spot = art.data.spots[info.species]!; frame = art.data.idle[info.species]! }

    var idle: String { front && info.species == "dog" ? "11" : art.data.idle[info.species]! }   // the dog faces you while you name it
    var move: GardenMove { art.data.move[info.species]! }
    var takeoff: String { info.species == "owl" ? "15" : "13" }
    func come(_ toFront: Bool) {   // from wherever it is, to the front of the garden or back to its spot
        let f = toFront ? art.data.front : art.data.spots[info.species]!; from = Double(spot[0] - f[0]) + x; fromY = Double(spot[1] - f[1]) + y
        let inAir = if case .come = mode, info.species == "cat" { y != 0 && t > 0.25 } else { false }
        spot = [f[0], f[1], spot[2]]; front = toFront; mode = .come; t = inAir ? 0.25 : 0; x = from; y = fromY
    }
    /// How far below its spot's height it stands: 0 but for the lizard, which goes down either side of its rock.
    var side: Double {
        guard info.species == "lizard" else { return 0 }
        let at = Double(spot[0]) + x, top = art.data.spots["lizard"]!
        return Double(top[1] - spot[1]) + min(Double(art.data.front[1] - top[1]), max(0, 24 - at, at - 68))
    }
    /// Out of the garden, or into it, by its own way: along the fence, over the lawn, off the rock, through the air.
    func go() { mode = .going; from = x; fromY = y; t = -.random(in: 0...0.5) }
    func enter(within s: Double) { x = move.out[0]; y = move.out[1]; back(within: s) }
    func back(within s: Double) { mode = .coming; from = x; fromY = y; t = -.random(in: 0...s) }   // from wherever it had got to
    var gone: Bool { if case .going = mode { abs(x - move.out[0]) < 0.01 } else { false } }
    public var passing: Bool { switch mode { case .going, .coming, .come: true; default: false } }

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
            let walk = art.data.wait[info.species]!.values.joined().first { $0.to != nil }!
            let speed = abs(walk.to!) / walk.length, gone = min(abs(from), speed * t)
            x = from - (from < 0 ? -gone : gone); left = turns && from > 0
            frame = walk.frames[Int(t / walk.each) % walk.frames.count]
            if gone >= abs(from) { x = 0; rest() }
        case .act(let a):
            var u = t, at = 0.0
            for (i, s) in art.data.wait[info.species]![a]!.enumerated() {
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
            let acts = art.data.wait[info.species]!.keys.filter { $0 != "blink" && $0 != last && ($0 != "ball" || ballFree) && (room || art.data.quiet.contains($0))
                && !(front && art.data.wait[info.species]![$0]!.contains { $0.to != nil }) }   // while you name it, only things it can do on the spot
            let blinks = art.data.wait[info.species]!["blink"] != nil   // lizards don't
            guard let a = still || acts.isEmpty || blinks && Double.random(in: 0..<1) < 0.35 ? (blinks ? "blink" : nil) : acts.randomElement() else { t = 0; return }
            if a != "blink" { last = a }
            mode = .act(a); t = 0
        }
    }
    private var passingOut: Bool { if case .going = mode { true } else { false } }
    func rest() { mode = .rest; t = 0; next = .random(in: 1.5...5); frame = idle; left = false }

    public var image: [Int] { art.data.images[name + "/" + frame]! }
    var origin: (Int, Int) { (spot[0] + Int(x.rounded()) - image[1] / 2, spot[1] - spot[2] + Int(y.rounded())) }
    func box(_ im: [Int]) -> CGRect {   // what is drawn of a frame, where the pet stands now
        var x0 = 99, x1 = 0, y0 = 99, y1 = 0
        for j in 0..<im[2] { for i in 0..<im[1] where art.px[im[0] + (j * im[1] + i) * 4 + 3] > 0 { let m = left ? im[1] - 1 - i : i; x0 = min(x0, m); x1 = max(x1, m); y0 = min(y0, j); y1 = max(y1, j) } }
        let o = origin; return CGRect(x: o.0 + x0, y: o.1 + y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
    public var hit: CGRect { box(image).union(box(art.data.images[name + "/" + idle]!)).insetBy(dx: -3, dy: -3) }
}

/// Where things are on the screen, in art pixels from its top left: the garden's corner, its title bar, the floor, the middle of the home.
public struct GardenPlace: Sendable { public init() {}
    public var x = 330.0, y = 110.0, bar = 19.0, floor = 560.0, home = 720.0 }

/// The way home: out of the window by its own way (docs/onboarding-design.md, step 3), over the desktop, and then it stays there.
public final class Journey {
    struct Leg { var secs: Double, frames: [String], each = 0.1, to: (Double, Double), left = false, turned = false, up: Double? = nil, loop = false }
    static let g = 900.0
    public let pet: GardenPet; let start: (Double, Double); var legs: [Leg] = [], t = 0.0, settled = 0.0; public private(set) var at: (Double, Double), turned = false
    var total: Double { legs.reduce(0) { $0 + $1.secs } }

    /// Which way home is from the window: 1 right, -1 left.
    static func side(_ s: GardenPlace) -> Double { s.home > s.x + 160 ? 1 : -1 }
    /// Where each ends up at its home: a dog on its doorstep, a cat on its cushion, a bird and an owl on a branch, a lizard on its rock.
    public static func landing(_ species: String, _ s: GardenPlace) -> (Double, Double) {
        switch species {
        case "dog": (s.home - side(s) * 56, s.floor)
        case "cat": (s.home + 11, s.floor - 90)
        case "bird": (s.home - 21, s.floor - 44)
        case "owl": (s.home - 23, s.floor - 60)
        default: (s.home, s.floor - 21)
        }
    }
    /// Seconds since it set off.
    public var seconds: Double { t }

    init(_ p: GardenPet, _ s: GardenPlace, still: Bool) {
        pet = p; let dir = Self.side(s), left = dir < 0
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
            go(s.home - dir * 86, s.floor, m.frames, m.each, m.speed); go(s.home - dir * 56, s.floor, ["1", "2"], 0.2, 32)   // slows to a walk for the last bit
        case "cat":
            stay(["6"], 0.3); hop(s.x + 118, s.y + 98, ["18", "19"], over: 10); stay(["6"], 0.3)
            hop(s.x + 160 + dir * 50, s.y - s.bar, ["18", "19"], over: 10); stay(["6"], 0.2)
            go(side - dir * 14, here.1, ["53", "54", "55", "56"], 0.08, 38); stay(["lookDown1", "lookDown2"], 1.4, each: 0.35)
            hop(dir > 0 ? min(side + 18, s.home - 62) : max(side - 18, s.home + 62), s.floor, ["59", "24", "19"], over: 5); stay(["6"], 0.35)
            if abs(here.0 - (s.home - dir * 62)) > 4 { go(s.home - dir * 62, s.floor, m.frames, m.each, m.speed); stay(["6"], 0.25) }
            hop(s.home - 12, s.floor - 41, ["18", "19"], over: 10); stay(["6"], 0.3); legs[legs.count - 1].left = false; hop(s.home + 11, s.floor - 90, ["18", "19"], over: 8); stay(["6"], 0.2)
        case "bird":
            stay(["13"], 0.2); go(here.0 + dir * 25, here.1 - 25, m.frames, m.each, 120)
            go(side - dir * 90, min(s.y + 262, s.floor - 90), m.frames, m.each, 120)   // on a slant all the way: straight down looks like a lift
            legs.append(Leg(secs: 0.95, frames: ["15"] + (1...7).map { "loop\($0)" }, to: here, left: left, loop: true))
            go(s.home - 21 - dir * 12, s.floor - 56, m.frames, m.each, 120); go(s.home - 21, s.floor - 44, ["18"], 0.1, 50)
        case "owl":
            stay(["15"], 0.25); go(here.0 + dir * 40, here.1 - 40, m.frames, m.each, 80)
            let far = (s.home - 23 - dir * 10 - here.0, s.floor - 70 - here.1), a = here   // long glides, with a few slow beats between
            for (k, f) in [(0.3, ["19"]), (0.42, m.frames), (0.72, ["19"]), (0.82, m.frames), (1, ["19"])] { go(a.0 + far.0 * k, a.1 + far.1 * k, f, m.each, 90) }
            go(s.home - 23, s.floor - 60, ["20"], 0.1, 45)
        default:   // over the window's bottom edge and head first down the wallpaper
            let edge = s.y + 192; go(here.0 + dir * 32, edge - 1, m.frames, m.each, m.speed)
            for (i, d) in [14.0, 24, 34, 41].enumerated() { here.1 = edge + d; legs.append(Leg(secs: 0.28, frames: ["over\(i + 1)"], to: here, turned: true)) }
            if s.floor > here.1 { go(here.0, s.floor, ["21", "22", "23", "24"], m.each, m.speed, turned: true); legs.append(Leg(secs: 0.2, frames: ["26"], to: here, turned: true)) }
            here.1 = s.floor; go(s.home - dir * 37, s.floor, m.frames, m.each, m.speed)
            go(s.home - dir * 16, s.floor - 21, m.frames, m.each, m.speed * 0.7); go(s.home, s.floor - 21, m.frames, m.each, m.speed)
        }
        end = Self.landing(p.info.species, s); step(0, still: still)
    }
    /// The one who lived here makes way: off the nearest side of the screen, by its own way, from wherever it is (`x`, `y`: its feet).
    public init(leaving name: String, art: GardenArt, x: Double, y: Double, floor: Double, width: Double) {
        pet = GardenPet(name, art); let dir = x > width / 2 ? 1.0 : -1.0, m = pet.move, out = dir > 0 ? width + 40 : -40, left = dir < 0
        start = (x, y); at = start; end = (out, floor); var here = start
        func leg(_ to: (Double, Double), _ f: [String], _ secs: Double, turned: Bool = false, up: Double? = nil) { legs.append(Leg(secs: secs, frames: f, each: m.each, to: to, left: left, turned: turned, up: up)); here = to }
        if !pet.turns {
            leg(here, [pet.takeoff], 0.25); let to = (out, y - 60 - abs(out - x) * 0.25); end = to; leg(to, m.frames, hypot(to.0 - x, to.1 - y) / 130)
        } else {
            let high = pet.info.species == "lizard" && floor - y > 30   // on the wall, the glass or the ceiling
            leg(here, [high ? "21" : "0"], 0.3, turned: high)
            if floor - y > 6 {
                if pet.info.species == "lizard" { leg((x, floor), ["21", "22", "23", "24"], (floor - y) / 70, turned: true) }
                else { let v = sqrt(2 * Self.g * 6); leg((x + dir * 20, floor), pet.info.species == "cat" ? ["18", "19"] : ["72", "73"], (v + sqrt(v * v + 2 * Self.g * (floor - y))) / Self.g, up: v) }
            }
            leg((out, floor), m.frames, abs(out - here.0) / (m.speed * 1.2))
        }
        step(0, still: false)
    }
    var end = (0.0, 0.0)
    /// It has arrived.
    public var home: Bool { t > total }

    public func step(_ dt: Double, still: Bool) {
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

/// The garden itself: who is in it, what clicks do, and what it looks like (docs/onboarding-design.md).
public final class GardenScene {
    public let art: GardenArt
    public private(set) var pets: [GardenPet] = []
    public var pointer: CGPoint?, still = false, dusk: Bool
    /// Chosen with the arrow keys instead of the pointer.
    public var focus: String?
    var clock = 0.0, ballAt: Double?, had: Set<String>, here: String?, usual: (String) -> String
    var looks: [String: [String]] = [:]
    public enum Stage { case garden, naming, leaving }
    public private(set) var stage = Stage.garden
    public var name = ""
    var waiting: [GardenPet] = [], left = 0.0
    public enum Click { case nothing, chosen, again, bring, skip }
    /// What a click there does. Bringing it home is up to whoever owns the window: its home has to be ready first.
    public func click(_ p: CGPoint) -> Click {
        func on(_ r: [Int]) -> Bool { CGRect(x: r[0], y: r[1], width: r[2], height: r[3]).contains(p) }
        switch stage {
        case .garden:
            if on(art.data.skip) { return .skip }
            if on(art.data.others) { others() } else if let q = pets.first(where: { $0.hit.contains(p) }) { choose(q); return .chosen }
        case .naming: if on(art.data.again) { chooseAgain(); return .again } else if on(art.data.bring) { return .bring }
        case .leaving: break
        }
        return .nothing
    }
    public func choose(_ p: GardenPet) {   // the others wander off while you name it
        next = []; again = false; stage = .naming; waiting = pets; name = usual(p.name); focus = nil; ballAt = nil
        let rest = still ? [] : pets.filter { $0 !== p }; pets = [p] + rest
        for q in rest { if case .going = q.mode {} else { q.go() } }
        p.come(true)
    }
    public func chooseAgain() {
        bringing = false   // it goes back to its spot, and the others come back too
        let p = pets[0]; stage = .garden; pets = waiting; waiting = []
        for q in pets { if still { q.x = 0; q.y = 0; q.front = false; q.spot = art.data.spots[q.info.species]!; q.rest() } else if q === p { q.come(false) } else { q.back(within: 0.4) } }
    }
    public var place = GardenPlace()
    public private(set) var journey: Journey?
    var bringing = false
    public func bring() { if stage == .naming { bringing = true; leave() } }
    private func leave() {   // not halfway through a leap to the front
        guard bringing, !pets[0].passing else { return }
        bringing = false; stage = .leaving; left = clock; journey = Journey(pets.removeFirst(), place, still: still)
    }
    /// Long enough to read, and the pet is clear of it: the window closes behind it.
    public private(set) var shut = false
    var next: [GardenPet] = [], again = false   // who's waiting outside; "Show me others" clicked once more meanwhile
    /// `had`: pets you've had before, who only visit once you've had all of their kind. `here`: the one on the desktop now, who never does.
    /// `usual`: the name filled in on the tag.
    public init(art: GardenArt, dusk: Bool, still: Bool = false, had: Set<String> = [], here: String? = nil, usual: @escaping (String) -> String = { $0.capitalized }) {
        self.art = art; self.dusk = dusk; self.still = still; self.had = had; self.here = here; self.usual = usual; arrive()
    }
    func arrive() { pets = pick(); next = []; if !still { pets.forEach { $0.enter(within: 1) } } }
    /// Testing: this one comes in, in place of whoever is there of its species.
    public func invite(_ name: String) {
        guard let info = art.data.pets[name], let i = pets.firstIndex(where: { $0.info.species == info.species }) else { return }
        pets[i] = GardenPet(name, art); pets[i].enter(within: 0)
    }
    public func others() {
        if still { pets = pick() } else if pets.contains(where: \.passing) { again = true } else { next = pick(); pets.forEach { $0.go() } }
    }
    /// One of each species, a different one every time: the ones you've never had first.
    func pick() -> [GardenPet] {
        let now = (pets + waiting).map(\.name)
        return ["cat", "lizard", "dog", "bird", "owl"].map { s in
            if looks[s, default: []].isEmpty {
                let all = art.data.pets.filter { $0.value.species == s && $0.key != here }.map(\.key).shuffled()
                looks[s] = all.filter(had.contains) + all.filter { !had.contains($0) }   // taken from the end
            }
            if now.contains(looks[s]!.last!), looks[s]!.count > 1 { looks[s]!.swapAt(looks[s]!.count - 1, looks[s]!.count - 2) }
            return GardenPet(looks[s]!.removeLast(), art)
        }
    }
    public var pointed: GardenPet? { focus.flatMap { f in pets.first { $0.name == f } } ?? pointer.flatMap { p in pets.first { $0.hit.contains(p) } } }
    var ballX: Int {
        guard let b = ballAt else { return 0 }
        let t = clock - b
        return Int((t < 0.7 ? 33 * t / 0.7 * (1.4 - 0.4 * t / 0.7) : 33 * pow(1 - min(1, (t - 0.7) / 3.2), 2)).rounded())
    }
    public func step(_ dt: Double) {
        clock += dt
        leave()
        if let j = journey {
            j.step(dt, still: still)
            if clock - left > 6, still || j.home || j.at.1 > place.y + Double(GardenArt.H) + 40 { shut = true }
        }
        if let b = ballAt, clock - b > 3.9 { ballAt = nil }
        for (i, n) in next.enumerated() where pets[i].gone { pets[i] = n; n.enter(within: 0.3) }
        if !pets.contains(where: \.passing) { next = []; if again { again = false; others() } }
        let p = pointed
        for q in pets { q.step(dt, pointed: q === p, room: pets.filter(\.busy).count < 2, still: still, ballFree: ballAt == nil) { ballAt = clock } }
    }
    /// The window's picture, `GardenArt.W` × `GardenArt.H`: red, green, blue, and a byte that isn't used. `typeset` draws a name the pixel lettering has no letters for.
    public func draw(typeset: (String) -> (Set<Dot>, Int)) -> [UInt8] {
        let W = GardenArt.W, H = GardenArt.H, data = art.data
        let bg = data.images[(stage == .garden ? "" : stage == .naming ? "naming-" : "leaving-") + (dusk ? "dusk" : "day")]![0]; var px = Array(art.px[bg..<bg + W * H * 4])
        func paste(_ im: [Int], _ x: Int, _ y: Int, flip: Bool = false) { art.paste(im, x, y, flip: flip, on: &px, width: W) }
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
            art.stampTag(pets[0].info.species, name, caret: Int(clock * 2) % 2 == 0, on: &px, width: W, at: data.tag, typeset: typeset)
        }
        for p in stage == .naming ? pets.prefix(1).filter({ !$0.passing }) : pets { let o = p.origin; paste(p.image, o.0, o.1, flip: p.left) }
        if dusk { for (i, f) in data.flies.enumerated() where stage != .naming || f[0] < data.tag[0] { paste(data.images["fly\((f[2] + (still ? 0 : Int(clock * 1.25) + i)) % 3)"]!, f[0] - 1, f[1] - 1) } }
        return px
    }
}
