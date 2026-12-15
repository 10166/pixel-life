import SwiftUI
import WorldCore
import PixelArt

struct PreviewScene: View {
    @ObservedObject var host: Host
    var badge: String
    var era: Era
    var body: some View {
        let past = era.title(for:host.previewWorld?.route)
        let canCompare = host.section == .journal && host.album == nil && host.screening == nil
        let split = canCompare && host.comparing
        ZStack(alignment:.topLeading) {
            Color.stage
            Lens(host:host).allowsHitTesting(false)
            if split {
                CutControl(divider:host.timeDivider).padding(.top,42)
            }
            MemoryControls(host:host,reel:host.reel,badge:badge,era:past,canCompare:canCompare,split:split)
                .padding(.horizontal,16).padding(.top,9)
        }
        .clipShape(RoundedRectangle(cornerRadius:12))
        .frame(height:178)
    }
}

struct JournalPage: View {
    @ObservedObject var host: Host
    private var entries: [Entry] {
        let query = host.journalQuery.trimmingCharacters(in:.whitespacesAndNewlines)
        return host.world.journal.reversed().filter { item in
            if let tile = host.journalTile, item.tile != tile { return false }
            let match = switch host.journalFilter {
            case 1: item.kind.important
            case 2: item.calamity != nil || item.kind == .crisis || item.kind == .miracle || item.kind == .extinction || item.kind == .impact || item.kind == .tradition
            case 3: item.radio != nil || item.ceremony == .homecoming || item.kind == .story || item.kind == .discovery || item.kind == .signal
            default: true
            }
            if !match || query.isEmpty { return match }
            let region = item.homeland ?? Homeland.chosen(seed:host.world.seed,epoch:item.epoch)
            let terms = [item.title,item.text,region.name,item.era.title(for:item.route),host.world.name(at:item),
                         host.world.tiles[item.tile].name,"第\(item.epoch)纪","第\(item.day)日"]
            return terms.joined(separator:" ").localizedCaseInsensitiveContains(query)
        }
    }

    private func row(_ e: Entry) -> some View {
        Button { host.showEntry(e) } label: {
            HStack(spacing:11) {
                Image(systemName:e.kind.symbol).frame(width:18)
                    .foregroundStyle(e.kind == .extinction || e.kind == .crisis ? Color.tangerine : .script)
                VStack(alignment:.leading,spacing:5) {
                    Text(e.title).smallTitle().lineLimit(1)
                    Text("第 \(e.epoch) 纪  ·  第 \(e.day) 日  ·  " + host.world.name(at:e))
                        .footnoteStyle().lineLimit(1)
                }
                Spacer(minLength:0)
            }
            .padding(.horizontal,13).frame(height:59)
            .background(host.journalID == e.id ? Color.paper : Color.clear,in:RoundedRectangle(cornerRadius:9))
            .contentShape(Rectangle())
        }.buttonStyle(.plain).id(e.id)
    }

    private var filters: some View {
        VStack(spacing:12) {
            HStack(spacing:8) {
                Image(systemName:"magnifyingglass").foregroundStyle(Color.softPen)
                TextField("按地名、人物或往事查找",text:$host.journalQuery).textFieldStyle(.plain)
                if !host.journalQuery.isEmpty {
                    Button { host.journalQuery = "" } label: { Image(systemName:"xmark.circle.fill") }
                        .buttonStyle(.plain).accessibilityLabel("清除搜索")
                }
            }.padding(9).background(Color.paper,in:RoundedRectangle(cornerRadius:7))
            Button { host.openScreening() } label: {
                HStack(spacing:7) {
                    Image(systemName:"film")
                    Text("河湾三幕").smallTitle()
                    Spacer()
                    Text("连放往事").font(.system(size:11))
                    Image(systemName:"chevron.right").font(.system(size:10))
                }
            }.buttonStyle(FlatButton(ink:.script,paper:.script.opacity(0.08),x:11,y:7))
            .help("第一场雨、第一束电、第二次仰望")
            Picker("筛选",selection:$host.journalFilter) {
                Text("全部").tag(0)
                Text("大事").tag(1)
                Text("神迹").tag(2)
                Text("故事").tag(3)
            }.pickerStyle(.segmented).labelsHidden()
            if let tile = host.journalTile {
                Button { host.journalTile = nil } label: {
                    HStack {
                        Label(host.world.tiles[tile].name + "的往事",systemImage:"mappin.and.ellipse")
                        Spacer()
                        Image(systemName:"xmark.circle.fill")
                    }
                }.buttonStyle(FlatButton(ink:.script,paper:.script.opacity(0.08)))
                    .help("取消地点筛选")
            }
        }.padding(.horizontal,15).padding(.top,15)
    }

    private func list(_ matches: [Entry]) -> some View {
        VStack(spacing:12) {
            filters
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing:4) {
                        if matches.isEmpty {
                            Text("没有找到这段往事").footnoteStyle().padding(.top,32)
                            Button("查看全部记录") {
                                host.journalFilter = 0
                                host.journalQuery = ""
                                host.journalTile = nil
                            }.buttonStyle(FlatButton(ink:.script))
                        }
                        ForEach(matches) { e in row(e) }
                    }.padding(.horizontal,10)
                }
                .onChange(of:matches.map(\.id),initial:true) { _, ids in
                    // SwiftUI can deliver the outgoing list's final diff after
                    // another page or a family portrait has claimed the lens.
                    guard host.section == .journal, host.album == nil, host.screening == nil else { return }
                    if let first = matches.first, !ids.contains(host.journalID ?? -1) {
                        host.showEntry(first)
                    }
                }
                .task(id:host.journalID) {
                    await Task.yield()
                    guard !Task.isCancelled, let id = host.journalID else { return }
                    reader.scrollTo(id,anchor:.center)
                }
            }
        }.frame(width:272).background(Color.parchment)
    }

    private func dateLine(_ entry: Entry) -> some View {
        HStack(spacing:11) {
            let place = entry.homeland ?? Homeland.chosen(seed:host.world.seed,epoch:entry.epoch)
            Text("第 \(entry.epoch) 纪  /  第 \(entry.day) 日  ·  "+place.locality)
                .font(.system(size:12,weight:.medium)).foregroundStyle(Color.script)
            Button {
                if host.journalTile != nil { host.journalTile = nil }
                else { host.reveal(entry,hereOnly:true) }
            } label: {
                Label(host.world.name(at:entry) + (host.journalTile == nil ? "沿革" : "  ×"),
                      systemImage:"mappin.and.ellipse")
            }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:9,y:4))
                .help(host.journalTile == nil ? "只看这个地点的记录" : "查看全世界")
            Spacer()
            Label(entry.weather.rawValue,systemImage:entry.weather.symbol).footnoteStyle()
        }
    }

    private func links(_ entry: Entry) -> some View {
        let results = host.world.journal.filter { $0.cause == entry.id }
        return HStack(spacing:10) {
            if let id = entry.cause,let previous = host.world.journal.first(where: { $0.id == id }) {
                Button { host.reveal(previous) } label: {
                    Label("起因　" + previous.title,systemImage:"arrow.turn.up.left").lineLimit(1)
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment))
            }
            if results.count > 1 {
                Menu {
                    ForEach(results) { next in
                        Button("第 \(next.epoch) 纪 · 第 \(next.day) 日　" + next.title) { host.reveal(next) }
                    }
                } label: {
                    Label("后来的 \(results.count) 件事",systemImage:"arrow.turn.down.right")
                        .font(.system(size:12,weight:.medium)).foregroundStyle(Color.script)
                }.menuStyle(.borderlessButton).fixedSize().padding(.horizontal,11).padding(.vertical,6)
                    .background(Color.parchment,in:RoundedRectangle(cornerRadius:7))
            } else if let next = results.first {
                Button { host.reveal(next) } label: {
                    Label("后来　" + next.title,systemImage:"arrow.turn.down.right").lineLimit(1)
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment))
            }
        }
    }

    var body: some View {
        let results = entries
        return HStack(spacing:0) {
            list(results)
            VStack(alignment:.leading,spacing:13) {
                if let entry = host.currentEntry, !results.isEmpty {
                    PreviewScene(host:host,badge:host.world.captured(entry) ? "往日近景" : "时代复原",era:entry.era)
                    dateLine(entry)
                    Text(entry.title).font(.system(size:22,weight:.semibold,design:.serif))
                    Text(entry.text).font(.system(size:15)).lineSpacing(5).lineLimit(5).fixedSize(horizontal:false,vertical:true)
                    links(entry)
                    Spacer(minLength:0)
                    if host.lastToast.hasPrefix("未恢复") {
                        Text(host.lastToast).font(.system(size:12)).foregroundStyle(Color.tangerine).lineLimit(2)
                    } else if host.lastToast.contains("已回到") {
                        Text(host.lastToast).footnoteStyle()
                    }
                    HStack(spacing:10) {
                        if !host.reduced && (entry.radio != nil || entry.kind == .launch || entry.kind == .extinction || entry.calamity != nil || entry.cast != nil || entry.ceremony != nil) {
                            Button { host.showEntry(entry) } label: {
                                Label("重播",systemImage:"gobackward")
                            }.buttonStyle(FlatButton(ink:.script,border:.rule))
                        }
                        if host.storeHealthy && host.pendingImpact == nil &&
                           (host.store.exists(.beforeImpact) || host.store.exists(.beforeCrisis)) {
                            Menu("灾前存档") {
                                if host.store.exists(.beforeCrisis) {
                                    Button("回到上次灾变前…") {
                                        host.rollbackSlot = .beforeCrisis
                                        host.confirmRollback = true
                                    }
                                }
                                if host.store.exists(.beforeImpact) {
                                    Button("回到上次陨星撞击前…") {
                                        host.rollbackSlot = .beforeImpact
                                        host.confirmRollback = true
                                    }
                                }
                            }.fixedSize().controlSize(.small)
                        }
                        Spacer()
                        if let rescue = entry.radio, rescue.ending != nil {
                            FilmExportButton(export:host.filmExport,rescue:rescue,district:host.previewWorld,onPaper:true)
                        } else if let pair = entry.meeting {
                            Button("翻开相逢篇") { host.openMeetings(pair,from:entry) }
                                .buttonStyle(FlatButton(ink:.script,paper:.parchment))
                        } else if entry.story != nil {
                            Button("翻开故事书") { host.readChapter(entry) }
                                .buttonStyle(FlatButton(ink:.script,paper:.parchment))
                        } else if let craft = entry.project, entry.epoch == host.world.epoch {
                            Button("查看工坊") {
                                host.choosePage(.workshop)
                                host.studySelection = craft
                            }.buttonStyle(FlatButton(ink:.script,paper:.parchment))
                        } else if entry.kind == .discovery, let find = host.world.collection.first(where: { $0.event == entry.id }) {
                            Button("查看旧物") { host.browseKeepsakes(find.id) }
                                .buttonStyle(FlatButton(ink:.script,paper:.parchment))
                        } else if entry.kind == .signal {
                            Button("听旧信号") {
                                if !host.prefs.quiet { host.audio.chime(.orbital,alternative:entry.changed == true) }
                            }.buttonStyle(FlatButton(ink:.script,paper:.parchment)).disabled(host.prefs.quiet)
                        }
                        Button("回到此地") { host.frameTile(entry.tile); host.choosePage(.watch) }
                            .buttonStyle(FlatButton(ink:.paper,paper:.pen))
                    }
                } else {
                    ContentUnavailableView("没有匹配的记录",systemImage:"book.closed")
                }
            }.padding(25).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }
        .alert(host.rollbackSlot == .beforeCrisis ? "回到上次随机灾变前？" : "回到上次大陨星撞击前？",isPresented:$host.confirmRollback) {
            Button("取消",role:.cancel) {}
            Button("恢复灾前存档",role:.destructive) {
                if host.rollback(host.rollbackSlot),let item = host.world.journal.last { host.showEntry(item) }
            }
        } message: {
            Text(host.rollbackSlot == .beforeCrisis ? "这会用灾前快照替换当前文明。这次危机会被化解，之后仍可能发生新的风波。" : "这会用灾前快照替换当前文明，包括撞击后的居民与记忆。查看普通往事不影响现在。")
        }
    }
}

struct StoriesPage: View {
    @ObservedObject var host: Host
    var tale: Legend { host.selectedTale }
    var era: Era { host.legendEra }
    var active: Entry? { host.selectedChapter }
    var fork: Bool { host.previewStoryBranch }
    var headline: String {
        if fork { return "另一段往事" }
        if let active { return "苇湾亲历　/　第 \(active.epoch) 纪　·　第 \(active.day) 日" }
        return "故事预览"
    }
    private var editions: [Int] {
        Array(Set(host.world.journal.compactMap { $0.story == nil ? nil : $0.epoch })).sorted(by:>)
    }
    private func version(_ epoch: Int?) {
        host.storyEpoch = epoch
        host.previewStoryBranch = false
        host.showStory(tale.id,era:era)
    }
    private func seen(_ story: Int) -> Int {
        let epoch = host.storyEpoch ?? host.world.journal.last { $0.story == story }?.epoch
        return Set(host.world.journal.compactMap { $0.epoch == epoch && $0.story == story ? $0.era : nil }).count
    }
    var body: some View {
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:7) {
                HStack(spacing:0) {
                    Text("苇湾故事集").font(.system(size:16,weight:.semibold,design:.serif))
                    Spacer()
                    Button { host.browseKeepsakes() } label: {
                        HStack(spacing:3) {
                            PixelStamp(image:Raster.keepsake(host.world.collection.last?.id ?? .copper).image(),scale:0.5)
                            Text("旧物图录")
                        }
                    }.buttonStyle(FlatButton(ink:.script,paper:.paper,x:7,y:4))
                    .help("已寻回 \(host.world.collection.count) / \(Keepsake.allCases.count) 件旧物")
                }.padding(.leading,22).padding(.trailing,14).padding(.top,16)
                HStack(spacing:3) {
                    Text("十二段记忆").footnoteStyle().lineLimit(1)
                    Spacer(minLength:2)
                    Button { host.openMeetings() } label: {
                        HStack(spacing:4) {
                            Image(systemName:"books.vertical")
                            Text("四篇相逢")
                        }.fixedSize()
                    }.buttonStyle(FlatButton(ink:.script,paper:.paper,x:7,y:4))
                }.padding(.leading,22).padding(.trailing,14)
                ScrollView {
                    LazyVStack(spacing:3) {
                        ForEach(Legend.book) { story in
                            let seen = seen(story.id)
                            Button {
                                host.previewStoryBranch = false
                                host.showStory(story.id,era:era)
                            } label: {
                                HStack(spacing:10) {
                                    Text(String(format:"%02d",story.id+1)).font(.system(size:12,design:.monospaced))
                                        .foregroundStyle(Color.softPen)
                                    Text(story.title).smallTitle()
                                    Spacer()
                                    if seen > 0 {
                                        Text("\(seen)/6").font(.system(size:11,design:.monospaced)).foregroundStyle(Color.script)
                                    }
                                }.padding(.horizontal,13).frame(height:30)
                                    .background(tale.id == story.id ? Color.paper : Color.clear,in:RoundedRectangle(cornerRadius:7))
                                    .contentShape(Rectangle())
                            }.buttonStyle(.plain)
                        }
                    }.padding(.horizontal,10).padding(.vertical,6)
                }
                if editions.count > 1 {
                    Menu {
                        Button("各篇最近一纪") { version(nil) }
                        ForEach(editions,id:\.self) { epoch in
                            Button("第 \(epoch) 纪") { version(epoch) }
                        }
                    } label: {
                        Label(host.storyEpoch.map { "第 \($0) 纪" } ?? "各篇最近一纪",systemImage:"books.vertical")
                            .smallTitle()
                    }.menuStyle(.borderlessButton).padding(.horizontal,22).padding(.bottom,16)
                }
            }.frame(width:230).background(Color.parchment)
            VStack(alignment:.leading,spacing:13) {
                PreviewScene(host:host,badge:headline,era:era)
                HStack(spacing:4) {
                    ForEach(Era.allCases) { e in
                        Button(["营地","聚落","王朝","蒸汽","电气","航天"][e.rawValue]) { host.showStory(tale.id,era:e) }
                            .buttonStyle(FlatButton(ink:era == e ? .paper : .softPen,paper:era == e ? .script : .parchment,x:12))
                    }
                    Spacer()
                    if tale.id == 9 {
                        Button { host.startDuet() } label: {
                            Label("去河边接一拍",systemImage:"music.note")
                        }.buttonStyle(FlatButton(ink:.script,border:.rule,x:9))
                         .disabled(!host.canSing).opacity(host.canSing ? 1 : 0.4)
                         .help("回到当前河湾，与守夜人合奏")
                    } else {
                        Button {
                            if !host.prefs.quiet { host.audio.chime(era,alternative:host.showingBranch && tale.id == 0) }
                        } label: {
                            Label("听铜铃",systemImage:"speaker.wave.2")
                        }.buttonStyle(FlatButton(ink:.script,border:.rule,x:9)).disabled(host.prefs.quiet)
                         .opacity(host.prefs.quiet ? 0.4 : 1)
                    }
                }
                HStack {
                    Text(tale.title).font(.system(size:22,weight:.bold,design:.serif))
                    Spacer()
                    Button(fork ? "回到原故事" : "另一种走向") {
                        host.previewStoryBranch.toggle()
                        host.showStory(tale.id,era:era)
                    }.buttonStyle(FlatButton(ink:.tangerine,x:2)).help(tale.fork)
                }
                Text(fork ? tale.text(in:era,changed:host.showingBranch) : (active?.text ?? tale.chapters[era.rawValue]))
                    .font(.system(size:15)).lineSpacing(6).lineLimit(4)
                    .fixedSize(horizontal:false,vertical:true)
                if fork {
                    Text(tale.fork).font(.system(size:12)).foregroundStyle(Color.softPen).lineSpacing(2).lineLimit(3)
                }
                Spacer(minLength:0)
                Divider()
                HStack(alignment:.top,spacing:15) {
                    Button {
                        host.browseKeepsakes(Keepsake.allCases.first { $0.tale?.id == tale.id })
                    } label: {
                        HStack(spacing:3) {
                            Text("留给下一纪").fontWeight(.semibold)
                            Image(systemName:"chevron.right").font(.system(size:10,weight:.semibold))
                        }.foregroundStyle(Color.script)
                    }.buttonStyle(.plain).help("在图录里查看" + tale.keepsake)
                    Text(tale.legacy).lineSpacing(4).foregroundStyle(Color.softPen)
                    Spacer()
                }.font(.system(size:13)).frame(minHeight:42,alignment:.topLeading)
            }.padding(25).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }
    }
}
