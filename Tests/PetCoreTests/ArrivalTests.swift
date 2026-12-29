import Foundation
import Testing
@testable import PetCore

private func env(_ hour: Double) -> Environment {
    var e = Environment(minX: 40, maxX: 1400, hour: hour, userIdle: 5, cursorX: nil); e.floorY = 860; e.topY = 25; return e
}
private func newPet(_ species: Species, _ seed: UInt64) -> Pet {
    var p = Pet(seed: seed, species: species)
    switch species {
    case .dog: p.objects = defaultObjects(width: 1440)
    case .bird: p.objects = birdHome(maxX: 1400)
    case .owl: p.objects = owlHome(maxX: 1400)
    case .cat: p.objects = catHome(minX: 40, maxX: 1400); p.withCat { $0.adoptCat("miso") }
    case .lizard: p.objects = lizardHome(minX: 40, maxX: 1400); p.withLizard { $0.adoptLizard(seed % 2 == 0 ? "zest" : "rumble") }
    }
    return p
}

/// Whatever the time, a new pet lands where it should, stays there a moment, and is up for its first five minutes.
@Test(arguments: [Species.dog, .bird, .owl, .cat, .lizard]) func aNewPetIsSeen(species: Species) {
    for hour in [3.0, 14, 23] { for seed in 1...12 {
        var p = newPet(species, UInt64(seed)); let up = [.dog: 0.0, .bird: 66, .owl: 90, .cat: 135, .lizard: 31.5][species]!
        let home = p.objects.first { [.kennel, .tree, .oak, .catTree, .rock].contains($0.kind) }!.x, x = home + [.dog: 84, .bird: -31.5, .owl: -34.5, .cat: 16.5, .lizard: 0][species]!
        p.arrive(x: x, up: up, facing: 1, floorY: 860)
        for i in 0..<300 {
            p.update(dt: 1, env: env(p.hour(hour)))
            if i < 5 { #expect(abs(p.pose.x - x) < 40 && abs((p.pose.y ?? 860) - (860 - up)) < 3, "\(species) moved off at once: \(p.pose.x) \(p.pose.y ?? -1)") }
            if p.activity.act == .sleep { Issue.record("\(species) \(seed) asleep after \(i) s at \(hour)"); break }
        }
        #expect(p.hour(hour) == hour)
    } }
}

/// One that you've had before comes back the same way, from however it was left.
@Test(arguments: [Species.dog, .bird, .owl, .cat, .lizard]) func anOldFriendArrives(species: Species) {
    var p = newPet(species, 9)
    for _ in 0..<4000 { p.update(dt: 1, env: env(11)) }
    p.resume(afterOffline: 5 * 86400); p.arrive(x: 300, up: species == .dog ? 0 : 60, facing: -1, floorY: 860)
    #expect(p.pose.x == 300 && !p.pose.hidden && !p.pose.inKennel && p.pose.anim != .sleep && p.pose.liz != .hidden)
    for _ in 0..<600 { p.update(dt: 1, env: env(11)) }
}
