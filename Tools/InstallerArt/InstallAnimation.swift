import CoreGraphics
import Foundation
import zlib

private extension Data {
    mutating func number<T:FixedWidthInteger>(_ value: T) {
        Swift.withUnsafeBytes(of:value.bigEndian) { append(contentsOf:$0) }
    }

    mutating func chunk(_ type: String, _ body: Data) {
        number(UInt32(body.count))
        let start = count
        append(contentsOf:type.utf8)
        append(body)
        let crc = withUnsafeBytes { (buffer:UnsafeRawBufferPointer) in
            crc32(0,buffer.bindMemory(to:Bytef.self).baseAddress?.advanced(by:start),uInt(body.count+4))
        }
        number(UInt32(crc))
    }
}

/// A fixed, opaque sRGB poster. Only the moving copy, pointer and drop target
/// change, so the download page need only transfer those rectangles per frame.
struct InstallAnimation {
    private var file = Data([137,80,78,71,13,10,26,10])
    private var previous = [UInt32]()
    private var sequence: UInt32 = 0
    private let w,h: Int

    init(width: Int, height: Int, frames: Int) {
        w = width
        h = height
        var header = Data()
        header.number(UInt32(w))
        header.number(UInt32(h))
        header.append(contentsOf:[8,6,0,0,0])
        file.chunk("IHDR",header)
        file.chunk("sRGB",Data([0]))
        var animation = Data()
        animation.number(UInt32(frames))
        animation.number(UInt32(2))
        file.chunk("acTL",animation)
    }

    mutating func add(_ image: CGImage, delay: Double, sparse: Bool = false) throws {
        var current = [UInt32](repeating:0,count:w*h)
        try current.withUnsafeMutableBytes { buffer in
            guard let context = CGContext(data:buffer.baseAddress,width:w,height:h,bitsPerComponent:8,bytesPerRow:w*4,
                                          space:CGColorSpace(name:CGColorSpace.sRGB)!,
                                          bitmapInfo:CGImageAlphaInfo.premultipliedLast.rawValue)
            else { throw CocoaError(.fileWriteUnknown) }
            context.draw(image,in:CGRect(x:0,y:0,width:w,height:h))
        }
        let first = previous.isEmpty
        var x0 = 0, y0 = 0, x1 = w, y1 = h
        if !first {
            x0 = w; y0 = h; x1 = 0; y1 = 0
            for i in current.indices where current[i] != previous[i] {
                x0 = min(x0,i%w); x1 = max(x1,i%w+1)
                y0 = min(y0,i/w); y1 = max(y1,i/w+1)
            }
            if x1 == 0 { x0 = 0; y0 = 0; x1 = 1; y1 = 1 }
        }
        var control = Data()
        control.number(sequence)
        sequence += 1
        for n in [x1-x0,y1-y0,x0,y0] { control.number(UInt32(n)) }
        control.number(UInt16((delay*1000).rounded()))
        control.number(UInt16(1000))
        // A rain scene changes only a few pixels across the full width.
        // Use APNG OVER for those frames and keep unchanged pixels clear.
        // With opaque input, this is pixel-identical to replacing the frame.
        let over = !first && sparse && current.allSatisfy { ($0 >> 24) == 255 }
        control.append(contentsOf:[0,over ? 1 : 0])
        file.chunk("fcTL",control)
        var patch = current
        if over {
            for i in patch.indices where patch[i] == previous[i] { patch[i] = 0 }
        }
        var scan = Data()
        patch.withUnsafeBytes { bytes in
            for row in y0..<y1 {
                scan.append(0)
                scan.append(contentsOf:bytes[((row*w+x0)*4)..<((row*w+x1)*4)])
            }
        }
        var size = compressBound(uLong(scan.count))
        var packed = [UInt8](repeating:0,count:Int(size))
        let rc = scan.withUnsafeBytes { src in
            compress2(&packed,&size,src.bindMemory(to:Bytef.self).baseAddress,uLong(src.count),Z_BEST_COMPRESSION)
        }
        guard rc == Z_OK else { throw CocoaError(.fileWriteUnknown) }
        var body = Data()
        if !first { body.number(sequence); sequence += 1 }
        body.append(contentsOf:packed.prefix(Int(size)))
        file.chunk(first ? "IDAT" : "fdAT",body)
        previous = current
    }

    mutating func finish(_ target: URL) throws {
        file.chunk("IEND",Data())
        try file.write(to:target,options:.atomic)
    }
}
