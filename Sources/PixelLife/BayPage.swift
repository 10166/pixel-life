import AppKit
import SwiftUI
import WorldCore
import PixelArt

@MainActor
extension Host {
    @discardableResult
    func enterBay(_ destination: BayDestination) -> Bool {
        guard storeHealthy, !inactive else { return false }
        guard pendingImpact == nil && currentFlight == nil && targeting == nil else { return false }
        do {
            let current = archive(), catalog = bays, saves = library
            let (updated, file) = try writer.sync {
                try saves.switchTo(destination,index:catalog,current:current)
            }
            // No live state changes until both stores and the manifest commit.
            disarm()
            resetCues()
            world = file.world
            relayScreen.reset(at:world.listening?.elapsed ?? 0)
            audio.stopEffects()
            timetable = file.timetable
            writeSequence += 1
            saveProblem = ""
            retryRebirthAt = 0
            savedThrough = file.savedAt
            savedLaunch = file.savedLaunch
            driver = Driver()
            presentation = PresentationPositions()
            renewal = nil
            stardust = nil
            input = SceneInput()
            bays = updated
            bayLabel = ""
            baySeed = ""
            bayStyle = nil
            createFresh = false
            prefs = file.preferences
            lastSave = now
            lastFrame = now
            clearHistorySelection()
            confirmRollback = false
            legendID = 0
            legendEra = world.era
            frameTile(world.era == .camp ? world.economy.campTile : World.stationTile)
            if world.era == .camp && world.tick < 15 { scheduleBell(delay:3.5) }
            inspector?.title = "一寸文明 · " + updated.activeName
            choosePage(.watch)
            updateStatusIcon()
            lastToast = ""
            return true
        } catch {
            lastToast = "切换失败。\(error.localizedDescription)"
            objectWillChange.send()
            return false
        }
    }
}

/// Only one bay is live. Freeze the current instant before trying the other
/// path through a story. Restoring another bay never replays the missing days.
struct BayPage: View {
    @ObservedObject var host: Host
    private var fresh: Bool { host.createFresh }
    private var label: String { host.bayLabel }
    private var seed: String { host.baySeed }

    private var seedText: String { seed.trimmingCharacters(in:.whitespacesAndNewlines) }
    private var seedValid: Bool { !fresh || seedText.isEmpty || UInt64(seedText) != nil }
    private var busy: Bool { host.currentFlight != nil || host.pendingImpact != nil || !host.storeHealthy }
    private var message: String {
        if !host.storeHealthy { return "当前为只读模式，不能切换存档。" }
        if busy { return "天空中还有动静，请稍后再切换。" }
        if !seedValid { return "请输入 0 到 18446744073709551615 之间的整数。" }
        if host.lastToast.hasPrefix("切换失败") { return host.lastToast }
        if fresh, let n = UInt64(seedText) {
            let story = Legend.book[World(seed:n).localLegend]
            return "沿着\(World(seed:n).riverbank.rawValue)安家。六位居民将遇见《\(story.title)》。"
        }
        return fresh ? "六个人带着两只羊重新出发。相同种子拥有相同的开局。" :
            "保留此刻的原档，从相同的地貌和历史出发，试试另一种选择。"
    }

    private func enter() {
        guard seedValid && !busy else { return }
        if fresh {
            host.enterBay(.fresh(name:label,seed:UInt64(seedText) ?? UInt64.random(in:1...UInt64.max),homeland:host.bayStyle))
        } else {
            host.enterBay(.fork(name:label))
        }
    }

    @ViewBuilder
    private func row(_ item: BaySummary, active: Bool) -> some View {
        let landmark: [Structure] = [.tent, item.route == .pasture ? .woolDepot : .granary,
                                     .belfry,.archStation,.northStation,.airlock]
        HStack(spacing:12) {
            PixelStamp(image:landmark[item.era.rawValue].sprite(phase:3,homeland:item.homeland).illuminated().image(),scale:1.25)
                .frame(width:85,height:46)
            VStack(alignment:.leading,spacing:6) {
                HStack(spacing:8) {
                    Text(item.name).font(.system(size:14,weight:.semibold))
                        .lineLimit(1).truncationMode(.middle)
                    Text((item.homeland?.locality ?? "河湾")+" · "+item.title).font(.system(size:12,weight:.semibold))
                        .foregroundStyle(active ? Color.lagoon : Color.script).fixedSize()
                }
                Text("第 \(item.epoch) 纪 · 第 \(item.day) 日　\(item.population) 人　《\(Legend.book[item.legend].title)》")
                    .font(.system(size:12)).lineLimit(1)
                    .foregroundStyle(active ? Color.paper.opacity(0.82) : Color.softPen)
            }
            Spacer(minLength:4)
            if active {
                Text("当前").font(.system(size:12,weight:.semibold)).foregroundStyle(Color.lagoon)
            } else {
                Button("继续") { host.enterBay(.resume(item.id)) }
                    .buttonStyle(FlatButton(ink:.script,border:.rule)).disabled(busy)
            }
        }.foregroundStyle(active ? Color.paper : Color.pen)
            .padding(.vertical,10).padding(.leading,5).padding(.trailing,16)
            .background(active ? Color.stage : Color.parchment,in:RoundedRectangle(cornerRadius:10))
            .help("种子 \(String(item.seed))")
    }

    var body: some View {
        let current = host.bays.current(host.world)
        row(current,active:true)
        HStack(spacing:8) {
            Text("种子　\(String(current.seed))").footnoteStyle().textSelection(.enabled)
            Spacer()
            Button("显示存档…") { NSWorkspace.shared.activateFileViewerSelecting([host.store.url(.current)]) }
                .buttonStyle(.borderless).controlSize(.small)
            Button("立即保存") {
                if host.persist(sync:true) { host.lastToast = "已保存第 \(current.epoch) 纪，第 \(current.day) 日。" }
            }.buttonStyle(.borderless).controlSize(.small).disabled(!host.storeHealthy)
        }.padding(.vertical,11)
        if host.lastToast.hasPrefix("已保存") { Text(host.lastToast).footnoteStyle().padding(.bottom,8) }
        Rectangle().fill(Color.rule).frame(height:1)
        HStack {
            Text("另存一份").smallTitle()
            Spacer()
            Picker("起点",selection:$host.createFresh) {
                Text("从此刻分支").tag(false)
                Text("从头开始").tag(true)
            }.labelsHidden().pickerStyle(.segmented).frame(width:226)
        }.padding(.top,17)
        HStack(spacing:10) {
            TextField("存档名，可留空",text:$host.bayLabel)
                .onChange(of:label) { _, value in
                    if value.count>24 { host.bayLabel = String(value.prefix(24)) }
                    if host.lastToast.hasPrefix("切换失败") { host.lastToast = "" }
                }
            if fresh {
                TextField("种子，留空随机",text:$host.baySeed).frame(width:180)
            }
            Button(fresh ? "创建并进入" : "另存并进入",action:enter)
                .buttonStyle(FlatButton(ink:.paper,paper:.script))
                .disabled(!seedValid || busy).opacity(!seedValid || busy ? 0.48 : 1)
        }.textFieldStyle(.roundedBorder).padding(.top,12)
        if fresh {
            HStack {
                Text("地域风格").smallTitle()
                Spacer()
                Picker("新河湾的地域风格",selection:$host.bayStyle) {
                    Text("每纪轮换").tag(Homeland?.none)
                    ForEach(Homeland.allCases) { place in Text(place.locality).tag(Optional(place)) }
                }.labelsHidden().pickerStyle(.segmented).frame(width:344)
            }.padding(.top,12)
        }
        Text(message).font(.system(size:12))
            .foregroundStyle(!seedValid || busy || host.lastToast.hasPrefix("切换失败") ? Color.tangerine : Color.softPen)
            .padding(.top,9)
        HStack(spacing:9) {
            Text("其他存档").smallTitle()
            Text("切换前自动保存。各地独立保留风土、进度和风波频率。").footnoteStyle()
        }.padding(.top,24).padding(.bottom,11)
        if host.bays.others.isEmpty {
            HStack(spacing:12) {
                Image(systemName:"books.vertical").font(.system(size:20))
                Text("从同一场雨前分出两个存档，看看牧场和河湾各自的未来。")
                    .font(.system(size:12))
            }.foregroundStyle(Color.softPen).frame(maxWidth:.infinity,minHeight:64)
                .overlay(RoundedRectangle(cornerRadius:10).stroke(Color.rule,style:StrokeStyle(lineWidth:1,dash:[4,4])))
        } else {
            LazyVStack(spacing:8) {
                ForEach(host.bays.others.reversed()) { item in row(item,active:false) }
            }
        }
    }
}
