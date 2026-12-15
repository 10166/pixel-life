import Foundation

/// Nearest-neighbour sample coordinates are stable for the life of a display
/// layout. Produce the enhanced image directly in the next physical surface.
/// Padding at the ends of rows does not participate in contour detection.
public struct EdgeMap: Sendable {
    public let width, height, sourceWidth, sourceHeight: Int
    private let columns: [Int]
    private let rows: [Int]

    public init(_ raster: Raster, width w: Int, height h: Int) {
        precondition(w >= 3 && h >= 3 && raster.width > 0 && raster.height > 0)
        width = w
        height = h
        sourceWidth = raster.width
        sourceHeight = raster.height
        columns = w == raster.width ? [] : (0..<w).map { ($0*2+1)*raster.width/(2*w) }
        rows = (0..<h).map { ($0*2+1)*raster.height/(2*h)*raster.width }
    }

    public func draw(_ raster: Raster, into target: UnsafeMutableBufferPointer<Ink>, stride: Int) {
        precondition(raster.width == sourceWidth && raster.height == sourceHeight)
        precondition(stride >= width && target.count >= (height-1)*stride+width)
        guard let base = target.baseAddress else { return }
        let w = width, h = height
        raster.pixels.withUnsafeBufferPointer { source in
            guard let pixels = source.baseAddress else { return }
            if columns.isEmpty && stride == w && sourceHeight == h {
                base.update(from:pixels,count:w*h)
            } else {
                columns.withUnsafeBufferPointer { samples in
                    var previous = -1
                    for y in 0..<h {
                        let row = rows[y]
                        let line = base.advanced(by:y*stride)
                        let src = pixels.advanced(by:row)
                        if row == previous {
                            line.update(from:line.advanced(by:-stride),count:w)
                        } else if let indices = samples.baseAddress, !columns.isEmpty {
                            for x in 0..<w { line[x] = src[indices[x]] }
                        } else {
                            line.update(from:src,count:w)
                        }
                        previous = row
                    }
                }
            }
        }
        // The pass never changes coverage and never reads neighbouring RGB.
        // The first and last row and column stay unchanged.
        @inline(__always) func rim(_ i: Int) {
            let c = base[i]
            if c == 0 { return }
            let top = base[i-stride] == 0, left = base[i-1] == 0
            let right = base[i+1] == 0, bottom = base[i+stride] == 0
            if !top && !bottom && !left && !right { return }
            if (top && bottom) || (left && right) { return }
            let value = ((c >> 16)&255)*3 + ((c >> 8)&255)*6 + (c&255)
            if top || left {
                base[i] = value < 1350 ? c.mixed(0xc5e3f5,145) : c.mixed(0xffecd1,75)
            } else {
                base[i] = value > 850 ? c.mixed(0x17223e,175) : c.mixed(0x101531,120)
            }
        }
        typealias Run = SIMD8<Ink>
        @inline(__always) func read(_ i: Int) -> Run {
            UnsafeRawPointer(base.advanced(by:i)).loadUnaligned(as:Run.self)
        }
        let alpha = Run(repeating:0x80000000)
        @inline(__always) func outline(_ start: Int, _ end: Int) {
            var i = start
            while i+8 <= end {
                let mask = read(i) & alpha
                if mask != .zero {
                    let interior = read(i-1) & read(i+1) & read(i-stride) & read(i+stride)
                    let edges = mask & ~interior
                    if edges != .zero {
                        // One bit per byte identifies exactly the lanes that
                        // have a transparent neighbour. Skip the interior.
                        let flags = SIMD8<UInt8>(truncatingIfNeeded:edges &>> 31)
                        var selected = UInt64(littleEndian:unsafeBitCast(flags,to:UInt64.self))
                        while selected != 0 {
                            rim(i+(selected.trailingZeroBitCount >> 3))
                            selected &= selected &- 1
                        }
                    }
                }
                i += 8
            }
            while i < end { rim(i); i += 1 }
        }
        for y in 1..<(h-1) { outline(y*stride+1,y*stride+w-1) }
    }
}
