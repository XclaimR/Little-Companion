import Testing
@testable import PetCore

/// Grab-and-shake toys stay in its mouth for the whole game (including the steps it wanders with them).
@Test func plushStaysInMouthWhilePlaying() {
    var b = DogBrain(seed: 21)
    b.s.objects = defaultObjects(width: 1400)
    b.s.x = 500
    let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
    b.debugStart(.play, target: "plush", env: env)
    var log: [String] = []
    for i in 0..<(60 * 10) {
        b.update(dt: 0.1, env: env)
        let a = b.s.activity
        if a.act == .play && a.destX == nil && b.s.carrying == nil && b.s.time > a.started + 15 { log.append("t\(i) dropped while playing") }
        if a.act != .play { log.append("t\(i) ended: \(a.act)"); break }
    }
    #expect(!log.contains { $0.contains("dropped") })
}

/// A content dog wags in bouts, far more while it is watching you than when it isn't, and never asleep.
@Test func wagsWhenHappyMostlyWhileWatching() {
    func wagTime(watching: Bool) -> Double {
        var total = 0.0
        for seed in 1...6 {
            var b = DogBrain(seed: UInt64(seed))
            b.s.objects = defaultObjects(width: 1400); b.s.x = 500
            b.s.needs = Needs(hunger: 0, thirst: 0, tiredness: 0, boredom: 0)
            let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: watching ? 520 : nil)
            for _ in 0..<(10 * 120) {
                if watching { b.s.attention = .head; b.s.attentionUntil = b.s.time + 10 }
                b.s.needs = Needs(hunger: 0, thirst: 0, tiredness: 0, boredom: 0)
                b.update(dt: 0.1, env: env)
                let p = b.pose
                #expect(!(p.wag && p.anim == .sleep))
                if p.wag { total += 0.1 }
            }
        }
        return total
    }
    let watching = wagTime(watching: true), alone = wagTime(watching: false)
    #expect(watching > 30)
    #expect(watching > alone * 3)
}

/// A standing jump crouches, flies forward along an arc that peaks mid-way, then lands in a crouch.
@Test func standingJumpArcsForward() {
    var b = DogBrain(seed: 3)
    b.s.objects = defaultObjects(width: 1400); b.s.x = 500; b.s.facing = 1
    let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
    b.debugStart(.sit, target: nil, env: env)
    b.jump(height: 20, length: 0.5)
    var stages: [String] = [], peak = 0.0
    let x0 = b.s.x
    for _ in 0..<12 {
        b.update(dt: 0.07, env: env)
        let p = b.pose
        let st = p.crouch ? "crouch" : p.jump != nil ? "air" : "ground"
        if stages.last != st { stages.append(st) }
        if let j = p.jump { peak = max(peak, 4 * j * (1 - j)) }
    }
    #expect(stages == ["crouch", "air", "crouch", "ground"])
    #expect(b.s.x - x0 > 12)   // travelled forward, not just up and down
    #expect(peak > 0.9)
}

/// Clumsy dogs trip and tumble on the move, graceful ones hardly ever; a tumble runs trip → roll → sprawl → up → sheepish and then carries on.
@Test func clumsyDogsFallOver() {
    func falls(_ clumsiness: Double) -> Int {
        var n = 0
        for seed in 1...4 {
            var b = DogBrain(seed: UInt64(seed))
            b.s.personality.clumsiness = clumsiness
            b.s.objects = defaultObjects(width: 1400); b.s.x = 500
            let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
            for i in 0..<(10 * 1800) {
                if i % 100 == 0 { b.debugStart(.zoomies, target: nil, env: env) }   // keep it sprinting
                let was = b.s.fallAt
                b.update(dt: 0.1, env: env)
                if was == nil && b.s.fallAt != nil { n += 1 }
            }
        }
        return n
    }
    let clumsy = falls(0.95), graceful = falls(0.05)
    #expect(clumsy >= 10)
    #expect(clumsy > graceful * 4)

    var b = DogBrain(seed: 9)
    b.s.objects = defaultObjects(width: 1400); b.s.x = 500
    let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
    b.debugStart(.zoomies, target: nil, env: env)
    b.update(dt: 0.1, env: env)
    b.debugFall(tumble: true)
    var stages: [String] = []
    for _ in 0..<30 {
        b.update(dt: 0.1, env: env)
        let f = b.pose.fall?.rawValue ?? "-"
        if stages.last != f { stages.append(f) }
    }
    #expect(stages == ["trip", "roll", "sprawl", "up", "sheepish", "-"])
}

/// Grooming is visible: it licks a paw or scratches an ear, and over a long groom switches between them.
@Test func groomingLicksAndScratches() {
    var seen = Set<String>()
    for seed in 1...6 {
        var b = DogBrain(seed: UInt64(seed))
        b.s.objects = defaultObjects(width: 1400); b.s.x = 500
        let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
        b.debugStart(.groom, target: nil, env: env)
        for _ in 0..<60 {
            b.update(dt: 0.1, env: env)
            guard b.s.activity.act == .groom else { break }
            let p = b.pose
            #expect(p.anim == .sit && p.groom != nil)
            if let g = p.groom { seen.insert(g.rawValue) }
        }
    }
    #expect(seen == ["lick", "scratch"])
}

/// Gulpers finish their meal quickly, dawdlers take their time; the bowl empties as it eats and is refilled later.
@Test func eatingPaceFollowsPersonality() {
    func meal(energy: Double, laziness: Double) -> (secs: Double, sawHalf: Bool, emptyAfter: Bool, fullLater: Bool) {
        var b = DogBrain(seed: 2)
        b.s.objects = defaultObjects(width: 1400); b.s.x = (b.s.objects.first { $0.id == "food" }!.x) - 24
        b.s.personality.energy = energy; b.s.personality.laziness = laziness
        b.s.needs.hunger = 0.9
        let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
        b.debugStart(.eat, target: "food", env: env)
        var t = 0.0, half = false
        while b.s.activity.act == .eat && t < 120 { b.update(dt: 0.1, env: env); t += 0.1; if b.foodLeft > 0.2 && b.foodLeft < 0.66 { half = true } }
        let empty = b.foodLeft == 0
        for _ in 0..<400 { b.update(dt: 1, env: env) }
        return (t, half, empty, b.foodLeft == 1 || b.s.activity.act == .eat)
    }
    let gulper = meal(energy: 0.95, laziness: 0.05), dawdler = meal(energy: 0.1, laziness: 0.95)
    #expect(gulper.secs < dawdler.secs * 0.6)
    #expect(gulper.sawHalf && dawdler.sawHalf && gulper.emptyAfter && gulper.fullLater)
}

/// A batted ball rolls: paw up first, then the ball moves a little each tick (never one jump), slows to a stop
/// inside the floor, and the dog runs after it — near the ends too, where it bounces back.
@Test func kickedBallRollsAndStaysOnTheFloor() {
    for (seed, startX) in [(4, 500.0), (5, 70.0), (6, 1330.0)] {
        var b = DogBrain(seed: UInt64(seed))
        b.s.objects = [PetObject(id: "ball", kind: .ball, x: startX)]
        b.s.x = startX + (startX < 700 ? 24 : -24)   // beside it, on the side away from the near end: kicks it into the end
        let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)
        b.debugStart(.play, target: "ball", env: env)
        var kicks = 0, swiped = false, biggestStep = 0.0, dogMoved = false, last = startX
        for _ in 0..<(30 * 20) {
            let rolling = b.s.objects[0].vx != nil, dogX = b.s.x
            b.update(dt: 0.05, env: env)
            guard b.s.activity.act == .play else { break }
            if b.pose.swipe { swiped = true }
            let x = b.s.objects[0].x
            #expect(x >= env.minX && x <= env.maxX)
            if !rolling && b.s.objects[0].vx != nil { kicks += 1; #expect(swiped); swiped = false }
            biggestStep = max(biggestStep, abs(x - last)); last = x
            if rolling && b.s.x != dogX { dogMoved = true }
        }
        #expect(kicks >= 2)
        #expect(biggestStep < 10)   // 160 pt/s at most: under 8 pt a tick, no teleport
        #expect(dogMoved)
    }
}
