import Dispatch
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics   // on a Mac (tests): CGRect and friends
#endif

// The part of Core Animation the pet's views use, under the same names, so World, BirdView, CatView (and the next
// species' view) are shared by the Mac and Windows apps. `Canvas` draws it. Coordinates are Core Animation's: points, y up.

public typealias CFTimeInterval = Double
public func CACurrentMediaTime() -> Double { Double(DispatchTime.now().uptimeNanoseconds) / 1e9 }

public struct CGColor: Equatable, Sendable {
    public var r, g, b, a: Double
    public init(srgbRed r: CGFloat, green g: CGFloat, blue b: CGFloat, alpha a: CGFloat) { self.r = r; self.g = g; self.b = b; self.a = a }
    public init(gray: CGFloat, alpha: CGFloat) { self.init(srgbRed: gray, green: gray, blue: gray, alpha: alpha) }
    public static let white = CGColor(gray: 1, alpha: 1)
    func premultiplied(coverage: Double) -> UInt32 {
        let k = min(1, max(0, a * coverage)) * 255
        return UInt32(k.rounded()) << 24 | UInt32((r * k).rounded()) << 16 | UInt32((g * k).rounded()) << 8 | UInt32((b * k).rounded())
    }
}

/// x' = a·x + c·y + tx, y' = b·x + d·y + ty, as in Core Graphics.
public struct CGAffineTransform: Equatable, Sendable {
    public var a = 1.0, b = 0.0, c = 0.0, d = 1.0, tx = 0.0, ty = 0.0
    public static let identity = CGAffineTransform()
    init() {}
    public init(translationX x: CGFloat, y: CGFloat) { tx = x; ty = y }
    public init(scaleX x: CGFloat, y: CGFloat) { a = x; d = y }
    public init(rotationAngle r: CGFloat) { a = cos(r); b = sin(r); c = -b; d = a }
    /// Does this first, then `t`.
    public func concatenating(_ t: CGAffineTransform) -> CGAffineTransform {
        var m = CGAffineTransform()
        m.a = a * t.a + b * t.c; m.b = a * t.b + b * t.d
        m.c = c * t.a + d * t.c; m.d = c * t.b + d * t.d
        m.tx = tx * t.a + ty * t.c + t.tx; m.ty = tx * t.b + ty * t.d + t.ty
        return m
    }
    public func rotated(by r: CGFloat) -> CGAffineTransform { CGAffineTransform(rotationAngle: r).concatenating(self) }
    public func translatedBy(x: CGFloat, y: CGFloat) -> CGAffineTransform { CGAffineTransform(translationX: x, y: y).concatenating(self) }
    func apply(_ x: Double, _ y: Double) -> (x: Double, y: Double) { (a * x + c * y + tx, b * x + d * y + ty) }
    var inverse: CGAffineTransform? {
        let det = a * d - b * c
        guard abs(det) > 1e-9 else { return nil }
        var m = CGAffineTransform()
        m.a = d / det; m.b = -b / det; m.c = -c / det; m.d = a / det
        m.tx = (c * ty - d * tx) / det; m.ty = (b * tx - a * ty) / det
        return m
    }
}

/// Rectangles and ellipses added together (a mask).
public final class CGMutablePath {
    enum Shape: Equatable { case rect(CGRect), ellipse(CGRect) }
    var shapes: [Shape] = []
    public init() {}
    public func addRect(_ r: CGRect) { shapes.append(.rect(r)) }
    public func addEllipse(in r: CGRect) { shapes.append(.ellipse(r)) }
}

public enum CALayerContentsFilter: Sendable { case nearest }

open class CALayer {
    public var name: String?
    public var contents: Any?   // a CGImage
    public var bounds = CGRect.zero, position = CGPoint.zero, anchorPoint = CGPoint(x: 0.5, y: 0.5)
    public var zPosition: CGFloat = 0, opacity: Float = 1, isHidden = false
    public var backgroundColor: CGColor?
    public var contentsScale: CGFloat = 1, magnificationFilter = CALayerContentsFilter.nearest   // always nearest here
    public var shadowColor: CGColor?, shadowOpacity: Float = 0, shadowRadius: CGFloat = 3, shadowOffset = CGSize.zero   // drawn for text only (its halo)
    public var mask: CALayer?
    public private(set) weak var superlayer: CALayer?
    private var children: [CALayer] = []
    var transform = CGAffineTransform.identity
    var animation: CAAnimationGroup?
    public init() {}

    public var sublayers: [CALayer]? {
        get { children.isEmpty ? nil : children }
        set {
            for l in children { l.superlayer = nil }
            children = []
            for l in newValue ?? [] { addSublayer(l) }
        }
    }
    public var frame: CGRect {   // of an untransformed layer: all the views ask for
        get { CGRect(x: position.x - anchorPoint.x * bounds.width, y: position.y - anchorPoint.y * bounds.height, width: bounds.width, height: bounds.height) }
        set { bounds.size = newValue.size; position = CGPoint(x: newValue.minX + anchorPoint.x * newValue.width, y: newValue.minY + anchorPoint.y * newValue.height) }
    }
    public func setAffineTransform(_ t: CGAffineTransform) { transform = t }
    public func addSublayer(_ l: CALayer) { l.removeFromSuperlayer(); children.append(l); l.superlayer = self }
    public func removeFromSuperlayer() { superlayer?.children.removeAll { $0 === self }; superlayer = nil }
    public func add(_ group: CAAnimationGroup, forKey: String?) { animation = group; CATransaction.commit() }
    public func removeAllAnimations() { animation = nil }
}

public final class CAShapeLayer: CALayer { public var path: CGMutablePath? }

public struct NSFont: Sendable {
    public enum Weight: Sendable { case regular, heavy }
    public var weight: Weight, mono = false
    public static func systemFont(ofSize: CGFloat, weight: Weight) -> NSFont { NSFont(weight: weight) }
    public static func monospacedSystemFont(ofSize: CGFloat, weight: Weight) -> NSFont { NSFont(weight: weight, mono: true) }
}

public final class CATextLayer: CALayer {
    public enum Alignment: Sendable { case natural, center }
    public var string: String?, font: NSFont?, fontSize: CGFloat = 36, alignmentMode = Alignment.natural, foregroundColor: CGColor?
    /// The system's text drawing: white-on-clear coverage of `text` at a size in device pixels.
    nonisolated(unsafe) public static var rasterize: ((_ text: String, _ pixels: Int, _ font: NSFont?) -> CGImage?)?
    var drawn: (key: String, image: CGImage?)?
}

public enum CATransaction {
    /// Set by the window that shows the layers: called when a batch of changes is ready to draw.
    nonisolated(unsafe) public static var onCommit: (() -> Void)?
    public static func begin() {}
    public static func setDisableActions(_: Bool) {}   // nothing animates by itself here
    public static func commit() { onCommit?() }
}

// Just enough animation for the z's: position, opacity and scale along key values, played once.
open class CAAnimation {
    public enum FillMode: Sendable { case removed, backwards }
    public var duration = 0.0, beginTime = 0.0, fillMode = FillMode.removed
    public init() {}
}
open class CAPropertyAnimation: CAAnimation {
    let keyPath: String
    public init(keyPath: String) { self.keyPath = keyPath }
    var keys: [Any] { [] }
    var times: [Double]? { nil }
    /// The two key values around `p` (0...1) and how far it is between them.
    func at(_ p: Double) -> (from: Any, to: Any, k: Double)? {
        guard keys.count > 1 else { return nil }
        let ts = times ?? keys.indices.map { Double($0) / Double(keys.count - 1) }
        let i = min(max((ts.firstIndex { $0 > p } ?? ts.count) - 1, 0), keys.count - 2)
        return (keys[i], keys[i + 1], min(1, max(0, (p - ts[i]) / (ts[i + 1] - ts[i]))))
    }
    func number(_ p: Double) -> Double? {
        func d(_ v: Any) -> Double { v as? Double ?? (v as? Int).map(Double.init) ?? 0 }
        return at(p).map { d($0.from) + (d($0.to) - d($0.from)) * $0.k }
    }
    func point(_ p: Double) -> CGPoint? {
        guard let s = at(p), let a = (s.from as? NSValue)?.pointValue, let b = (s.to as? NSValue)?.pointValue else { return nil }
        return CGPoint(x: a.x + (b.x - a.x) * s.k, y: a.y + (b.y - a.y) * s.k)
    }
}
public final class CAKeyframeAnimation: CAPropertyAnimation {
    public var values: [Any]?, keyTimes: [Double]?
    override var keys: [Any] { values ?? [] }
    override var times: [Double]? { keyTimes }
}
public final class CABasicAnimation: CAPropertyAnimation {
    public var fromValue: Any?, toValue: Any?
    override var keys: [Any] { [fromValue, toValue].compactMap { $0 } }
}
public final class CAAnimationGroup: CAAnimation { public var animations: [CAAnimation]? }
