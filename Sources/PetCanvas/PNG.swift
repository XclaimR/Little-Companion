import Foundation
#if canImport(CoreGraphics)
import CoreGraphics   // on a Mac (tests): CGRect and friends
#endif

/// A picture: rows from the top, each pixel premultiplied 0xAARRGGBB (what a Windows bitmap wants).
/// Named after Core Graphics' so the Mac app's views compile against it on Windows.
public final class CGImage: Equatable, @unchecked Sendable {
    public let width: Int, height: Int
    public let pixels: [UInt32]
    public init(width: Int, height: Int, pixels: [UInt32]) {
        precondition(pixels.count == width * height)
        self.width = width; self.height = height; self.pixels = pixels
    }
    public static func == (a: CGImage, b: CGImage) -> Bool { a === b }

    public func cropping(to r: CGRect) -> CGImage? {
        let x = Int(r.minX), y = Int(r.minY), w = Int(r.width), h = Int(r.height)
        guard x >= 0, y >= 0, w > 0, h > 0, x + w <= width, y + h <= height else { return nil }
        var out = [UInt32](); out.reserveCapacity(w * h)
        for row in y..<(y + h) { out += pixels[(row * width + x)..<(row * width + x + w)] }
        return CGImage(width: w, height: h, pixels: out)
    }

    public func mirrored() -> CGImage {
        var out = [UInt32](); out.reserveCapacity(pixels.count)
        for row in 0..<height { out += pixels[(row * width)..<((row + 1) * width)].reversed() }
        return CGImage(width: width, height: height, pixels: out)
    }

    /// Only the part right of column `x` and above row `y`; the rest cleared.
    public func keeping(right x: Int, above y: Int) -> CGImage {
        CGImage(width: width, height: height, pixels: pixels.enumerated().map { $0 % width >= x && $0 / width < y ? $1 : 0 })
    }

    /// The same shape in one flat colour.
    public func silhouette(_ c: CGColor) -> CGImage { CGImage(width: width, height: height, pixels: pixels.map { c.premultiplied(coverage: Double($0 >> 24) / 255) }) }

    /// Reads an 8-bit RGBA, non-interlaced PNG: what tools/art writes. nil for anything else, or a damaged file.
    public init?(png data: Data) {
        let b = [UInt8](data)
        func u32(_ i: Int) -> Int { Int(b[i]) << 24 | Int(b[i + 1]) << 16 | Int(b[i + 2]) << 8 | Int(b[i + 3]) }
        guard b.count > 33, Array(b[0..<8]) == [137, 80, 78, 71, 13, 10, 26, 10] else { return nil }
        let w = u32(16), h = u32(20)
        guard w > 0, h > 0, w * h < 1 << 26, b[24] == 8, b[25] == 6, b[28] == 0 else { return nil }
        var z = [UInt8](), i = 8
        while i + 12 <= b.count {
            let n = u32(i)
            guard i + 12 + n <= b.count else { return nil }
            if Array(b[(i + 4)..<(i + 8)]) == Array("IDAT".utf8) { z += b[(i + 8)..<(i + 8 + n)] }
            i += 12 + n
        }
        let stride = w * 4
        guard z.count > 2, var raw = inflate(z, from: 2, size: h * (stride + 1)) else { return nil }
        var out = [UInt32](repeating: 0, count: w * h)
        for y in 0..<h {   // undo each row's filter, in place
            let row = y * (stride + 1) + 1, up = row - stride - 1, filter = raw[row - 1]
            guard filter <= 4 else { return nil }
            for x in 0..<stride where filter != 0 {
                let a = x >= 4 ? Int(raw[row + x - 4]) : 0, u = y > 0 ? Int(raw[up + x]) : 0, c = x >= 4 && y > 0 ? Int(raw[up + x - 4]) : 0
                let guess: Int
                switch filter {
                case 1: guess = a
                case 2: guess = u
                case 3: guess = (a + u) / 2
                default:
                    let p = a + u - c, pa = abs(p - a), pb = abs(p - u), pc = abs(p - c)
                    guess = pa <= pb && pa <= pc ? a : pb <= pc ? u : c
                }
                raw[row + x] = raw[row + x] &+ UInt8(guess)
            }
            for x in 0..<w {
                let p = row + x * 4, a = Int(raw[p + 3])
                func pre(_ v: UInt8) -> UInt32 { UInt32((Int(v) * a + 127) / 255) }
                out[y * w + x] = UInt32(a) << 24 | pre(raw[p]) << 16 | pre(raw[p + 1]) << 8 | pre(raw[p + 2])
            }
        }
        width = w; height = h; pixels = out
    }
}

/// Unpacks a raw DEFLATE stream (RFC 1951) of a known size; nil if it's damaged.
func inflate(_ z: [UInt8], from start: Int, size: Int) -> [UInt8]? {
    var pos = start, bits = 0, held = 0, out = [UInt8](); out.reserveCapacity(size)
    func take(_ n: Int) -> Int? {
        while held < n {
            guard pos < z.count else { return nil }
            bits |= Int(z[pos]) << held; pos += 1; held += 8
        }
        defer { bits >>= n; held -= n }
        return bits & ((1 << n) - 1)
    }
    struct Codes {   // canonical Huffman: how many codes of each length, and their symbols in order
        var count = [Int](repeating: 0, count: 16), symbols = [Int]()
        init(_ lengths: [Int]) {
            for l in lengths { count[l] += 1 }
            count[0] = 0
            for l in 1...15 { for (s, n) in lengths.enumerated() where n == l { symbols.append(s) } }
        }
    }
    func symbol(_ c: Codes) -> Int? {
        var code = 0, first = 0, index = 0
        for l in 1...15 {
            guard let bit = take(1) else { return nil }
            code |= bit
            if code - first < c.count[l] { return c.symbols[index + code - first] }
            index += c.count[l]; first = (first + c.count[l]) << 1; code <<= 1
        }
        return nil
    }
    let lengthBase = [3, 4, 5, 6, 7, 8, 9, 10, 11, 13, 15, 17, 19, 23, 27, 31, 35, 43, 51, 59, 67, 83, 99, 115, 131, 163, 195, 227, 258]
    let lengthExtra = [0, 0, 0, 0, 0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2, 3, 3, 3, 3, 4, 4, 4, 4, 5, 5, 5, 5, 0]
    let distBase = [1, 2, 3, 4, 5, 7, 9, 13, 17, 25, 33, 49, 65, 97, 129, 193, 257, 385, 513, 769, 1025, 1537, 2049, 3073, 4097, 6145, 8193, 12289, 16385, 24577]
    while true {
        guard let last = take(1), let type = take(2) else { return nil }
        if type == 0 {
            bits = 0; held = 0
            guard pos + 4 <= z.count else { return nil }
            let n = Int(z[pos]) | Int(z[pos + 1]) << 8
            pos += 4
            guard pos + n <= z.count else { return nil }
            out += z[pos..<(pos + n)]; pos += n
        } else {
            var literals = Codes([Int](repeating: 8, count: 144) + [Int](repeating: 9, count: 112) + [Int](repeating: 7, count: 24) + [Int](repeating: 8, count: 8))
            var distances = Codes([Int](repeating: 5, count: 30))
            if type == 3 { return nil }
            if type == 2 {
                guard let a = take(5), let d = take(5), let c = take(4) else { return nil }
                var lengths = [Int](repeating: 0, count: 19)
                for k in [16, 17, 18, 0, 8, 7, 9, 6, 10, 5, 11, 4, 12, 3, 13, 2, 14, 1, 15].prefix(c + 4) {
                    guard let l = take(3) else { return nil }
                    lengths[k] = l
                }
                let codes = Codes(lengths)
                lengths = []
                while lengths.count < a + 257 + d + 1 {
                    guard let s = symbol(codes) else { return nil }
                    switch s {
                    case 16: guard let l = lengths.last, let n = take(2) else { return nil }; lengths += [Int](repeating: l, count: n + 3)
                    case 17: guard let n = take(3) else { return nil }; lengths += [Int](repeating: 0, count: n + 3)
                    case 18: guard let n = take(7) else { return nil }; lengths += [Int](repeating: 0, count: n + 11)
                    default: lengths.append(s)
                    }
                }
                literals = Codes(Array(lengths[0..<(a + 257)])); distances = Codes(Array(lengths[(a + 257)...]))
            }
            while true {
                guard let s = symbol(literals), out.count <= size else { return nil }
                if s < 256 { out.append(UInt8(s)); continue }
                if s == 256 { break }
                guard s < 286, let le = take(lengthExtra[s - 257]), let ds = symbol(distances), ds < 30, let de = take(max(0, ds / 2 - 1)) else { return nil }
                let from = out.count - distBase[ds] - de
                guard from >= 0 else { return nil }
                for k in 0..<(lengthBase[s - 257] + le) { out.append(out[from + k]) }
            }
        }
        if last == 1 { break }
    }
    return out.count == size ? out : nil
}
