import SwiftUI
import WorldCore
import PixelArt

extension Host {
    func useFixture(_ era: Era, full: Bool = false) {
        guard options.lab else { return }
        clearFlight(settle:false)
        pendingImpact = nil
        driver = Driver()
        renewal = nil
        resetCues()
        clearHistorySelection()
        savedLaunch = false
        presentation = PresentationPositions()
        world = World.showcase(era,seed:world.seed,route:labRoute,population:full ? 48 : nil)
        timetable.trainSeconds = (Rail(era:era)?.drivingTime ?? 0)*0.21
        frameTile(era == .camp ? 7 : 14)
        objectWillChange.send()
    }
}

struct StudioPage: View {
    @ObservedObject var host: Host
    var body: some View {
        VStack(alignment:.leading,spacing:14) {
            VStack(spacing:0) {
                Lens(host:host).frame(height:148)
                Lens(host:host,map:true).frame(height:44).background(Color(hex:0x1e3a44))
            }.background(Color.stage)
            VStack(alignment:.leading,spacing:15) {
                HStack {
                    Text("开发试验场").font(.system(size:19,weight:.semibold))
                    Text("独立存档  /  \(String(host.world.seed))").footnoteStyle()
                    Spacer()
                    Text("\(host.world.people.count) 人　 \(host.frameRate) fps　 \(Int(RuntimeStats.memoryMB())) MiB").monospacedDigit()
                }
                HStack {
                    ForEach(Era.allCases) { era in
                        Button(era.title) { host.useFixture(era) }
                            .buttonStyle(FlatButton(ink:host.world.era == era ? .paper : .pen,
                                                    paper:host.world.era == era ? .script : .parchment))
                    }
                    Spacer()
                    Picker("路线",selection:$host.labRoute) {
                        Text("耕作").tag(Route.fields)
                        Text("换牧").tag(Route.pasture)
                    }.pickerStyle(.segmented).frame(width:146)
                    Button("48 人") { host.useFixture(host.world.era,full:true) }
                }
                HStack {
                    Text("固定天气").smallTitle()
                    ForEach(Weather.allCases,id:\.self) { type in
                        Button { host.prefs.weatherMode = .fixed; host.prefs.forcedWeather = type } label: {
                            Label(type.rawValue,systemImage:type.symbol)
                        }
                        .buttonStyle(FlatButton(ink:.script,paper:host.activeWeather == type ? .parchment : .clear))
                    }
                    Spacer()
                    Button("恢复模拟") { host.prefs.weatherMode = .simulation }
                }
                HStack {
                    Text("城心 \(host.clockText)").monospacedDigit()
                    Slider(value:Binding(get:{host.sky.hour},set:{t in
                        host.prefs.preview(hour:t)
                        host.sky = Light(hour:t)
                    }),in:0...23.99)
                    Picker("地面",selection:$host.prefs.band) {
                        ForEach([20,28,36],id:\.self) { n in Text("\(n) pt").tag(n) }
                    }.frame(width:225).pickerStyle(.segmented)
                }
                HStack {
                    Button("小雨") { host.cast(Cast(.rain,tile:14)) }
                    Button("北门落雷") { host.cast(Cast(.bolt,tile:14)) }
                    Button("小陨石") { host.cast(Cast(.meteor,tile:8)) }
                    Button("预演发射") {
                        host.useFixture(.orbital)
                        _ = host.play(.launch,manual:true)
                    }
                    Button("定位高铁") {
                        host.useFixture(.electric)
                        host.followTrain = true
                        host.choosePage(.watch)
                    }
                    Spacer()
                    Button("模拟 1 日") {
                        for _ in 0..<450 { host.world.step() }
                        host.objectWillChange.send()
                    }
                }
                HStack(spacing:16) {
                    Text("模拟感应").smallTitle()
                    Toggle("CPU 高负载",isOn:$host.labLoad)
                    Toggle("120 BPM",isOn:$host.labMusic)
                    Toggle("屋檐与阵风",isOn:$host.labRoof)
                    Spacer()
                    Button("清除") {
                        host.labLoad = false
                        host.labMusic = false
                        host.labRoof = false
                    }
                }.toggleStyle(.switch).controlSize(.small)
                Text("选雨天查看城心的遮雨效果。实验使用独立存档，不改动正式世界。").footnoteStyle()
            }.padding(.horizontal,24)
            Spacer()
        }.controlSize(.small)
    }
}
