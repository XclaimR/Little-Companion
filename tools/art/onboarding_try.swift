// The window behind onboarding_try.py. A try-out, not app code.
import AppKit

struct Step: Decodable { let frames: [String]; let each: Double; let n: Int; let to: Double?; var length: Double { each * Double(n) } }
struct Beat: Decodable { let frame: String, secs: Double
    init(from d: Decoder) throws { var c = try d.unkeyedContainer(); frame = try c.decode(String.self); secs = try c.decode(Double.self) } }
struct Info: Decodable { let species: String; let intro, loop: [Beat] }
struct Garden: Decodable {
    let images: [String: [Int]], pets: [String: Info], quiet: [String], flies: [[Int]], ball: [Int], spots: [String: [Int]], idle: [String: String]
    let wait: [String: [String: [Step]]], plain: [[[UInt8]]], shade: [[UInt8]], others, skip: [Int]
}
let dir = CommandLine.arguments[1], W = 320, H = 192
let data = try! JSONDecoder().decode(Garden.self, from: Data(contentsOf: URL(fileURLWithPath: dir + "/garden.json")))
let blob = [UInt8](try! Data(contentsOf: URL(fileURLWithPath: dir + "/garden.bin")))

final class Pet {
    enum Mode { case rest, act(String), happy, home }
    let name: String, info: Info, spot: [Int]
    var mode = Mode.rest, t = 0.0, x = 0.0, left = false, frame: String, next = Double.random(in: 0.5...5), last = "", from = 0.0
    var busy: Bool { switch mode { case .act(let a): !data.quiet.contains(a); case .home: true; default: false } }
    var turns: Bool { info.species != "bird" && info.species != "owl" }
    init(_ n: String) { name = n; info = data.pets[n]!; spot = data.spots[info.species]!; frame = data.idle[info.species]! }

    func step(_ dt: Double, pointed: Bool, room: Bool, still: Bool, ballFree: Bool, nudge: () -> Void) {
        t += dt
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
                    frame = s.frames[Int(u / s.each) % s.frames.count]
                    x = at + ((s.to ?? at) - at) * u / s.length
                    left = turns && (s.to.map { $0 < at } ?? false)
                    if a == "ball", i == 3, ballFree { nudge() }
                    return
                }
                u -= s.length; at = s.to ?? at
            }
            x = 0; rest()
        case .rest:
            frame = data.idle[info.species]!; left = false
            guard t > next else { return }
            let acts = data.wait[info.species]!.keys.filter { $0 != "blink" && $0 != last && ($0 != "ball" || ballFree) && (room || data.quiet.contains($0)) }
            let blinks = data.wait[info.species]!["blink"] != nil   // lizards don't
            guard let a = still || acts.isEmpty || blinks && Double.random(in: 0..<1) < 0.35 ? (blinks ? "blink" : nil) : acts.randomElement() else { t = 0; return }
            if a != "blink" { last = a }
            mode = .act(a); t = 0
        }
    }
    func rest() { mode = .rest; t = 0; next = .random(in: 1.5...5); frame = data.idle[info.species]!; left = false }

    var image: [Int] { data.images[name + "/" + frame]! }
    var origin: (Int, Int) { (spot[0] + Int(x.rounded()) - image[1] / 2, spot[1] - spot[2]) }
    func box(_ im: [Int]) -> CGRect {   // what is drawn of a frame, where the pet stands now
        var x0 = 99, x1 = 0, y0 = 99, y1 = 0
        for j in 0..<im[2] { for i in 0..<im[1] where blob[im[0] + (j * im[1] + i) * 4 + 3] > 0 { let m = left ? im[1] - 1 - i : i; x0 = min(x0, m); x1 = max(x1, m); y0 = min(y0, j); y1 = max(y1, j) } }
        let o = origin; return CGRect(x: o.0 + x0, y: o.1 + y0, width: x1 - x0 + 1, height: y1 - y0 + 1)
    }
    var hit: CGRect { box(image).union(box(data.images[name + "/" + data.idle[info.species]!]!)).insetBy(dx: -3, dy: -3) }
}

final class World {
    var pets: [Pet] = [], clock = 0.0, ballAt: Double?, dusk: Bool, pointer: CGPoint?, still = false
    var looks: [String: [String]] = [:]
    init(dusk: Bool) { self.dusk = dusk; others() }
    func others() {   // one of each, a different one every time, all 22 within five looks
        let now = pets.map(\.name)
        pets = ["cat", "lizard", "dog", "bird", "owl"].map { s in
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
        clock += dt; if let b = ballAt, clock - b > 3.9 { ballAt = nil }
        let p = pointed
        for q in pets { q.step(dt, pointed: q === p, room: pets.filter(\.busy).count < 2, still: still, ballFree: ballAt == nil) { ballAt = clock } }
    }
    func draw() -> CGImage {
        let bg = data.images[dusk ? "dusk" : "day"]![0]; var px = Array(blob[bg..<bg + W * H * 4])
        func paste(_ im: [Int], _ x: Int, _ y: Int, flip: Bool = false) {
            for j in 0..<im[2] { for i in 0..<im[1] {
                let s = im[0] + (j * im[1] + (flip ? im[1] - 1 - i : i)) * 4, a = x + i, b = y + j
                if blob[s + 3] > 0, a >= 0, a < W, b >= 0, b < H { for c in 0..<3 { px[(b * W + a) * 4 + c] = blob[s + c] } }
            } }
        }
        let plain = data.plain[dusk ? 1 : 0], z = data.shade[dusk ? 1 : 0]
        func shadow(_ x: Int, _ y: Int, _ rx: Double, _ ry: Double) {   // only on bare grass, so tufts stay in front
            for j in y - Int(ry)...y + Int(ry) { for i in x - Int(rx)...x + Int(rx) where pow(Double(i - x) / rx, 2) + pow(Double(j - y) / ry, 2) <= 1 {
                let o = (j * W + i) * 4; if plain.contains(Array(px[o..<o + 3])) { for c in 0..<3 { px[o + c] = z[c] } }
            } }
        }
        for p in pets where p.info.species == "dog" { shadow(p.spot[0] - 4 + Int(p.x.rounded()), 158, 21, 2.2) }
        shadow(208 + ballX, 160, 6, 1.4)
        paste(data.images[dusk ? "ball-dusk" : "ball-day"]!, data.ball[0] + ballX, data.ball[1])
        for p in pets { let o = p.origin; paste(p.image, o.0, o.1, flip: p.left) }
        if dusk { for (i, f) in data.flies.enumerated() { paste(data.images["fly\((f[2] + (still ? 0 : Int(clock * 1.25) + i)) % 3)"]!, f[0] - 1, f[1] - 1) } }
        return CGImage(width: W, height: H, bitsPerComponent: 8, bitsPerPixel: 32, bytesPerRow: W * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.noneSkipLast.rawValue), provider: CGDataProvider(data: Data(px) as CFData)!, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}

final class View: NSView {
    let world: World
    init(_ w: World) { world = w; super.init(frame: CGRect(x: 0, y: 0, width: 480, height: 288)) }
    required init?(coder: NSCoder) { fatalError() }
    override var isFlipped: Bool { true }
    override var acceptsFirstResponder: Bool { true }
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
        let q = convert(e.locationInWindow, from: nil), p = CGPoint(x: q.x / 1.5, y: q.y / 1.5)
        func on(_ r: [Int]) -> Bool { CGRect(x: r[0], y: r[1], width: r[2], height: r[3]).contains(p) }
        if on(data.others) { world.others() } else if on(data.skip) { NSApp.terminate(nil) }
    }
    override func keyDown(with e: NSEvent) {
        if e.keyCode == 53 { NSApp.terminate(nil) } else if e.charactersIgnoringModifiers?.lowercased() == "d" { world.dusk.toggle() }
    }
}

func save(_ w: World, _ path: String) { try! NSBitmapImageRep(cgImage: w.draw()).representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: path)) }

if CommandLine.arguments.contains("--check") {
    let w = World(dusk: false); var seen = Set(w.pets.map(\.name)), mid = 0, shot = false, moved = 0.0
    for _ in 0..<4 { w.others(); seen.formUnion(w.pets.map(\.name)) }
    precondition(seen.count == 22, "five looks must show all 22")
    var hold = 0, old: [String: Double] = [:]
    for i in 0..<30 * 600 {
        w.pointer = nil
        if hold > 0, let p = w.pets.first(where: { if case .happy = $0.mode { true } else { false } }) { hold -= 1; w.pointer = CGPoint(x: p.hit.midX, y: p.hit.midY) }
        else if hold > 0 { hold = 0 }
        else if i % 200 == 0, let p = w.pets.first(where: { abs($0.x) > 5 }) ?? w.pets.randomElement() { w.pointer = CGPoint(x: p.hit.midX, y: p.hit.midY); hold = 75; if abs(p.x) > 5 { mid += 1 } }
        w.step(1 / 30)
        precondition(w.pets.filter(\.busy).count <= 3)   // two by choice, and one more walking home after you pointed at it
        for p in w.pets { moved = max(moved, abs(p.x - old[p.name, default: 0])); old[p.name] = p.x }
        if !shot, hold == 30, let c = w.pets.first, abs(c.x) > 15, case .happy = c.mode { save(w, dir + "/mid-stroll.png"); shot = true }
    }
    precondition(moved < 1, "a pet jumped \(moved) px in one frame")
    w.pointer = nil; for _ in 0..<30 * 20 { w.still = true; w.step(1 / 30) }
    precondition(w.pets.allSatisfy { $0.x == 0 }, "someone never went home")
    print("ok: 22 pets seen, pointed at \(mid) mid-walk, biggest move \(moved) px a frame, picture \(shot)")
    exit(0)
}

final class App: NSObject, NSApplicationDelegate {
    var window: NSWindow!, view: View!
    func applicationDidFinishLaunching(_ n: Notification) {
        let h = Calendar.current.component(.hour, from: Date()); view = View(World(dusk: h < 7 || h >= 18))
        window = NSWindow(contentRect: view.frame, styleMask: [.titled, .closable, .miniaturizable], backing: .buffered, defer: false)
        window.title = "Garden try-out"; window.contentView = view; window.center(); window.makeKeyAndOrderFront(nil); window.makeFirstResponder(view); NSApp.activate(ignoringOtherApps: true)
        RunLoop.main.add(Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in self?.view.tick() }, forMode: .common)
    }
    func applicationShouldTerminateAfterLastWindowClosed(_ s: NSApplication) -> Bool { true }
}
let app = NSApplication.shared, delegate = App(); app.setActivationPolicy(.regular); app.delegate = delegate; app.run()
