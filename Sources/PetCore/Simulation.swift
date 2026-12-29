import Foundation

/// The default home contents. shortcut: laid out on the desktop floor until the house popup exists (roadmap step 3).
public func defaultObjects(width: Double) -> [PetObject] {
    [PetObject(id: "kennel", kind: .kennel, x: 60),
     PetObject(id: "bed", kind: .bed, x: 150),
     PetObject(id: "food", kind: .foodBowl, x: 240),
     PetObject(id: "water", kind: .waterBowl, x: 290),
     PetObject(id: "ball", kind: .ball, x: width * 0.45),
     PetObject(id: "plush", kind: .plush, x: width * 0.65),
     PetObject(id: "rope", kind: .rope, x: width * 0.85)]
}

public struct SimReport: Sendable {
    public var seed: UInt64
    public var hours: Double
    public var personality: Personality
    public var actTime: [Act: Double] = [:]
    public var interactions: [String: Int] = [:]   // "play:ball"
    public var prefs: [String: Double] = [:]
    public var timeline: [String] = []              // hourly "HH:mm act"
    public var decisions = 0
    public var jumps = 0, runs = 0, glances = 0, turns = 0, follows = 0
    public var busyRetreats = 0, frontSits = 0
    public var flights = 0, falls = 0, windowVisits = 0, rides = 0   // a bird's
    public var perchFlights = 0   // flights just to go and sit somewhere else (not to food, water, toys or home)
    public var failures: [String] = []

    public func share(_ a: Act) -> Double { (actTime[a] ?? 0) / (hours * 3600) }
}

/// Runs one dog for `hours` of simulated time at the app's tick rate, with a workday pattern
/// (you're away at lunch and overnight), a few pokes, and a new tennis ball introduced at 11:00.
/// Checks the invariants that "leave it alone for hours and nothing goes wrong" depends on.
public func simulate(seed: UInt64, hours: Double = 24, dt: Double = 0.2) -> SimReport {
    let width = 1400.0
    var brain = DogBrain(seed: seed)
    for o in defaultObjects(width: width) { brain.s.objects.append(o) }
    var world = SplitMix(seed: seed ^ 0x5EED)
    var r = SimReport(seed: seed, hours: hours, personality: brain.s.personality)

    let startHour = 8.0
    var idle = 0.0, cursorX: Double? = nil, nextCursorChange = 0.0
    var lastX = brain.s.x, stillSince = 0.0
    var hungryFor = 0.0, thirstyFor = 0.0
    var lastStarted = -1.0, lastActivity = brain.s.activity
    var nextTimeline = 0.0
    var addedBall = false
    var wasJumping = false, lastAttention: Attention? = nil
    var busySince: Double? = nil, wasBusyRetreat = false

    var t = 0.0
    while t < hours * 3600 {
        let hour = (startHour + t / 3600).truncatingRemainder(dividingBy: 24)
        let atDesk = (hour >= 9 && hour < 12.5) || (hour >= 13.5 && hour < 18.5)
        idle = atDesk ? (Double.random(in: 0...1, using: &world) < 0.02 ? 0 : idle + dt).truncatingRemainder(dividingBy: 90) : idle + dt
        if t >= nextCursorChange {
            nextCursorChange = t + 30
            cursorX = atDesk && Double.random(in: 0...1, using: &world) < 0.3 ? Double.random(in: 40...(width - 40), using: &world) : nil
        }
        if let c = cursorX { cursorX = min(width - 40, max(40, c + Double.random(in: -6...6, using: &world))) }   // you're moving the mouse
        let busy = (hour >= 10 && hour < 10 + 20.0 / 60) || (hour >= 15 && hour < 15 + 10.0 / 60)   // e.g. a build or an export
        let env = Environment(minX: 40, maxX: width - 40, hour: hour, userIdle: idle, cursorX: cursorX, systemBusy: busy)

        if !addedBall && hour >= 11 { addedBall = true; brain.add(PetObject(id: "tennis", kind: .ball, x: width * 0.3), env: env) }
        if atDesk && Double.random(in: 0...1, using: &world) < dt / 2700 { brain.poke(env: env) } // ~every 45 min

        brain.update(dt: dt, env: env)
        let s = brain.s

        // Bookkeeping
        r.actTime[s.activity.act, default: 0] += dt
        if s.activity.started != lastStarted {
            lastStarted = s.activity.started
            r.decisions += 1
            if s.activity.running == true { r.runs += 1 }
            if s.activity.act == .follow { r.follows += 1 }
            if s.activity.front == true { r.frontSits += 1 }
            r.interactions["\(lastActivity.act.rawValue)\(lastActivity.target.map { ":" + $0 } ?? "")", default: 0] += 1
            lastActivity = s.activity
        }
        if t >= nextTimeline {
            nextTimeline += 3600
            let h = Int(hour), m = Int((hour - Double(h)) * 60)
            r.timeline.append(String(format: "%02d:%02d %@%@", h, m, s.activity.act.rawValue, s.activity.target.map { " " + $0 } ?? ""))
        }

        let jumping = s.jumpAt != nil
        if jumping && !wasJumping {
            r.jumps += 1
            if s.activity.act == .sleep && s.activity.destX == nil { r.failures.append("jumped while asleep at t=\(Int(t))s") }
        }
        wasJumping = jumping
        if s.attention != lastAttention {
            if s.attention == .head { r.glances += 1 } else if s.attention == .body { r.turns += 1 }
            lastAttention = s.attention
        }

        if (s.busyRetreat == true) && !wasBusyRetreat { r.busyRetreats += 1 }
        wasBusyRetreat = s.busyRetreat == true
        let outOfTheWay = s.activity.act == .kennel && s.activity.kennel == .inside || s.activity.act == .sleep && s.activity.destX == nil
        busySince = busy && !outOfTheWay ? (busySince ?? t) : nil   // time out and about during a busy spell
        if let since = busySince, t - since > 120, s.activity.act != .eat, s.activity.act != .drink {
            r.failures.append("still out and about 2 min into a busy spell at t=\(Int(t))s (\(s.activity.act))"); busySince = t
        }

        // Invariants
        let n = s.needs
        for (name, v) in [("hunger", n.hunger), ("thirst", n.thirst), ("tiredness", n.tiredness), ("boredom", n.boredom)] where !(0...1).contains(v) || v.isNaN {
            r.failures.append("\(name) out of range: \(v) at t=\(Int(t))s")
        }
        if !(env.minX...env.maxX).contains(s.x) { r.failures.append("dog off-floor x=\(s.x) at t=\(Int(t))s") }
        if s.x != lastX || s.activity.act == .sleep || s.activity.act == .kennel { lastX = s.x; stillSince = t }
        if t - stillSince > 20 * 60 { r.failures.append("stuck awake in one spot for 20 min at t=\(Int(t))s (\(s.activity.act))"); stillSince = t }
        hungryFor = n.hunger > 0.95 ? hungryFor + dt : 0
        thirstyFor = n.thirst > 0.95 ? thirstyFor + dt : 0
        if hungryFor > 3600 { r.failures.append("hunger maxed for an hour at t=\(Int(t))s"); hungryFor = 0 }
        if thirstyFor > 3600 { r.failures.append("thirst maxed for an hour at t=\(Int(t))s"); thirstyFor = 0 }
        if let c = s.carrying, !s.objects.contains(where: { $0.id == c }) { r.failures.append("carrying missing object \(c)") }
        t += dt
    }

    for o in brain.s.objects { r.prefs[o.id] = brain.pref(o) }
    r.prefs["floor"] = brain.floorPref
    if hours >= 24 {
        let sleep = r.share(.sleep)
        if sleep < 0.3 || sleep > 0.8 { r.failures.append(String(format: "slept %.0f%% of the day (expected 30–80%%)", sleep * 100)) }
        for a in Act.allCases where a != .sleep && r.share(a) > 0.3 {
            r.failures.append(String(format: "%@ took %.0f%% of the day", a.rawValue, r.share(a) * 100))
        }
        let awakeActs = Set(r.actTime.filter { $0.key != .sleep && $0.value > 60 }.keys)
        if awakeActs.count < 8 { r.failures.append("only \(awakeActs.count) different activities in a day") }
    }
    return r
}

/// One bird for `hours` on a 1440×900 screen with a few windows that get dragged, covered, minimised and closed through
/// the day, the same workday pattern and busy spells as the dogs. Checks the invariants a bird's life depends on.
public func simulateBird(seed: UInt64, hours: Double = 24, dt: Double = 0.2, species: Species = .bird) -> SimReport {
    let width = 1440.0, topY = 25.0, floorY = 830.0
    var brain = BirdBrain(seed: seed, species: species)
    brain.s.objects = species == .owl ? owlHome(maxX: width - 40) : birdHome(maxX: width - 40)
    var dayAsleep = 0.0, dayTotal = 0.0, nightAwake = 0.0, nightTotal = 0.0
    brain.s.x = 400
    var world = SplitMix(seed: seed ^ 0xB12D)
    var r = SimReport(seed: seed, hours: hours, personality: brain.s.personality)
    let startHour = 8.0
    var idle = 0.0, cursor: (Double, Double)? = nil, nextCursorChange = 0.0
    var lastStarted = -1.0, lastActivity = brain.s.activity, nextTimeline = 0.0
    var busySince: Double? = nil, wasBusyRetreat = false, wasFlying = false, lastPerch: String? = nil
    var goneFor = 0.0, stuckSince = 0.0, stuckStarted = -1.0

    var t = 0.0
    while t < hours * 3600 {
        let hour = (startHour + t / 3600).truncatingRemainder(dividingBy: 24)
        let atDesk = (hour >= 9 && hour < 12.5) || (hour >= 13.5 && hour < 18.5)
        idle = atDesk ? (Double.random(in: 0...1, using: &world) < 0.02 ? 0 : idle + dt).truncatingRemainder(dividingBy: 90) : idle + dt
        if t >= nextCursorChange {
            nextCursorChange = t + 30
            cursor = atDesk ? (Double.random(in: 40...(width - 40), using: &world), Double.random(in: 60...800, using: &world)) : nil
        }
        // The windows: an editor (dragged for 3 s every hour at :30), a browser (closed at 14:00, a new one opens at 14:10),
        // a narrow chat window (too narrow to perch on), the editor minimised 16:00–16:20, and a maximised window over everything 12:00–12:20.
        let m = (hour - floor(hour)) * 60
        var wins: [Win] = []
        if hour >= 12 && hour < 12 + 20.0 / 60 { wins.append(Win(id: 9, box: Box(x: 0, y: topY, w: width, h: floorY - topY))) }
        if !(hour >= 16 && hour < 16 + 20.0 / 60) {
            let drag = m >= 30 && m < 30.05 ? (m - 30) / 0.05 * 260 : m >= 30.05 ? 260 : 0   // 3 s
            wins.append(Win(id: 1, box: Box(x: 200 + drag, y: 260, w: 640, h: 420)))
        }
        wins.append(Win(id: 3, box: Box(x: 1100, y: 120, w: 150, h: 500)))
        if hour < 14 || hour >= 14 + 10.0 / 60 { wins.append(Win(id: hour < 14 ? 2 : 4, box: Box(x: 760, y: 180, w: 560, h: 480))) }
        let busy = (hour >= 10 && hour < 10 + 20.0 / 60) || (hour >= 15 && hour < 15 + 10.0 / 60)
        var env = Environment(minX: 40, maxX: width - 40, hour: hour, userIdle: idle, cursorX: cursor?.0, systemBusy: busy)
        env.cursorY = cursor?.1; env.floorY = floorY; env.topY = topY; env.windows = wins
        env.windowClosed = brain.s.perch == "w:2" && hour >= 14   // the browser was closed, not minimised
        if atDesk && Double.random(in: 0...1, using: &world) < dt / 2700 { brain.poke(env: env) }

        brain.update(dt: dt, env: env)
        let s = brain.s

        r.actTime[s.activity.act, default: 0] += dt
        if s.activity.started != lastStarted {
            lastStarted = s.activity.started; r.decisions += 1
            r.interactions["\(lastActivity.act.rawValue)\(lastActivity.target.map { ":" + $0 } ?? "")", default: 0] += 1
            lastActivity = s.activity
        }
        if t >= nextTimeline {
            nextTimeline += 3600
            let h = Int(hour), mm = Int((hour - Double(h)) * 60)
            r.timeline.append(String(format: "%02d:%02d %@ %@", h, mm, s.activity.act.rawValue, s.perch ?? "air"))
        }
        let flying = s.flight != nil
        if flying && !wasFlying { r.flights += 1; if s.activity.act == .fly { r.perchFlights += 1 }; if s.flight?.kind == .fall { r.falls += 1 } }
        wasFlying = flying
        if s.perch != lastPerch, let p = s.perch, p.hasPrefix("w:") { r.windowVisits += 1 }
        lastPerch = s.perch
        if (s.rideSince != nil) && s.rideLast == s.time { r.rides += 1 }
        if (s.busyRetreat == true) && !wasBusyRetreat { r.busyRetreats += 1 }
        wasBusyRetreat = s.busyRetreat == true
        let tucked = s.activity.target == "house" && s.activity.kennel == .inside
        busySince = busy && !tucked ? (busySince ?? t) : nil
        if let since = busySince, t - since > 120, s.activity.act != .eat, s.activity.act != .drink {
            r.failures.append("still out 2 min into a busy spell at t=\(Int(t))s (\(s.activity.act))"); busySince = t
        }

        // Invariants
        let n = s.needs
        for (name, v) in [("hunger", n.hunger), ("thirst", n.thirst), ("tiredness", n.tiredness), ("boredom", n.boredom)] where !(0...1).contains(v) || v.isNaN {
            r.failures.append("\(name) out of range: \(v) at t=\(Int(t))s")
        }
        let y = s.y ?? floorY
        if !(0...width).contains(s.x) || !(topY...floorY).contains(y) || s.x.isNaN || y.isNaN { r.failures.append("bird off-screen (\(Int(s.x)), \(Int(y))) at t=\(Int(t))s") }
        if let p = s.perch, let id = Int(p.dropFirst(2)), p.hasPrefix("w:") {
            if let w = wins.first(where: { $0.id == id }) {
                if abs(y - w.box.y) > 0.5 { r.failures.append("perched \(Int(abs(y - w.box.y))) pt off its window's top at t=\(Int(t))s") }
                goneFor = 0
            } else { goneFor += dt; if goneFor > 1 { r.failures.append("perched on a window that's gone at t=\(Int(t))s"); goneFor = 0 } }
        }
        let asleep = s.activity.act == .sleep || s.activity.act == .kennel
        if hour >= 10 && hour < 17 { dayTotal += dt; if asleep { dayAsleep += dt } }
        if hour >= 22 || hour < 4 { nightTotal += dt; if !asleep { nightAwake += dt } }
        if s.activity.started != stuckStarted || asleep || flying { stuckStarted = s.activity.started; stuckSince = t }
        if t - stuckSince > 20 * 60 { r.failures.append("stuck awake doing \(s.activity.act) for 20 min at t=\(Int(t))s"); stuckSince = t }
        t += dt
    }
    if hours >= 24 {
        let sleep = r.share(.sleep) + r.share(.kennel) * 0.5
        if sleep < 0.3 || sleep > 0.8 { r.failures.append(String(format: "slept %.0f%% of the day (expected 30–80%%)", sleep * 100)) }
        for a in Act.allCases where a != .sleep && r.share(a) > 0.3 { r.failures.append(String(format: "%@ took %.0f%% of the day", a.rawValue, r.share(a) * 100)) }
        let awake = Set(r.actTime.filter { $0.key != .sleep && $0.value > 60 }.keys)
        if awake.count < 8 { r.failures.append("only \(awake.count) different activities in a day") }
        let awakeHours = hours * (1 - r.share(.sleep) - r.share(.kennel))
        if r.flights < 10 || Double(r.perchFlights) / awakeHours > 8 || Double(r.flights) / awakeHours > 20 { r.failures.append(String(format: "%d flights (%d perch to perch) in %.1f awake hours (expected a few an hour)", r.flights, r.perchFlights, awakeHours)) }
        if r.windowVisits == 0 && species == .bird { r.failures.append("never perched on a window") }   // owls may keep to their oak and lantern all night; window perching is the same code
        if species == .owl {   // the other way round from the birds: asleep by day, up at night
            if dayAsleep / dayTotal < 0.6 { r.failures.append(String(format: "an owl awake %.0f%% of the day (10–17)", 100 - dayAsleep / dayTotal * 100)) }
            if nightAwake / nightTotal < 0.4 { r.failures.append(String(format: "an owl awake only %.0f%% of the night (22–04)", nightAwake / nightTotal * 100)) }
            if (r.actTime[.hunt] ?? 0) == 0 { r.failures.append("never hunted") }
        }
    }
    return r
}

/// One cat's day: its tree at the left, a short window standing on the floor beside it (a stepping stone), a wider one
/// a little higher behind it, a tall editor out of reach, a few clicks and a cursor that wanders.
/// Checks what "leave it alone for hours and nothing goes wrong" needs, and that it only leaps as far as a cat can.
public func simulateCat(seed: UInt64, name: String = "miso", hours: Double = 24, dt: Double = 0.2, reduceMotion: Bool = false) -> SimReport {
    let width = 1440.0, topY = 25.0, floorY = 830.0
    var brain = CatBrain(seed: seed)
    brain.s.objects = catHome(minX: 40, maxX: width - 40)
    brain.adoptCat(name)
    brain.s.x = 500
    var world = SplitMix(seed: seed ^ 0xCA75)
    var r = SimReport(seed: seed, hours: hours, personality: brain.s.personality)
    let startHour = 8.0
    var idle = 0.0, cursor: (Double, Double)? = nil, nextCursorChange = 0.0
    var lastStarted = -1.0, lastActivity = brain.s.activity, nextTimeline = 0.0
    var busySince: Double? = nil, lastPerch: String? = nil
    var goneFor = 0.0, stuckSince = 0.0, stuckStarted = -1.0
    var t = 0.0
    while t < hours * 3600 {
        let hour = (startHour + t / 3600).truncatingRemainder(dividingBy: 24)
        let atDesk = (hour >= 9 && hour < 12.5) || (hour >= 13.5 && hour < 18.5)
        idle = atDesk ? (Double.random(in: 0...1, using: &world) < 0.02 ? 0 : idle + dt).truncatingRemainder(dividingBy: 90) : idle + dt
        if t >= nextCursorChange {
            nextCursorChange = t + Double.random(in: 2...30, using: &world)
            cursor = atDesk ? (Double.random(in: 40...(width - 40), using: &world), Double.random(in: 60...820, using: &world)) : nil
        }
        // A short window on the floor (14:00–14:10 minimised), a wider one stepping up from it (dragged at :30), a tall editor.
        let m = (hour - floor(hour)) * 60
        var wins: [Win] = []
        wins.append(Win(id: 1, box: Box(x: 200, y: 100, w: 900, h: 440)))
        let drag = m >= 30 && m < 30.05 ? (m - 30) / 0.05 * 120 : m >= 30.05 ? 120 : 0
        wins.insert(Win(id: 3, box: Box(x: 520 + drag, y: floorY - 190, w: 520, h: 190)), at: 0)
        if !(hour >= 14 && hour < 14 + 10.0 / 60) { wins.insert(Win(id: 2, box: Box(x: 150, y: floorY - 120, w: 400, h: 120)), at: 0) }
        let busy = (hour >= 10 && hour < 10 + 20.0 / 60)
        var env = Environment(minX: 40, maxX: width - 40, hour: hour, userIdle: idle, cursorX: cursor?.0, systemBusy: busy, reduceMotion: reduceMotion)
        env.cursorY = cursor?.1; env.floorY = floorY; env.topY = topY; env.windows = wins
        if atDesk && Double.random(in: 0...1, using: &world) < dt / 1800 { brain.poke(env: env) }

        let before = brain.s.flight
        brain.update(dt: dt, env: env)
        let s = brain.s
        r.actTime[s.activity.act, default: 0] += dt
        if s.activity.started != lastStarted {
            lastStarted = s.activity.started; r.decisions += 1
            r.interactions["\(lastActivity.act.rawValue)\(lastActivity.target.map { ":" + $0 } ?? "")", default: 0] += 1
            lastActivity = s.activity
        }
        if t >= nextTimeline {
            nextTimeline += 3600
            let h = Int(hour), mm = Int((hour - Double(h)) * 60)
            r.timeline.append(String(format: "%02d:%02d %@ %@", h, mm, s.activity.act.rawValue, s.perch ?? "air"))
        }
        if let f = s.flight, f != before, s.time - f.start < 0.3 {   // a new leap: never higher or further down than a cat goes
            r.flights += 1
            if f.kind == .fall { r.falls += 1 }
            if f.kind == .fly {
                r.jumps += 1
                let rise = f.y0 - f.y1
                if rise > CatBrain.catUp + 0.5 { r.failures.append("leapt \(Int(rise)) pt up at t=\(Int(t))s") }
                if -rise > CatBrain.catDrop + 0.5 { r.failures.append("jumped \(Int(-rise)) pt down at t=\(Int(t))s") }
                if reduceMotion { r.failures.append("leapt under Reduce Motion at t=\(Int(t))s") }
            }
        }
        if s.perch != lastPerch, let p = s.perch, p.hasPrefix("w:") {
            r.windowVisits += 1
            if reduceMotion { r.failures.append("onto a window under Reduce Motion at t=\(Int(t))s") }
        }
        lastPerch = s.perch
        if s.rideSince != nil && s.rideLast == s.time { r.rides += 1 }
        let tucked = s.perch == "cubby"
        busySince = busy && !tucked ? (busySince ?? t) : nil
        if let since = busySince, t - since > 120, ![.eat, .drink].contains(s.activity.act) {
            r.failures.append("still out 2 min into a busy spell at t=\(Int(t))s (\(s.activity.act))"); busySince = t
        }
        let n = s.needs
        for (nm, v) in [("hunger", n.hunger), ("thirst", n.thirst), ("tiredness", n.tiredness), ("boredom", n.boredom)] where !(0...1).contains(v) || v.isNaN {
            r.failures.append("\(nm) out of range: \(v) at t=\(Int(t))s")
        }
        let y = s.y ?? floorY
        if !(0...width).contains(s.x) || !(topY...floorY).contains(y) || s.x.isNaN || y.isNaN { r.failures.append("cat off-screen (\(Int(s.x)), \(Int(y))) at t=\(Int(t))s") }
        for o in s.objects where !(0...width).contains(o.x) || o.x.isNaN { r.failures.append("\(o.id) off-screen at t=\(Int(t))s") }
        if let p = s.perch, let id = Int(p.dropFirst(2)), p.hasPrefix("w:") {
            if let w = wins.first(where: { $0.id == id }) {
                if abs(y - w.box.y) > 0.5 { r.failures.append("on a window but \(Int(abs(y - w.box.y))) pt off its top at t=\(Int(t))s") }
                goneFor = 0
            } else { goneFor += dt; if goneFor > 1 { r.failures.append("on a window that's gone at t=\(Int(t))s"); goneFor = 0 } }
        }
        let asleep = s.activity.act == .sleep || s.activity.act == .kennel
        if s.activity.started != stuckStarted || asleep || s.flight != nil { stuckStarted = s.activity.started; stuckSince = t }
        if t - stuckSince > 20 * 60 { r.failures.append("stuck awake doing \(s.activity.act) for 20 min at t=\(Int(t))s [phase \(s.activity.phase ?? "-") perch \(s.perch ?? "nil") dest \(s.activity.destX.map { Int($0) } ?? -1) left \(Int(s.activity.remaining)) route \(s.route ?? []) hang \(s.hangUntil != nil) x \(Int(s.x)) y \(Int(s.y ?? -1))]"); stuckSince = t }
        t += dt
    }
    if hours >= 24 {
        let sleep = r.share(.sleep) + r.share(.kennel) * 0.5
        if sleep < 0.35 || sleep > 0.85 { r.failures.append(String(format: "slept %.0f%% of the day (expected 35–85%%)", sleep * 100)) }
        for a in Act.allCases where a != .sleep && r.share(a) > 0.3 { r.failures.append(String(format: "%@ took %.0f%% of the day", a.rawValue, r.share(a) * 100)) }
        let awake = Set(r.actTime.filter { $0.key != .sleep && $0.value > 60 }.keys)
        if awake.count < 8 { r.failures.append("only \(awake.count) different activities in a day") }
    }
    return r
}

/// One lizard's day: its rock, hides and branch at the left; an editor in front and a browser behind it, a typing spell,
/// the editor dragged once an hour, a few clicks and a cursor that wanders.
/// Checks "leave it alone and nothing goes wrong", the glass rules, and that wall and glass only meet through the grass, and that it never jumps.
public func simulateLizard(seed: UInt64, name: String = "zest", hours: Double = 24, dt: Double = 0.2, reduceMotion: Bool = false) -> SimReport {
    let width = 1440.0, topY = 25.0, floorY = 830.0
    var brain = LizardBrain(seed: seed)
    brain.s.objects = lizardHome(minX: 40, maxX: width - 40)
    brain.adoptLizard(name)
    brain.s.x = 600
    var world = SplitMix(seed: seed ^ 0x112A)
    var r = SimReport(seed: seed, hours: hours, personality: brain.s.personality)
    let startHour = 8.0
    var idle = 0.0, cursor: (Double, Double)? = nil, nextCursorChange = 0.0
    var lastStarted = -1.0, lastActivity = brain.s.activity, nextTimeline = 0.0
    var badGlass = 0.0, lastSurface = "grass", stuckSince = 0.0, stuckStarted = -1.0, lastMid: (Double, Double)?
    var sleepDay = 0.0, sleepNight = 0.0
    let trace = ProcessInfo.processInfo.environment["LIZ_TRACE"].flatMap(Double.init)   // debugging: print the half minute around this time
    var t = 0.0
    while t < hours * 3600 {
        let hour = (startHour + t / 3600).truncatingRemainder(dividingBy: 24)
        let atDesk = (hour >= 9 && hour < 12.5) || (hour >= 13.5 && hour < 18.5)
        idle = atDesk ? (Double.random(in: 0...1, using: &world) < 0.02 ? 0 : idle + dt).truncatingRemainder(dividingBy: 90) : idle + dt
        if t >= nextCursorChange {
            nextCursorChange = t + Double.random(in: 2...30, using: &world)
            cursor = atDesk ? (Double.random(in: 40...(width - 40), using: &world), Double.random(in: 60...820, using: &world)) : nil
        }
        let m = (hour - floor(hour)) * 60
        let drag = m >= 30 && m < 30.05 ? (m - 30) / 0.05 * 300 : m >= 30.05 ? 300 : 0
        let wins = [Win(id: 1, box: Box(x: 500 + drag, y: 120, w: 700, h: 600)), Win(id: 2, box: Box(x: 300, y: 60, w: 900, h: 720))]
        let typing = atDesk && m >= 10 && m < 20
        var env = Environment(minX: 40, maxX: width - 40, hour: hour, userIdle: typing ? 0 : idle, cursorX: cursor?.0, systemBusy: false, reduceMotion: reduceMotion)
        env.cursorY = cursor?.1; env.floorY = floorY; env.topY = topY; env.windows = wins; env.busyHands = typing
        if atDesk && Double.random(in: 0...1, using: &world) < dt / 1800 { brain.poke(env: env) }

        brain.update(dt: dt, env: env)
        let s = brain.s
        if let trace, abs(trace - t) < 30 {
            print(String(format: "t=%.1f %@ %@ x=%.0f y=%.0f surf=%@ turn=%@ route=%@", t, s.activity.act.rawValue, s.activity.phase ?? "-", s.x, s.y ?? -1, s.surface ?? "grass", s.turn ?? "-", "\(s.route?.map { "\($0.surface)(\(Int($0.x)),\(Int($0.y)))" } ?? [])"))
        }
        r.actTime[s.activity.act, default: 0] += dt
        if s.activity.act == .sleep || (s.activity.act == .kennel && s.surface == "hide") { if hour >= 8 && hour < 18 { sleepDay += dt } else if hour >= 21 || hour < 5 { sleepNight += dt } }
        if s.activity.started != lastStarted {
            lastStarted = s.activity.started; r.decisions += 1
            r.interactions["\(lastActivity.act.rawValue)\(lastActivity.target.map { ":" + $0 } ?? "")", default: 0] += 1
            if trace == -1 { print(String(format: "%5.2f %@ → %@:%@ %.0fs", hour, lastActivity.act.rawValue, s.activity.act.rawValue, s.activity.target ?? "-", s.activity.remaining)) }
            lastActivity = s.activity
        }
        if t >= nextTimeline {
            nextTimeline += 3600
            let h = Int(hour), mm = Int((hour - Double(h)) * 60)
            r.timeline.append(String(format: "%02d:%02d %@ %@", h, mm, s.activity.act.rawValue, s.surface ?? "grass"))
        }
        let surface = s.surface ?? "grass"
        if surface != lastSurface {
            if Set([lastSurface, surface]) == ["wall", "glass"] || (surface == "glass" && lastSurface == "branch") { r.failures.append("\(lastSurface) → \(surface) without the grass at t=\(Int(t))s") }
            if surface == "glass" { r.windowVisits += 1; if typing { r.failures.append("onto the glass while you type at t=\(Int(t))s") } }
            if surface == "wall" || surface == "branch" { r.flights += 1 }
            if surface == "ceiling" { r.rides += 1 }
            if (surface == "ceiling" && lastSurface != "wall") || (lastSurface == "ceiling" && surface != "wall") { r.failures.append("\(lastSurface) → \(surface) without the wall at t=\(Int(t))s") }
            lastSurface = surface
        }
        let p = brain.pose   // it never jumps or falls: its middle moves no further than a dash, or a turn from one surface to the next
        let flat = p.liz.map { $0.view != "side" } ?? false, mid = (p.x, (p.y ?? floorY) + (flat ? 0 : p.hang ? 14 : -14))
        if !p.hidden, let m = lastMid, hypot(mid.0 - m.0, mid.1 - m.1) > (s.activity.running == true ? 120 : 80) * dt + 12 { r.failures.append("jumped \(Int(hypot(mid.0 - m.0, mid.1 - m.1))) pt (\(s.turn ?? s.activity.act.rawValue) on \(surface)) at t=\(Int(t))s") }
        lastMid = p.hidden ? nil : mid
        if s.activity.running == true && s.route != nil && reduceMotion { r.failures.append("dashed under Reduce Motion at t=\(Int(t))s") }
        if surface == "glass" && s.turnAt == nil, let y = s.y {
            let c = LizardBrain.cover(s.x, y, env)
            let leaving = s.route?.last?.surface == "grass"   // on its way down (under Reduce Motion a slow climb)
            if (c.share > LizardBrain.glassShare + 0.01 || c.front || typing) && !leaving { badGlass += dt } else { badGlass = 0 }
            if badGlass > 4 { r.failures.append(String(format: "on the glass breaking its rules (%.0f%% over windows, front %@, typing %@) at t=%ds", c.share * 100, c.front ? "yes" : "no", typing ? "yes" : "no", Int(t))); badGlass = 0 }
        } else { badGlass = 0 }
        let n = s.needs
        for (nm, v) in [("hunger", n.hunger), ("thirst", n.thirst), ("tiredness", n.tiredness), ("boredom", n.boredom), ("cold", s.cold ?? 0)] where !(0...1).contains(v) || v.isNaN {
            r.failures.append("\(nm) out of range: \(v) at t=\(Int(t))s")
        }
        let y = s.y ?? floorY
        if !(-20...width).contains(s.x) || !(topY...floorY).contains(y) || s.x.isNaN || y.isNaN { r.failures.append("lizard off-screen (\(Int(s.x)), \(Int(y))) at t=\(Int(t))s"); break }
        let asleep = s.activity.act == .sleep || s.activity.act == .kennel || s.activity.act == .bask
        if s.activity.started != stuckStarted || asleep { stuckStarted = s.activity.started; stuckSince = t }
        if t - stuckSince > 20 * 60 { r.failures.append("stuck awake doing \(s.activity.act) for 20 min at t=\(Int(t))s [phase \(s.activity.phase ?? "-") on \(surface) left \(Int(s.activity.remaining)) route \(s.route ?? []) x \(Int(s.x)) y \(Int(y))]"); stuckSince = t }
        t += dt
    }
    if hours >= 24 {
        let sleep = r.share(.sleep) + r.share(.kennel)
        if sleep < 0.3 || sleep > 0.85 { r.failures.append(String(format: "slept %.0f%% of the day (expected 30–85%%)", sleep * 100)) }
        let isDay = name == "zest" || name == "disco"
        if isDay ? sleepNight < sleepDay : sleepDay < sleepNight { r.failures.append(String(format: "a %@ lizard slept %.0f min by day and %.0f min at night", isDay ? "day" : "night", sleepDay / 60, sleepNight / 60)) }
        for a in Act.allCases where a != .sleep && r.share(a) > 0.3 { r.failures.append(String(format: "%@ took %.0f%% of the day", a.rawValue, r.share(a) * 100)) }
        if (r.actTime[.bask] ?? 0) < 60 { r.failures.append("never basked") }
        if (r.actTime[.hunt] ?? 0) + (r.actTime[.eat] ?? 0) < 30 { r.failures.append("never hunted or ate") }
        let awake = Set(r.actTime.filter { $0.key != .sleep && $0.value > 60 }.keys)
        if awake.count < 6 { r.failures.append("only \(awake.count) different activities in a day") }
    }
    return r
}
