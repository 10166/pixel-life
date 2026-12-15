import Foundation

/// Three bars at 100 bpm. Time is elapsed monotonic seconds, independent of
/// the civilization's speed, pause state, refresh cadence and audio device.
public struct ValleySong: Equatable, Sendable {
    public static let tile = 7
    public static let step = 0.6
    public static let start = 0.75
    public static let duration = start+12*step
    public static let tolerance = 0.265
    public private(set) var answers: UInt8 = 0
    public private(set) var attempts: UInt8 = 0
    public private(set) var lastReply: Double?
    public init() {}

    public struct Cue: Sendable, Equatable {
        public let bar: Int
        public let beat: Int
        public let accepting: Bool
        public let feedback: Feedback
        public let done: Bool
        public enum Feedback: Sendable { case ready, listening, early, late, answered, missed }
    }

    public var count: Int { answers.nonzeroBitCount }

    public static func fourth(_ bar: Int) -> Double {
        start+(Double(bar)*4+3)*step
    }

    public func cue(at seconds: Double) -> Cue {
        let t = seconds.isFinite ? seconds : -1
        let done = t >= Self.duration
        let index = min(11,Int((min(Self.duration,max(Self.start,t))-Self.start)/Self.step + 1e-8))
        let bar = index/4, mask = UInt8(1 << bar)
        let beat = t < Self.start || done ? 0 : index%4+1
        let delta = t-Self.fourth(bar)
        let accepting = abs(delta) <= Self.tolerance+1e-8 && attempts & mask == 0
        let feedback: Cue.Feedback
        if answers & mask != 0 { feedback = .answered }
        else if attempts & mask != 0 { feedback = (lastReply ?? t) < Self.fourth(bar) ? .early : .late }
        else if delta > Self.tolerance { feedback = .missed }
        else if t < Self.start { feedback = .ready }
        else { feedback = .listening }
        return Cue(bar:bar,beat:beat,accepting:accepting,feedback:feedback,done:done)
    }

    /// Ignore key repeats and extra taps in the same bar, even after a miss.
    @discardableResult public mutating func tap(at seconds: Double) -> Bool {
        guard seconds.isFinite,seconds >= Self.start,seconds < Self.duration,
              seconds >= (lastReply ?? 0) else { return false }
        let cue = cue(at:seconds)
        let bit = UInt8(1 << cue.bar)
        guard attempts & bit == 0 else { return false }
        attempts |= bit
        lastReply = seconds
        if cue.accepting { answers |= bit }
        return cue.accepting
    }
}

extension World {
    /// Keep the bars the player answered, so a memory can sing them back.
    /// An encore of the same standard doesn't displace other history.
    @discardableResult public mutating func answer(_ song: ValleySong) -> Bool {
        guard listening == nil, disaster == nil, song.count > (economy.chorus ?? 0).nonzeroBitCount else { return false }
        economy.chorus = song.answers
        if localLegend == 9 { alternateLegend = true }
        let cause = journal.last { $0.epoch == epoch && $0.story == 9 }?.id
        let ending = era >= .electric ? "沿河那一排窗灯，也跟着应了一声。" : "孩子们把这段停顿唱进了歌里。"
        let title = song.count == 3 ? "山谷里的三声回音" : "少一拍的歌 · 有人应了"
        record(.festival,title,"守夜人敲了三下。你在空拍里应了 \(song.count) 次。" + ending,
               at:ValleySong.tile,cause:cause,capture:true,song:song.answers)
        return true
    }
}
