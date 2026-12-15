import SwiftUI
import WorldCore
import PixelArt

/// The reader chose a specific edition. Keep that edition on screen even
/// as the live journal gains entries or a new household moves in.
struct Screening {
    let archive: World
    let program: [RiverStory]
    let story: RiverStory
    let epochs: [Int]
    var index = 0
    var rolling = false
    var page: RiverStory.Page? {
        story.pages.indices.contains(index) ? story.pages[index] : nil
    }

    init(_ archive: World, act: RiverAct, epoch: Int? = nil) {
        self.archive = archive
        let list = RiverAct.allCases.map { RiverStory($0,in:archive,epoch:act == $0 ? epoch : nil) }
        program = list
        story = list[act.rawValue]
        epochs = Array(Set(archive.journal.compactMap { item -> Int? in
            switch act {
            case .rain: return item.kind == .route || item.kind == .origin || item.kind == .rebirth ||
                item.ceremony == .ribbon ? item.epoch : nil
            case .lightning: return item.cast?.spell == .bolt || item.project == .conductors ? item.epoch : nil
            case .stars: return nil
            }
        })).sorted(by:>)
    }
}

extension Host {
    func openScreening(_ act: RiverAct = .rain, epoch: Int? = nil) {
        disarm()
        choosePage(.journal)
        let edition = Screening(world,act:act,epoch:epoch)
        screening = edition
        if let page = edition.page {
            showEntry(page.entry)
        } else {
            previewStart = now
            previewWorld = world
            previewCamera = World.center(edition.story.tile)
            previewHour = sky.hour
            retelling = Retelling(illustration:world,center:previewCamera,hour:previewHour,entry:nil)
        }
    }

    func showPart(_ index: Int, play: Bool = false) {
        guard var show = screening,show.story.pages.indices.contains(index) else { return }
        show.index = index
        show.rolling = play
        screening = show
        showEntry(show.story.pages[index].entry)
    }

    func tickScreening() {
        guard section == .journal, let show = screening,show.rolling,
              let page = show.page,reel.cut == nil,memoryTime >= page.duration else { return }
        if show.index+1 < show.story.pages.count {
            showPart(show.index+1,play:true)
        } else {
            screening?.rolling = false
            pauseMemory(at:page.duration - MemoryReel.step)
        }
    }

    func leaveScreening() {
        if let entry = screening?.page?.entry,world.journal.contains(where:{ $0.id == entry.id }) {
            reveal(entry)
        } else {
            choosePage(.journal)
        }
    }
}

struct ScreeningPage: View {
    @ObservedObject var host: Host
    let show: Screening
    private var story: RiverStory { show.story }

    private var rail: some View {
        VStack(alignment:.leading,spacing:13) {
            Button { host.leaveScreening() } label: {
                Label("编年史",systemImage:"chevron.left")
            }.buttonStyle(FlatButton(ink:.script,x:1,y:5))
            Text("河湾三幕").font(.system(size:21,weight:.bold,design:.serif))
            Text("从你留下的记录里选出").footnoteStyle()
            VStack(spacing:6) {
                ForEach(show.program,id:\.act) { item in
                    let chosen = item.act == story.act
                    Button { host.openScreening(item.act) } label: {
                        HStack(spacing:9) {
                            PixelStamp(image:Raster.keepsake(item.act.mark).illuminated().image(),scale:1)
                                .frame(width:40,height:46)
                            VStack(alignment:.leading,spacing:6) {
                                Text(item.act.name).smallTitle()
                                let count = item.pages.count
                                Text(count > 0 ? "\(count) 个片段 · \(Int(item.duration.rounded())) 秒" : "还未开篇")
                                    .font(.system(size:11,weight:.medium)).foregroundStyle(chosen ? Color.script : Color.softPen)
                            }
                            Spacer(minLength:0)
                            if chosen { Image(systemName:"chevron.right").font(.system(size:10)).foregroundStyle(Color.script) }
                        }.padding(.horizontal,10).frame(height:65)
                            .background(chosen ? Color.paper : .clear,in:RoundedRectangle(cornerRadius:9))
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
            }.padding(.horizontal,-7)
            Spacer(minLength:0)
            if show.epochs.count > 1 {
                Menu {
                    ForEach(show.epochs,id:\.self) { age in
                        Button("第 \(age) 纪") { host.openScreening(story.act,epoch:age) }
                    }
                } label: {
                    Label(story.span + " · 换一纪",systemImage:"books.vertical").smallTitle()
                }.menuStyle(.borderlessButton)
            }
            Button { host.openScreening(story.act) } label: {
                Label("读入最新记录",systemImage:"arrow.clockwise")
            }.buttonStyle(FlatButton(ink:.script,paper:.paper,x:10,y:6))
                .help("放映时河湾照常生活。重新翻开，查看新发生的事")
            Text("日期和文字来自编年史。旧画面若已散失，会标明「时代复原」。")
                .font(.system(size:12)).foregroundStyle(Color.softPen).lineSpacing(3)
                .fixedSize(horizontal:false,vertical:true)
        }.padding(21).frame(width:235).background(Color.parchment)
    }

    private var transport: some View {
        HStack(spacing:10) {
            Text(story.act.name).font(.system(size:22,weight:.bold,design:.serif))
            Text(story.span).footnoteStyle()
            Spacer()
            FilmExportButton(export:host.filmExport,edition:show)
            if show.page != nil {
                Button {
                    if show.rolling { host.screening?.rolling = false }
                    else { host.showPart(0,play:true) }
                } label: {
                    Label(show.rolling ? "停止连放" : "从头连放",systemImage:show.rolling ? "stop.fill" : "play.fill")
                }.buttonStyle(FlatButton(ink:.paper,paper:.pen))
            }
        }
    }

    private var selector: some View {
        HStack(spacing:6) {
            ForEach(Array(story.pages.enumerated()),id:\.element.id) { index,part in
                let highlighted = index == show.index
                Button { host.showPart(index) } label: {
                    HStack(spacing:5) {
                        Text(String(format:"%02d",index+1)).font(.system(size:11,weight:.medium,design:.monospaced))
                        Image(systemName:part.entry.kind.symbol).font(.system(size:12))
                    }.foregroundStyle(highlighted ? Color.paper : Color.script)
                        .frame(maxWidth:.infinity).frame(height:29)
                        .background(highlighted ? Color.script : Color.parchment,in:RoundedRectangle(cornerRadius:6))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).help(part.heading)
                    .accessibilityLabel("第 \(index+1) 段，" + part.heading)
                    .accessibilityAddTraits(highlighted ? .isSelected : [])
            }
        }
    }

    @ViewBuilder private var details: some View {
        if let part = show.page {
            let e = part.entry
            let badge = "第 \(e.epoch) 纪 · 第 \(e.day) 日　/　" + show.archive.name(at:e)
            PreviewScene(host:host,badge:show.archive.captured(e) ? badge : "时代复原　·　" + badge,era:e.era)
            selector
            HStack(alignment:.firstTextBaseline) {
                Text(part.heading).font(.system(size:17,weight:.semibold,design:.serif))
                Spacer()
                Text(e.title).footnoteStyle().lineLimit(1)
            }
            Text(e.text).font(.system(size:14)).lineSpacing(4).lineLimit(4)
                .fixedSize(horizontal:false,vertical:true)
        } else {
            PreviewScene(host:host,badge:"此刻的河湾",era:show.archive.era)
            Text("等这件事发生").font(.system(size:19,weight:.semibold,design:.serif))
            Text(story.note).font(.system(size:15)).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
        }
    }

    var body: some View {
        HStack(spacing:0) {
            rail
            VStack(alignment:.leading,spacing:12) {
                transport
                details
                Spacer(minLength:0)
                Rectangle().fill(Color.rule).frame(height:1)
                HStack(spacing:18) {
                    if show.page != nil {
                        Text(story.note).footnoteStyle().lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer(minLength:0)
                    if let row = show.page?.entry, host.world.journal.contains(where:{ $0.id == row.id }) {
                        Button("看原记录") { host.reveal(row) }.buttonStyle(FlatButton(ink:.script,border:.rule))
                    } else {
                        Button("去河湾看看") {
                            host.choosePage(.watch)
                            host.frameTile(story.tile)
                        }.buttonStyle(FlatButton(ink:.paper,paper:.pen))
                    }
                }
            }.padding(24).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }
    }
}
