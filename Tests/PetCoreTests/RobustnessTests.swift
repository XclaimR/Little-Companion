import Foundation
import Testing
@testable import PetCore

private let env = Environment(minX: 40, maxX: 1360, hour: 11, userIdle: 0, cursorX: nil)

/// A save written before the optional fields existed (jumps, attention, sleep positions, falls, wags, clumsiness…) still loads.
@Test func oldSaveStillLoads() throws {
    var b = DogBrain(seed: 5)
    b.s.objects = defaultObjects(width: 1400)
    var json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(b.s)) as! [String: Any]
    for k in ["jumpAt", "jumpLen", "jumpHeight", "attention", "attentionUntil", "attentionCooldown", "lastCursorX", "busyRetreat", "nextRoll",
              "nextDream", "sleepPos", "posTaste", "tossUntil", "wagUntil", "fallAt", "fallKind", "fallSpeed", "pendingCarry"] { json[k] = nil }
    var p = json["personality"] as! [String: Any]; p["clumsiness"] = nil; json["personality"] = p
    var a = json["activity"] as! [String: Any]; for k in ["running", "front", "back", "phase"] { a[k] = nil }; json["activity"] = a
    let old = try JSONDecoder().decode(DogState.self, from: JSONSerialization.data(withJSONObject: json))
    #expect(old.personality.clumsy == 0.35)
    var brain = DogBrain(state: old)
    for _ in 0..<600 { brain.update(dt: 1, env: env) }   // and it carries on living
}

/// Back after a night away: needs drift toward neutral and it wakes in its favourite sleeping spot.
@Test func resumeAfterANightAway() {
    var b = DogBrain(seed: 8)
    b.s.objects = defaultObjects(width: 1400)
    b.s.needs = Needs(hunger: 0.9, thirst: 0.9, tiredness: 0.9, boredom: 0.9)
    b.s.learned["bed"] = 0.9
    b.resume(afterOffline: 10 * 3600)
    #expect(abs(b.s.needs.hunger - 0.3) < 0.01 && abs(b.s.needs.tiredness - 0.2) < 0.01)
    #expect(b.s.activity.act == .sleep && b.s.activity.target == "bed")
    #expect(b.s.x == b.s.objects.first { $0.id == "bed" }!.x)
}

/// Catching up a delayed timer in one go lives the same seconds as ticking through them.
@Test func catchUpMatchesTicking() {
    var a = DogBrain(seed: 13), b = DogBrain(seed: 13)
    a.s.objects = defaultObjects(width: 1400); b.s.objects = a.s.objects
    a.advance(by: 40, env: env)
    for _ in 0..<40 { b.update(dt: 1, env: env) }
    #expect(a.s == b.s)
}

/// Coming back with the cursor far from the floor: a light dozer sits up facing you and wags; a deep sleeper lets you be.
@Test func welcomeBackInPlace() {
    var b = DogBrain(seed: 21)
    b.s.objects = defaultObjects(width: 1400)
    b.debugStart(.sleep, target: "bed", env: env)
    for _ in 0..<60 { b.update(dt: 1, env: env) }
    b.s.needs.tiredness = 0.3
    b.welcomeBack(env: env)
    #expect(b.s.activity.act == .sit && b.pose.front && b.pose.wag)

    var deep = DogBrain(seed: 21)
    deep.s.objects = defaultObjects(width: 1400)
    deep.debugStart(.sleep, target: "bed", env: env)
    for _ in 0..<60 { deep.update(dt: 1, env: env) }
    deep.s.needs.tiredness = 0.9
    deep.welcomeBack(env: env)
    #expect(deep.s.activity.act == .sleep)

    // and the same happens on its own when you return after being away (idle → active)
    var c = DogBrain(seed: 4)
    c.s.objects = defaultObjects(width: 1400)
    c.debugStart(.sit, target: nil, env: env)
    var away = env; away.userIdle = 900
    c.update(dt: 1, env: away)
    c.update(dt: 1, env: env)
    #expect(c.s.time < c.s.greetBoostUntil)
}

/// Reduce Motion: no jumps, zoomies or tumbles, and it never runs.
@Test func reduceMotionIsCalm() {
    var calm = env; calm.reduceMotion = true
    for seed in 1...3 {
        var b = DogBrain(seed: UInt64(seed))
        b.s.objects = defaultObjects(width: 1400)
        b.s.personality.clumsiness = 0.95; b.s.personality.energy = 0.95; b.s.personality.playfulness = 0.95
        b.s.needs.boredom = 1; b.s.needs.tiredness = 0   // would be zoomies weather
        for i in 0..<(4 * 3600) {
            if i % 300 == 0 { b.debugStart([.play, .wander, .follow, .carry][i / 300 % 4], target: [0, 3].contains(i / 300 % 4) ? "ball" : nil, env: calm) }
            b.update(dt: 1, env: calm)
            #expect(b.s.jumpAt == nil && b.s.fallAt == nil && b.s.activity.running != true)
            #expect(b.s.activity.act != .zoomies)
        }
    }
}

/// A home is tidied: a kennel exists, nothing overlaps it, and everything is inside the floor.
@Test func homeRepair() {
    var objs = [PetObject(id: "bed", kind: .bed, x: 70), PetObject(id: "ball", kind: .ball, x: 5000)]
    repairHome(&objs, minX: 40, maxX: 1360) { $0.kind == .kennel ? 50 : 30 }
    let k = objs.first { $0.kind == .kennel }!, bed = objs.first { $0.id == "bed" }!
    #expect(bed.x - 30 >= k.x + 50)
    #expect(objs.allSatisfy { $0.x >= 40 && $0.x <= 1360 })
}

/// Quit in the middle of anything (a cursor followed, a toy carried), with the clock moved back an hour: it comes back whole and lives on.
@Test(arguments: [Species.dog, .bird, .owl, .cat, .lizard]) func aRestartMidActionLeavesNothingStuck(species: Species) {
    var e = env; e.floorY = 830; e.topY = 25; e.cursorY = 800
    var p = Pet(seed: 7, species: species)
    switch species {
    case .dog: p.objects = defaultObjects(width: 1400)
    case .bird: p.objects = birdHome(maxX: 1360)
    case .owl: p.objects = owlHome(maxX: 1360)
    case .cat: p.objects = catHome(minX: 40, maxX: 1360); p.withCat { $0.adoptCat("miso") }
    case .lizard: p.objects = lizardHome(minX: 40, maxX: 1360); p.withLizard { $0.adoptLizard("zest") }
    }
    if species == .owl { p.debugStart(.carry, target: "mouse", env: e) }   // it seldom does by itself
    var carried = false, followed = false
    for i in 0..<(12 * 3600) {
        e.cursorX = 700 + 500 * sin(Double(i) / 9)
        p.update(dt: 1, env: e)
        let carrying = p.pose.carrying != nil, following = p.dog?.s.attention == .follow
        guard i % 600 == 0 || (carrying && !carried) || (following && !followed) else { continue }
        carried = carried || carrying; followed = followed || following
        var back = p
        back.resume(afterOffline: -3600)
        #expect(back.pose.carrying == nil && back.dog?.s.attention == nil && (back.lizard?.s.cold ?? 0) >= 0)
        if (back.lizard?.s.cold ?? 0) >= 0 { for _ in 0..<120 { back.update(dt: 1, env: e) } }   // below 0 it would crash here
    }
    #expect(carried || species == .lizard, "never carried anything: this checked nothing")
    #expect(followed || species != .dog, "never followed the cursor: this checked nothing")
}

/// One at a time: they both move the saves folder.
@Suite(.serialized) struct SavesFolder {
    /// A save this build can't use is never written over: an unreadable one is moved aside, a newer one is left alone.
    @Test func storeNeverOverwritesASaveItCannotRead() throws {
        let fm = FileManager.default, dir = fm.temporaryDirectory.appendingPathComponent("lc-store-\(UUID())")
        try fm.createDirectory(at: dir, withIntermediateDirectories: true)
        let real = Store.dir
        defer { try? fm.removeItem(at: dir); Store.readOnly = []; Store.dir = real }
        Store.dir = dir
        let state = DogBrain(seed: 1).s

        try Data("not json".utf8).write(to: Store.url("bean"))
        #expect(Store.load("bean") == nil)
        let aside = try fm.contentsOfDirectory(atPath: dir.path).filter { $0.contains("unreadable") }
        #expect(aside.count == 1)
        #expect(try String(contentsOf: dir.appendingPathComponent(aside[0]), encoding: .utf8) == "not json")

        let newer = Data(#"{"savedAt": 0, "state": {"version": 99}}"#.utf8)
        try newer.write(to: Store.url("mochi"))
        #expect(Store.load("mochi") == nil)
        Store.save(state, dog: "mochi")
        #expect(try Data(contentsOf: Store.url("mochi")) == newer)

        // There but can't be opened just now (a folder stands in for a locked file): not written over, until it opens again.
        try fm.createDirectory(at: Store.url("ollie"), withIntermediateDirectories: false)
        #expect(Store.load("ollie") == nil && Store.readOnly.contains("ollie"))
        try fm.removeItem(at: Store.url("ollie"))
        #expect(Store.load("ollie") == nil && !Store.readOnly.contains("ollie"))

        Store.save(state, dog: "pip")
        #expect(Store.load("pip")?.state == state)

        // Every species saves and loads through Pet as its own state (a wrong mapping would move a good save aside).
        var e = Environment(minX: 40, maxX: 1400, hour: 11, userIdle: 0, cursorX: nil)
        e.floorY = 830; e.topY = 25
        for (id, species) in [("rex", Species.dog), ("kiwi", .bird), ("pip2", .owl), ("miso", .cat)] {
            var pet = Pet(seed: 7, species: species)
            for _ in 0..<50 { pet.update(dt: 0.2, env: e) }
            pet.save(id)
            let back = try #require(Pet.load(id, species: species))
            #expect(back.pet.dog?.s == pet.dog?.s && back.pet.bird?.s == pet.bird?.s && back.pet.cat?.s == pet.cat?.s)
            #expect((back.pet.dog != nil) == (species == .dog) && (back.pet.bird != nil) == (species == .bird || species == .owl) && (back.pet.cat != nil) == (species == .cat))
        }
        #expect(try fm.contentsOfDirectory(atPath: dir.path).filter { $0.contains("unreadable") }.count == 1)   // only the broken bean was moved aside
    }

    /// Names and the pets you've had: saved, kept through a rename, and never lost to a damaged file.
    @Test func friendsAreKept() throws {
        let was = Store.dir; defer { Store.dir = was; Store.reloadFriends() }
        Store.dir = FileManager.default.temporaryDirectory.appendingPathComponent("lc-friends-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: Store.dir) }
        Store.reloadFriends()
        #expect(!Store.had("moth"))
        let met = Date(timeIntervalSince1970: 1_800_000_000)
        Store.befriend("moth", name: "मोती", met: met)
        Store.befriend("moth", name: "Luna")
        Store.befriend("moth", name: "Luna", met: Date())   // meeting again doesn't change the day you met
        Store.reloadFriends()
        #expect(Store.friends == ["moth": Store.Friend(name: "Luna", met: met)] && Store.had("moth") && !Store.had("pip"))
        try Data("{oops".utf8).write(to: Store.friendsURL)
        Store.reloadFriends()
        #expect(Store.friends.isEmpty)
        #expect(try FileManager.default.contentsOfDirectory(atPath: Store.dir.path).contains { $0.hasPrefix("friends.unreadable") })
    }
}
