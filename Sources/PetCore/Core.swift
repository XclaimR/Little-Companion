import Foundation

/// What every pet's saved life has, whatever its species. Each species' state adds its own fields; saves stay flat JSON,
/// so a state type reads the files earlier builds wrote for that species.
protocol PetState: Codable, Sendable, Equatable {
    var personality: Personality { get set }
    var innate: [Kind: Double] { get set }
    var learned: [String: Double] { get set }
    var needs: Needs { get set }
    var objects: [PetObject] { get set }
    var x: Double { get set }
    var facing: Double { get set }
    var activity: Activity { get set }
    var carrying: String? { get set }
    var lastDone: [Act: Double] { get set }
    var memory: [Memory] { get set }
    var time: Double { get set }
    var rng: SplitMix { get set }
    var emote: String? { get set }
    var emoteUntil: Double { get set }
    var twitchUntil: Double { get set }
    var greetBoostUntil: Double { get set }
    var lastIdle: Double { get set }
    var nextInterruptCheck: Double { get set }
    var jumpAt: Double? { get set }
    var jumpLen: Double? { get set }
    var jumpHeight: Double? { get set }
    var nextDream: Double? { get set }
    var attention: Attention? { get set }
    /// In the air (a bird's flight, a cat's leap): harder work than walking.
    var airborne: Bool { get }
}
extension PetState { var airborne: Bool { false } }

/// One species' behaviour engine. What every species shares (needs, preferences, memory, the weighted choice, jumps,
/// randomness) lives in this protocol's extension; a species says what it considers doing and how it does it.
protocol PetBrain: Sendable {
    associatedtype State: PetState
    var s: State { get set }
    /// The user asked for less motion (from the environment each update).
    var calm: Bool { get set }
    /// Top candidates of the last decision, for the debug overlay.
    var lastScores: [String] { get set }
    mutating func update(dt: Double, env: Environment)
    mutating func welcomeBack(env: Environment)
    mutating func poke(env: Environment)
    mutating func resume(afterOffline secs: Double)
    mutating func debugStart(_ act: Act, target: String?, env: Environment)
    var pose: Pose { get }
    mutating func candidates(_ env: Environment) -> [Candidate]
    mutating func start(_ act: Act, target: String?, _ env: Environment)
    mutating func finish()
    /// Something it means to do next anyway (a dog trotting off with the ball it was playing with). true: started.
    mutating func preDecide(_ env: Environment) -> Bool
}

struct Candidate { var act: Act; var target: String?; var score: Double }

/// What all the species share: when you count as away, the clock's sleep pressure, jump timing, how a rolled toy slows.
public enum Brain {
    /// Seconds without input after which the user counts as away (sleep is likelier; coming back is a welcome).
    public static let awayAfter = 600.0
    /// A new pet stays up for its first five minutes.
    static let newFor = 300.0
    static let jumpCrouch = 0.14, jumpLand = 0.12
    static let ballFriction = 140.0   // points/s² a rolling ball slows by

    /// 0...1 sleep pressure from the local clock: nights, an after-lunch dip, winding down in the evening.
    public static func sleepiness(hour: Double) -> Double {
        let night = (hour >= 22 || hour < 6.5) ? 1.0 : 0
        let siesta = exp(-pow((hour - 14.5) / 1.5, 2)) * 0.6
        let evening = (hour >= 19 && hour < 22) ? (hour - 19) / 3 * 0.8 : 0
        return min(1, max(night, siesta, evening) + 0.1)
    }
}

extension PetBrain {
    mutating func preDecide(_ env: Environment) -> Bool { false }

    /// Catches up on `gap` seconds of real time: a long gap (the app wasn't running) resumes from the save;
    /// otherwise it's simulated in steps of at most 1 s so nothing is skipped.
    mutating func advance(by gap: Double, env: Environment) {
        var gap = gap
        if gap > 8 * 3600 { resume(afterOffline: gap); return }
        while gap > 0 { let step = min(gap, 1); update(dt: step, env: env); gap -= step }
    }

    /// Effective preference for an object, -1...1. Before any experience it's a faint hint of innate taste.
    func pref(_ o: PetObject) -> Double { s.learned[o.id] ?? 0.3 * (s.innate[o.kind] ?? 0) }
    var floorPref: Double { s.learned["floor"] ?? 0.3 * (s.innate[.floor] ?? 0) }

    /// After a long time away (the app wasn't running): needs drift back toward neutral (capped).
    mutating func driftNeeds(_ secs: Double) {
        let k = min(1, max(0, secs) / (8 * 3600))
        s.needs.hunger += (0.3 - s.needs.hunger) * k
        s.needs.thirst += (0.3 - s.needs.thirst) * k
        s.needs.tiredness += (0.2 - s.needs.tiredness) * k
        s.needs.boredom += (0.3 - s.needs.boredom) * k
    }

    mutating func evolveNeeds(_ dt: Double, circ: Double) {
        let a = s.activity
        let p = s.personality
        s.needs.hunger += dt / (5 * 3600)
        s.needs.thirst += dt / (3 * 3600)
        if a.act == .kennel && a.kennel == .inside && a.destX == nil {
            s.needs.tiredness -= dt / (5 * 3600)   // resting in its den: a light nap
        } else if a.act == .sleep && a.destX == nil {
            s.needs.tiredness -= dt / (3 * 3600) * (1.2 - 0.6 * circ) // sleeps deeper/longer at night
        } else {
            let effort = a.act == .zoomies ? 4.0 : a.act == .play ? 2.5 : a.destX != nil || s.airborne ? 1.5 : 1.0
            s.needs.tiredness += dt / (5 * 3600) * effort * (0.6 + 0.8 * circ) * (1.2 - 0.6 * p.energy + 0.3 * p.laziness)
            if ![.play, .zoomies, .swing, .bell, .splash].contains(a.act) { s.needs.boredom += dt / (1.5 * 3600) * (0.5 + p.playfulness) }
        }
        s.needs.clamp()
    }

    /// Unused preferences fade over ~2 weeks toward a faint version of innate taste, so the dog can change its mind.
    mutating func decayPreferences(_ dt: Double) {
        let k = dt / (14 * 86400)
        for (id, v) in s.learned {
            let kind = id == "floor" ? Kind.floor : s.objects.first { $0.id == id }?.kind
            guard let kind else { continue }
            let rest = 0.3 * (s.innate[kind] ?? 0)
            s.learned[id] = v + (rest - v) * k
        }
    }

    /// History: no immediate repeats (except sleep), cooldowns, then noise.
    mutating func applyHistory(_ c: inout [Candidate]) {
        let lastTarget = s.memory.last?.target
        for i in c.indices {
            let a = c[i].act
            if a == s.activity.act && a != .sleep { c[i].score *= 0.35 }
            if let t = c[i].target, t == lastTarget, a != .sleep, a != .eat, a != .drink { c[i].score *= 0.4 } // just did something with it
            if a == .sniff, let t = c[i].target, let m = s.memory.last(where: { $0.act == .sniff && $0.target == t }), s.time - m.t < 900 { c[i].score *= 0.15 }
            if let last = s.lastDone[a], s.time - last < a.cooldown { c[i].score *= 0.05 }
            c[i].score *= exp(gauss() * 0.3)
        }
    }

    mutating func decide(_ env: Environment) {
        if preDecide(env) { return }
        var c = candidates(env)
        if s.time < Brain.newFor, c.contains(where: { $0.act != .sleep }) { c.removeAll { $0.act == .sleep } }   // just adopted: up, so you see it
        lastScores = c.sorted { $0.score > $1.score }.prefix(6).map { "\($0.act.rawValue)\($0.target.map { ":" + $0 } ?? "") \(String(format: "%.2f", $0.score))" }
        let pick: Candidate
        if rand(0...1) < 0.03 {
            let open = c.filter { $0.score > 0 }   // got distracted (never into something ruled out, like zoomies under Reduce Motion)
            pick = open.isEmpty ? c[0] : open[Int.random(in: open.indices, using: &s.rng)]
        } else {
            let w = c.map { pow(max($0.score, 1e-6), 1.5) }
            var r = rand(0...w.reduce(0, +))
            var chosen = c[c.count - 1]
            for (i, wi) in w.enumerated() { r -= wi; if r <= 0 { chosen = c[i]; break } }
            pick = chosen
        }
        start(pick.act, target: pick.target, env)
    }

    /// A kicked ball rolls on, slowing to a stop, and bounces back off the ends of the floor.
    mutating func roll(_ i: Int, _ v: Double, _ dt: Double, _ env: Environment) {
        var v = v, x = s.objects[i].x + v * dt
        if x < env.minX || x > env.maxX { x = min(max(x, env.minX), env.maxX); v = -v * 0.5 }
        v -= (v > 0 ? 1 : -1) * min(abs(v), Brain.ballFriction * dt)
        s.objects[i].x = x
        s.objects[i].vx = abs(v) < 4 ? nil : v
    }

    /// Learns from what it just did (toys, food, sleeping spots): returns how much it enjoyed it.
    mutating func learn(_ a: Activity) -> Double? {
        var enjoyment: Double?
        let learnable: Set<Act> = [.play, .carry, .sniff, .sleep, .eat, .kennel]
        if learnable.contains(a.act), a.destX == nil || a.act == .carry {
            let o = a.target.flatMap { id in s.objects.first { $0.id == id } }
            let key = o?.id ?? (a.act == .sleep ? "floor" : nil)
            let kind = o?.kind ?? .floor
            if let key {
                let taste = s.innate[kind] ?? 0
                let mood = (a.act == .play || a.act == .carry) ? (s.personality.playfulness - 0.5) * 0.4 : 0
                let e = taste + mood + gauss() * 0.35
                enjoyment = e
                let current = s.learned[key] ?? 0.3 * taste
                let rate = a.act == .sniff ? 0.04 : 0.12
                s.learned[key] = min(1, max(-1, current + rate * (e - current)))
            }
        }
        return enjoyment
    }

    mutating func remember(_ a: Activity, _ enjoyment: Double?) {
        s.memory.append(Memory(t: s.time, act: a.act, target: a.target, enjoyment: enjoyment))
        if s.memory.count > 200 { s.memory.removeFirst(s.memory.count - 200) }
    }

    /// Urgent needs can break into an activity; sleep only for the most urgent.
    func shouldInterrupt() -> Bool {
        let a = s.activity.act, n = s.needs
        switch a {
        case .sleep: return n.hunger > 0.97 || n.thirst > 0.97
        case .eat, .drink, .react, .stretch, .hunt: return false   // an owl eats by hunting: never cut a hunt short
        default: return (n.hunger > 0.85 && a != .eat) || (n.thirst > 0.85 && a != .drink) || n.tiredness > 0.92
        }
    }

    func novelty(_ o: PetObject) -> Double { exp(-(s.time - o.addedAt) / (3 * 3600)) }

    /// Every minute or few of sleep, a short dream: paws paddle, the tail tip and an ear twitch.
    mutating func dreamTick() {
        guard s.time >= (s.nextDream ?? s.activity.started + rand(20...90)) else { return }
        if s.nextDream == nil { s.nextDream = s.activity.started + rand(20...90); return }
        // Playful, energetic dogs dream more often and twitch longer; lazy ones barely stir.
        let lively = 0.4 + s.personality.playfulness + 0.6 * s.personality.energy - 0.4 * s.personality.laziness
        s.nextDream = s.time + rand(60...300) / max(0.3, lively)
        s.twitchUntil = s.time + rand(1.0...2.5) * max(0.5, lively)
    }


    /// How fast it eats and drinks: energetic, eager dogs gulp (up to ~1.6×); lazy ones dawdle (down to ~0.55×).
    var eatPace: Double { let p = s.personality; return 0.55 + 0.7 * p.energy + 0.35 * (1 - p.laziness) }

    /// How full the food bowl looks, 0...1: it empties as it eats and is refilled a few minutes after the meal.
    var foodLeft: Double {
        let a = s.activity
        if a.act == .eat, a.destX == nil, let total = a.total, total > 0 { return max(0, min(1, a.remaining / total)) }
        if let t = s.lastDone[.eat], s.time - t < 300 { return 0 }
        return 1
    }

    /// 0 (needs unmet) ... 1 (fed, watered, rested, entertained).
    var mood: Double {
        let n = s.needs
        return max(0, min(1, 1 - (0.3 * n.hunger + 0.3 * n.thirst + 0.25 * n.boredom + 0.15 * n.tiredness)))
    }

    /// A jump layers on top of whatever it is doing; it never replaces the activity.
    mutating func jump(height: Double, length: Double) {
        guard s.jumpAt == nil, !calm else { return }
        // Standing jumps gather into a crouch first; on the move it springs straight off its stride.
        s.jumpAt = s.time + (s.activity.destX == nil ? Brain.jumpCrouch : 0); s.jumpLen = length; s.jumpHeight = height
    }

    // MARK: - Randomness

    mutating func rand(_ r: ClosedRange<Double>) -> Double { Double.random(in: r, using: &s.rng) }
    mutating func gauss() -> Double {
        let u1 = max(1e-12, rand(0...1)), u2 = rand(0...1)
        return sqrt(-2 * log(u1)) * cos(2 * .pi * u2)
    }
    mutating func setEmote(_ e: String, _ secs: Double) { s.emote = e; s.emoteUntil = s.time + secs }}
