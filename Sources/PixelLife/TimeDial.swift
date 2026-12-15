import SwiftUI
import WorldCore

/// The ring shows progress through the current simulation day. Its interaction
/// is transient, independent of the sun slider and the saved speed picker.
struct TimeDial: View {
    @ObservedObject var host: Host
    private var fraction: Double {
        let t = (host.world.tick-host.world.dawn) % World.ticksPerDay
        return Double(t)/Double(World.ticksPerDay)
    }
    private var title: String {
        let date = "第 \(host.world.day) 日"
        if let press = host.momentary {
            if press != .hold && host.world.threat?.sheltered == false { return "预警  ·  " + date }
            return (press == .hold ? "暂停" : "快进 \(press.rawValue)×") + "  ·  " + date
        }
        return "第 \(host.world.epoch) 纪 · \(host.world.day) 日"
    }

    var body: some View {
        let tint = host.momentary == nil ? Color.lagoon : Color.gold
        HStack(spacing:8) {
            ZStack {
                Circle().stroke(tint.opacity(0.27),lineWidth:1.75)
                Circle().trim(from:0,to:max(0.012,fraction))
                    .stroke(tint,style:StrokeStyle(lineWidth:1.75,lineCap:.round))
                    .rotationEffect(.degrees(-90))
                Image(systemName:host.momentary == .hold ? "pause.fill" : "forward.fill")
                    .font(.system(size:8,weight:.bold))
            }.frame(width:21,height:21)
            Text(title).monospacedDigit().lineLimit(1)
                .font(.system(size:13,weight:.medium))
        }.foregroundStyle(tint)
            .frame(height:32)
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance:0,coordinateSpace:.local)
                .onChanged { value in
                    guard host.section == .watch else { return }
                    if host.momentary == nil { host.disarm() }
                    let pace = MomentaryPace(drag:value.translation.width)
                    if host.momentary != pace { host.momentary = pace }
                }
                .onEnded { _ in host.momentary = nil })
            .help("按住暂停，向右拖动可临时快进至 4×、16×、64× 或 96×，松手恢复原速。")
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("模拟时间，" + title)
            .accessibilityHint("按住暂停，向右拖动快进。也可用下方的暂停和速度控件。")
    }
}
