import Foundation


/// A rectangle in screen points, top-left origin (PetCore stays free of CoreGraphics).
public struct Box: Codable, Sendable, Equatable {
    public var x, y, w, h: Double
    public init(x: Double, y: Double, w: Double, h: Double) { self.x = x; self.y = y; self.w = w; self.h = h }
    public var maxX: Double { x + w }
    public var maxY: Double { y + h }
    public func contains(_ px: Double, _ py: Double) -> Bool { px >= x && px <= maxX && py >= y && py <= maxY }
}

/// Another app's ordinary window, as the bird sees it.
public struct Win: Sendable, Equatable {
    public var id: Int
    public var box: Box
    public init(id: Int, box: Box) { self.id = id; self.box = box }
}

/// A toy flung or dropped from a perch: it flies on at `vx`, falls under gravity and (with `bounce`, the share of its speed
/// it keeps) bounces a few times before it settles on the floor.
public struct Toss: Codable, Sendable, Equatable {
    public var id: String
    public var x0, y0, vx, at: Double
    public var bounce: Double? = nil
    public static let g = 900.0   // points/s²
    public func fallTime(floorY: Double) -> Double { sqrt(2 * max(0, floorY - y0) / Toss.g) }
    /// Its bottom, in screen points from the top, `t` seconds after it left the perch.
    public func y(_ t: Double, floorY: Double) -> Double {
        let t0 = fallTime(floorY: floorY)
        if t < t0 { return y0 + 0.5 * Toss.g * t * t }
        var v = Toss.g * t0 * (bounce ?? 0), tt = t - t0
        while v > 40 {
            let up = 2 * v / Toss.g
            if tt < up { return floorY - (v * tt - 0.5 * Toss.g * tt * tt) }
            tt -= up; v *= bounce ?? 0
        }
        return floorY
    }
    /// How long until it lies still.
    public func duration(floorY: Double) -> Double {
        var total = fallTime(floorY: floorY), v = Toss.g * total * (bounce ?? 0)
        while v > 40 { total += 2 * v / Toss.g; v *= bounce ?? 0 }
        return total
    }
}

/// Something small that's alive on the floor: a beetle scuttling about or a moth fluttering low. A hungry owl hunts it.
public struct Prey: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case beetle, moth, butterfly, cricket }
    public var kind: Kind
    public var x: Double, vx: Double
    public var h = 0.0               // a moth's height above the floor
    public var nextTurn = 0.0
    public var caught = false
}

/// A flight is a quadratic Bézier from (x0, y0) through the pull of (vx, vy) to (x1, y1); a fall drops under gravity;
/// a recovery is a few hard flaps that catch it in the air.
public struct Flight: Codable, Sendable, Equatable {
    public enum Kind: String, Codable, Sendable { case fly, fall, recover, climb }   // climb: a cat walking up or down (a side edge, or its tree under Reduce Motion)
    public var kind: Kind
    public var x0, y0, x1, y1, vx, vy: Double
    public var start, len: Double
    public var to: String           // the perch it lands on ("" for none: decides in the air)
    public var dx: Double?          // landing spot along a window's top edge
}

/// How it's moving through the air, for the renderer.
public enum FlightStage: String, Sendable { case takeoff, flap, glide, flare, fall, recover }

/// Window tops it may land on, with the spots along each top edge: an ordinary window at least 200 pt wide on its
/// screen, with ≥ 48 pt of room below the menu bar, at a spot where no other window — in front of it or behind it —
/// overlaps the 48 pt the bird takes up above the edge (it's drawn behind every window, so it would be hidden), and
/// clear of the traffic-light buttons at the left.
public func perchableWindows(_ env: Environment) -> [(win: Win, xs: [Double])] {
    var out: [(Win, [Double])] = []
    for w in env.windows where w.box.w >= 200 && w.box.y - env.topY >= 48 && w.box.y < env.floorY - 60 {
        var xs: [Double] = []
        var x = w.box.x + 96
        while x <= w.box.maxX - 24 {
            let covered = env.windows.contains { $0.id != w.id && $0.box.x - 24 <= x && x <= $0.box.maxX + 24 && $0.box.y <= w.box.y + 4 && $0.box.maxY >= w.box.y - 48 }
            if !covered && x >= env.minX && x <= env.maxX { xs.append(x) }
            x += 24
        }
        if !xs.isEmpty { out.append((w, xs)) }
    }
    return out
}

struct Spot { var perch: String; var x: Double; var y: Double; var dx: Double? = nil }

/// Desktop helpers shared by the species that get about the desktop (birds and owls fly, cats leap).
extension PetBrain {
    func object(_ kind: Kind) -> PetObject? { s.objects.first { $0.kind == kind } }
    func windowID(_ perch: String?) -> Int? { perch.flatMap { $0.hasPrefix("w:") ? Int($0.dropFirst(2)) : nil } }
    func bezier(_ f: Flight, _ t: Double) -> (Double, Double) {
        let u = 1 - t
        return (u * u * f.x0 + 2 * u * t * f.vx + t * t * f.x1, u * u * f.y0 + 2 * u * t * f.vy + t * t * f.y1)
    }

    /// Few windows open, or they cover little of the screen: what it does now will be seen, not hidden behind your work.
    func clearDesktop(_ env: Environment) -> Bool {
        if env.desktopUnknown { return false }
        let screenArea = (env.maxX - env.minX + 80) * max(1, env.floorY - env.topY)
        let covered = env.windows.reduce(0) { $0 + $1.box.w * $1.box.h } / screenArea   // overlaps count twice: a rough measure is enough
        return env.windows.count <= 2 || covered < 0.35
    }
    /// How far along a window's top edge it may stand: clear of the traffic-light buttons, on the screen.
    func windowRange(_ perch: String, _ env: Environment) -> ClosedRange<Double>? {
        guard let id = windowID(perch), let w = env.windows.first(where: { $0.id == id }) else { return nil }
        let lo = max(w.box.x + 96, env.minX), hi = min(w.box.maxX - 24, env.maxX)
        return lo <= hi ? lo...hi : nil
    }
}
