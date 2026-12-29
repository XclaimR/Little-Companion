import Foundation
#if os(macOS)
import CoreGraphics
import ImageIO
#else
import PetCanvas
#endif
import PetCore

/// The current dog's pixel-art frames, from Resources/<dog>.png (48×36 frames facing right, built by tools/art/ollie_sheet.py).
enum DogSprite {
    enum Frame: Int { case stand, walkA, walkB, sit, sleep, bow, runA, runB, zoomA, zoomB, look, sitFront, pawUp, shakeA, shakeB, sitBack, sleepTwitch, sleepCurl, sleepSide, sleepBelly, sleepCurlTwitch, sleepSideTwitch, sleepBellyTwitch
        case wagStandA = 55, wagStandB, wagSitA, wagSitB, wagFrontA, wagFrontB, wagBackA, wagBackB,   // after the 32 baked toy frames
             wagWalkA1, wagWalkA2, wagWalkB1, wagWalkB2, wagLookA, wagLookB, wagBowA, wagBowB,
             jumpCrouch, jumpUp, jumpDown, trip, tumbleRoll, tumbleSprawl, lickA, lickB, scratchA, scratchB,
             blinkStand, blinkSit, blinkFront,
             eatA, eatB, drinkA, drinkB, sniffA, sniffB, stretchB

        /// The same pose with its eyes shut for an idle blink; nil if this pose has no blink art.
        var blinking: Frame? {
            switch self {
            case .stand: .blinkStand
            case .sit: .blinkSit
            case .sitFront: .blinkFront
            default: nil
            }
        }

        /// The same pose with the tail wagging, flicking between two frames at `t`; nil if this pose has no wag art.
        func wagging(_ t: Double) -> Frame? {
            let base: Frame? = switch self {
            case .stand: .wagStandA
            case .sit: .wagSitA
            case .sitFront: .wagFrontA
            case .sitBack: .wagBackA
            case .walkA: .wagWalkA1
            case .walkB: .wagWalkB1
            case .look: .wagLookA
            case .bow: .wagBowA
            default: nil
            }
            return base.flatMap { Frame(rawValue: $0.rawValue + Int(t * 7) % 2) }
        }
    }
    /// Mango's frames, in the order tools/art/bird_sheet.py draws them (32×32, facing right).
    enum Bird: Int { case idle, idleCrest, front, lookBack, bobA, bobB, lookUp, tilt, blink, hopA, hopB, peckA, peckB,
                          takeoff, flapUp, flapMid, flapDown, glide, flare, wobble, preenA, preenB, stretch, eatA, eatB, splashA, splashB,
                          swing, bellA, bellB, nap, sleep, dream, startled, fallA, fallB, recover, frontBlink, recoverB }
    /// An owl's frames, in the order tools/art/owl_sheet.py draws them (32×32, facing right).
    enum Owl: Int { case idle, front, blink, slowBlink, swivelBack, tiltL, tiltR, alert, fluffed, hootA, hootB, walkA, walkB, pounce, mantle,
                         takeoff, flapUp, flapMid, flapDown, glide, flare, preen, stretch, eatA, eatB, dayDoze, sleep, dream, startled, fallA, fallB, recover, mantleBare, gulp }
    /// A cat's frames, in the order tools/art/cat_sheet.py draws them (`SHEET`: 48×36, facing right).
    enum Cat: Int { case stand, walkA, walkB, sit, loaf, sleep, crouch, stretch, knead1, knead2, groom, belly, bellySwat, scratch1, scratch2,
                         puff, flick1, flick2, leap, pounce, runA, runB, climb, hang, fall, splat, swat, cup, snub, front, frontBlink, frontShut,
                         curl1, curl2, curl3, swish1, swish2, swish3, greet1, greet2, eatA, eatB, drinkA, drinkB, standBlink, alert, blink, purr, peek,
                         carryCrinkleA, carryCrinkleB, carryYarnA, carryYarnB, walk1, walk2, walk3, walk4,
                         climb2, hang2, twist, carryCrinkle2, carryCrinkle4, carryYarn2, carryYarn4 }
    /// A lizard's frames, in the order tools/art/lizard_sheet.py draws them (`SHEET`: 48×48; side-on facing right, back and belly head-up).
    enum Lizard: Int { case stand, walk0, walk1, walk2, walk3, stalk, bask, sleep, peek, lick1, lick2, tongue1, tongue2, bobUp, bobDown, fan1, fan2, land, rearBack, rearBelly,
                            back, backWalk0, backWalk1, backWalk2, backWalk3, backTongue, backTurn,
                            belly, bellyWalk0, bellyWalk1, bellyWalk2, bellyWalk3, bellyTongue, bellySlip, bellyLunge, bellyTurn,
                            shedDull, shedPeel, backShedPeel, tailless, tailDrop0, tailDrop1, stub, backStub, bellyStub,
                            stubWalk0, stubWalk1, stubWalk2, stubWalk3, backStubWalk0, backStubWalk1, backStubWalk2, backStubWalk3,
                            bellyStubWalk0, bellyStubWalk1, bellyStubWalk2, bellyStubWalk3 }
    static var pixels: CGSize { isLizard ? CGSize(width: 48, height: 48) : isBird ? CGSize(width: 32, height: 32) : CGSize(width: 48, height: 36) }
    static let pointsPerPixel: CGFloat = 1.5   // 72×54 pt: 3 device pixels per art pixel on Retina, so edges stay crisp
    static var size: CGSize { CGSize(width: pixels.width * pointsPerPixel, height: pixels.height * pointsPerPixel) }
    static var footRows: CGFloat { isBird ? 1 : 2 }   // empty art rows under the paws (feet)
    static let scale: CGFloat = 2              // backing scale for the CoreGraphics-drawn objects

    /// The dogs you can have: sheet name, name, and what they are. Every sheet has the same frame layout.
    static let dogs = [("ollie", "Ollie", "beagle"), ("biscuit", "Biscuit", "shiba"), ("mochi", "Mochi", "fluffy white pup"),
                       ("bean", "Bean", "dachshund"), ("pepper", "Pepper", "border collie")]
    /// The birds: same layout as `dogs`; their sheets are bird frames (see `Bird`).
    static let birds = [("mango", "Mango", "cockatiel"), ("pearl", "Pearl", "lutino cockatiel"), ("kiwi", "Kiwi", "budgie"), ("sunny", "Sunny", "sun conure")]
    /// The owls: birds of the night, on the bird engine with their own frames and home.
    static let owls = [("moth", "Moth", "barn owl"), ("pip", "Pip", "little owl"), ("hedwig", "Hedwig", "snowy owl"), ("bramble", "Bramble", "long-eared owl")]
    /// The cats: their own engine and home (a cat tree where a dog's kennel sits).
    static let cats = [("miso", "Miso", "orange tabby"), ("inky", "Inky", "tuxedo"), ("clover", "Clover", "calico"), ("earl", "Earl", "Siamese")]
    /// The lizards: their own engine and home (a wild rock, hides, a branch from the screen's edge), and the glass.
    static let lizards = [("zest", "Zest", "giant day gecko"), ("rumble", "Rumble", "tokay gecko"), ("gremlin", "Gremlin", "gargoyle gecko"),
                          ("disco", "Disco", "green anole"), ("duchess", "Duchess", "crested gecko")]
    /// Change pet ▸ …: every pet you can have, in the order the menus show them.
    static let groups = [("Dogs", dogs), ("Birds", birds), ("Owls", owls), ("Cats", cats), ("Lizards", lizards)]
    static var isCat: Bool { cats.contains { $0.0 == dog } }
    static var isLizard: Bool { lizards.contains { $0.0 == dog } }
    static var isOwl: Bool { owls.contains { $0.0 == dog } }
    static var isBird: Bool { isOwl || birds.contains { $0.0 == dog } }   // owls are drawn and moved like birds
    /// The current pet's species, as the garden calls it.
    static var species: String { isLizard ? "lizard" : isCat ? "cat" : isOwl ? "owl" : isBird ? "bird" : "dog" }
    static func usualName(_ pet: String) -> String { groups.flatMap(\.1).first { $0.0 == pet }?.1 ?? "Little Companion" }
    /// What you call a pet: the name you gave it, or its usual one.
    static func name(of pet: String) -> String { Store.friends[pet]?.name ?? usualName(pet) }
    static var name: String { name(of: dog) }
    nonisolated(unsafe) static var dog = "ollie" { didSet { if dog != oldValue { cache = [:]; loaded = nil } } }
    nonisolated(unsafe) private static var loaded: CGImage?
    private static var sheet: CGImage {
        if let loaded { return loaded }
        guard let img = picture(dog) else { fatalError("\(dog).png missing from the app bundle") }
        loaded = img
        return img
    }
    nonisolated(unsafe) private static var cache: [String: CGImage] = [:]

    static func image(_ frame: Frame, facing dir: CGFloat) -> CGImage { image(frame.rawValue, facing: dir) }

    /// Ollie holding a toy: frames 23 + toy×8 + pose (walk A/B, run A/B, stand, shake up/down, toss).
    static let toys = ["ball", "tennis", "plush", "rope"]
    /// Which toy art a held object uses: the tennis ball has its own; otherwise the kind's.
    static func toyArt(_ o: PetObject) -> String { o.id == "tennis" ? "tennis" : o.kind.rawValue }
    static func toyFrame(_ toy: String, _ pose: Int) -> Int? { toys.firstIndex(of: toy).map { 23 + $0 * 8 + pose } }

    static func image(_ index: Int, facing dir: CGFloat) -> CGImage {
        let key = "\(index)\(dir)"
        if let img = cache[key] { return img }
        let w = Int(pixels.width), h = Int(pixels.height)
        var img = sheet.cropping(to: CGRect(x: index * w, y: 0, width: w, height: h))!
        if dir < 0 { img = img.mirrored() }   // facing left
        cache[key] = img
        return img
    }

    /// The same frame as a soft dark shadow: how it looks through the kennel window.
    static func silhouette(_ index: Int, facing dir: CGFloat) -> CGImage {
        let key = "s\(index)\(dir)"
        if let img = cache[key] { return img }
        let img = image(index, facing: dir).silhouette(rgb(0.48, 0.34, 0.24))   // soft shadow against the lamp-lit interior
        cache[key] = img
        return img
    }

    static func rgb(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) -> CGColor { CGColor(srgbRed: r, green: g, blue: b, alpha: 1) }
}

/// Home objects from Resources/objects.png (drawn in Pixelwright), bottom-aligned on the floor.
enum ObjectSprite {
    private static let atlas: CGImage = {
        guard let img = picture("objects") else { fatalError("objects.png missing from the app bundle") }
        return img
    }()
    private static let rects: [String: [Int]] = {
        guard let url = resource("objects", "json"),
              let data = try? Data(contentsOf: url),
              let r = try? JSONDecoder().decode([String: [Int]].self, from: data)
        else { fatalError("objects.json missing from the app bundle") }
        return r
    }()
    nonisolated(unsafe) private static var cache: [String: (CGImage, CGSize)] = [:]

    /// The picture and its size in points (art pixels × DogSprite.pointsPerPixel).
    static func image(id: String, kind: String) -> (CGImage, CGSize) {
        let key = id == "tennis" ? kind.replacingOccurrences(of: "ball", with: "tennis") : kind == "kennel" ? "kennelBack" : kind
        if let hit = cache[key] { return hit }
        let r = rects[key] ?? rects["ball"]!
        let img = atlas.cropping(to: CGRect(x: r[0], y: r[1], width: r[2], height: r[3]))!
        let result = (img, CGSize(width: CGFloat(r[2]) * DogSprite.pointsPerPixel, height: CGFloat(r[3]) * DogSprite.pointsPerPixel))
        cache[key] = result
        return result
    }
}

#if os(macOS)
func picture(_ name: String) -> CGImage? {
    resource(name, "png").flatMap { CGImageSourceCreateWithURL($0 as CFURL, nil) }.flatMap { CGImageSourceCreateImageAtIndex($0, 0, nil) }
}

extension CGImage {
    private var canvas: CGContext {
        CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                  space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    }
    func mirrored() -> CGImage {
        let c = canvas
        c.translateBy(x: CGFloat(width), y: 0); c.scaleBy(x: -1, y: 1)
        c.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage()!
    }
    /// Only the part right of column `x` and above row `y`; the rest cleared.
    func keeping(right x: Int, above y: Int) -> CGImage {
        let c = canvas
        c.clip(to: CGRect(x: x, y: height - y, width: width - x, height: y))   // CG's origin is bottom-left
        c.draw(self, in: CGRect(x: 0, y: 0, width: width, height: height))
        return c.makeImage()!
    }
    /// The same shape in one flat colour.
    func silhouette(_ colour: CGColor) -> CGImage {
        let c = canvas, r = CGRect(x: 0, y: 0, width: width, height: height)
        c.draw(self, in: r)
        c.setBlendMode(.sourceIn)
        c.setFillColor(colour)
        c.fill(r)
        return c.makeImage()!
    }
}
#else
func picture(_ name: String) -> CGImage? {
    resource(name, "png").flatMap { try? Data(contentsOf: $0) }.flatMap { CGImage(png: $0) }
}
#endif

/// The packaged .app carries its art in Contents/Resources; `swift run` finds it in SwiftPM's resource bundle.
func resource(_ name: String, _ ext: String) -> URL? {
    Bundle.main.url(forResource: name, withExtension: ext) ?? Bundle.module.url(forResource: name, withExtension: ext)
}
