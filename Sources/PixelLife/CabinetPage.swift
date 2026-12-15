import SwiftUI
import WorldCore
import PixelArt

@MainActor
extension Host {
    func browseKeepsakes(_ item: Keepsake? = nil) {
        reel.reset()
        lensAim = nil
        momentary = nil
        readingMeeting = nil
        section = .legends
        previewWorld = nil
        retelling = nil
        cabinetItem = item ?? world.collection.last?.id ?? .copper
    }

    func readOrigin(of item: Keepsake) {
        if let chapter = world.chapter(of:item) {
            readChapter(chapter)
        } else if let tale = item.tale {
            storyEpoch = nil
            legendID = tale.id
            legendEra = world.find(item)?.relic.era ?? .camp
            previewStoryBranch = false
            choosePage(.legends)
        }
    }
}

/// This is a catalogue, not an inventory. Browsing even the last page never
/// advances the world, grants a benefit or marks anything as discovered.
struct CabinetPage: View {
    @ObservedObject var host: Host
    let item: Keepsake
    var world: World { host.world }
    var find: Find? { world.find(item) }
    var event: Entry? {
        guard let find else { return nil }
        return world.journal.first { $0.id == find.event }
    }
    private var source: String {
        if let story = item.tale { return "《" + story.title + "》" }
        return item.origin?.title(for:find?.relic.route ?? world.route) ?? ""
    }
    private var clue: String {
        if let find {
            let same = world.relic == find.relic && world.disaster == nil
            if same && world.era < .steam {
                return "工匠还在研究它。每四日，工坊就能多积累一份工时，直到蒸汽时代。"
            }
            if let chapter = world.chapter(of:item) {
                return "在第 \(chapter.epoch) 纪的第 \(chapter.day) 日，居民们最后一次讲起了这段往事。"
            }
            return "曾经的遗址在\(find.place)。换了几代人，孩子们仍会照着图录临摹它的样子。"
        }
        if let era = item.origin {
            return era == .camp ? "最初的营地留下了羊铃的一角。新居民重回河岸时，才有机会在草丛里找到它。" :
                "若文明在\(era.title(for:world.route))结束，下一纪的新居民有机会从旧址上找到它。"
        }
        if world.localLegend == item.tale?.id {
            return "这一纪正在讲这个故事。庇护一片陆地，若新纪元在守护中来临，这件旧物会留在原地。"
        }
        return "在讲述\(source)的纪元里，一片受到庇护的陆地能为下一纪保留这件旧物。"
    }

    private func chooser(_ piece: Keepsake) -> some View {
        let chosen = piece == item, found = world.find(piece) != nil
        return Button { host.cabinetItem = piece } label: {
            VStack(spacing:1) {
                PixelStamp(image:Raster.keepsake(piece).image(),scale:1)
                    .saturation(found || chosen ? 1 : 0.42)
                    .opacity(found || chosen ? 1 : 0.72)
                HStack(spacing:3) {
                    if found { Image(systemName:"checkmark").font(.system(size:9,weight:.bold)) }
                    Text(String(format:"%02d",piece.rawValue+1)).font(.system(size:10,weight:.medium,design:.monospaced))
                }.foregroundStyle(found || chosen ? Color.gold : Color.lagoon)
            }
            .frame(width:57,height:69)
            .background(chosen ? Color(hex:0x28545b) : .stage,in:RoundedRectangle(cornerRadius:8))
            .overlay(RoundedRectangle(cornerRadius:8).strokeBorder(chosen ? Color.gold : .clear,lineWidth:2))
            .contentShape(Rectangle())
        }.buttonStyle(.plain)
            .help(piece.name + (found ? "　·　已寻回" : "　·　预览"))
            .accessibilityLabel(piece.name)
            .accessibilityValue(found ? "已寻回" : "尚未寻回")
            .accessibilityAddTraits(chosen ? .isSelected : [])
    }

    private func shelf(_ items: ArraySlice<Keepsake>) -> some View {
        HStack(spacing:8) {
            ForEach(items) { piece in chooser(piece) }
            if items.count == 5 {
                Image(systemName:"sparkles").foregroundStyle(Color.script.opacity(0.46))
                    .frame(width:57,height:69)
                    .accessibilityHidden(true)
            }
        }
    }

    private var shelves: some View {
        let items = Keepsake.allCases
        return VStack(alignment:.leading,spacing:12) {
            HStack {
                Text("旧物图录").font(.system(size:22,weight:.bold,design:.serif))
                Spacer()
                Button { host.choosePage(.legends) } label: {
                    Label("回到故事书",systemImage:"chevron.left")
                }.buttonStyle(FlatButton(ink:.script,paper:.paper))
            }
            HStack {
                Text("已寻回 \(world.collection.count) / \(items.count)").font(.system(size:12,weight:.medium)).foregroundStyle(Color.script)
                Spacer()
                Text("点选旧物查看来历").footnoteStyle()
            }
            Divider()
            Text("岁月留下的痕迹").smallTitle().padding(.top,3)
            shelf(items.prefix(6))
            Text("故事里的信物").smallTitle().padding(.top,12)
            shelf(items[6..<12])
            shelf(items.suffix(5))
            Spacer(minLength:0)
            Text("每个新纪元只能寻回一件旧物，图录会记住最近一次发现的地点。")
                .footnoteStyle().lineSpacing(3).fixedSize(horizontal:false,vertical:true)
        }.padding(.vertical,25).padding(.horizontal,27).frame(width:436)
            .frame(maxHeight:.infinity,alignment:.topLeading).background(Color.parchment)
    }

    private var actions: some View {
        HStack(spacing:8) {
            if item.tale != nil {
                Button("读原故事") { host.readOrigin(of:item) }
                    .buttonStyle(FlatButton(ink:.script,paper:.parchment))
            }
            if let event {
                Button("发现那天") { host.reveal(event) }
                    .buttonStyle(FlatButton(ink:.script,paper:.parchment))
            }
            Spacer(minLength:0)
            if let find {
                Button("回到此地") { host.frameTile(find.relic.tile); host.choosePage(.watch) }
                    .buttonStyle(FlatButton(ink:.paper,paper:.pen))
            } else {
                Button("导出明信片") { host.exportPostcard() }
                    .buttonStyle(FlatButton(ink:.script,border:.rule))
            }
        }
    }
    var body: some View {
        HStack(spacing:0) {
            shelves
            VStack(alignment:.leading,spacing:13) {
                PixelStamp(image:Raster.vitrine(item,recovered:find != nil).image(),scale:2)
                    .clipShape(RoundedRectangle(cornerRadius:12))
                HStack {
                    Text(item.name).font(.system(size:22,weight:.bold,design:.serif))
                    Spacer()
                    Text("№ " + String(format:"%02d",item.rawValue+1))
                        .font(.system(size:12,weight:.medium,design:.monospaced)).foregroundStyle(Color.softPen)
                }
                HStack {
                    if let find {
                        Label("第 \(find.relic.epoch+1) 纪　·　" + find.place,systemImage:"checkmark.seal.fill")
                            .lineLimit(1)
                    } else {
                        Label("图录预览",systemImage:"eye")
                    }
                    Spacer(minLength:4)
                    Text(source).lineLimit(1)
                }.font(.system(size:12,weight:.medium)).foregroundStyle(Color.script)
                Text(item.trace).font(.system(size:15)).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
                Divider()
                Text(clue).font(.system(size:13)).lineSpacing(4).foregroundStyle(Color.softPen)
                    .fixedSize(horizontal:false,vertical:true)
                Spacer(minLength:0)
                actions
            }.frame(width:360).padding(.vertical,25).frame(maxWidth:.infinity,maxHeight:.infinity)
        }
    }
}
