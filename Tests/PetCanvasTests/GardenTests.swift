import Foundation
import Testing
import PetCanvas
@testable import PetCore

/// The garden, on the art the app ships, read the way Windows reads it.
private let art: GardenArt = {
    let dir = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Sources/LittleCompanion/Resources").standardized
    let img = PetCanvas.CGImage(png: try! Data(contentsOf: dir.appendingPathComponent("garden.png")))!
    let px = img.pixels.flatMap { p in [UInt8(p >> 16 & 255), UInt8(p >> 8 & 255), UInt8(p & 255), UInt8(p >> 24)] }
    return try! GardenArt(json: Data(contentsOf: dir.appendingPathComponent("garden.json")), pixels: px)
}()
private let none: @Sendable (String) -> (Set<Dot>, Int) = { _ in ([], Dot.mid) }
private func middle(_ r: [Int]) -> CGPoint { CGPoint(x: Double(r[0]) + Double(r[2]) / 2, y: Double(r[1]) + Double(r[3]) / 2) }
private func at(_ p: GardenPet) -> CGPoint { CGPoint(x: p.hit.midX, y: p.hit.midY) }

/// Steps the garden, checking that nobody jumps, appears or vanishes in sight.
private struct Watch {
    var seen: [String: (Double, Double)] = [:]
    mutating func run(_ s: GardenScene, _ secs: Double) {
        look(s); for _ in 0..<Int(secs * 30) { s.step(1 / 30); look(s) }
    }
    mutating func look(_ s: GardenScene) {
        let now = Dictionary(uniqueKeysWithValues: s.pets.map { ($0.name, (Double($0.spot[0]) + $0.x, Double($0.spot[1]) + $0.y)) })
        func unseen(_ p: (Double, Double)) -> Bool { p.0 < -20 || p.0 > 340 || p.1 < -20 }
        for (n, p) in now {
            if let o = seen[n] { if !(hypot(p.0 - o.0, p.1 - o.1) < 12 || unseen(p) && unseen(o)) { Issue.record("\(n) jumped from \(o) to \(p)") } } else if !unseen(p) { Issue.record("\(n) appeared at \(p)") }
        }
        for (n, o) in seen where now[n] == nil && n != s.journey?.pet.name && !unseen(o) { Issue.record("\(n) vanished at \(o)") }
        seen = now
    }
}

@Test func fiveLooksShowEveryoneAndTheyBehave() {
    let s = GardenScene(art: art, dusk: false); var w = Watch(), seen = Set(s.pets.map(\.name))
    w.run(s, 6)
    for _ in 0..<4 { #expect(s.click(middle(art.data.others)) == .nothing); w.run(s, 9); #expect(!s.pets.contains { $0.passing }); seen.formUnion(s.pets.map(\.name)) }
    #expect(seen.count == 22)
    for i in 0..<30 * 120 {   // two minutes, pointing at someone now and then
        s.pointer = i % 200 < 60 ? s.pets.randomElement().map(at) : nil
        s.step(1 / 30); w.look(s)
        
    }
}

/// The ones you've never had come first; the one on your desktop never does.
@Test func newPetsFirst() {
    let had = Set(art.data.pets.filter { $0.value.species == "dog" }.keys).union(["miso", "inky", "earl", "mango"])
    for _ in 0..<20 {
        let s = GardenScene(art: art, dusk: false, still: true, had: had, here: "ollie")
        #expect(s.pets.count == 5)
        #expect(s.pets.first { $0.info.species == "cat" }?.name == "clover")
        #expect(s.pets.first { $0.info.species == "bird" }?.name != "mango")
        for _ in 0..<12 { let was = s.pets.map(\.name); s.others(); #expect(!s.pets.contains { $0.name == "ollie" } && s.pets.count == 5); #expect(zip(was, s.pets).allSatisfy { $0 != $1.name }) }
    }
}

/// Everyone can be chosen, sent back at any moment, named and brought home, to either side, and it all adds up.
@Test(arguments: [720.0, 250, 40, 1600]) func everyoneGetsHome(home: Double) {
    var left = Set(art.data.pets.keys)
    while !left.isEmpty {
        let s = GardenScene(art: art, dusk: true); var w = Watch(); s.place.home = home
        w.run(s, 6)
        while !s.pets.contains(where: { left.contains($0.name) }) { s.others(); w.run(s, 9) }
        let p = s.pets.first { left.contains($0.name) }!
        for wait in [0.1, 0.4, 0.9, 6] { s.choose(p); w.run(s, wait); #expect(s.click(middle(art.data.again)) == .again); w.run(s, 7); #expect(s.pets.count == 5 && s.pets.allSatisfy { !$0.passing && $0.y == 0 }) }
        #expect(s.click(at(p)) == .chosen); #expect(s.name == p.name.capitalized)
        w.run(s, 0.2); #expect(s.click(middle(art.data.bring)) == .bring); s.bring()   // while it's still coming to the front: it gets there first
        var was: (Double, Double)?, turned = false, i = 0
        while s.journey?.home != true, i < 30 * 60 {
            s.step(1 / 30); i += 1
            guard let j = s.journey else { continue }
            #expect(art.data.images[p.name + "/" + p.frame] != nil, "\(p.name) has no frame \(p.frame)")
            if let o = was, hypot(j.at.0 - o.0, j.at.1 - o.1) >= 34, turned == j.turned { Issue.record("\(p.name) jumped from \(o) to \(j.at)") }
            was = j.at; turned = j.turned
        }
        let end = Journey.landing(p.info.species, s.place)
        #expect(s.journey?.home == true && was.map { hypot($0.0 - end.0, $0.1 - end.1) < 34 } == true, "\(p.name) never got home")
        for _ in 0..<30 * 7 { s.step(1 / 30) }
        #expect(s.shut)
        left.remove(p.name)
    }
}

/// Whoever lived here gets off the screen from anywhere, on frames the garden has, without a jump.
@Test func theOldPetMakesWay() {
    for name in art.data.pets.keys { for (x, y) in [(60.0, 560.0), (500, 560), (940, 470), (300, 120)] {
        let j = Journey(leaving: name, art: art, x: x, y: y, floor: 560, width: 980); var was = j.at, i = 0
        #expect(was == (x, y))
        while !j.home, i < 30 * 15 {
            j.step(1 / 30, still: false); i += 1
            #expect(art.data.images[name + "/" + j.pet.frame] != nil, "\(name) has no frame \(j.pet.frame)")
            if hypot(j.at.0 - was.0, j.at.1 - was.1) >= 40 { Issue.record("\(name) jumped from \(was) to \(j.at)") }
            was = j.at
        }
        #expect(j.home && (was.0 < -20 || was.0 > 1000), "\(name) is still here at \(was)")
    } }
}

@Test func namesAreTidyAndStamped() {
    #expect(tidyName(" \u{1F43E}Marmalade Moon the Second") == " Marmalade Moo")
    #expect(tidyName("मोती") == "मोती" && tidyName("R2 D2") == "R2 D2")
    let s = GardenScene(art: art, dusk: false); s.choose(s.pets[2])
    s.name = ""; let empty = s.draw(typeset: none); s.name = "Pip"
    #expect(empty.count == 320 * 192 * 4 && s.draw(typeset: none) != empty)
}
