import CoreGraphics
import Foundation

/// Pixels are 0xAARRGGBB with rows stored top down. Drawing uses a bottom-left origin.
public typealias Ink = UInt32

extension Ink {
    @inline(__always) func mixed(_ other: Ink, _ amount: Int) -> Ink {
        let t = UInt32(Swift.max(0, Swift.min(256, amount)))
        let a = 256 - t
        let rb = (((self & 0xff00ff) &* a &+ (other & 0xff00ff) &* t) >> 8) & 0xff00ff
        let g = (((self & 0xff00) &* a &+ (other & 0xff00) &* t) >> 8) & 0xff00
        return 0xff000000 | rb | g
    }
}

public struct Raster: Sendable {
    public let width: Int
    public let height: Int
    public private(set) var pixels: [Ink]

    public init(width: Int, height: Int, background: Ink = 0) {
        self.width = width
        self.height = height
        pixels = [Ink](repeating: background == 0 ? 0 : 0xff000000 | background, count: width * height)
    }

    @inline(__always) public mutating func dot(_ x: Int, _ y: Int, _ color: Ink) {
        if x >= 0 && y >= 0 && x < width && y < height {
            pixels[(height - 1 - y) * width + x] = 0xff000000 | color
        }
    }

    @inline(__always) public func read(_ x: Int, _ y: Int) -> Ink {
        guard x >= 0 && y >= 0 && x < width && y < height else { return 0 }
        return pixels[(height - 1 - y) * width + x]
    }

    @inline(__always) public mutating func rect(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ color: Ink) {
        let x0 = max(0, x), x1 = min(width, x + w)
        let y0 = max(0, y), y1 = min(height, y + h)
        guard x0 < x1 && y0 < y1 else { return }
        let c = 0xff000000 | color
        let stride = width, top = height-y1, bottom = height-y0
        pixels.withUnsafeMutableBufferPointer { buffer in
            for j in top..<bottom {
                let start = j*stride
                for i in (start+x0)..<(start+x1) { buffer[i] = c }
            }
        }
    }

    public mutating func line(_ x: Int, _ y: Int, _ x1: Int, _ y1: Int, _ color: Ink) {
        var x0 = x, y0 = y
        let dx = abs(x1 - x), dy = -abs(y1 - y)
        let sx = x < x1 ? 1 : -1, sy = y < y1 ? 1 : -1
        var err = dx + dy
        while true {
            dot(x0, y0, color)
            if x0 == x1 && y0 == y1 { break }
            let twice = 2 * err
            if twice >= dy { err += dy; x0 += sx }
            if twice <= dx { err += dx; y0 += sy }
        }
    }

    public mutating func box(_ x: Int, _ y: Int, _ w: Int, _ h: Int, _ fill: Ink, _ edge: Ink) {
        rect(x, y, w, h, edge)
        rect(x + 1, y + 1, w - 2, h - 2, fill)
    }

    public mutating func stamp(_ other: Raster, x: Int, y: Int, scale: Int = 1, flip: Bool = false) {
        for row in 0..<other.height {
            for column in 0..<other.width {
                let color = other.pixels[row * other.width + column]
                if color == 0 { continue }
                let xx = x + (flip ? other.width - 1 - column : column) * scale
                let yy = y + (other.height - 1 - row) * scale
                if scale == 1 { dot(xx, yy, color) }
                else { rect(xx, yy, scale, scale, color) }
            }
        }
    }

    /// Already-lit scenery has no blending, transparency is a zero word.
    /// All other words can be copied without another colour lookup.
    mutating func placeFacade(_ sprite: Raster, left: Int) {
        let w = width, sw = sprite.width
        let top = height - sprite.height - 5
        let lo = max(0,-left), hi = min(w-left,sw)
        guard lo < hi && top >= 0 else { return }
        pixels.withUnsafeMutableBufferPointer { dst in
            sprite.pixels.withUnsafeBufferPointer { src in
                for j in 0..<sprite.height {
                    let from = j*sw, to = (top+j)*w+left
                    for i in lo..<hi {
                        let ink = src[from+i]
                        if ink != 0 { dst[to+i] = ink }
                    }
                }
            }
        }
    }

    mutating func keepLowestRows(_ count: Int) {
        guard count < height else { return }
        for i in 0..<(height-max(count,0))*width { pixels[i] = 0 }
    }

    struct Overlay {
        // Record only opaque texels. Terrain samples the sun every eight
        // columns, rails every sixteen. Keep their indices for later relighting.
        var indices: [Int32] = []
        var colors: [Ink] = []
        private var zones: [Int32] = []
        init(_ source: Raster, height: Int? = nil, span: Int = 0) {
            let w = source.width
            let offset = ((height ?? source.height)-source.height)*w
            let capacity = w * (span == 8 ? 7 : 4)
            indices.reserveCapacity(capacity)
            colors.reserveCapacity(capacity)
            if span != 0 { zones.reserveCapacity(capacity) }
            for (i,c) in source.pixels.enumerated() where c != 0 {
                indices.append(Int32(i+offset))
                colors.append(c)
                if span != 0 { zones.append(Int32((i%w)/span)) }
            }
        }
        func lit(_ lights: [Sunlight]) -> Self {
            var overlay = self
            overlay.colors.withUnsafeMutableBufferPointer { dst in
                for i in dst.indices {
                    dst[i] = 0xff000000 | lights[Int(zones[i])].color(dst[i])
                }
            }
            return overlay
        }
    }
    mutating func compose(_ overlay: Overlay) {
        pixels.withUnsafeMutableBufferPointer { buffer in
            for i in overlay.indices.indices {
                buffer[Int(overlay.indices[i])] = overlay.colors[i]
            }
        }
    }

    public func image(display: Bool = false) -> CGImage {
        let data = pixels.withUnsafeBytes { Data($0) }
        let provider = CGDataProvider(data: data as CFData)!
        return CGImage(width: width, height: height, bitsPerComponent: 8, bitsPerPixel: 32,
                       bytesPerRow: width * 4, space: display ? CGColorSpaceCreateDeviceRGB() : CGColorSpace(name: CGColorSpace.sRGB)!,
                       bitmapInfo: [.byteOrder32Little, CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)],
                       provider: provider, decode: nil, shouldInterpolate: false, intent: .defaultIntent)!
    }
}
extension Raster {
    /// Optional one-device-pixel contour for busy backgrounds. Perform nearest
    /// sampling first, then change only the outermost *opaque* texels. The alpha
    /// mask is invariant. No wallpaper information or expanded blur is needed.
    public func emphasized(width w: Int, height h: Int) -> Raster {
        guard w >= 3, h >= 3, width > 0, height > 0 else { return self }
        let map = EdgeMap(self,width:w,height:h)
        var result = Raster(width:w,height:h)
        result.pixels.withUnsafeMutableBufferPointer { target in
            map.draw(self,into:target,stride:w)
        }
        return result
    }
}
extension Raster {
    /// Copy complete scanline fragments. In particular do not create a cropped
    /// CGImage here, as it keeps the entire parent surface alive.
    public func slice(_ columns: Range<Int>) -> Raster {
        precondition(columns.lowerBound >= 0 && !columns.isEmpty && columns.upperBound <= width)
        if columns.count == width { return self }
        let count = columns.count
        var output = Raster(width:count,height:height)
        pixels.withUnsafeBufferPointer { source in
            output.pixels.withUnsafeMutableBufferPointer { target in
                guard let origin = source.baseAddress, let destination = target.baseAddress else { return }
                for i in 0..<height {
                    destination.advanced(by:i*count).update(from:origin.advanced(by:i*width+columns.lowerBound),count:count)
                }
            }
        }
        return output
    }
}

extension Raster {
    /// Resolve the colour of each painted texel and blend straight into the
    /// target at integer coordinates. Acquire a single mutable array buffer per
    /// sprite, including the large ground and track layers. This avoids a
    /// copy-on-write uniqueness test for every painted pixel.
    mutating func place(_ other: Raster, _ x: Int, _ y: Int, _ light: Sunlight,
                        flip: Bool = false, snow: Bool = false, clip: Range<Int>? = nil) {
        let w = width, h = height, sw = other.width, sh = other.height
        let left = x - sw/2
        let top = h - sh - y
        let start = max(0,max(0,clip?.lowerBound ?? 0)-left)
        let end = min(sw,min(w,clip?.upperBound ?? w)-left)
        guard start < end, top < h, top+sh > 0 else { return }
        let hasSnow = snow && light.cold
        let hasRim = light.day < 142 && sw < 280
        let alpha: Ink = 0xff000000
        pixels.withUnsafeMutableBufferPointer { dst in
            other.pixels.withUnsafeBufferPointer { src in
                if !hasRim && !hasSnow && !flip {
                    // Horizontal traversal keeps both source and destination
                    // contiguous across a row of ground or sunlit roofs.
                    for row in max(0,-top)..<min(sh,h-top) {
                        let destination = (row+top)*w + left
                        let source = row*sw
                        for i in start..<end {
                            let c = src[source+i]
                            if c != 0 { dst[destination+i] = alpha | light.color(c) }
                        }
                    }
                    return
                }
                // Snow and rim light affect only the topmost opaque texel
                // of each column, even if a tall roof extends past the clip.
                for i in start..<end {
                    let u = left+i
                    var dust = hasSnow && (u & 7) != 1
                    var rim = hasRim
                    let source = flip ? sw-1-i : i
                    for row in 0..<min(sh,h-top) {
                        let c = src[row*sw+source]
                        if c == 0 { continue }
                        let v = top+row
                        let index = v*w+u
                        if dust {
                            if v >= 0 { dst[index] = alpha | light.color(0xe0f5ff) }
                            if v > 0 && h-1-v < 39 { dst[index-w] = alpha | light.color(0xf8ffff) }
                            dust = false
                            rim = false
                        } else if rim {
                            if v >= 0 { dst[index] = light.color(c).mixed(0x94bee4,(142-light.day)/2) }
                            rim = false
                        } else if v >= 0 { dst[index] = alpha | light.color(c) }
                    }
                }
            }
        }
    }
}


extension Raster {
    /// The two images use a shared projection. A transparent pixel on the
    /// right must also erase the earlier roof behind it.
    public mutating func reveal(_ right: Raster, after column: Int) {
        guard width == right.width, height == right.height else { return }
        if column <= 0 { self = right; return }
        let span = width-column
        guard span > 0 else { return }
        let w = width, h = height
        pixels.withUnsafeMutableBufferPointer { out in
            right.pixels.withUnsafeBufferPointer { other in
                guard let a = out.baseAddress, let b = other.baseAddress else { return }
                for j in 0..<h {
                    let offset = j*w+column
                    a.advanced(by:offset).update(from:b.advanced(by:offset),count:span)
                }
            }
        }
    }
}

