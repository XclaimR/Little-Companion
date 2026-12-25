import Foundation
#if canImport(CoreGraphics)
import CoreGraphics   // on a Mac (tests): CGRect and friends
#endif

/// A rectangle of device pixels, from the top left.
public struct PixelRect: Equatable, Sendable {
    public var x0, y0, x1, y1: Int
    var isEmpty: Bool { x0 >= x1 || y0 >= y1 }
    func clipped(to o: PixelRect) -> PixelRect { PixelRect(x0: max(x0, o.x0), y0: max(y0, o.y0), x1: min(x1, o.x1), y1: min(y1, o.y1)) }
    func union(_ o: PixelRect) -> PixelRect { PixelRect(x0: min(x0, o.x0), y0: min(y0, o.y0), x1: max(x1, o.x1), y1: max(y1, o.y1)) }
}

/// Draws a tree of layers into a bitmap, redrawing only the parts that changed since last time.
public final class Canvas {
    public let width: Int, height: Int
    let scale: Double   // device pixels per point
    let pixels: UnsafeMutablePointer<UInt32>
    private var shown: [Item] = []

    /// `pixels` is `width × height`, premultiplied 0xAARRGGBB from the top row, cleared, and outlives the canvas.
    public init(width: Int, height: Int, scale: Double, pixels: UnsafeMutablePointer<UInt32>) {
        self.width = width; self.height = height; self.scale = scale; self.pixels = pixels
    }

    /// One thing to draw. Two equal items draw the same pixels.
    private struct Item: Equatable {
        var image: CGImage?, color: CGColor?
        var rect: PixelRect
        var toUnit: CGAffineTransform      // device pixel → 0...1 across and down the picture
        var opacity: Double
        var mask: [CGMutablePath.Shape]?, maskSize = CGSize.zero
    }

    /// Redraws what changed. Returns the parts redrawn, and whether an animation is playing (so call again soon).
    public func update(_ root: CALayer, now: Double = CACurrentMediaTime()) -> (dirty: [PixelRect], animating: Bool) {
        var items: [Item] = [], animating = false
        var toDevice = CGAffineTransform(scaleX: scale, y: -scale)
        toDevice.ty = Double(height)
        collect(root, toDevice, 1, now, &items, &animating)

        // Anything that isn't in the same place in the list is redrawn where it was and where it is.
        var dirty: [PixelRect] = []
        if items.count == shown.count {   // nearly always: far cheaper than looking for what was put in or taken out
            for (new, old) in zip(items, shown) where new != old { dirty.append(old.rect); dirty.append(new.rect) }
        } else { for d in items.difference(from: shown) {
            switch d { case .insert(_, let i, _), .remove(_, let i, _): dirty.append(i.rect) }
        } }
        var merged: [PixelRect] = []
        for var r in dirty {
            while let i = merged.firstIndex(where: { !$0.clipped(to: r).isEmpty }) { r = r.union(merged.remove(at: i)) }
            merged.append(r)
        }
        shown = items
        for r in merged {
            for y in r.y0..<r.y1 { (pixels + y * width + r.x0).update(repeating: 0, count: r.x1 - r.x0) }
            for i in items { draw(i, in: i.rect.clipped(to: r)) }
        }
        return (merged, animating)
    }

    private func collect(_ l: CALayer, _ parent: CGAffineTransform, _ parentOpacity: Double, _ now: Double, _ out: inout [Item], _ animating: inout Bool) {
        guard !l.isHidden else { return }
        var position = l.position, opacity = Double(l.opacity), grow = 1.0
        if let g = l.animation {
            var p = (now - g.beginTime) / max(g.duration, 0.001)
            if p >= 1 { l.animation = nil } else {
                animating = true
                if p >= 0 || g.fillMode == .backwards {
                    p = max(0, p)
                    for case let a as CAPropertyAnimation in g.animations ?? [] {
                        switch a.keyPath {
                        case "position": position = a.point(p) ?? position
                        case "opacity": opacity = a.number(p) ?? opacity
                        case "transform.scale": grow = a.number(p) ?? grow
                        default: break
                        }
                    }
                }
            }
        }
        opacity *= parentOpacity
        guard opacity > 0 else { return }
        let size = l.bounds.size
        let toDevice = CGAffineTransform(translationX: -l.anchorPoint.x * size.width, y: -l.anchorPoint.y * size.height)
            .concatenating(CGAffineTransform(scaleX: grow, y: grow)).concatenating(l.transform)
            .concatenating(CGAffineTransform(translationX: position.x, y: position.y)).concatenating(parent)
        let mask = (l.mask as? CAShapeLayer).map { $0.path?.shapes ?? [] }
        if let c = l.backgroundColor { add(nil, c, size, toDevice, opacity, nil, &out) }
        if let t = l as? CATextLayer { addText(t, size, toDevice, opacity, grow, &out) }
        else if let img = l.contents as? CGImage { add(img, nil, size, toDevice, opacity, mask, &out) }
        for s in (l.sublayers ?? []).enumerated().sorted(by: { ($0.element.zPosition, $0.offset) < ($1.element.zPosition, $1.offset) }) {
            collect(s.element, toDevice, opacity, now, &out, &animating)
        }
    }

    private func add(_ image: CGImage?, _ color: CGColor?, _ size: CGSize, _ m: CGAffineTransform, _ opacity: Double, _ mask: [CGMutablePath.Shape]?, _ out: inout [Item]) {
        guard size.width > 0, size.height > 0 else { return }
        var m = m
        if m.b == 0 && m.c == 0 {   // upright: onto whole device pixels, so every art pixel is the same size
            let w = max(1, (abs(m.a) * size.width).rounded()), h = max(1, (abs(m.d) * size.height).rounded())
            let x = min(m.tx, m.tx + m.a * size.width).rounded(), y = min(m.ty, m.ty + m.d * size.height).rounded()
            m.tx = m.a < 0 ? x + w : x; m.ty = m.d < 0 ? y + h : y
            m.a = (m.a < 0 ? -w : w) / size.width; m.d = (m.d < 0 ? -h : h) / size.height
        }
        let corners = [m.apply(0, 0), m.apply(size.width, 0), m.apply(0, size.height), m.apply(size.width, size.height)]
        let xs = corners.map(\.x), ys = corners.map(\.y)
        let rect = PixelRect(x0: Int(xs.min()!.rounded(.down)), y0: Int(ys.min()!.rounded(.down)), x1: Int(xs.max()!.rounded(.up)), y1: Int(ys.max()!.rounded(.up)))
            .clipped(to: PixelRect(x0: 0, y0: 0, x1: width, y1: height))
        guard !rect.isEmpty, let inverse = m.inverse else { return }
        var unit = CGAffineTransform(scaleX: 1 / size.width, y: -1 / size.height)   // layers are y up, pictures y down
        unit.ty = 1
        out.append(Item(image: image, color: color, rect: rect, toUnit: inverse.concatenating(unit), opacity: opacity, mask: mask, maskSize: mask == nil ? .zero : size))
    }

    /// Text is drawn by the system at its final size, once per string and size, along the top of its layer.
    private func addText(_ t: CATextLayer, _ size: CGSize, _ m: CGAffineTransform, _ opacity: Double, _ grow: Double, _ out: inout [Item]) {
        guard let s = t.string, !s.isEmpty else { return }
        let px = max(1, Int((t.fontSize * scale * grow).rounded()))
        let key = "\(px) \(s)"
        if t.drawn?.key != key {
            let halo = t.shadowOpacity > 0 ? t.shadowColor : nil
            t.drawn = (key, CATextLayer.rasterize?(s, px, t.font).map { Self.tint($0, t.foregroundColor ?? .white, halo: halo, opacity: Double(t.shadowOpacity), radius: t.shadowRadius * scale) })
        }
        guard let img = t.drawn?.image else { return }
        let top = m.apply(t.alignmentMode == .center ? size.width / 2 : 0, size.height)
        let x = top.x - (t.alignmentMode == .center ? Double(img.width) / 2 : 0)
        var place = CGAffineTransform(scaleX: 1, y: -1)
        place.tx = x; place.ty = top.y + Double(img.height)
        add(img, nil, CGSize(width: Double(img.width), height: Double(img.height)), place, opacity, nil, &out)
    }

    /// Coverage in `color`, over a soft halo so it reads on any wallpaper.
    static func tint(_ cover: CGImage, _ color: CGColor, halo: CGColor?, opacity: Double, radius: Double) -> CGImage {
        let pad = halo == nil ? 0 : Int(radius.rounded(.up)) + 1
        let w = cover.width + pad * 2, h = cover.height + pad * 2
        var out = [UInt32](repeating: 0, count: w * h)
        func at(_ x: Int, _ y: Int) -> Double {
            x < 0 || y < 0 || x >= cover.width || y >= cover.height ? 0 : Double(cover.pixels[y * cover.width + x] >> 24) / 255
        }
        for y in 0..<h {
            for x in 0..<w {
                if let halo {
                    var near = 0.0
                    for dy in -pad...pad { for dx in -pad...pad {
                        let c = at(x - pad + dx, y - pad + dy)
                        if c > 0 { near = max(near, c * min(1, max(0, 1.5 - (Double(dx * dx + dy * dy)).squareRoot() / radius))) }
                    } }
                    out[y * w + x] = halo.premultiplied(coverage: near * opacity)
                }
                out[y * w + x] = over(color.premultiplied(coverage: at(x - pad, y - pad)), out[y * w + x])
            }
        }
        return CGImage(width: w, height: h, pixels: out)
    }

    private func draw(_ i: Item, in r: PixelRect) {
        guard !r.isEmpty else { return }
        let m = i.toUnit, fade = UInt32((min(1, i.opacity) * 255).rounded())
        let flat = i.color?.premultiplied(coverage: i.opacity)
        if let img = i.image, i.mask == nil, m.b == 0, m.c == 0 {   // upright, as nearly everything is: each column shows one column of the picture
            let w = Double(img.width), h = Double(img.height)
            let columns = (r.x0..<r.x1).map { x in let u = m.apply(Double(x) + 0.5, 0).x; return u >= 0 && u < 1 ? Int(u * w) : -1 }
            img.pixels.withUnsafeBufferPointer { art in
                for y in r.y0..<r.y1 {
                    let v = m.apply(0, Double(y) + 0.5).y
                    guard v >= 0, v < 1 else { continue }
                    let row = Int(v * h) * img.width, line = pixels + y * width + r.x0
                    for (x, c) in columns.enumerated() where c >= 0 {
                        var s = art[row + c]
                        if s == 0 { continue }
                        if fade < 255 { s = scaled(s, fade) }
                        line[x] = over(s, line[x])
                    }
                }
            }
            return
        }
        for y in r.y0..<r.y1 {
            let line = pixels + y * width
            for x in r.x0..<r.x1 {
                let u = m.apply(Double(x) + 0.5, Double(y) + 0.5)
                guard u.x >= 0, u.y >= 0, u.x < 1, u.y < 1 else { continue }
                if let shapes = i.mask {   // in the layer's own points, y up
                    let p = CGPoint(x: u.x * i.maskSize.width, y: (1 - u.y) * i.maskSize.height)
                    guard shapes.contains(where: { s in
                        switch s {
                        case .rect(let r): return r.contains(p)
                        case .ellipse(let r):
                            let dx = (p.x - r.midX) / (r.width / 2), dy = (p.y - r.midY) / (r.height / 2)
                            return dx * dx + dy * dy <= 1
                        }
                    }) else { continue }
                }
                if let flat { line[x] = over(flat, line[x]); continue }
                guard let img = i.image else { continue }
                var s = img.pixels[Int(u.y * Double(img.height)) * img.width + Int(u.x * Double(img.width))]
                if fade < 255 { s = scaled(s, fade) }
                if s != 0 { line[x] = over(s, line[x]) }
            }
        }
    }
}

/// Every channel of a pixel × k/255.
@inline(__always) private func scaled(_ p: UInt32, _ k: UInt32) -> UInt32 {
    let rb = (p & 0xFF00FF) * k + 0x800080, ag = (p >> 8 & 0xFF00FF) * k + 0x800080
    return ((rb + (rb >> 8 & 0xFF00FF)) >> 8 & 0xFF00FF) | ((ag + (ag >> 8 & 0xFF00FF)) & 0xFF00FF00)
}

/// Premultiplied `s` over `d`.
@inline(__always) private func over(_ s: UInt32, _ d: UInt32) -> UInt32 {
    let a = s >> 24
    return a == 255 ? s : a == 0 ? d : s &+ scaled(d, 255 - a)
}
