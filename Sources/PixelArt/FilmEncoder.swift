@preconcurrency import AVFoundation
import AudioToolbox
import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import VideoToolbox
import WorldCore

/// An encoder source owns its art, audio score and immutable game snapshots.
/// Construct it off the main actor, on the same task that drains its frames.
public protocol PixelMovie {
    var sceneLengths: [Int] { get }
    func pcm() -> [Int16]
    mutating func draw(in g: CGContext, shot: Int, frame: Int)
}

public struct FilmReport: Sendable {
    public let frames, samples, peak: Int
    public let seconds: Double
    public var summary: String {
        "PASS \(frames) frames · \(seconds)s · \(samples) samples · peak \(peak)/32767"
    }
}

private struct FilmError: LocalizedError {
    var errorDescription: String?
    init(_ description: String) { errorDescription = description }
}

private func formatDescription() throws -> CMAudioFormatDescription {
    var format = AudioStreamBasicDescription(
        mSampleRate: Double(Score.rate), mFormatID:kAudioFormatLinearPCM,
        mFormatFlags:kAudioFormatFlagIsSignedInteger | kAudioFormatFlagIsPacked,
        mBytesPerPacket:2, mFramesPerPacket:1, mBytesPerFrame:2, mChannelsPerFrame:1,
        mBitsPerChannel:16, mReserved:0)
    var result: CMAudioFormatDescription?
    let rc = CMAudioFormatDescriptionCreate(allocator:nil,asbd:&format,layoutSize:0,layout:nil,
                                            magicCookieSize:0,magicCookie:nil,extensions:nil,
                                            formatDescriptionOut:&result)
    guard rc == noErr, let result else { throw FilmError("PCM format \(rc)") }
    return result
}

private func audioFrame(_ pcm: [Int16], frame: Int, format: CMAudioFormatDescription) throws -> CMSampleBuffer {
    let n = FilmEncoder.samplesPerFrame
    let offset = n * frame
    var block: CMBlockBuffer?
    let alloc = CMBlockBufferCreateWithMemoryBlock(allocator:nil,memoryBlock:nil,blockLength:n*2,
                                                    blockAllocator:nil,customBlockSource:nil,
                                                    offsetToData:0,dataLength:n*2,flags:0,blockBufferOut:&block)
    guard alloc == noErr, let block else { throw FilmError("PCM allocation \(alloc)") }
    let filled = pcm.withUnsafeBytes { bytes in
        CMBlockBufferReplaceDataBytes(with:bytes.baseAddress!.advanced(by:offset*2),blockBuffer:block,
                                      offsetIntoDestination:0,dataLength:n*2)
    }
    guard filled == noErr else { throw FilmError("PCM block \(filled)") }
    var buffer: CMSampleBuffer?
    let stage = CMAudioSampleBufferCreateReadyWithPacketDescriptions(
        allocator:nil,dataBuffer:block,formatDescription:format,sampleCount:n,
        presentationTimeStamp:CMTime(value:Int64(offset),timescale:Int32(Score.rate)),
        packetDescriptions:nil,sampleBufferOut:&buffer)
    guard stage == noErr, let buffer else { throw FilmError("PCM buffer \(stage)") }
    return buffer
}

private func render<M: PixelMovie>(_ film: inout M, in pool: CVPixelBufferPool, shot: Int, frame: Int) throws -> CVPixelBuffer {
    var pixelBuffer: CVPixelBuffer?
    guard CVPixelBufferPoolCreatePixelBuffer(nil,pool,&pixelBuffer) == kCVReturnSuccess,
          let buffer = pixelBuffer, CVPixelBufferLockBaseAddress(buffer,[]) == kCVReturnSuccess
    else { throw FilmError("Video buffer") }
    defer { CVPixelBufferUnlockBaseAddress(buffer,[]) }
    guard let space = CGColorSpace(name:CGColorSpace.sRGB),
          let g = CGContext(data:CVPixelBufferGetBaseAddress(buffer),width:FilmEncoder.width,height:FilmEncoder.height,
                            bitsPerComponent:8,bytesPerRow:CVPixelBufferGetBytesPerRow(buffer),
                            space:space,bitmapInfo:CGBitmapInfo.byteOrder32Little.rawValue |
                            CGImageAlphaInfo.premultipliedFirst.rawValue) else { throw FilmError("Canvas") }
    film.draw(in:g,shot:shot,frame:frame)
    return buffer
}

/// Audio and video encoders need different amounts of look-ahead. Waiting
/// for the slower queue before refilling the other can stall both tracks.
private func drain<M: PixelMovie>(_ writer: AVAssetWriter, film: inout M, video: AVAssetWriterInput, audio: AVAssetWriterInput,
                   adaptor: AVAssetWriterInputPixelBufferAdaptor, pool: CVPixelBufferPool,
                   format: CMAudioFormatDescription, pcm: [Int16],
                   progress: @Sendable (Double) -> Void) throws {
    let parts = film.sceneLengths
    let count = parts.reduce(0,+)
    var deadline = ProcessInfo.processInfo.systemUptime+12
    var index = 0, shot = 0, frame = 0, audioIndex = 0
    while index<count || audioIndex<count {
        try Task.checkCancellation()
        var progressed = false
        if index<count && video.isReadyForMoreMediaData {
            try autoreleasepool {
                let buffer = try render(&film,in:pool,shot:shot,frame:frame)
                let pts = CMTime(value:Int64(index),timescale:FilmEncoder.rate)
                guard adaptor.append(buffer,withPresentationTime:pts) else {
                    throw writer.error ?? FilmError("Frame \(index)")
                }
            }
            progressed = true
            index += 1
            frame += 1
            if index.isMultiple(of:24) { progress(0.85*Double(index)/Double(count)) }
            if frame == parts[shot] {
                shot += 1
                frame = 0
            }
            if index == count { video.markAsFinished() }
        }
        if audioIndex<count && audio.isReadyForMoreMediaData {
            try autoreleasepool {
                guard try audio.append(audioFrame(pcm,frame:audioIndex,format:format)) else {
                    throw writer.error ?? FilmError("Sound \(audioIndex)")
                }
            }
            progressed = true
            audioIndex += 1
            if audioIndex == count { audio.markAsFinished() }
        }
        if progressed {
            deadline = ProcessInfo.processInfo.systemUptime+12
        } else {
            guard writer.status == .writing, ProcessInfo.processInfo.systemUptime<deadline else {
                throw writer.error ?? FilmError("Encoder stalled at picture \(index), sound \(audioIndex)")
            }
            Thread.sleep(forTimeInterval:0.002)
        }
    }
}

private func encode<M: PixelMovie>(_ url: URL, film: inout M,
                                    progress: @Sendable (Double) -> Void) async throws {
    let count = film.sceneLengths.reduce(0,+)
    guard count > 0 && count <= 24*180, film.sceneLengths.allSatisfy({ $0 > 0 }) else {
        throw FilmError("没有可放映的片段。")
    }
    try Task.checkCancellation()
    let writer = try AVAssetWriter(outputURL:url,fileType:.mp4)
    writer.shouldOptimizeForNetworkUse = true
    let video = AVAssetWriterInput(mediaType:.video,outputSettings:[
        AVVideoCodecKey:AVVideoCodecType.h264, AVVideoWidthKey:FilmEncoder.width, AVVideoHeightKey:FilmEncoder.height,
        AVVideoCompressionPropertiesKey:[
            AVVideoAverageBitRateKey:5_600_000,
            AVVideoExpectedSourceFrameRateKey:Int(FilmEncoder.rate),
            AVVideoMaxKeyFrameIntervalKey:Int(FilmEncoder.rate),
            AVVideoProfileLevelKey:AVVideoProfileLevelH264HighAutoLevel
        ]
    ])
    let audio = AVAssetWriterInput(mediaType:.audio,outputSettings:[
        AVFormatIDKey:kAudioFormatMPEG4AAC, AVSampleRateKey:Score.rate, AVNumberOfChannelsKey:1,
        AVEncoderBitRateKey:64_000
    ])
    guard writer.canAdd(video),writer.canAdd(audio) else { throw FilmError("No H.264 or AAC encoder") }
    writer.add(video)
    writer.add(audio)
    let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput:video,
        sourcePixelBufferAttributes:[
            kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA,
            kCVPixelBufferWidthKey as String:FilmEncoder.width, kCVPixelBufferHeightKey as String:FilmEncoder.height,
            kCVPixelBufferCGImageCompatibilityKey as String:true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String:true
        ])
    let format = try formatDescription()
    let pcm = film.pcm()
    guard pcm.count == count*FilmEncoder.samplesPerFrame else { throw FilmError("PCM length mismatch") }
    try Task.checkCancellation()
    guard writer.startWriting() else { throw writer.error ?? FilmError("Cannot start encoder") }
    defer { if writer.status == .writing { writer.cancelWriting() } }
    writer.startSession(atSourceTime:.zero)
    guard let pool = adaptor.pixelBufferPool else { throw FilmError("No pixel pool") }
    try drain(writer,film:&film,video:video,audio:audio,adaptor:adaptor,pool:pool,format:format,pcm:pcm,progress:progress)
    writer.endSession(atSourceTime:CMTime(value:Int64(count),timescale:FilmEncoder.rate))
    await writer.finishWriting()
    guard writer.status == .completed else { throw writer.error ?? FilmError("Incomplete video") }
}

private func validate(_ url: URL, lengths: [Int], stills: URL?,
                      progress: @Sendable (Double) -> Void) async throws -> FilmReport {
    let count = lengths.reduce(0,+)
    try Task.checkCancellation()
    let asset = AVURLAsset(url:url)
    let duration = try await asset.load(.duration)
    guard abs(duration.seconds - Double(count)/Double(FilmEncoder.rate))<0.05,
          let picture = try await asset.loadTracks(withMediaType:.video).first,
          let sound = try await asset.loadTracks(withMediaType:.audio).first else {
        throw FilmError("Missing track or unexpected running time")
    }
    let reader = try AVAssetReader(asset:asset)
    let video = AVAssetReaderTrackOutput(track:picture,outputSettings:[
        kCVPixelBufferPixelFormatTypeKey as String:kCVPixelFormatType_32BGRA
    ])
    let audio = AVAssetReaderTrackOutput(track:sound,outputSettings:[
        AVFormatIDKey:kAudioFormatLinearPCM,AVLinearPCMBitDepthKey:16, AVLinearPCMIsFloatKey:false
    ])
    guard reader.canAdd(video),reader.canAdd(audio) else { throw FilmError("No decoder") }
    reader.add(video)
    reader.add(audio)
    guard reader.startReading() else { throw reader.error ?? FilmError("Cannot decode") }
    var pictures = 0, samples = 0
    var positions = [Int:Int]()
    var offset = 0
    for (i,n) in lengths.enumerated() {
        positions[offset+n/2] = i
        offset += n
    }
    if let stills { try FileManager.default.createDirectory(at:stills,withIntermediateDirectories:true) }
    defer { if reader.status == .reading { reader.cancelReading() } }
    var peak = 0
    while let clip = video.copyNextSampleBuffer() {
        guard let frame = CMSampleBufferGetImageBuffer(clip),
              CVPixelBufferGetWidth(frame) == FilmEncoder.width, CVPixelBufferGetHeight(frame) == FilmEncoder.height else {
            throw FilmError("Video dimensions")
        }
        if pictures.isMultiple(of:24) {
            progress(0.85+0.14*Double(pictures)/Double(count))
            try Task.checkCancellation()
        }
        if let stills,let i = positions[pictures] {
            let path = stills.appendingPathComponent(String(format:"%02d.png",i+1))
            var image: CGImage?
            guard VTCreateCGImageFromCVPixelBuffer(frame,options:nil,imageOut:&image) == noErr,
                  let image, let dest = CGImageDestinationCreateWithURL(path as CFURL,UTType.png.identifier as CFString,1,nil)
            else { throw FilmError("Still \(i)") }
            CGImageDestinationAddImage(dest,image,nil)
            guard CGImageDestinationFinalize(dest) else { throw FilmError("Still write \(i)") }
        }
        pictures += 1
    }
    while let chunk = audio.copyNextSampleBuffer() {
        samples += CMSampleBufferGetNumSamples(chunk)
        guard let buffer = CMSampleBufferGetDataBuffer(chunk) else { throw FilmError("Missing audio data") }
        let length = CMBlockBufferGetDataLength(buffer)
        var data = [Int16](repeating:0,count:length/2)
        let rc = data.withUnsafeMutableBytes { bytes in
            CMBlockBufferCopyDataBytes(buffer,atOffset:0,dataLength:length,destination:bytes.baseAddress!)
        }
        guard rc == noErr else { throw FilmError("PCM decode \(rc)") }
        for value in data { peak = max(peak,abs(Int(value))) }
    }
    guard reader.status == .completed, pictures == count, peak>500, peak<32767,
          abs(samples-count*FilmEncoder.samplesPerFrame)<2048 else {
        throw reader.error ?? FilmError("Decode mismatch: \(pictures) frames, \(samples) samples, peak \(peak)")
    }
    return FilmReport(frames:pictures,samples:samples,peak:peak,seconds:duration.seconds)
}

public enum FilmEncoder {
    public static let width = 1536
    public static let height = 864
    public static let rate: Int32 = 24
    public static let samplesPerFrame = Score.rate/Int(rate)

    /// Write and fully decode a private sibling first. A failed encode or
    /// cancellation never replaces a file that was already at the destination.
    public static func write<M: PixelMovie>(to destination: URL, stills: URL? = nil,
                                            make: @Sendable () -> M,
                                            progress: @Sendable (Double) -> Void = { _ in }) async throws -> FilmReport {
        guard destination.isFileURL, destination.pathExtension.lowercased() == "mp4" else {
            throw FilmError("请选择本地 MP4 文件。")
        }
        let folder = destination.deletingLastPathComponent()
        try Task.checkCancellation()
        // AVAssetWriter may create additional *.sb-* siblings on an
        // external filesystem. Always isolate and retire the whole set.
        let work = folder.appendingPathComponent(".PixelLife-\(UUID().uuidString)",isDirectory:true)
        try FileManager.default.createDirectory(at:work,withIntermediateDirectories:false,
                                                attributes:[.posixPermissions:0o700])
        defer { try? FileManager.default.removeItem(at:work) }
        let scratch = work.appendingPathComponent("film.mp4")
        var film = make()
        try await encode(scratch,film:&film,progress:progress)
        let result = try await validate(scratch,lengths:film.sceneLengths,stills:stills,progress:progress)
        try Task.checkCancellation()
        guard rename(scratch.path,destination.path) == 0 else { throw FilmError("无法将影片写到所选位置。") }
        progress(1)
        return result
    }
}
