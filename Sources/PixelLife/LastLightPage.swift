import SwiftUI
import WorldCore
import PixelArt

private enum Lamp {
    static let base = Color(hex:0x101f21)
    static let strip = Color(hex:0x192d2d)
    static let panel = Color(hex:0x223a37)
    static let rule = Color(hex:0x38504a)
    static let mist = Color(hex:0xb2c4b9)
    static let paper = Color(hex:0xfff4d7)
    static let flame = Color(hex:0xffbf67)
    static let bud = Color(hex:0xb1db94)
}

@MainActor final class RelayCanvas: NSView {
    private let bitmap = CALayer()
    private let surfaces = FrameSurfaces()
    var hasFrame: Bool { bitmap.contents != nil && bitmap.bounds.width > 0 }

    override init(frame: NSRect) {
        super.init(frame:frame)
        wantsLayer = true
        bitmap.magnificationFilter = .nearest
        bitmap.minificationFilter = .nearest
        layer?.addSublayer(bitmap)
    }
    required init?(coder: NSCoder) { nil }
    override func layout() {
        super.layout()
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bitmap.frame = bounds
        CATransaction.commit()
    }
    func show(_ picture: Raster) {
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bitmap.frame = bounds
        surfaces.publish(picture,to:bitmap)
        CATransaction.commit()
    }
}

private struct RelayImage: NSViewRepresentable {
    let display: RelayScreen
    func makeNSView(context: Context) -> RelayCanvas {
        let view = RelayCanvas(frame:.zero)
        display.canvas = view
        if let current = display.picture { view.show(current) }
        return view
    }
    func updateNSView(_ view: RelayCanvas, context: Context) {}
}

private struct EveningImage: View {
    @ObservedObject var display: RelayScreen
    let story: LastLight
    let day, epoch: Int
    var body: some View {
        ZStack(alignment:.topLeading) {
            Lamp.base
            RelayImage(display:display).allowsHitTesting(false)
            HStack(spacing:8) {
                Circle().fill(story.ending == nil ? Lamp.flame : Lamp.bud).frame(width:6,height:6)
                Text(story.region.locality)
                Text("／").foregroundStyle(Lamp.mist.opacity(0.6))
                Text("第 \(epoch) 纪 · 第 \(day) 日").monospacedDigit()
                Text("末日 · 余灯").foregroundStyle(Lamp.flame)
            }.font(.system(size:12,weight:.medium))
                .padding(.horizontal,12).frame(height:27)
                .background(Lamp.base.opacity(0.86),in:RoundedRectangle(cornerRadius:4))
                .padding(16)
            HStack(spacing:13) {
                Label("\(story.atHome) / 8 已会合",systemImage:"house").foregroundStyle(Lamp.bud)
                Label("\(story.heard.count) / 3 留言",systemImage:"waveform").foregroundStyle(Lamp.flame)
            }.font(.system(size:12,weight:.medium)).monospacedDigit()
                .padding(.horizontal,12).frame(height:27)
                .background(Lamp.base.opacity(0.86),in:RoundedRectangle(cornerRadius:4))
                .padding(16).frame(maxWidth:.infinity,alignment:.trailing)
            if display.focus != nil {
                Button { display.focus = nil } label: {
                    Label("回到队伍",systemImage:"location.fill")
                }.buttonStyle(FlatButton(ink:Lamp.paper,paper:Lamp.base.opacity(0.9)))
                    .frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.bottomTrailing)
                    .padding(14)
            }
        }.frame(width:854,height:296)
            .accessibilityElement(children:.contain)
            .accessibilityLabel(story.region.locality+" · "+story.title)
    }
}

private struct RadioLine: View {
    @ObservedObject var display: RelayScreen
    let story: LastLight
    var body: some View {
        GeometryReader { geo in
            let size = geo.size.width
            let span = size-56
            let x = 28+story.position()/Double(LastLight.length)*span
            ZStack(alignment:.topLeading) {
                Rectangle().fill(Lamp.rule).frame(width:span,height:2).offset(x:28,y:17)
                ForEach(Refuge.allCases) { site in
                    let seen = story.rescued.contains(site)
                    point(site.position,site.rawValue,seen ? "checkmark" : site.symbol,
                          lit:seen,selected:site == story.target)
                        .position(x:28+Double(site.position)*span/Double(LastLight.length),y:28)
                }
                point(LastLight.shelter,"北门避难所","house.fill",lit:true,selected:story.target == nil)
                    .position(x:28+Double(LastLight.shelter)*span/Double(LastLight.length),y:28)
                if story.walking {
                    Circle().fill(Lamp.flame).frame(width:7,height:7)
                        .overlay(Circle().stroke(Lamp.base,lineWidth:1))
                        .position(x:x,y:18).allowsHitTesting(false)
                }
            }
        }.frame(height:57).background(Lamp.strip)
    }

    func point(_ position: Int, _ title: String, _ icon: String, lit: Bool, selected: Bool) -> some View {
        Button {
            display.focus = display.focus == position ? nil : position
        } label: {
            VStack(spacing:4) {
                Image(systemName:icon)
                    .font(.system(size:11,weight:.semibold))
                    .foregroundStyle(selected ? Lamp.base : (lit ? Lamp.bud : Lamp.mist))
                    .frame(width:23,height:23)
                    .background(selected ? Lamp.flame : Lamp.base,in:Circle())
                    .overlay(Circle().stroke(display.focus == position ? Lamp.paper : (lit ? Lamp.bud : Lamp.rule),lineWidth:1))
                Text(title).font(.system(size:11,weight:.medium))
                    .foregroundStyle(selected ? Lamp.flame : Lamp.mist)
            }.frame(width:100,height:50).contentShape(Rectangle())
        }.buttonStyle(.plain).help("查看"+title+"，再次点击跟随队伍")
            .accessibilityLabel("查看"+title)
    }
}

private struct Dial: View {
    @ObservedObject var host: Host
    let story: LastLight
    var body: some View {
        HStack(spacing:18) {
            VStack(alignment:.leading,spacing:3) {
                Text(String(format:"%.1f",88.0+Double(story.dial)*0.02)+" MHz")
                    .font(.system(size:17,weight:.medium,design:.monospaced))
                    .foregroundStyle(story.inRange ? Lamp.bud : Lamp.flame)
                Text(story.inRange ? "保持信号…" : "拖动调频")
                    .font(.system(size:11)).foregroundStyle(Lamp.mist)
            }.frame(width:114,alignment:.leading)
            GeometryReader { area in
                let w = area.size.width
                let needle = Double(story.dial)/1_000*w
                let center = Double(story.frequency)/1_000*w
                let meter = story.inRange ? Lamp.bud : Lamp.flame
                Canvas { context, _ in
                    context.fill(Path(CGRect(x:center-0.036*w,y:0,width:0.072*w,height:32)),
                                 with:.color(meter.opacity(0.23)))
                    for i in 0...100 {
                        let x = Double(i)*w/100
                        let h = i%5 == 0 ? 9.0 : 4.0
                        let k = max(0,1-abs(center-x)/46)
                        let strength = h + k*(i%2 == 0 ? 18 : 9)
                        let shape = Path(CGRect(x:x,y:31-strength,width:i%5 == 0 ? 2 : 1,height:strength))
                        context.fill(shape,with:.color(k>0.5 ? meter : Lamp.mist.opacity(0.7)))
                    }
                    context.fill(Path(CGRect(x:needle-1,y:0,width:3,height:34)),with:.color(Lamp.paper))
                    context.fill(Path(CGRect(x:0,y:37,width:w*Double(story.tuned)/4,height:2)),with:.color(Lamp.bud))
                }
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance:0).onChanged { value in
                    let t = max(0,min(1,value.location.x/max(1,w)))
                    host.sendRadio(.tune(Int((1_000*t).rounded())))
                })
                .accessibilityLabel("电台调频，向"+(story.dial < story.frequency ? "右" : "左")+"找信号")
                .accessibilityValue(story.inRange ? "已对准" : "强度 \(Int(story.strength*100))%")
                .accessibilityAdjustableAction { direction in
                    let n = direction == .increment ? 25 : -25
                    host.sendRadio(.tune(min(1_000,max(0,story.dial+n))))
                }
            }.frame(height:40)
        }.padding(.horizontal,17).frame(height:56)
            .background(Lamp.panel,in:RoundedRectangle(cornerRadius:7))
    }
}

struct LastLightPage: View {
    @ObservedObject var host: Host
    let display: RelayScreen
    let story: LastLight
    var quick: Bool { story.hurrying }
    var waiting: String? {
        guard let count = story.waitTicks else { return nil }
        let scale = quick ? 20 : 5
        let seconds = (count+scale-1)/scale
        switch story.phase {
        case .incoming: return "\(seconds) 秒后集合"
        case .home: return "\(seconds) 秒后出发"
        case .searching: return "\(seconds) 秒后归队"
        case .outbound,.escort: return "还有 \(seconds) 秒"
        case .decision: return "\(seconds) 秒后自动点灯"
        case .dawn: return story.restoring ? "正在复明" : "\(seconds) 秒后开始重建"
        }
    }

    var body: some View {
        VStack(spacing:0) {
            EveningImage(display:display,story:story,day:host.world.day,epoch:host.world.epoch)
            RadioLine(display:display,story:story)
            VStack(alignment:.leading,spacing:0) {
                HStack(alignment:.center,spacing:10) {
                    Text(story.title).font(.system(size:19,weight:.semibold,design:.serif))
                    if story.paused || waiting != nil {
                        Text(story.paused ? "已暂停" : (waiting ?? "")).monospacedDigit().foregroundStyle(Lamp.flame)
                    }
                    Spacer()
                    if story.phase != .incoming && story.phase != .decision && story.phase != .dawn {
                        Button { host.sendRadio(.automatic) } label: {
                            Label("自动探路",systemImage:story.automatic ? "checkmark.circle.fill" : "circle")
                        }.buttonStyle(FlatButton(ink:story.automatic ? Lamp.bud : Lamp.mist,x:6))
                            .help("抵达避难所后自动去下一个地点")
                        Button { host.sendRadio(.speed) } label: {
                            Text(story.phase == .searching ? "1×" : (story.fast ? "4×" : "1×")).monospacedDigit().frame(width:23)
                        }.buttonStyle(FlatButton(ink:Lamp.paper,paper:Lamp.panel))
                            .help("切换行进速度，调频时自动恢复到 1×")
                    }
                    Button { host.sendRadio(.pause) } label: {
                        Label(story.paused ? "继续" : "暂停",systemImage:story.paused ? "play.fill" : "pause.fill")
                            .frame(width:48)
                    }.buttonStyle(FlatButton(ink:Lamp.paper,paper:Lamp.panel))
                }.frame(height:38)
                Text(story.detail).foregroundStyle(Lamp.mist).lineLimit(2)
                    .frame(maxWidth:.infinity,minHeight:32,alignment:.leading)
                Spacer(minLength:2)
                actions
                Spacer(minLength:2)
                Text(host.saveProblem.isEmpty ? note : host.saveProblem)
                    .font(.system(size:11)).foregroundStyle(host.saveProblem.isEmpty ? Lamp.mist : Lamp.flame)
                    .lineLimit(1).minimumScaleFactor(0.86)
            }.padding(.horizontal,26).padding(.vertical,12)
                .frame(width:854,height:181,alignment:.topLeading)
        }.frame(width:854,height:534)
            .font(.system(size:13)).background(Lamp.base).foregroundStyle(Lamp.paper)
            .environment(\.colorScheme,.dark)
            .onAppear { host.refreshRadio() }
    }

    private var note: String {
        if host.world.interruptedSearch != nil { return "听到北门呼叫，守夜人将带上原来的名单，继续上次未完成的搜救。" }
        if story.restoring { return "搜救已写入编年史。街灯亮起后，居民会回到自己的家。" }
        if story.phase == .dawn { return "带回的信物　"+(story.heard.isEmpty ? "未收听留言" : story.heard.map(\.gift).joined(separator:"　/　")) }
        if story.phase == .decision { return "天就要亮了。这次选择会留在第 \(host.world.epoch) 纪的河湾。" }
        let coast = story.origin?.prior.title ?? host.world.title
        let loss = coast == host.world.era.title ? coast : coast+" → "+host.world.era.title
        return "\(loss)　·　\(host.world.people.count) 位居民　·　\(story.caller) 领队　　关窗后，搜救继续在 Dock 上进行。"
    }

    @ViewBuilder private var actions: some View {
        switch story.phase {
        case .incoming:
            HStack(spacing:14) {
                HStack(spacing:3) {
                    ForEach(0..<48,id:\.self) { i in
                        let h = 3 + abs((i*17+9+story.age*2)%31-15)
                        RoundedRectangle(cornerRadius:1).fill(i < story.age ? Lamp.flame : Lamp.mist)
                            .frame(width:3,height:Double(h))
                    }
                }.accessibilityHidden(true)
                Spacer()
                Button { host.sendRadio(.answer) } label: {
                    option("回应求救",symbol:"antenna.radiowaves.left.and.right",detail:"前往北门避难所",lit:true)
                }.buttonStyle(.plain).frame(width:339)
            }.frame(height:50)
        case .searching:
            Dial(host:host,story:story)
        case .decision:
            HStack(spacing:10) {
                ForEach(SafeHaven.allCases) { route in
                    Button {
                        host.sendRadio(.finish(route))
                    } label: {
                        option(route.rawValue,symbol:route == .lights ? "lightbulb" : "ferry",
                               detail:route == .lights ? "住宅和车站获一日庇护" : "渡船送回全城口粮",lit:true)
                    }.buttonStyle(.plain)
                }
            }
        case .dawn:
            HStack(spacing:18) {
                Button { host.sendRadio(.rebuild) } label: {
                    option(story.restoring ? "重建中" : "开始重建",symbol:"sunrise",
                           detail:story.ending == .lights ? "为北门与住宅点灯" : "接收渡船的口粮",lit:!story.restoring)
                }.buttonStyle(.plain).disabled(story.restoring)
                FilmExportButton(export:host.filmExport,rescue:story,district:host.world)
            }
        default:
            HStack(spacing:10) {
                ForEach(Refuge.allCases) { site in
                    let saved = story.rescued.contains(site)
                    let active = story.target == site
                    let ready = !saved && story.phase == .home
                    Button {
                        if ready { host.sendRadio(.depart(site)) }
                        else { display.focus = display.focus == site.position ? nil : site.position }
                    } label: {
                        option(site.rawValue,symbol:saved ? "checkmark.circle" : site.symbol,
                               detail:saved ? "已接回" : active ? (story.phase == .escort ? "返程" : "在路上") :
                                (ready ? "去接 \(site.group) 人" : "\(site.group) 人等候"),lit:ready || active)
                    }.buttonStyle(.plain).help(ready ? "前往"+site.rawValue : "查看"+site.rawValue)
                }
            }
        }
    }

    func option(_ title: String, symbol: String, detail: String, lit: Bool) -> some View {
        HStack(spacing:10) {
            Image(systemName:symbol).font(.system(size:16)).foregroundStyle(lit ? Lamp.flame : Lamp.bud)
            Text(title).font(.system(size:14,weight:.semibold))
            Spacer()
            Text(detail).foregroundStyle(lit ? Lamp.flame : Lamp.mist).font(.system(size:12))
        }.padding(.horizontal,16).frame(maxWidth:.infinity).frame(height:49)
            .background(Lamp.panel,in:RoundedRectangle(cornerRadius:6))
            .overlay(RoundedRectangle(cornerRadius:6).stroke(lit ? Lamp.flame.opacity(0.4) : Lamp.rule,lineWidth:1))
            .contentShape(Rectangle())
    }
}
