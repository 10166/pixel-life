import AppKit
import SwiftUI
import WorldCore

struct PreferenceRow<Accessory: View>: View {
    let title: String
    var hint: String?
    @ViewBuilder let accessory: () -> Accessory
    init(_ title: String, _ hint: String? = nil, @ViewBuilder accessory: @escaping () -> Accessory) {
        self.title = title
        self.hint = hint
        self.accessory = accessory
    }
    var body: some View {
        HStack(spacing:24) {
            VStack(alignment:.leading,spacing:5) {
                Text(title).smallTitle()
                if let hint { Text(hint).footnoteStyle().lineSpacing(3).fixedSize(horizontal:false,vertical:true) }
            }
            Spacer(minLength:0)
            accessory()
                .labelsHidden()
                .controlSize(.small)
        }.frame(minHeight:41).padding(.vertical,6)
        Rectangle().fill(Color.rule).frame(height:1)
    }
}

extension Host {
    @available(macOS 14.2,*)
    func confirmSystemRhythm() {
        guard !inactive, !prefs.quiet, !audio.rhythm.engaged, let inspector else { return }
        let alert = NSAlert()
        alert.messageText = "让居民跟随系统声音起舞？"
        alert.informativeText = "Mac 播放的所有声音都可能参与，包括视频、通知和通话。只计算短时响度，不保存或上传音频，不使用麦克风。\n\n你可以从菜单栏随时关闭。锁屏、切换输出设备或进入「工作中」后，需要手动重新开启。"
        alert.addButton(withTitle:"取消")
        alert.addButton(withTitle:"仅本次开启")
        alert.beginSheetModal(for:inspector) { [weak self] response in
            guard let self, response == .alertSecondButtonReturn, !self.inactive, !self.prefs.quiet,
                  !self.audio.rhythm.engaged else { return }
            self.audio.startRhythm(SystemRhythm())
        }
    }
}

struct SettingsPage: View {
    @ObservedObject var host: Host
    let pages = ["桌面与显示","时间与天气","施法与声音","系统感应","河湾存档","关于与更新","漫游手册","风土与变迁"]
    let icons = ["display","sun.horizon","wand.and.stars","waveform.path.ecg","books.vertical","info.circle","questionmark.circle","mountain.2"]
    var body: some View {
        HStack(spacing:0) {
            VStack(spacing:6) {
                ForEach([0,7,1,2,3,4,5,6],id:\.self) { i in
                    Button { host.preferencesPage = i } label: {
                        HStack(spacing:10) {
                            Image(systemName:icons[i]).frame(width:18)
                            Text(pages[i])
                            Spacer()
                        }.padding(.vertical,11).padding(.horizontal,14)
                            .foregroundStyle(host.preferencesPage == i ? Color.script : Color.softPen)
                            .background(host.preferencesPage == i ? Color.paper : .clear,in:RoundedRectangle(cornerRadius:9))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Spacer()
                Text("一寸文明　·　Pixel Life\nmacOS　/　\(host.updates.version)").footnoteStyle().lineSpacing(5)
                    .frame(maxWidth:.infinity,alignment:.leading).padding(.leading,13)
            }.padding(15).frame(width:190).background(Color.parchment)
            ScrollView {
                VStack(alignment:.leading,spacing:0) {
                    Text(pages[host.preferencesPage])
                        .font(.system(size:20,weight:.semibold,design:.serif)).padding(.bottom,16)
                    if !host.saveProblem.isEmpty {
                        HStack(spacing:12) {
                            Text(host.saveProblem).foregroundStyle(Color.tangerine).fixedSize(horizontal:false,vertical:true)
                            Spacer()
                            Button("重新保存") {
                                if host.persist(sync:true) { host.retryRebirthAt = 0 }
                            }
                        }.padding(.bottom,12)
                    }
                    if !host.caution.isEmpty {
                        Text(host.caution).foregroundStyle(Color.tangerine).padding(.bottom,12)
                    }
                    switch host.preferencesPage {
                    case 0: display
                    case 1: times
                    case 2: controls
                    case 3: sensors
                    case 4: BayPage(host:host)
                    case 6: Handbook(host:host)
                    case 7: HomelandPage(host:host)
                    default: about
                    }
                }.padding(.horizontal,28).padding(.vertical,24)
            }.id(host.preferencesPage).frame(maxWidth:.infinity,maxHeight:.infinity)
        }.toggleStyle(.switch)
    }

    @ViewBuilder var display: some View {
        PreferenceRow("显示器","拔出副屏后自动迁回主屏。") {
            Picker("显示器",selection:Binding(get:{host.layout.id},set:{host.prefs.displayID = $0})) {
                ForEach(NSScreen.screens,id:\.displayID) { s in Text(s.localizedName).tag(s.displayID) }
            }.frame(width:184)
        }
        PreferenceRow("地面高度","越繁荣的城市，会沿水平方向扩建。") {
            Picker("高度",selection:$host.prefs.band) {
                Text("20 pt").tag(20)
                Text("28 pt").tag(28)
                Text("36 pt").tag(36)
            }.pickerStyle(.segmented).frame(width:204)
        }
        PreferenceRow("地面位置","随底部 Dock 收放，两端避开圆角。") {
            Picker("地面位置",selection:Binding(get:{ host.prefs.screenWidth ?? false },set:{ host.prefs.screenWidth = $0 })) {
                Text("跟随 Dock").tag(false)
                Text("沿屏幕").tag(true)
            }.pickerStyle(.segmented).frame(width:204)
        }
        PreferenceRow("居中宽度",host.layout.restingOnDock ? "按 Dock 宽度调整。" : "按屏幕可用宽度调整。") {
            Slider(value:Binding(get:{ host.prefs.width },set:{ host.prefs.width = ($0*100).rounded()/100 }),in:0.25...1).tint(.script).frame(width:170)
            Text("\(Int((host.prefs.width*100).rounded()))%").monospacedDigit().frame(width:44)
        }
        PreferenceRow("不透明度") {
            Slider(value:Binding(get:{ host.prefs.opacity },set:{ host.prefs.opacity = ($0*100).rounded()/100 }),in:0.2...1).tint(.script).frame(width:170)
            Text("\(Int((host.prefs.opacity*100).rounded()))%").monospacedDigit().frame(width:44)
        }
        PreferenceRow("增强轮廓","适合花纹较多的壁纸。只调整物体内侧一像素，不读取桌面。") {
            Toggle("增强轮廓",isOn:Binding(get:{ host.emphasizeEdges },set:{ host.prefs.emphasizeEdges = $0 }))
        }
        PreferenceRow("上下微调","0 pt 自动贴合。负值让地面再低一点。") {
            Stepper(value:$host.prefs.baseline,in:-10...240,step:1) { EmptyView() }
            Text("\(Int(host.prefs.baseline)) pt").monospacedDigit().frame(width:48)
            Button("试放") { host.inspector?.orderOut(nil); host.showTrial() }
            Button("贴合 Dock") { host.fitDock() }
        }
        PreferenceRow("只在桌面空处显示","普通窗口能遮住它下方的河岸，空处仍然可见。") {
            Toggle("只在桌面空处显示",isOn:$host.prefs.desktopOnly)
        }
        PreferenceRow("日月","隐藏日月仍然保留各地的晨昏。") {
            HStack(spacing:12) {
                Toggle("太阳",isOn:$host.prefs.sun).labelsHidden()
                Image(systemName:"sun.max")
                Toggle("月亮",isOn:$host.prefs.moon).labelsHidden()
                Image(systemName:"moon")
            }
        }
    }

    @ViewBuilder var times: some View {
        PreferenceRow("文明速度","1× 每 90 秒过一天，0.5× 每 3 分钟过一天。十分钟漫游会加速到首次升空。") {
            Picker("文明速度",selection:$host.prefs.pace) {
                ForEach(Pace.allCases) { pace in Text(pace.rawValue).tag(pace) }
            }.frame(width:154)
        }
        PreferenceRow("昼夜","不影响文明进度。城市模式会请求所选城市的日出日落。") {
            Picker("昼夜",selection:Binding(get:{host.prefs.clock},set:{ clock in
                if clock == .still { host.prefs.preview(hour:host.sky.hour) }
                else { host.prefs.clock = clock }
            })) {
                ForEach(SkyClock.allCases,id:\.self) { mode in Text(mode.rawValue).tag(mode) }
            }.frame(width:154)
        }
        if host.prefs.clock == .still {
            PreferenceRow("城心时刻") {
                Slider(value:$host.prefs.fixedHour,in:0...23.99).frame(width:167)
                Text(host.clockText).monospacedDigit()
            }
        }
        PreferenceRow("天气","默认离线模拟。城市天气每 20 分钟刷新，无需定位。") {
            Picker("天气",selection:$host.prefs.weatherMode) {
                ForEach(WeatherMode.allCases,id:\.self) { m in Text(m.rawValue).tag(m) }
            }.frame(width:154)
        }
        if host.prefs.weatherMode == .fixed {
            PreferenceRow("固定天气") {
                Picker("天气",selection:$host.prefs.forcedWeather) {
                    ForEach(Weather.allCases,id:\.self) { weather in Text(weather.rawValue).tag(weather) }
                }.pickerStyle(.segmented).frame(width:280)
            }
        }
        if host.prefs.weatherMode == .city || host.prefs.clock == .solar {
            PreferenceRow("同步城市",host.environment?.status ?? "正在连接…") {
                Picker("同步城市",selection:$host.prefs.city) {
                    ForEach(Town.list) { city in Text(city.id).tag(city.id) }
                }.frame(width:154)
            }
            HStack {
                Link("Weather data by Open-Meteo",destination:URL(string:"https://open-meteo.com/")!)
                Link("CC BY 4.0",destination:URL(string:"https://creativecommons.org/licenses/by/4.0/")!)
            }.font(.caption).padding(.top,15)
            Text("仅取城市近似天气，在游戏中转换为像素表现。超过两小时无法刷新时回到模拟天气，日出日落缺失时跟随本机时间。")
                .footnoteStyle().lineSpacing(3).padding(.top,10)
        }
        PreferenceRow("离线发展","最多结算两小时的标准进度。第一次发射会等你回来。") {
            Toggle("离线发展",isOn:$host.prefs.offline)
        }
    }

    @ViewBuilder var controls: some View {
        PreferenceRow("施法快捷键","开启后点按落雷，横扫降雨，再按一次取消。") {
            Picker("快捷键",selection:$host.prefs.hotKey) {
                ForEach(Shortcuts.labels.indices,id:\.self) { i in Text(Shortcuts.labels[i]).tag(i) }
            }.frame(width:135)
        }
        PreferenceRow("连续施法","陨星始终需要单独选中。Esc 或右键结束施法。") {
            Toggle("连续施法",isOn:$host.prefs.continuous)
        }
        PreferenceRow("越界特效",host.reduced ? "系统已开启减少动态效果，当前只显示地面结果。" : "仅发射、落雷和陨星可以短暂越过地面。") {
            Picker("越界特效",selection:$host.prefs.effects) {
                ForEach(SpectaclePolicy.allCases,id:\.self) { p in Text(p.rawValue).tag(p) }
            }.frame(width:135)
        }
        PreferenceRow("文明声音","铜铃、城钟、汽笛、北门报站和卫星问候。") {
            Toggle("声音",isOn:$host.prefs.sound)
        }
        PreferenceRow("工作中","关闭音效和大动作，模拟继续运行。") {
            Toggle("工作中",isOn:$host.prefs.quiet)
        }
        Text("按住 ⌥ 从地面拖出，可画圈聚雨、画折线落雷或画拱形庇护。没有识别出的手势不会改变世界。")
            .footnoteStyle().lineSpacing(5).padding(.top,16)
    }

    @ViewBuilder var sensors: some View {
        PreferenceRow("跟随 CPU 负载","只读取系统总负载，连续繁忙时增强火光或设备指示灯。") {
            Toggle("负载",isOn:$host.prefs.senseLoad)
        }
        PreferenceRow("窗口挡雨","仅使用普通窗口的矩形，雨滴避开被遮住的地面。") {
            Toggle("窗口挡雨",isOn:$host.prefs.senseWindows)
        }
        PreferenceRow("节能模式联动","系统开启低电量模式时降低帧率，设备过热时始终减负。") {
            Toggle("节能模式联动",isOn:$host.prefs.energyAware)
        }
        PreferenceRow("本地音乐",host.audio.isPlaying ? host.audio.title : "播放一个音频文件，居民会跟着节拍跳舞。") {
            if host.audio.isPlaying {
                Button("停止播放") { host.audio.stopMusic(); host.objectWillChange.send() }
            } else {
                Button("选择并播放…") {
                    do { try host.audio.chooseMusic() }
                    catch { host.caution = "无法播放这首曲目。\(error.localizedDescription)" }
                }.disabled(host.prefs.quiet || host.audio.rhythm.engaged)
            }
        }
        if #available(macOS 14.2,*) {
            PreferenceRow("系统节拍",host.audio.rhythm.message) {
                if host.audio.rhythm.engaged {
                    Button(host.audio.rhythm == .requesting ? "取消连接" : "停止联动") {
                        host.audio.stopRhythm()
                    }
                } else {
                    Button("开启…") { host.confirmSystemRhythm() }
                        .disabled(host.prefs.quiet || host.audio.isPlaying)
                }
            }
        }
        if host.prefs.quiet { Text("工作中已关闭音乐。").footnoteStyle().padding(.vertical,12) }
    }

    @ViewBuilder var about: some View {
        UpdatePane(host:host,updates:host.updates)
        Text("每分钟及重大事件后自动保存。每份河湾存档都有独立的上一版与灾前快照。")
            .footnoteStyle().padding(.bottom,16)
        PreferenceRow("导出纪元明信片","保存此刻的地貌、人物和记忆为一张 PNG。") {
            Button("导出…") { host.exportPostcard() }
        }
        VStack(alignment:.leading,spacing:13) {
            Text("一寸文明 · Pixel Life").font(.system(size:18,weight:.bold,design:.serif))
            Text("六个人带着两只羊走到河边。许多年后，北门站的末班车、划过屋顶的卫星，还记得第一枚羊铃的声音。")
                .lineSpacing(5)
            Text("24 块土地　/　6 个时代　/　12 段记忆").footnoteStyle()
        }.padding(.top,22)
    }
}
