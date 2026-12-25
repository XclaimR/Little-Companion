import Foundation
import Testing
import PetCanvas
#if canImport(ImageIO)
import ImageIO
#endif

private let sheets = URL(fileURLWithPath: #filePath).deletingLastPathComponent().appendingPathComponent("../../Sources/LittleCompanion/Resources").standardized

private func picture(_ w: Int, _ h: Int, _ p: [UInt32]) -> PetCanvas.CGImage { PetCanvas.CGImage(width: w, height: h, pixels: p) }

private func read(_ d: Data) -> PetCanvas.CGImage? { PetCanvas.CGImage(png: d) }
private func channelsDiffer(_ a: UInt32, _ b: UInt32) -> Bool {
    for shift in [UInt32(0), 8, 16, 24] {
        let x = Int(a >> shift & 255), y = Int(b >> shift & 255)
        if abs(x - y) > 1 { return true }
    }
    return false
}

private final class Bitmap {
    let p: UnsafeMutablePointer<UInt32>, n: Int
    init(_ n: Int) { self.n = n; p = .allocate(capacity: n); p.initialize(repeating: 0, count: n) }
    deinit { p.deallocate() }
    var all: [UInt32] { Array(UnsafeBufferPointer(start: p, count: n)) }
}

@Test func everySheetReads() throws {
    let files = try FileManager.default.contentsOfDirectory(at: sheets, includingPropertiesForKeys: nil).filter { $0.pathExtension == "png" }
    #expect(files.count >= 18)
    for f in files {
        let ours = try #require(read(try Data(contentsOf: f)), "\(f.lastPathComponent)")
        #if canImport(ImageIO)   // the same pixels as the system's reader (it may round a translucent one differently)
        let src = try #require(CGImageSourceCreateWithURL(f as CFURL, nil)), theirs = try #require(CGImageSourceCreateImageAtIndex(src, 0, nil))
        let b = Bitmap(theirs.width * theirs.height)
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        CGContext(data: b.p, width: theirs.width, height: theirs.height, bitsPerComponent: 8, bytesPerRow: theirs.width * 4, space: theirs.colorSpace!, bitmapInfo: info)!
            .draw(theirs, in: CGRect(x: 0, y: 0, width: theirs.width, height: theirs.height))
        #expect(ours.width == theirs.width && ours.height == theirs.height)
        let off = zip(ours.pixels, b.all).filter { channelsDiffer($0, $1) }.count
        #expect(off == 0, "\(f.lastPathComponent): \(off) pixels differ")
        #endif
    }
}

@Test func damagedPicturesAreRefused() throws {
    let good = try Data(contentsOf: sheets.appendingPathComponent("ollie.png"))
    #expect(read(Data()) == nil)
    #expect(read(good.prefix(good.count / 2)) == nil)
    for i in stride(from: 45, to: good.count, by: 977) { var bad = good; bad[i] ^= 0x5A; _ = read(bad) }   // must not crash
}

/// Art pixels stay square and the right way up; higher zPosition wins; facing left mirrors.
@Test func drawsLayers() {
    let r: UInt32 = 0xFFFF0000, g: UInt32 = 0xFF00FF00, b: UInt32 = 0xFF0000FF, w: UInt32 = 0xFFFFFFFF
    let bits = Bitmap(36), canvas = Canvas(width: 6, height: 6, scale: 2, pixels: bits.p), root = PetCanvas.CALayer()
    let l = PetCanvas.CALayer()
    l.contents = picture(2, 2, [r, g, b, w]); l.anchorPoint = .zero; l.bounds = CGRect(x: 0, y: 0, width: 2, height: 2); l.position = .zero
    root.addSublayer(l)
    _ = canvas.update(root)
    #expect(bits.all[12] == r && bits.all[13] == r && bits.all[14] == g && bits.all[30] == b && bits.all[33] == w)   // bottom left, 4 device pixels each way
    #expect(bits.all[0] == 0 && bits.all[16] == 0)
    let over = PetCanvas.CALayer()
    over.backgroundColor = PetCanvas.CGColor(gray: 0, alpha: 1); over.frame = CGRect(x: 0, y: 0, width: 1, height: 1); over.zPosition = -1
    root.addSublayer(over)
    _ = canvas.update(root)
    #expect(bits.all[30] == b)
    over.zPosition = 1
    #expect(canvas.update(root).dirty.isEmpty == false && bits.all[30] == 0xFF000000)
    #expect(canvas.update(root).dirty.isEmpty)   // nothing changed: nothing redrawn
    #expect((l.contents as! PetCanvas.CGImage).mirrored().pixels == [g, r, w, b])
    #expect((l.contents as! PetCanvas.CGImage).keeping(right: 1, above: 1).pixels == [0, g, 0, 0])
}

/// Redrawing only what changed gives the same picture as drawing it all from scratch.
@Test func partialRedrawMatchesFull() {
    var rng = SystemRandomNumberGenerator()
    let root = PetCanvas.CALayer(), part = Bitmap(80 * 60), canvas = Canvas(width: 80, height: 60, scale: 4.0 / 3, pixels: part.p)
    let layers = (0..<8).map { k in
        let l = PetCanvas.CALayer()
        l.contents = picture(6, 5, (0..<30).map { UInt32(($0 * 37 + k * 50) % 256) &* 0x01010101 })
        l.bounds = CGRect(x: 0, y: 0, width: 9, height: 7.5)
        root.addSublayer(l)
        return l
    }
    for _ in 0..<60 {
        let l = layers.randomElement(using: &rng)!
        l.position = CGPoint(x: .random(in: -5...65), y: .random(in: -5...50)); l.zPosition = .random(in: 0...2)
        l.setAffineTransform(Bool.random() ? .identity : PetCanvas.CGAffineTransform(rotationAngle: .random(in: -1...1)))
        l.opacity = Bool.random() ? 1 : 0.5; l.isHidden = .random(in: 0...5) == 0
        _ = canvas.update(root, now: 0)
        let whole = Bitmap(80 * 60)
        _ = Canvas(width: 80, height: 60, scale: 4.0 / 3, pixels: whole.p).update(root, now: 0)
        #expect(part.all == whole.all)
    }
}

/// A puff of z's plays once: it reports that it's animating, then stops costing anything.
@Test func animationEnds() {
    let root = PetCanvas.CALayer(), l = PetCanvas.CALayer(), bits = Bitmap(400), canvas = Canvas(width: 20, height: 20, scale: 1, pixels: bits.p)
    l.contents = picture(1, 1, [0xFFFFFFFF]); l.bounds = CGRect(x: 0, y: 0, width: 2, height: 2); l.opacity = 0
    root.addSublayer(l)
    let rise = PetCanvas.CAKeyframeAnimation(keyPath: "position"), fade = PetCanvas.CAKeyframeAnimation(keyPath: "opacity"), group = PetCanvas.CAAnimationGroup()
    rise.values = [NSValue(point: NSPoint(x: 5, y: 5)), NSValue(point: NSPoint(x: 5, y: 15))]
    fade.values = [0, 1, 1, 0]; fade.keyTimes = [0, 0.15, 0.7, 1]
    group.animations = [rise, fade]; group.duration = 2; group.beginTime = 100; group.fillMode = .backwards
    l.add(group, forKey: "float")
    #expect(canvas.update(root, now: 99).animating && bits.all.allSatisfy { $0 == 0 })
    #expect(canvas.update(root, now: 101).animating && bits.all[10 * 20 + 5] == 0xFFFFFFFF)   // half way up
    #expect(!canvas.update(root, now: 103).animating && bits.all.allSatisfy { $0 == 0 })
}

/// The quick way to draw an upright picture gives the same pixels as the general one (which a mask over all of it asks for).
@Test func uprightMatchesGeneral() {
    for (k, flip) in [1.0, -1].enumerated() {
        let shots = [false, true].map { masked in
            let bits = Bitmap(40 * 40), root = PetCanvas.CALayer()
            for (i, x) in [-3.3, 8.2, 21.7].enumerated() {   // off the edge, overlapping, see-through
                let l = PetCanvas.CALayer()
                l.contents = picture(6, 5, (0..<30).map { UInt32(($0 * 37 + i * 50) % 256) &* 0x01010101 })
                l.bounds = CGRect(x: 0, y: 0, width: 13, height: 7.5); l.position = CGPoint(x: x, y: x + 2)
                l.setAffineTransform(PetCanvas.CGAffineTransform(scaleX: flip, y: 1)); l.opacity = i == 1 ? 0.4 : 1
                if masked {
                    let m = PetCanvas.CAShapeLayer(), all = PetCanvas.CGMutablePath()
                    all.addRect(CGRect(x: -99, y: -99, width: 999, height: 999)); m.path = all; l.mask = m
                }
                root.addSublayer(l)
            }
            _ = Canvas(width: 40, height: 40, scale: k == 0 ? 4.0 / 3 : 2, pixels: bits.p).update(root, now: 0)
            return bits.all
        }
        #expect(shots[0] == shots[1] && shots[0].contains { $0 != 0 })
    }
}
