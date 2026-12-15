import AppKit
import PixelArt
import SwiftUI
import WorldCore

extension Host {
    func selectHomeland(_ choice: Homeland?) {
        guard world.listening == nil, pendingImpact == nil, world.disaster == nil, storeHealthy else { return }
        var next = archive()
        next.world.chooseHomeland(choice)
        guard save(next,sync:true) else { return }
        world = next.world
        if occasion?.ceremony == .homecoming { occasion = nil; input.ceremony = nil }
        renewal = nil
        objectWillChange.send()
    }

    func inviteNeighbours() {
        guard world.listening == nil, pendingImpact == nil, world.threat == nil, world.disaster == nil, storeHealthy else { return }
        var next = archive()
        guard let record = next.world.gatherAtHome() else { return }
        if next.world.nextID != world.nextID {
            guard save(next,sync:true) else { return }
            world = next.world
        }
        disarm()
        if section != .watch || !panelVisible { open(.watch) }
        frameTile(record.tile)
        occasion = (.homecoming,timetable.seconds,record.tile)
        input.ceremony = CeremonyFrame(.homecoming,age:0,tile:record.tile)
        lastToast = record.title
        if prefs.sound && !prefs.quiet { scheduleBell(delay:1.22) }
        objectWillChange.send()
    }

    func protectValley() {
        guard let warning = world.threat, !warning.sheltered, pendingImpact == nil else { return }
        disarm()
        if panelVisible && section == .watch { frameTile(warning.tile) }
        cast(Cast(warning.kind.remedy,tile:warning.tile))
        lastToast = "守住了"+world.tiles[warning.tile].name
        updateStatusIcon()
    }
}

struct HomelandPage: View {
    @ObservedObject var host: Host
    private var world: World { host.world }

    private func vignette(_ region: Homeland) -> some View {
        let selected = world.homeland == region
        return Button { host.selectHomeland(region) } label: {
            VStack(alignment:.leading,spacing:8) {
                ZStack {
                    Color.stage
                    PixelStamp(image:Self.portraits[region]!,scale:1.5)
                }.frame(height:78).clipShape(RoundedRectangle(cornerRadius:8))
                HStack {
                    Text(region.name).smallTitle()
                    Spacer()
                    Image(systemName:selected ? "checkmark.circle.fill" : "circle")
                        .foregroundStyle(selected ? Color.script : .softPen.opacity(0.5))
                }
                Text(region.signature).footnoteStyle().lineSpacing(3).fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:0)
            }.padding(11).frame(maxWidth:.infinity,minHeight:179,maxHeight:179,alignment:.topLeading)
                .background(selected ? Color(hex:0xe2efe4) : Color.parchment,in:RoundedRectangle(cornerRadius:12))
                .overlay(RoundedRectangle(cornerRadius:12).stroke(selected ? Color.script : Color.rule,lineWidth:1))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).help("固定为"+region.name+"风格")
    }

    private static let portraits = Dictionary(uniqueKeysWithValues:Homeland.allCases.map { region in
        var art = Raster(width:110,height:47)
        let main = Structure.gate.sprite(phase:3,homeland:region).illuminated()
        let house = Structure.hut.sprite(phase:2,homeland:region).illuminated()
        art.rect(0,4,110,2,0x478d83)
        art.rect(0,6,110,1,0x92c66e)
        art.stamp(house,x:-14,y:7)
        art.stamp(main,x:34,y:7)
        return (region,art.image())
    })

    var body: some View {
        HStack(alignment:.top,spacing:10) {
            ForEach(Homeland.allCases) { item in vignette(item) }
        }.disabled(world.listening != nil || world.disaster != nil || host.pendingImpact != nil || !host.storeHealthy)
            .padding(.bottom,6)
        PreferenceRow("每一纪换一种风土","第 \(world.epoch) 纪 · "+world.homeland.landmark(in:world.era)+"。点上方卡片可以固定风格。") {
            Toggle("每一纪换一种风土",isOn:Binding(get:{ world.fixedHomeland == nil },set:{ value in
                host.selectHomeland(value ? nil : world.homeland)
            })).disabled(world.listening != nil || world.disaster != nil || host.pendingImpact != nil || !host.storeHealthy)
        }
        PreferenceRow("随机事件",host.prefs.crises.description) {
            Picker("随机事件",selection:Binding(get:{ host.prefs.crises },set:{ host.prefs.crisisRate = $0 })) {
                ForEach(CrisisRate.allCases) { item in Text(item.rawValue).tag(item) }
            }.frame(width:135)
        }
        if let threat = world.threat {
            CrisisRow(host:host,threat:threat).padding(.top,12)
        } else if world.listening != nil {
            Text("北门正在搜救。待居民回到各自的住处后，就可以换风土、办庆典。")
                .footnoteStyle().padding(.top,12)
        } else {
            Text("到河湾近景点「"+world.homeland.gathering+"」，和居民一起过节。\n收到预警时，可从小屋菜单或近景守护河岸。风波会损坏设施、让文明倒退一两代，偶尔也会开启新纪。旧手稿能加快重建，入轨的卫星仍会经过。")
                .footnoteStyle().lineSpacing(4).fixedSize(horizontal:false,vertical:true).padding(.top,12)
            Text("编年史里的「灾前存档」分别保留上次随机灾变和陨星撞击前的进度。")
                .footnoteStyle().lineSpacing(3).padding(.top,7)
        }
    }
}

struct CrisisRow: View {
    @ObservedObject var host: Host
    let threat: Threat
    var body: some View {
        HStack(spacing:12) {
            VStack(alignment:.leading,spacing:5) {
                HStack(spacing:6) {
                    Image(systemName:threat.kind.symbol)
                    Text(threat.kind.rawValue+" · "+host.world.tiles[threat.tile].name)
                        .lineLimit(1)
                    if !threat.sheltered {
                        let rate = min(1,host.prefs.pace.multiplier(host.world))
                        Text(host.prefs.pause ? "已暂停" : "\(Int(ceil(Double(host.world.warningTicks)/(5*rate)))) 秒")
                            .monospacedDigit()
                    }
                }.font(.system(size:13,weight:.semibold)).foregroundStyle(threat.sheltered ? Color.script : .tangerine)
                Text(threat.sheltered ? "河岸已经受到保护。" :
                     (host.world.nightWarning ? "若未及时庇护，全城将停电，北门会发出求救信号。" : threat.kind.sign))
                    .lineLimit(2).footnoteStyle().lineSpacing(2)
            }
            Spacer(minLength:0)
            if !threat.sheltered {
                Button(threat.kind.remedy.rawValue+"救援") { host.protectValley() }
                    .buttonStyle(FlatButton(ink:.paper,paper:.script)).fixedSize()
            }
        }
    }
}
