// The window behind onboarding_try.py. A try-out, not app code.
import AppKit

struct Step: Decodable { let frames: [String]; let each: Double; let n: Int; let to: Double?; var length: Double { each * Double(n) } }
struct Beat: Decodable { let frame: String, secs: Double
    init(from d: Decoder) throws { var c = try d.unkeyedContainer(); frame = try c.decode(String.self); secs = try c.decode(Double.self) } }
struct Info: Decodable { let species: String; let intro, loop: [Beat] }
struct Move: Decodable { let frames: [String]; let each, speed: Double, out: [Double], land: String }
struct Garden: Decodable {
    let images: [String: [Int]], pets: [String: Info], quiet: [String], flies: [[Int]], ball: [Int], spots: [String: [Int]], idle: [String: String]
    let wait: [String: [String: [Step]]], plain: [[[UInt8]]], shade: [[UInt8]], others, skip, again, bring, tag, front: [Int]
    let glyphs: [String: [Int]], move: [String: Move]
}
setvbuf(stdout, nil, _IONBF, 0)
let dir = CommandLine.arguments[1], W = 320, H = 192
let data = try! JSONDecoder().decode(Garden.self, from: Data(contentsOf: URL(fileURLWithPath: dir + "/garden.json")))
let blob = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: dir + "/garden.bin")))

final class Pet {
    enum Mode { case rest, act(String), happy, home, come, leave, going, coming }
    let name: String, info: Info; var spot: [Int], front = false, y = 0.0, fromY = 0.0
    var mode = Mode.rest, t = 0.0, x = 0.0, left = false, frame: String, next = Double.random(in: 0.5...5), last = "", from = 0.0
    var busy: Bool { switch mode { case .act(let a): !data.quiet.contains(a); case .home: true; default: false } }
    var turns: Bool { info.species != "bird" && info.species != "owl" }
    init(_ n: String) { name = n; info = data.pets[n]!; spot = data.spots[info.species]!; frame = data.idle[info.species]! }

    var idle: String { front && info.species == "dog" ? "11" : data.idle[info.species]! }   // the dog faces you while you name it
    var move: Move { data.move[info.species]! }
    func come(_ toFront: Bool) {   // from wherever it is, to the front of the garden or back to its spot
        let f = toFront ? data.front : data.spots[info.species]!; from = Double(spot[0] - f[0]) + x; fromY = Double(spot[1] - f[1]) + y
        spot = [f[0], f[1], spot[2]]; front = toFront; mode = .come; t = 0; x = from; y = fromY
    }
    /// Out of the garden, or into it, by its own way: along the fence, over the lawn, off the rock, through the air.
    func go() { mode = .going; from = x; fromY = y; t = -.random(in: 0...0.5) }
    func enter(within s: Double) { x = move.out[0]; y = move.out[1]; back(within: s) }
    func back(within s: Double) { mode = .coming; from = x; fromY = y; t = -.random(in: 0...s) }   // from wherever it had got to
    var gone: Bool { if case .going = mode { abs(x - move.out[0]) < 0.01 } else { false } }
    var passing: Bool { switch mode { case .going, .coming, .come: true; default: false } }
    func leave() { mode = .leave; t = 0; left = false }

    func step(_ dt: Double, pointed: Bool, room: Bool, still: Bool, ballFree: Bool, nudge: () -> Void) {
        t += dt
        switch mode {
        case .come:
            let k = still ? 1 : min(1, t / 0.7); x = from * (1 - k); y = fromY * (1 - k) - 14 * sin(.pi * k); left = from > 0
            frame = move.frames[Int(t / move.each) % move.frames.count]
            if k == 1 { x = 0; y = 0; rest() }
            return
        case .leave:
            x = still ? 999 : move.speed * t; y = turns ? 0 : -min(60, 45 * t); frame = move.frames[Int(t / move.each) % move.frames.count]
            return
        case .going, .coming:
            guard t > 0 else { if from == 0 { frame = idle; left = false }; return }
            let to = passingOut ? move.out : [0, 0], dx = to[0] - from, dy = to[1] - fromY, k = min(1, move.speed * t / max(1, hypot(dx, dy)))
            x = from + dx * k; y = fromY + dy * k; left = dx < 0
            if info.species == "lizard" { y = min(21, max(0, 12 - Double(spot[0]) - x)) }   // down the side of its rock
            frame = !passingOut && k > 0.8 && !turns ? move.land : move.frames[Int(t / move.each) % move.frames.count]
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
            let walk = data.wait[info.species]!.values.joined().first { $0.to != nil }!
            let speed = abs(walk.to!) / walk.length, gone = min(abs(from), speed * t)
            x = from - (from < 0 ? -gone : gone); left = turns && from > 0
            frame = walk.frames[Int(t / walk.each) % walk.frames.count]
            if gone >= abs(from) { x = 0; rest() }
        case .act(let a):
            var u = t, at = 0.0
            for (i, s) in data.wait[info.species]![a]!.enumerated() {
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
        case .come, .leave, .going, .coming: break
        case .rest:
            frame = idle; left = false
            guard t > next else { return }
            let acts = data.wait[info.species]!.keys.filter { $0 != "blink" && $0 != last && ($0 != "ball" || ballFree) && (room || data.quiet.contains($0))
                && !(front && data.wait[info.species]![$0]!.contains { $0.to != nil }) }   // while you name it, only things it can do on the spot
            let blinks = data.wait[info.species]!["blink"] != nil   // lizards don't
            guard let a = still || acts.isEmpty || blinks && Double.random(in: 0..<1) < 0.35 ? (blinks ? "blink" : nil) : acts.randomElement() else { t = 0; return }
            if a != "blink" { last = a }
            mode = .act(a); t = 0
        }
    }
    private var passingOut: Bool { if case .going = mode { true } else { false } }
    func rest() { mode = .rest; t = 0; next = .random(in: 1.5...5); frame = idle; left = false }

    var image: [Int] { data.images[name + "/" + frame]! }
    var origin: (Int, Int) { (spot[0] + Int(x.rounded()) - image[1] / 2, spot[1] - spot[2] + Int(y.rounded())) }
    func box(_ im: [Int]) -> CGRect {   // what is drawn of a frame, where the pet stands now
        var x0 = 99, x1 = 0, y0 = 99, y1 = 0
        for j in 0..<im[2] { for i in 0..<im[1] where blob[im[0] + (j * im[1] + i) * 4 + 3] > 0 { let m = left ? im[1] - 1 - i : i; x0 = min(x0, m); x1 = max(x1, m); y0 = min(y0, j); y1 = max(y1, j) } }
        let o = origin; return CGRect(x: o.0 + x0, y: o.1 + y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
    var hit: CGRect { box(image).union(box(data.images[name + "/" + idle]!)).insetBy(dx: -3, dy: -3) }
}

final class World {
    var pets: [Pet] = [], clock = 0.0, ballAt: Double?, dusk: Bool, pointer: CGPoint?, still = false
    var looks: [String: [String]] = [:]
    enum Stage { case garden, naming, leaving }
    var stage = Stage.garden, waiting: [Pet] = [], name = "", left = 0.0
    /// What a click there does. True when it's Skip.
    func click(_ p: CGPoint) -> Bool {
        func on(_ r: [Int]) -> Bool { CGRect(x: r[0], y: r[1], width: r[2], height: r[3]).contains(p) }
        switch stage {
        case .garden:
            if on(data.skip) { return true }
            if on(data.others) { others() } else if let q = pets.first(where: { $0.hit.contains(p) }) { choose(q) }
        case .naming: if on(data.again) { chooseAgain() } else if on(data.bring) { bring() }
        case .leaving: break
        }
        return false
    }
    func choose(_ p: Pet) {   // the others wander off while you name it
        next = []; again = false; stage = .naming; waiting = pets; name = p.name.capitalized; ballAt = nil
        let rest = still ? [] : pets.filter { $0 !== p }; pets = [p] + rest
        for q in rest { if case .going = q.mode {} else { q.go() } }
        p.come(true)
    }
    func chooseAgain() {   // it goes back to its spot, and the others come back too
        let p = pets[0]; stage = .garden; pets = waiting; waiting = []
        for q in pets { if still { q.x = 0; q.y = 0; q.front = false; q.spot = data.spots[q.info.species]!; q.rest() } else if q === p { q.come(false) } else { q.back(within: 0.4) } }
    }
    func bring() { guard stage == .naming else { return }; stage = .leaving; left = clock; pets[0].leave() }
    var next: [Pet] = [], again = false   // who's waiting outside; "Show me others" clicked once more meanwhile
    init(dusk: Bool, still: Bool = false) { self.dusk = dusk; self.still = still; arrive() }
    func arrive() { pets = pick(); next = []; if !still { pets.forEach { $0.enter(within: 1) } } }
    func others() {
        if still { pets = pick() } else if pets.contains(where: \.passing) { again = true } else { next = pick(); pets.forEach { $0.go() } }
    }
    func pick() -> [Pet] {   // one of each, a different one every time, all 22 within five looks
        let now = (pets + waiting).map(\.name)
        return ["cat", "lizard", "dog", "bird", "owl"].map { s in
            if looks[s, default: []].isEmpty {
                looks[s] = data.pets.filter { $0.value.species == s }.map(\.key).shuffled()
                if now.contains(looks[s]!.last!) { looks[s]!.reverse() }
            }
            return Pet(looks[s]!.removeLast())
        }
    }
    var pointed: Pet? { pointer.flatMap { p in pets.first { $0.hit.contains(p) } } }
    var ballX: Int {
        guard let b = ballAt else { return 0 }
        let t = clock - b
        return Int((t < 0.7 ? 33 * t / 0.7 * (1.4 - 0.4 * t / 0.7) : 33 * pow(1 - min(1, (t - 0.7) / 3.2), 2)).rounded())
    }
    func step(_ dt: Double) {
        clock += dt
        if stage == .leaving, clock - left > 5.5 { stage = .garden; arrive() }   // here it starts again
        if let b = ballAt, clock - b > 3.9 { ballAt = nil }
        for (i, n) in next.enumerated() where pets[i].gone { pets[i] = n; n.enter(within: 0.3) }
        if !pets.contains(where: \.passing) { next = []; if again { again = false; others() } }
        let p = pointed
        for q in pets { q.step(dt, pointed: q === p, room: pets.filter(\.busy).count < 2, still: still, ballFree: ballAt == nil) { ballAt = clock } }
    }
    func draw() -> CGImage {
        let bg = data.images[(stage == .garden ? "" : stage == .naming ? "naming-" : "leaving-") + (dusk ? "dusk" : "day")]![0]; var px = Array(blob[bg..<bg + W * H * 4])
        func paste(_ im: [Int], _ x: Int, _ y: Int, flip: Bool = false) {
            for j in 0..<im[2] { for i in 0..<im[1] {
                let s = im[0] + (j * im[1] + (flip ? im[1] - 1 - i : i)) * 4, a = x + i, b = y + j
                if blob[s + 3] > 0, a >= 0, a < W, b >= 0, b < H { for c in 0..<3 { px[(b * W + a) * 4 + c] = blob[s + c] } }
            } }
        }
        let plain = data.plain[dusk ? 1 : 0], z = data.shade[dusk ? 1 : 0]
        func shadow(_ x: Int, _ y: Int, _ rx: Double, _ ry: Double) {   // only on bare grass, so tufts stay in front
            for j in y - Int(ry)...y + Int(ry) { for i in x - Int(rx)...x + Int(rx) where i >= 0 && i < W && pow(Double(i - x) / rx, 2) + pow(Double(j - y) / ry, 2) <= 1 {
                let o = (j * W + i) * 4; if plain.contains(Array(px[o..<o + 3])) { for c in 0..<3 { px[o + c] = z[c] } }
            } }
        }
        if stage != .garden, let p = pets.first {   // on the lawn, whoever it is
            if case .come = p.mode {} else if p.y == 0 { shadow(p.spot[0] - (p.turns ? 2 : 0) + Int(p.x.rounded()), 158, p.turns ? 18 : 8, 2.2) }
        }
        do { for p in pets where p.info.species == "dog" && !p.front { shadow(p.spot[0] - 4 + Int(p.x.rounded()), 158, 21, 2.2) } }
        if stage != .naming {
        shadow(208 + ballX, 160, 6, 1.4)
        paste(data.images[dusk ? "ball-dusk" : "ball-day"]!, data.ball[0] + ballX, data.ball[1])
        }
        if stage == .naming {
            for p in pets.dropFirst() { let o = p.origin; paste(p.image, o.0, o.1, flip: p.left) }   // leaving behind the tag
            paste(data.images["tag-" + pets[0].info.species]!, data.tag[0], data.tag[1])
            func dot(_ x: Int, _ y: Int, _ c: [UInt8]) { for i in 0..<3 { px[((data.tag[1] + y) * W + data.tag[0] + x) * 4 + i] = c[i] } }
            let (pts, end) = letters(name)
            for p in pts where !pts.contains(Dot(x: p.x + 1, y: p.y + 1)) { dot(p.x + 1, p.y + 1, [0xF2, 0xDC, 0xA0]) }   // stamped in: dark, with a lit edge
            for p in pts { dot(p.x, p.y, [0x5A, 0x34, 0x20]) }
            if Int(clock * 2) % 2 == 0 { for y in 61..<78 { dot(min(end + 1, 95), y, [0x5A, 0x34, 0x20]) } }
        }
        for p in stage == .naming ? [pets[0]] : pets { let o = p.origin; paste(p.image, o.0, o.1, flip: p.left) }
        if dusk { for (i, f) in data.flies.enumerated() where stage != .naming || f[0] < data.tag[0] { paste(data.images["fly\((f[2] + (still ? 0 : Int(clock * 1.25) + i)) % 3)"]!, f[0] - 1, f[1] - 1) } }
        return CGImage(width: W, height: H, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

struct Dot: Hashable { let x, y: Int }
/// The name as dots on the tag, and where it ends: the pixel lettering, or a real font when it has no such letter.
func letters(_ s: String) -> (Set<Dot>, Int) {
    var pts = Set<Dot>(); let mid = 52, base = 76
    if s.allSatisfy({ data.glyphs[String($0)] != nil }) {
        let cols = s.flatMap { data.glyphs[String($0)]! + [0] }, big = (cols.count - 1) * 2 <= 76 ? 2 : 1, x0 = mid - cols.count * big / 2
        for (x, bits) in cols.enumerated() { for y in 0..<9 where bits >> y & 1 == 1 { for a in 0..<big { for b in 0..<big { pts.insert(Dot(x: x0 + x * big + a, y: base - 7 * big + y * big + b)) } } } }
        return (pts, x0 + cols.count * big)
    }
    var size = 17.0, line: CTLine, w = 0.0
    repeat {
        size -= 1
        line = CTLineCreateWithAttributedString(NSAttributedString(string: s, attributes: [.font: NSFont.systemFont(ofSize: size, weight: .medium), .foregroundColor: NSColor.white]))
        w = CTLineGetTypographicBounds(line, nil, nil, nil)
    } while w > 84 && size > 6
    let W = 96, H = 32, c = CGContext(data: nil, width: W, height: H, bitsPerComponent: 8, bytesPerRow: W, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    c.textPosition = CGPoint(x: 2, y: 10); CTLineDraw(line, c)
    let g = c.data!.assumingMemoryBound(to: UInt8.self), x0 = mid - Int(w / 2) - 2
    for y in 0..<H { for x in 0..<W where g[y * W + x] > 110 { pts.insert(Dot(x: min(max(x0 + x, 6), 96), y: base + y - (H - 10))) } }
    return (pts, x0 + 2 + Int(w))
}
/// Up to 14 characters, any language, no emoji.
func tidy(_ s: String) -> String {
    String(s.filter { c in !c.isNewline && !c.unicodeScalars.contains { $0.properties.isEmojiPresentation || $0.value == 0xFE0F || $0.properties.isEmoji && $0.value > 0x2000 } }.prefix(14))
}

final class View: NSView, NSTextFieldDelegate {
    let world: World, field = NSTextField(frame: CGRect(x: 280, y: 160, width: 100, height: 22))   // unseen: it gives the tag proper typing, in any language
    init(_ w: World) { world = w; super.init(frame: CGRect(x: 0, y: 0, width: 480, height: 288)); field.alphaValue = 0; field.delegate = self; addSubview(field) }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
    override func acceptsFirstMouse(for e: NSEvent?) -> Bool { true }   // the first click counts, even when another app is in front
    override func hitTest(_ p: NSPoint) -> NSView? { frame.contains(p) ? self : nil }   // clicks are ours, never the unseen field's
    func controlTextDidChange(_ n: Notification) {
        if let e = field.currentEditor() as? NSTextView, e.hasMarkedText() { return }   // halfway through a character
        let s = tidy(field.stringValue); if s != field.stringValue { field.stringValue = s }
        world.name = s
    }
    func control(_ c: NSControl, textView: NSTextView, doCommandBy s: Selector) -> Bool {
        if s == #selector(NSResponder.insertNewline(_:)) { world.bring(); follow(); return true }
        if s == #selector(NSResponder.cancelOperation(_:)) { NSApp.terminate(nil); return true }
        return s == #selector(NSResponder.insertTab(_:))
    }
    func follow() {   // the keyboard goes where the step needs it
        if world.stage == .naming { field.stringValue = world.name; window!.makeFirstResponder(field); field.currentEditor()?.selectedRange = NSRange(location: (world.name as NSString).length, length: 0) }
        else { window!.makeFirstResponder(self) }
    }
    func tick() {
        world.still = NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let p = convert(window!.mouseLocationOutsideOfEventStream, from: nil)
        world.pointer = bounds.contains(p) ? CGPoint(x: p.x / 1.5, y: p.y / 1.5) : nil
        world.step(1 / 30); needsDisplay = true
    }
    override func draw(_ r: NSRect) {
        let c = NSGraphicsContext.current!.cgContext; c.interpolationQuality = .none
        c.translateBy(x: 0, y: bounds.height); c.scaleBy(x: 1, y: -1); c.draw(world.draw(), in: bounds)
    }
    override func mouseUp(with e: NSEvent) {
        let q = convert(e.locationInWindow, from: nil), was = world.stage
        if world.click(CGPoint(x: q.x / 1.5, y: q.y / 1.5)) { NSApp.terminate(nil) } else if world.stage != was { follow() }
    }
    override func keyDown(with e: NSEvent) {
        if e.keyCode == 53 { NSApp.terminate(nil) } else if e.charactersIgnoringModifiers?.lowercased() == "d" { world.dusk.toggle() }
    }
}

func save(_ w: World, _ path: String) { try! NSBitmapImageRep(cgImage: w.draw()).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)) }

if CommandLine.arguments.contains("--check") {
    let w = World(dusk: false); var seen = Set(w.pets.map(\.name)), mid = 0, shot = false, moved = 0.0
    for _ in 0..<4 { w.others(); for _ in 0..<30 * 9 { w.step(1 / 30) }; precondition(!w.pets.contains(where: \.passing), "still coming or going after 9 s"); seen.formUnion(w.pets.map(\.name)) }
    precondition(seen.count == 22, "five looks must show all 22")
    var hold = 0, old: [String: Double] = [:]
    for i in 0..<30 * 600 {
        w.pointer = nil
        if hold > 0, let p = w.pets.first(where: { if case .happy = $0.mode { true } else { false } }) { hold -= 1; w.pointer = CGPoint(x: p.hit.midX, y: p.hit.midY) }
        else if hold > 0 { hold = 0 }
        else if i % 200 == 0, let p = w.pets.first(where: { abs($0.x) > 5 }) ?? w.pets.randomElement() { w.pointer = CGPoint(x: p.hit.midX, y: p.hit.midY); hold = 75; if abs(p.x) > 5 { mid += 1 } }
        w.step(1 / 30)
        precondition(w.pets.filter(\.busy).count <= 3)   // two by choice, and one more walking home after you pointed at it
        for p in w.pets { moved = max(moved, abs(p.x - old[p.name, default: p.x])); old[p.name] = p.x }
        if !shot, hold == 30, let c = w.pets.first, abs(c.x) > 15, case .happy = c.mode { save(w, dir + "/mid-stroll.png"); shot = true }
    }
    precondition(moved < 1, "a pet jumped \(moved) px in one frame")
    w.pointer = nil; for _ in 0..<30 * 20 { w.still = true; w.step(1 / 30) }
    precondition(w.pets.allSatisfy { $0.x == 0 }, "someone never went home")
    print("ok: 22 pets seen, pointed at \(mid) mid-walk, biggest move \(moved) px a frame, picture \(shot)")

    // Real mouse and key events through a real (unshown) window: choose every pet, name it, bring it home.
    _ = NSApplication.shared
    let v = View(World(dusk: false)), win = NSWindow(contentRect: v.frame, styleMask: [.titled], backing: .buffered, defer: false); win.contentView = v
    win.setFrameOrigin(NSPoint(x: -3000, y: 0)); win.orderBack(nil)   // out of sight, but shown: a hidden window drops clicks
    func click(_ x: Double, _ y: Double) {
        for t in [NSEvent.EventType.leftMouseDown, .leftMouseUp] { win.sendEvent(NSEvent.mouseEvent(with: t, location: CGPoint(x: x * 1.5, y: 288 - y * 1.5), modifierFlags: [], timestamp: 0, windowNumber: win.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!) }
    }
    func click(_ r: [Int]) { click(Double(r[0]) + Double(r[2]) / 2, Double(r[1]) + Double(r[3]) / 2) }
    var at: [String: (Double, Double)] = [:]
    func watch() {   // nobody jumps, and nobody appears or vanishes in sight
        let now = Dictionary(uniqueKeysWithValues: v.world.pets.map { ($0.name, (Double($0.spot[0]) + $0.x, Double($0.spot[1]) + $0.y)) })
        func unseen(_ p: (Double, Double)) -> Bool { p.0 < -20 || p.0 > 340 || p.1 < -20 }
        for (n, p) in now { if let o = at[n] { precondition(hypot(p.0 - o.0, p.1 - o.1) < 12 || unseen(p) && unseen(o), "\(n) jumped from \(o) to \(p)") } else { precondition(unseen(p), "\(n) appeared at \(p)") } }
        for (n, o) in at where now[n] == nil { precondition(unseen(o), "\(n) vanished at \(o)") }
        at = now
    }
    func run(_ s: Double) { watch(); for _ in 0..<Int(s * 30) { v.world.step(1 / 30); watch() } }
    var done = Set<String>()
    for look in 0..<5 {
        for i in 0..<5 {
            run(look + i == 0 ? 6 : 3); let p = v.world.pets[i], n = p.name; click(p.hit.midX, p.hit.midY)
            precondition(v.world.stage == .naming && v.world.pets[0].name == n, "clicking \(n) did nothing"); done.insert(n)
            precondition(win.firstResponder === v.field.currentEditor(), "can't type")
            run(0.3); if look == 0 { save(v.world, dir + "/come-\(p.info.species).png") }
            run(20); precondition(v.world.pets[0].x == 0 && v.world.pets[0].y == 0)
            if look == 0 {
                (v.field.currentEditor() as! NSTextView).insertText(["", " \u{1F43E}é", " the Marvellous", "", " 3"][i], replacementRange: NSRange(location: NSNotFound, length: 0))
                precondition(v.world.name.count <= 14 && !v.world.name.contains("\u{1F43E}"), v.world.name)
                if i == 3 { v.world.name = "मोती"; v.world.dusk = true }
                save(v.world, dir + "/naming-\(p.info.species).png"); v.world.dusk = false
            }
            click(data.again); precondition(v.world.stage == .garden && v.world.pets.map(\.name).contains(n) && v.world.pets.count == 5)
        }
        run(1); let q = v.world.pets[look]; click(q.hit.midX, q.hit.midY); run(1); click(data.bring); precondition(v.world.stage == .leaving, "Bring them home did nothing")
        run(0.8); save(v.world, dir + "/leaving-\(look).png"); run(12); precondition(v.world.stage == .garden && v.world.pets.count == 5 && !v.world.pets.contains(where: \.passing))
    }
    let before = v.world.pets.map(\.name); click(data.others)
    for i in 0..<12 { run(0.4); save(v.world, dir + String(format: "/swap-%02d.png", i)) }
    run(5); precondition(before != v.world.pets.map(\.name), "Show me others did nothing")
    for wait in [0.1, 0.4, 0.9, 1.6, 6] {   // changing your mind at any moment, even halfway through a swap
        for p in 0..<5 {
            run(6); if p == 3 { click(data.others); run(wait) }
            let q = v.world.pets[p]; guard (10...310).contains(q.hit.midX), (10...160).contains(q.hit.midY) else { continue }
            v.world.choose(q); v.follow()
            let film = wait == 6 && p == 0
            for i in 0..<(film ? 9 : 0) { run(0.25); save(v.world, dir + String(format: "/again-%02d.png", i)) }
            run(wait); click(data.again); precondition(v.world.stage == .garden)
            for i in 0..<(film ? 9 : 0) { run(0.25); save(v.world, dir + String(format: "/again-%02d.png", i + 9)) }
            run(6); precondition(v.world.pets.allSatisfy { !$0.passing && !$0.front && $0.y == 0 }, "someone didn't get back")
        }
    }
    precondition(done.count == 22); print("ok: clicked, named and brought home; all \(done.count) can be chosen")
    exit(0)
}

final class App: NSObject, NSApplicationDelegate {
    var window: NSWindow!, view: View!
    func applicationDidFinishLaunching(_ n: Notification) {
        let h = Calendar.current.component(.hour, from: Date()); view = View(World(dusk: h < 7 || h >= 18, still: NSWorkspace.shared.accessibilityDisplayShouldReduceMotion))
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Garden try-out"; window.contentView = view; window.center(); window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view); NSApp.activate(ignoringOtherApps: true)
        RunLoop.main.add(Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.view.tick() }, forMode: .common)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}
let app = NSApplication.shared, delegate = App(); app.setActivationPolicy(.regular); app.delegate = delegate; app.run()
