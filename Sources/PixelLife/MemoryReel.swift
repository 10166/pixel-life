import SwiftUI
import WorldCore
import PixelArt

/// The journal and the storybook share a private playhead. Only its small
/// controls redraw during a drag. It never talks to the simulation driver.
@MainActor
final class MemoryReel: ObservableObject {
    nonisolated static let step = 1.0 / 24.0
    struct Cut {
        let start: Double
        let span: Double
        var position: Double

        var range: ClosedRange<Double> { start...(start+span-Self.frame) }
        static var frame: Double { MemoryReel.step }
        var fraction: Double { (position-start)/(span-Self.frame) }
    }

    @Published private(set) var cut: Cut?
    private(set) var revision = 0

    func freeze(_ time: Double, length: Double) {
        guard time.isFinite, time >= 0, length.isFinite, length > 0.5 else { return }
        // Retain the exact phase of the running illustration, including
        // ambient motion, even if the page has been left open for an hour.
        let start = time - time.truncatingRemainder(dividingBy:length)
        revision &+= 1
        cut = Cut(start:start,span:max(length,time-start+Self.step),position:time)
    }

    func seek(_ seconds: Double) {
        guard var shot = cut, seconds.isFinite else { return }
        let grid = shot.start+((seconds-shot.start)/Self.step).rounded()*Self.step
        shot.position = max(shot.range.lowerBound,min(shot.range.upperBound,grid))
        guard shot.position != cut?.position else { return }
        revision &+= 1
        cut = shot
    }

    func advance(_ frames: Int) {
        guard let current = cut else { return }
        seek(current.position+Double(frames)*Self.step)
    }

    func reset() {
        guard cut != nil else { return }
        revision &+= 1
        cut = nil
    }
}

extension Host {
    var memoryTime: Double { reel.cut?.position ?? max(0,now-previewStart) }

    var memoryLength: Double {
        if section == .journal, album == nil, let entry = currentEntry {
            if entry.meeting != nil { return MeetingFrame.duration }
            if entry.kind == .extinction { return 15 }
            if entry.kind == .launch { return 6 }
            if entry.ceremony == .ribbon { return 11 }
            if entry.cast != nil || entry.ceremony != nil { return 8 }
        }
        if section == .legends {
            if readingMeeting != nil { return MeetingFrame.duration }
            if legendID == 0 && legendEra == .orbital { return 6 }
        }
        return 12
    }

    func pauseMemory(at time: Double? = nil) {
        guard previewWorld != nil, section == .journal || section == .legends else { return }
        reel.freeze(time ?? memoryTime,length:memoryLength)
    }

    func resumeMemory() {
        if let time = reel.cut?.position { previewStart = now-time }
    }
}

/// Lives in the sky above the picture. No timeline, text or control bar
/// is added to the desktop strip or to an exported image.
struct MemoryControls: View {
    let host: Host
    @ObservedObject var reel: MemoryReel
    let badge: String
    let era: String
    let canCompare: Bool
    let split: Bool

    private func control(_ symbol: String,_ hint: String,_ action: @escaping () -> Void) -> some View {
        Button(action:action) {
            Image(systemName:symbol)
                .font(.system(size:12,weight:.semibold))
                .frame(width:24,height:24).contentShape(Rectangle())
        }.buttonStyle(.plain).foregroundStyle(Color.lagoon)
            .help(hint).accessibilityLabel(hint)
    }

    private var comparison: some View {
        Button { host.comparing.toggle() } label: {
            Label(split ? "收起对照" : "今昔对照",systemImage:"rectangle.split.2x1")
        }.buttonStyle(FlatButton(ink:split ? .stage : .paper,
                                paper:split ? .gold : .white.opacity(0.1),x:9,y:5))
            .help("在相同光照和倍率下，拉动分隔线对照今天的河湾")
    }

    private func track(_ shot: MemoryReel.Cut) -> some View {
        GeometryReader { shape in
            let length = max(1,shape.size.width-10)
            let position = max(0,min(length,shot.fraction*length))
            ZStack(alignment:.leading) {
                Capsule().fill(Color.paper.opacity(0.25)).frame(width:length,height:3).offset(x:5)
                Capsule().fill(Color.lagoon).frame(width:position,height:3).offset(x:5)
                Circle().fill(Color.gold).frame(width:10,height:10).offset(x:position)
            }.frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.leading)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { value in
                    let fraction = (value.location.x-5)/length
                    reel.seek(shot.start+fraction*(shot.span-MemoryReel.step))
                })
        }.frame(minWidth:52).frame(height:26)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("回放位置")
            .accessibilityValue(String(format:"%.2f 秒",shot.position-shot.start))
            .accessibilityAdjustableAction { reel.advance($0 == .increment ? 1 : -1) }
            .help("拖动挑选这一段的画面。可以在右上角导出明信片")
    }

    @ViewBuilder var body: some View {
        if let shot = reel.cut {
            HStack(spacing:7) {
                control("play.fill","从这里继续回放") { host.resumeMemory() }
                control("arrow.counterclockwise","定格在开头") { host.pauseMemory(at:0) }
                control("backward.frame.fill","上一帧") { reel.advance(-1) }
                track(shot)
                control("forward.frame.fill","下一帧") { reel.advance(1) }
                Text(String(format:"%.2f s",shot.position-shot.start))
                    .font(.system(size:11,weight:.medium,design:.monospaced)).foregroundStyle(Color.gold)
                    .frame(width:60,alignment:.trailing)
                if canCompare { comparison.padding(.leading,5) }
            }
        } else {
            ZStack {
                HStack(spacing:9) {
                    Label(split ? (badge == "时代复原" ? "复原 · " : "往日 · ") + era : badge,systemImage:"clock.arrow.circlepath")
                        .font(.system(size:12,weight:.medium)).foregroundStyle(Color.lagoon)
                    Spacer(minLength:2)
                    Text(split ? "今天 · " + host.world.title : era)
                        .font(.system(size:12,weight:.medium)).foregroundStyle(Color.gold)
                    control("pause.fill","定格回放，可以拖动时间或逐帧观看。河湾继续生活") { host.pauseMemory() }
                }.lineLimit(1)
                if canCompare { comparison }
            }
        }
    }
}
