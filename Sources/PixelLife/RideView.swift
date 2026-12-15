import SwiftUI
import WorldCore
import PixelArt

/// The timetable is driven by the same stopped train position as the strip.
/// It is independent of production speed and uses no second clock or timer.
struct RideView: View {
    @ObservedObject var host: Host
    let rail: Rail
    private var world: World { host.world }
    private var seconds: Double { host.timetable.trainSeconds }
    private var time: Double { seconds.truncatingRemainder(dividingBy:rail.period) }
    private var cycling: Bool { host.renewal?.oldNetwork == true }
    private var stop: StationStop? { StationStop(rail,at:seconds,reduced:host.reduced) }
    private var center: Double {
        if let renewal = host.renewal, renewal.oldNetwork { return renewal.outbound ?? World.center(14) }
        return rail.journey(at:seconds).center
    }
    private var station: String { world.tiles[World.stationTile].name }
    private var message: String {
        if cycling { return "旧车驶离，站台正换上新的轨道。" }
        if let stop { return stop.activity + "。" }
        let point = world.tiles[World.tile(at:center)]
        if center < 4.0/24 { return "从西口驶出，开往" + station + "站。" }
        if center > 20.0/24 { return "驶过东口，等下一班从西边出发。" }
        if time < rail.stationArrival && time > rail.stationArrival-2.6 {
            return "正在减速进站。留意报站前的两声问候。"
        }
        switch rail {
        case .steam: return "汽笛声传到" + point.name + "，车轮带动连杆。"
        case .bullet: return "正沿高架经过" + point.name + "。"
        case .maglev: return "列车驶过" + point.name + "，导轨灯逐段亮起。"
        }
    }
    private var arrival: String {
        if cycling { return "线路改建" }
        if (host.prefs.pause && host.momentary == nil) || host.momentary == .hold { return "已暂停" }
        if stop != nil {
            return "\(max(1,Int(ceil(rail.stationArrival + rail.dwell - time)))) 秒后发车"
        }
        let remain = rail.stationArrival-time
        let t = remain < 0 ? remain+rail.period : remain
        return "\(Int(ceil(t))) 秒后到站"
    }

    private var line: some View {
        VStack(spacing:5) {
            GeometryReader { area in
                let left = 4.0/24, right = 20.0/24
                let fraction = max(0,min(1,(center-left)/(right-left)))
                let stationX = area.size.width*(World.center(World.stationTile)-left)/(right-left)
                let x = area.size.width*fraction
                ZStack(alignment:.leading) {
                    Rectangle().fill(Color.rule).frame(height:2)
                    Rectangle().fill(Color.script).frame(width:x,height:2)
                    ForEach([0,stationX,area.size.width],id:\.self) { p in
                        Circle().fill(Color.paper).frame(width:7,height:7)
                            .overlay(Circle().stroke(Color.script,lineWidth:1.5))
                            .offset(x:p-3.5)
                    }
                    Circle().fill(Color.tangerine).frame(width:11,height:11)
                        .overlay(Circle().stroke(Color.paper,lineWidth:2))
                        .offset(x:x-5.5)
                }.frame(height:13)
            }.frame(height:13).padding(.horizontal,13)
            GeometryReader { area in
                let stationX = 13 + (area.size.width-26)*(World.center(World.stationTile)*24-4)/16
                HStack {
                    Text("西口")
                    Spacer()
                    Text("东口")
                }.footnoteStyle()
                Button { host.frameTile(World.stationTile) } label: {
                    Label(station + "站",systemImage:"tram.fill").font(.system(size:12,weight:.medium))
                }.buttonStyle(.plain).foregroundStyle(Color.script).help("留在站台等车")
                    .position(x:stationX,y:7)
            }.frame(height:16)
        }
    }
    var body: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:10) {
                Text(world.era.vehicle).font(.system(size:17,weight:.bold))
                PixelStamp(image:rail.train(width:800,phase:0).illuminated().image(),scale:1)
                Spacer()
                Text(arrival).font(.system(size:12,weight:.semibold)).monospacedDigit().foregroundStyle(Color.script)
            }
            line
            Text(message).font(.system(size:13)).lineLimit(1)
            Spacer(minLength:0)
            HStack(spacing:12) {
                Button { host.frameTile(World.stationTile) } label: {
                    Label("在" + station + "等车",systemImage:"mappin.and.ellipse")
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:10,y:6))
                if let record = world.journal.last(where: { $0.story == 0 && $0.tile == World.stationTile }) {
                    Button { host.reveal(record,hereOnly:true) } label: {
                        Label("车站的往事",systemImage:"book")
                    }.buttonStyle(FlatButton(ink:.script,x:4,y:6))
                }
            }
        }
    }
}
