import Foundation

/// The pet on your desktop, whichever species: what the app talks to. Each species runs on its own engine.
public struct Pet: Sendable {
    // Exactly one is set. Separate stored engines (not an enum) so every update mutates in place: no copy of the
    // pet's memory and home on each tick.
    public private(set) var dog: DogBrain?, bird: BirdBrain?, cat: CatBrain?, lizard: LizardBrain?

    /// A newly adopted pet (a new hidden personality).
    public init(seed: UInt64, species: Species) {
        switch species {
        case .dog: dog = DogBrain(seed: seed)
        case .bird, .owl: bird = BirdBrain(seed: seed, species: species)
        case .cat: cat = CatBrain(seed: seed)
        case .lizard: lizard = LizardBrain(seed: seed)
        }
    }
    init(dog: DogBrain? = nil, bird: BirdBrain? = nil, cat: CatBrain? = nil, lizard: LizardBrain? = nil) { self.dog = dog; self.bird = bird; self.cat = cat; self.lizard = lizard }

    /// `id`'s saved life, read as its species' state.
    public static func load(_ id: String, species: Species) -> (pet: Pet, savedAt: Date)? {
        switch species {
        case .dog: Store.load(id, as: DogState.self).map { (Pet(dog: DogBrain(state: $0.state)), $0.savedAt) }
        case .bird, .owl: Store.load(id, as: BirdState.self).map { (Pet(bird: BirdBrain(state: $0.state)), $0.savedAt) }
        case .cat: Store.load(id, as: CatState.self).map { (Pet(cat: CatBrain(state: $0.state)), $0.savedAt) }
        case .lizard: Store.load(id, as: LizardState.self).map { (Pet(lizard: LizardBrain(state: $0.state)), $0.savedAt) }
        }
    }

    public func save(_ id: String) {
        if let d = dog { Store.save(d.s, dog: id) } else if let b = bird { Store.save(b.s, dog: id) } else if let c = cat { Store.save(c.s, dog: id) } else if let l = lizard { Store.save(l.s, dog: id) }
    }

    /// For the debug overlay's reads only (it boxes a copy: never on the per-frame path, never mutated through).
    var engine: any PetBrain { (dog as (any PetBrain)?) ?? (bird as (any PetBrain)?) ?? (cat as (any PetBrain)?) ?? lizard! }

    public mutating func update(dt: Double, env: Environment) {
        if dog != nil { dog!.update(dt: dt, env: env) } else if bird != nil { bird!.update(dt: dt, env: env) } else if cat != nil { cat!.update(dt: dt, env: env) } else { lizard!.update(dt: dt, env: env) }
    }
    public mutating func advance(by gap: Double, env: Environment) {
        if dog != nil { dog!.advance(by: gap, env: env) } else if bird != nil { bird!.advance(by: gap, env: env) } else if cat != nil { cat!.advance(by: gap, env: env) } else { lizard!.advance(by: gap, env: env) }
    }
    public mutating func poke(env: Environment) {
        if dog != nil { dog!.poke(env: env) } else if bird != nil { bird!.poke(env: env) } else if cat != nil { cat!.poke(env: env) } else { lizard!.poke(env: env) }
    }
    public mutating func welcomeBack(env: Environment) {
        if dog != nil { dog!.welcomeBack(env: env) } else if bird != nil { bird!.welcomeBack(env: env) } else if cat != nil { cat!.welcomeBack(env: env) } else { lizard!.welcomeBack(env: env) }
    }
    public mutating func resume(afterOffline secs: Double) {
        if dog != nil { dog!.resume(afterOffline: secs) } else if bird != nil { bird!.resume(afterOffline: secs) } else if cat != nil { cat!.resume(afterOffline: secs) } else { lizard!.resume(afterOffline: secs) }
    }
    /// Testing hook: start an act right now (e.g. "play" with "ball").
    public mutating func debugStart(_ act: Act, target: String?, env: Environment) {
        if dog != nil { dog!.debugStart(act, target: target, env: env) } else if bird != nil { bird!.debugStart(act, target: target, env: env) } else if cat != nil { cat!.debugStart(act, target: target, env: env) } else { lizard!.debugStart(act, target: target, env: env) }
    }

    public var pose: Pose { dog?.pose ?? bird?.pose ?? cat?.pose ?? lizard!.pose }
    public var lastScores: [String] { engine.lastScores }
    public var foodLeft: Double { dog?.foodLeft ?? bird?.foodLeft ?? cat?.foodLeft ?? lizard!.foodLeft }   // read each frame: no boxed copy
    public func pref(_ o: PetObject) -> Double { engine.pref(o) }

    // What every species has, for the app's rendering and debug overlay.
    public var objects: [PetObject] {
        get { dog?.s.objects ?? bird?.s.objects ?? cat?.s.objects ?? lizard!.s.objects }
        set { if dog != nil { dog!.s.objects = newValue } else if bird != nil { bird!.s.objects = newValue } else if cat != nil { cat!.s.objects = newValue } else { lizard!.s.objects = newValue } }
    }
    public var x: Double {
        get { dog?.s.x ?? bird?.s.x ?? cat?.s.x ?? lizard!.s.x }
        set { if dog != nil { dog!.s.x = newValue } else if bird != nil { bird!.s.x = newValue } else if cat != nil { cat!.s.x = newValue } else { lizard!.s.x = newValue } }
    }
    public var activity: Activity { dog?.s.activity ?? bird?.s.activity ?? cat?.s.activity ?? lizard!.s.activity }
    public var needs: Needs { dog?.s.needs ?? bird?.s.needs ?? cat?.s.needs ?? lizard!.s.needs }
    public var personality: Personality { dog?.s.personality ?? bird?.s.personality ?? cat?.s.personality ?? lizard!.s.personality }
    public var time: Double { dog?.s.time ?? bird?.s.time ?? cat?.s.time ?? lizard!.s.time }
    public var jumpAt: Double? { dog != nil ? dog!.s.jumpAt : bird != nil ? bird!.s.jumpAt : cat != nil ? cat!.s.jumpAt : lizard!.s.jumpAt }
    public var attention: Attention? { dog != nil ? dog!.s.attention : bird != nil ? bird!.s.attention : cat != nil ? cat!.s.attention : lizard!.s.attention }

    // Getting about the desktop (birds, owls and cats).
    public var perch: String? { bird?.s.perch ?? cat?.s.perch }
    public var flight: Flight? { bird?.s.flight ?? cat?.s.flight }
    public var toss: Toss? { bird?.s.toss ?? cat?.s.toss }
    public var prey: Prey? { bird?.s.prey ?? cat?.s.prey ?? lizard?.s.prey }

    // A species' own engine, for what only it has (its debug hooks, a cat's box).
    public mutating func withDog(_ f: (inout DogBrain) -> Void) { if dog != nil { f(&dog!) } }
    public mutating func withBird(_ f: (inout BirdBrain) -> Void) { if bird != nil { f(&bird!) } }
    public mutating func withCat(_ f: (inout CatBrain) -> Void) { if cat != nil { f(&cat!) } }
    public mutating func withLizard(_ f: (inout LizardBrain) -> Void) { if lizard != nil { f(&lizard!) } }

    // MARK: - Coming home from the garden

    /// A new pet is up for its first five minutes whatever the time, so you see it before it goes to bed: the hour it lives by.
    public func hour(_ real: Double) -> Double {
        guard time < Brain.newFor else { return real }
        if bird?.isOwl == true { return 7.5 }   // dusk to dawn is its day; its evening, with the lantern not yet needed
        if let l = lizard, !l.day { return 19 }
        return cat != nil ? 9 : 10
    }

    /// It has just come home from the garden: on its kennel's doorstep, its tree, its oak or its rock, and stays there a moment.
    /// `x`: along the floor, in points; `up`: above the floor.
    public mutating func arrive(x: Double, up: Double, facing: Double, floorY: Double) {
        func moment(_ time: Double) -> Activity { Activity(act: .idle, target: nil, destX: nil, remaining: 12, started: time) }
        if dog != nil {
            dog!.s.x = x; dog!.s.facing = facing; dog!.s.carrying = nil; dog!.s.jumpAt = nil; dog!.s.fallAt = nil; dog!.s.activity = moment(dog!.s.time)
        } else if bird != nil {
            bird!.s.x = x; bird!.s.y = floorY - up; bird!.s.facing = facing; bird!.s.carrying = nil; bird!.s.flight = nil; bird!.s.perchDX = nil
            bird!.s.perch = bird!.isOwl ? "b1" : "b0"; bird!.s.activity = moment(bird!.s.time)
        } else if cat != nil {
            cat!.s.x = x; cat!.s.y = floorY - up; cat!.s.facing = facing; cat!.s.flight = nil; cat!.s.route = nil; cat!.s.perch = "top"; cat!.s.perchDX = nil; cat!.s.activity = moment(cat!.s.time)
        } else {
            lizard!.s.x = x; lizard!.s.y = floorY - up; lizard!.s.facing = facing; lizard!.s.surface = "rock"; lizard!.s.hide = nil; lizard!.s.heading = nil
            lizard!.s.route = nil; lizard!.s.turn = nil; lizard!.s.turnAt = nil; lizard!.s.activity = moment(lizard!.s.time)
        }
    }
}
