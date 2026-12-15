import SwiftUI
import WorldCore
import PixelArt

extension Color {
    init(hex: UInt32) {
        self.init(.sRGB,red:Double((hex >> 16)&255)/255,green:Double((hex >> 8)&255)/255,blue:Double(hex & 255)/255)
    }
    static let paper = Color(hex:0xf7f4eb)
    static let parchment = Color(hex:0xeeeade)
    static let pen = Color(hex:0x203b3e)
    static let softPen = Color(hex:0x596c6b)
    static let script = Color(hex:0x187362)
    static let tangerine = Color(hex:0xb8502d)
    static let stage = Color(hex:0x142934)
    static let gold = Color(hex:0xffcd78)
    static let lagoon = Color(hex:0x85d6c4)
    static let rule = Color(hex:0xdeddd1)
}

extension View {
    func footnoteStyle() -> some View {
        self.font(.system(size:12)).foregroundStyle(Color.softPen)
    }
    func smallTitle() -> some View {
        self.font(.system(size:13,weight:.semibold)).foregroundStyle(Color.pen)
    }
}

struct FlatButton: ButtonStyle {
    var ink = Color.pen
    var paper = Color.clear
    var border = Color.clear
    var x: Double = 11
    var y: Double = 7
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size:12,weight:.medium))
            .foregroundStyle(ink)
            .padding(.horizontal,x).padding(.vertical,y)
            .background(paper,in:RoundedRectangle(cornerRadius:7))
            .overlay(RoundedRectangle(cornerRadius:7).stroke(border,lineWidth:1))
            .contentShape(Rectangle())
            .opacity(configuration.isPressed ? 0.65 : 1)
    }
}

struct PixelStamp: View {
    let image: CGImage
    let scale: Double
    var body: some View {
        Image(decorative:image,scale:1)
            .interpolation(.none).resizable()
            .frame(width:Double(image.width)*scale,height:Double(image.height)*scale)
    }
}

@MainActor
extension Host {
    var activeWeather: Weather { weatherOverride ?? world.weather }
    var currentEntry: Entry? {
        if let screening { return screening.page?.entry }
        return world.journal.first { $0.id == journalID } ?? world.journal.last
    }
    var selectedTale: Legend { Legend.book[legendID] }
    var selectedChapter: Entry? {
        let epoch = selectedStoryEpoch
        return world.journal.last { $0.story == legendID && $0.era == legendEra && $0.epoch == epoch }
    }
    var selectedStoryEpoch: Int? {
        storyEpoch ?? world.journal.last { $0.story == legendID }?.epoch
    }

    func clearHistorySelection() {
        reel.reset()
        if comparing { comparing = false }
        album = nil
        screening = nil
        journalID = nil
        journalQuery = ""
        journalFilter = 0
        journalTile = nil
        storyEpoch = nil
        cabinetItem = nil
        readingMeeting = nil
        previewStoryBranch = false
        previewWorld = nil
        retelling = nil
    }

    func reveal(_ entry: Entry, hereOnly: Bool = false) {
        journalQuery = ""
        journalFilter = 0
        journalTile = hereOnly ? entry.tile : nil
        journalID = entry.id
        choosePage(.journal)
    }

    func readChapter(_ entry: Entry) {
        guard let story = entry.story else { return }
        storyEpoch = entry.epoch
        previewStoryBranch = false
        legendID = story
        legendEra = entry.era
        choosePage(.legends)
    }

    func choosePage(_ target: SectionID) {
        endDuet()
        reel.reset()
        if comparing { comparing = false }
        album = nil
        screening = nil
        if momentary != nil { momentary = nil }
        if lensAim != nil { lensAim = nil }
        cabinetItem = nil
        readingMeeting = nil
        if target != .watch { endTour() }
        section = target
        if target == .workshop { studySelection = nil }
        switch target {
        case .legends: showStory(legendID,era:legendEra)
        case .journal:
            if let e = currentEntry { showEntry(e) }
        default: previewWorld = nil; retelling = nil
        }
    }

    var showingBranch: Bool { (selectedChapter?.changed ?? false) != previewStoryBranch }

    func showEntry(_ entry: Entry) {
        journalID = entry.id
        let stage = Retelling(entry,in:screening?.archive ?? world,width:layout.viewport.width)
        previewWorld = stage.base
        retelling = stage
        previewStart = now
        previewCamera = stage.center
        previewHour = stage.hour
    }

    func showStory(_ index: Int, era: Era) {
        readingMeeting = nil
        legendID = index
        legendEra = era
        let entry = selectedChapter
        let changed = showingBranch
        let fixture = world.illustrating(index,era:era,entry:entry,changed:changed)
        previewWorld = fixture
        previewStart = now
        let tale = Legend.book[index]
        previewCamera = World.center(tale.location(in:fixture,changed:changed))
        let hour = index == 0 ? [6.6,10.5,18.4,14,19,22][era.rawValue] : tale.localHour
        previewHour = Light(hour:hour-12+24*previewCamera).hour
        retelling = Retelling(illustration:fixture,center:previewCamera,hour:previewHour,entry:entry,
                              legend:index,changed:changed)
    }

    func frameTile(_ index: Int) {
        endTour()
        followTrain = false
        selection = max(0,min(23,index))
        selectedResident = nil
        camera = World.center(selection)
    }

    var clockText: String {
        let minute = Int(sky.hour * 60) % 1440
        return String(format:"%02d:%02d",minute/60,minute%60)
    }
}

struct Observatory: View {
    @ObservedObject var host: Host
    var pages: [SectionID] {
        SectionID.allCases.filter { $0 != .lab || host.showTestMenu }
    }

    var body: some View {
        VStack(spacing:0) {
            HStack(spacing:0) {
                Spacer().frame(width:82)
                Text("一寸文明").font(.system(size:15,weight:.bold,design:.serif))
                Text(" / ").foregroundStyle(Color.softPen.opacity(0.58))
                Button {
                    host.preferencesPage = 4
                    host.choosePage(.settings)
                } label: {
                    HStack(spacing:5) {
                        Text(host.bays.active == 0 ? "苇湾" : host.bays.activeName)
                            .font(.system(size:13,weight:.semibold)).lineLimit(1).truncationMode(.middle)
                        Image(systemName:"chevron.down").font(.system(size:9,weight:.bold))
                    }.frame(maxWidth:host.showTestMenu ? 83 : 113,alignment:.leading).foregroundStyle(Color.script).contentShape(Rectangle())
                }.buttonStyle(.plain).help("管理河湾存档")
                Spacer()
                ForEach(pages) { page in
                    Button {
                        host.choosePage(page)
                    } label: {
                        HStack(spacing:5) {
                            Image(systemName:page.symbol).font(.system(size:12,weight:.medium))
                            Text(page.rawValue)
                        }
                    }
                    .buttonStyle(FlatButton(ink:host.section == page ? .paper : .softPen,
                                            paper:host.section == page ? .pen : .clear,x:host.showTestMenu ? 9 : 12,y:7))
                    .accessibilityLabel(page.rawValue)
                    .padding(.horizontal,1)
                }
                Spacer().frame(width:host.showTestMenu ? 5 : 14)
                Rectangle().fill(Color.rule).frame(width:1,height:19)
                Button { host.readHandbook() } label: {
                    Image(systemName:"questionmark.circle").font(.system(size:15)).frame(width:16,height:16)
                }.buttonStyle(FlatButton(ink:.script,x:9))
                    .padding(.leading,6).help("漫游手册").accessibilityLabel("漫游手册")
                Button { host.exportPostcard() } label: {
                    Image(systemName:"square.and.arrow.up").font(.system(size:14))
                        .frame(width:16,height:16)
                }.buttonStyle(FlatButton(ink:.script,x:14))
                 .help(host.comparing ? "导出今昔明信片" : (host.cabinetItem == nil ? "导出纪元明信片" : "导出旧物明信片"))
                Spacer().frame(width:9)
            }
            .frame(height:56).background(Color.paper)
            ZStack {
                switch host.section {
                case .watch:
                    if let night = host.world.listening {
                        LastLightPage(host:host,display:host.relayScreen,story:night)
                    } else {
                        WatchPage(host:host)
                    }
                case .workshop: WorkshopPage(host:host)
                case .journal:
                    if let show = host.screening {
                        ScreeningPage(host:host,show:show)
                    } else if let book = host.album, let current = host.albumPhoto {
                        AlbumPage(host:host,book:book,photo:current)
                    } else { JournalPage(host:host) }
                case .legends:
                    if let selected = host.readingMeeting { MeetingPage(host:host,selected:selected) }
                    else if let item = host.cabinetItem { CabinetPage(host:host,item:item) }
                    else { StoriesPage(host:host) }
                case .settings: SettingsPage(host:host)
                case .lab: StudioPage(host:host)
                }
            }.frame(maxWidth:.infinity,maxHeight:.infinity)
        }
        .font(.system(size:13))
        .foregroundStyle(Color.pen)
        .background(Color.paper)
        .tint(.script)
        .environment(\.colorScheme,.light)
        .frame(width:854,height:590)
        .ignoresSafeArea()
    }
}

struct WatchPage: View {
    @ObservedObject var host: Host
    var world: World { host.world }
    var tile: Tile { world.tiles[host.selection] }
    var localTime: String {
        let h = host.sky.local(at:tile.position)
        return String(format:"%02d:%02d",Int(h),Int(h*60)%60)
    }
    var recent: Entry? {
        world.journal.last { $0.tile == tile.id } ??
        world.journal.last { $0.story == 0 || $0.kind == .era || $0.kind == .miracle }
    }
    var hero: some View {
        VStack(spacing:0) {
            HStack(spacing:9) {
                Text(world.disaster?.stage ?? world.title).fixedSize()
                    .font(.system(size:21,weight:.semibold,design:.serif)).foregroundStyle(Color.paper)
                TimeDial(host:host).fixedSize()
                if world.disaster == nil && world.threat == nil {
                    Button { host.inviteNeighbours() } label: {
                        ViewThatFits(in:.horizontal) {
                            Label(world.homeland.locality+" · "+world.homeland.gathering,systemImage:world.homeland.symbol)
                                .fixedSize()
                            Text(world.homeland.locality+" · "+world.homeland.gathering).fixedSize()
                            Text(world.homeland.gathering).fixedSize()
                        }.font(.system(size:12,weight:.medium)).lineLimit(1)
                    }.buttonStyle(FlatButton(ink:.lagoon,paper:.white.opacity(0.065),x:9,y:6))
                    .accessibilityLabel(world.homeland.name+" · "+world.homeland.gathering)
                    .help(world.homeland.name+" · "+world.homeland.gatheringStory)
                    .disabled(host.pendingImpact != nil || !host.storeHealthy)
                }
                Spacer(minLength:0)
                Label(host.activeWeather.rawValue,systemImage:host.activeWeather.symbol)
                    .font(.system(size:13)).foregroundStyle(Color.gold)
                Rectangle().fill(.white.opacity(0.2)).frame(width:1,height:14)
                Button {
                    if host.guiding { host.endTour() } else { host.startTour() }
                } label: {
                    Label(host.guiding ? "停止取景" : "自动取景",systemImage:host.guiding ? "stop.fill" : "viewfinder")
                }
                .buttonStyle(FlatButton(ink:host.guiding ? .stage : .paper,paper:host.guiding ? .lagoon : .white.opacity(0.08)))
                .fixedSize().help("跟着河湾里的新鲜事走，随时拖动近景接手")
                if let rail = Rail(era:world.era),world.disaster == nil {
                    Button {
                        host.disarm()
                        host.selectedResident = nil
                        host.followTrain.toggle()
                    } label: {
                        let train = rail == .maglev ? "磁浮" : rail == .steam ? "蒸汽" : "高铁"
                        Label(host.followTrain ? "停止跟随" : "跟随"+train,systemImage:"tram.fill").fixedSize()
                    }
                    .buttonStyle(FlatButton(ink:host.followTrain ? .stage : .paper,paper:host.followTrain ? .lagoon : .white.opacity(0.08)))
                    .help(rail == .bullet ? "跟随高铁驶入北门站" : "镜头跟随车辆")
                }
                HStack(spacing:2) {
                    ForEach([2,3,4],id:\.self) { i in
                        Button("\(i)×") { host.disarm(); host.zoom = Double(i) }
                            .buttonStyle(FlatButton(ink:host.zoom == Double(i) ? .stage : .paper,
                                                    paper:host.zoom == Double(i) ? .gold : .clear,x:9,y:5))
                    }
                }.background(.white.opacity(0.08),in:RoundedRectangle(cornerRadius:8))
            }
            .padding(.horizontal,26).frame(height:56).disabled(host.duet != nil)
            Lens(host:host).frame(height:164).clipped()
            HStack(spacing:12) {
                Button { host.frameTile(host.selection-1) } label: { Image(systemName:"chevron.left") }
                    .buttonStyle(.plain).help("上一块地")
                Lens(host:host,map:true).frame(height:42)
                Button { host.frameTile(host.selection+1) } label: { Image(systemName:"chevron.right") }
                    .buttonStyle(.plain).help("下一块地")
            }
            .padding(.horizontal,23).padding(.vertical,5).disabled(host.duet != nil)
            .foregroundStyle(Color.paper)
            .background(Color(hex:0x1e3a44))
        }.background(Color.stage)
    }

    var body: some View {
        VStack(spacing:0) {
            hero
            if let duet = host.duet {
                RhythmBoard(host:host,duet:duet)
            } else {
                HStack(alignment:.top,spacing:22) {
                    plot.frame(width:367,alignment:.leading)
                    Rectangle().fill(Color.rule).frame(width:1)
                    society.frame(maxWidth:.infinity,alignment:.leading)
                }.padding(.horizontal,27).padding(.vertical,19)
            }
            Rectangle().fill(Color.rule).frame(height:1)
            HStack(spacing:7) {
                ForEach(Spell.allCases) { spell in
                    let aiming = host.lensAim?.spell == spell
                    let ink: Color = spell == .meteor ? .tangerine : .script
                    Button { host.toggleLensSpell(spell) } label: {
                        Label(spell.rawValue,systemImage:spell.symbol)
                    }.buttonStyle(FlatButton(ink:aiming ? .paper : ink,
                                            paper:aiming ? ink : (spell == .meteor ? Color(hex:0xfae7d5) : .parchment),x:10))
                     .help(spell.hint + "。右键可到桌面施法。")
                     .contextMenu { Button("到桌面施法") { host.beginCast(spell) } }
                }.disabled(host.duet != nil).opacity(host.duet == nil ? 1 : 0.42)
                Spacer()
                if host.canSing || host.duet != nil {
                    Button {
                        if host.duet == nil { host.startDuet() } else { host.endDuet() }
                    } label: {
                        Label(host.duet == nil ? "接一拍" : "回河湾",systemImage:host.duet == nil ? "music.note" : "arrow.uturn.backward")
                    }.buttonStyle(FlatButton(ink:.pen,paper:.gold.opacity(0.58),x:10))
                    .help(host.duet == nil ? "跟守夜人玩一曲「少一拍的歌」" : "退出合奏 · Esc")
                    Spacer()
                }
                Button { host.prefs.pause.toggle() } label: {
                    Image(systemName:host.prefs.pause ? "play.fill" : "pause.fill")
                }.buttonStyle(FlatButton(ink:.paper,paper:.pen,x:10))
                    .accessibilityLabel(host.prefs.pause ? "继续文明" : "暂停文明")
                    .help(host.prefs.pause ? "继续文明" : "暂停文明")
                Picker("速度",selection:$host.prefs.pace) {
                    ForEach(Pace.allCases) { p in Text(p.rawValue).tag(p) }
                }.labelsHidden().frame(width:124).help("文明速度")
            }.padding(.horizontal,25).frame(height:60)
        }
    }

    @ViewBuilder var plot: some View {
        if host.guiding, let shot = host.tour.shot {
            TourView(host:host,shot:shot)
        } else if host.followTrain, let rail = Rail(era:world.era),world.disaster == nil {
            RideView(host:host,rail:rail)
        } else if let index = host.selectedBird, let bird = host.bird(at:index) {
            Birdwatch(host:host,flight:bird)
        } else if let animal = host.selectedAnimal, world.disaster == nil {
            PastureView(host:host,animal:animal)
        } else if let id = host.selectedResident, world.people.indices.contains(id) {
            let person = world.people[id]
            VStack(alignment:.leading,spacing:10) {
                HStack(spacing:12) {
                    PixelStamp(image:Raster.person(era:world.era,pose:.idle,phase:0,job:person.job,
                                                    variant:id,child:person.child,close:true,stage:person.stage,homeland:world.homeland).illuminated().image(),scale:2)
                        .background(Color.parchment,in:RoundedRectangle(cornerRadius:8))
                    VStack(alignment:.leading,spacing:4) {
                        Text(person.name).font(.system(size:17,weight:.semibold))
                        Text("\(person.stage.rawValue)  ·  \(person.habit)  ·  \(person.carrying)").footnoteStyle()
                            .help(person.lineage ?? "第一代，擅长" + person.craft + "。")
                    }
                    Spacer()
                    Button { host.selectedResident = nil } label: { Image(systemName:"xmark") }.buttonStyle(.plain)
                }
                if let event = host.input.ceremony, event.active, event.actor(in:world) == id {
                    if event.event == .custom,let rite = world.tiles[event.tile].custom {
                        Text(person.name + "正在" + rite.action + "。")
                    } else {
                        Text(event.event == .reception ? person.name + "正在转动旋钮，寻找旧卫星的声音。" :
                                                        person.name + "跑到老树下，给树枝系一条红布。")
                    }
                } else if let scene = host.input.meeting, scene.actor(in:world) == id {
                    Button { host.openMeetings(scene.scene) } label: {
                        Label(person.name + "在《" + scene.scene.title + "》里。",systemImage:"books.vertical")
                    }.buttonStyle(.plain).foregroundStyle(Color.script)
                } else if let song = host.input.music, song.player == id {
                    Text(person.name + "在" + world.tiles[song.tile].name + "演奏" + song.instrument(world.era) +
                         "。邻居们也跟着起舞。").lineSpacing(3).lineLimit(2)
                } else if let song = host.input.music, song.dancers.contains(id),person.job != .hide,
                          world.people.indices.contains(song.player) {
                    Text(person.name + "跟着" + world.people[song.player].name + "的" +
                         song.instrument(world.era) + "跳舞，等音乐停了就回去" + person.task(in:world) + "。")
                        .lineSpacing(3).lineLimit(2)
                } else {
                    Text(person.name + "正在" + person.task(in:world) + "。" + person.reason(in:world)
                         .trimmingCharacters(in:CharacterSet(charactersIn:"。")) + "。")
                        .lineSpacing(3).lineLimit(2)
                }
                Text((person.lineage ?? "") + (person.lastEvent.isEmpty ? "家在\(world.tiles[person.home].name)，今天又走到了\(tile.name)。" : person.lastEvent))
                    .footnoteStyle().lineLimit(2)
                Spacer(minLength:0)
                HStack {
                    Label(tile.name,systemImage:"scope").footnoteStyle()
                    Spacer()
                    Button { host.readFamily(id) } label: {
                        Label("手艺簿",systemImage:"person.text.rectangle")
                    }.buttonStyle(.plain).foregroundStyle(Color.script).font(.system(size:12,weight:.semibold))
                    .help("翻看几代人留下的近景")
                    Spacer()
                    if world.people.indices.contains(person.friend) {
                        let friend = world.people[person.friend]
                        Button {
                            host.selectedResident = friend.id
                        } label: { Label("去看好友 " + friend.name,systemImage:"person.2") }
                            .buttonStyle(.plain).foregroundStyle(Color.script).font(.system(size:12,weight:.semibold))
                    }
                }
            }
        } else {
            VStack(alignment:.leading,spacing:10) {
                HStack(spacing:8) {
                    Text(String(format:"%02d",tile.id+1))
                        .font(.system(size:12,weight:.bold,design:.monospaced))
                        .foregroundStyle(Color.script)
                        .padding(.horizontal,6).padding(.vertical,4)
                        .background(Color.script.opacity(0.1),in:RoundedRectangle(cornerRadius:5))
                    if let local = world.journal.last(where: { $0.tile == tile.id }) {
                        Button { host.reveal(local,hereOnly:true) } label: {
                            HStack(spacing:5) {
                                Text(tile.name).font(.system(size:17,weight:.bold))
                                Image(systemName:"clock.arrow.circlepath").font(.system(size:11)).foregroundStyle(Color.script)
                            }
                        }.buttonStyle(.plain).help("只读这一块地的往事")
                    } else { Text(tile.name).font(.system(size:17,weight:.bold)) }
                    if let asset = Structure.resolve(tile,era:world.era,route:world.route,land:world.riverbank),
                       asset.label != tile.name {
                        Text(tile.site == .landmark && world.era > .camp ? world.homeland.landmark(in:world.era) : asset.label)
                            .footnoteStyle().lineLimit(1)
                    }
                    Spacer()
                    Text("当地 " + localTime).footnoteStyle().monospacedDigit()
                }
                HStack(spacing:12) {
                    Text(tile.id < 5 ? world.riverbank.rawValue : tile.ground.rawValue)
                    Text("湿度 \(tile.moisture)%")
                    Text("肥力 \(tile.fertility)%")
                    if tile.fire > 0 { Text("着火").foregroundStyle(Color.tangerine) }
                    if tile.shield > 0 { Text("庇护中").foregroundStyle(Color.script) }
                    if let festival = tile.custom,let days = world.daysToFestival(at:tile.id),world.disaster == nil {
                        let caption = (days == 0 ? "今天" : "\(days) 日后") + festival.festival
                        if let record = world.naming(of:tile.id) ?? world.journal.last(where:{
                            $0.tile == tile.id && $0.ceremony == .custom && $0.placeName == festival.rawValue
                        }) {
                            Button(caption) { host.reveal(record,hereOnly:true) }
                                .buttonStyle(.plain).foregroundStyle(Color.script)
                                .lineLimit(1).help(festival.action + "。点按查看这一天的由来。")
                        } else { Text(caption).lineLimit(1).help(festival.action + "。") }
                    }
                }.footnoteStyle()
                if let market = world.economy.market, market.tile == tile.id, world.disaster == nil {
                    MarketReport(host:host,market:market)
                } else if let item = recent {
                    Button {
                        host.reveal(item)
                    } label: {
                        VStack(alignment:.leading,spacing:5) {
                            HStack {
                                Label(item.title,systemImage:item.kind.symbol).font(.system(size:13,weight:.semibold))
                                Spacer()
                                Image(systemName:"chevron.right").font(.caption)
                            }.foregroundStyle(Color.script)
                            Text(item.text).font(.system(size:13)).lineSpacing(3).lineLimit(3)
                        }.contentShape(Rectangle())
                    }.buttonStyle(.plain)
                }
                Spacer(minLength:0)
                if let aim = host.lensAim {
                    HStack(spacing:6) {
                        Image(systemName:aim.spell.symbol)
                        if aim.spell == .rain && world.marketSite == tile.id && world.economy.market == nil {
                            Text(world.marketHint).lineLimit(2)
                        } else { Text(aim.spell.hint).lineLimit(2) }
                        Spacer(minLength:0)
                        Button("取消") { host.disarm() }.buttonStyle(.plain)
                    }.font(.system(size:12,weight:.semibold))
                     .foregroundStyle(aim.spell == .meteor ? Color.tangerine : .script)
                } else if tile.id == World.stationTile && world.era >= .electric && world.disaster == nil && world.threat == nil {
                    if world.stationVulnerable {
                        Text("北门站已积水。此时落雷会让电网过载。")
                            .font(.system(size:12,weight:.semibold)).foregroundStyle(Color.tangerine)
                    } else if tile.shield > 0 {
                        Text("庇护仍在，北门站的电网很安全。").footnoteStyle()
                    } else {
                        Text(world.interruptedSearch != nil ? "上次搜救的名单还在。北门再停电时，队伍会接着走。" :
                             "站长提醒，聚雨后若有落雷，北门可能断电。").footnoteStyle().lineLimit(2)
                    }
                } else {
                    Text("拖动近景，点选居民和小动物，或在这里施法。").footnoteStyle()
                }
            }
        }
    }

    var society: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:12) {
                Label("\(world.people.count) 人",systemImage:"person.2")
                if world.disaster == nil { FlockMenu(host:host) }
                Label("\(world.food) 份口粮",systemImage:"leaf")
                Spacer()
                if let site = world.marketSite { LivelihoodMenu(host:host,site:site) }
                else { Text(world.route.rawValue).foregroundStyle(Color.script) }
            }.smallTitle()
            if let threat = world.threat {
                CrisisRow(host:host,threat:threat)
            } else if let tech = world.economy.studying, world.disaster == nil {
                Button { host.choosePage(.workshop) } label: {
                    HStack(spacing:8) {
                        Text((world.economy.rebuilding ? "重建  ·  " : "工坊  ·  ")+tech.label(in:world)).smallTitle()
                        WorkMeter(value:world.economy.progress)
                        Text("\(world.economy.research)/\(tech.cost)").monospacedDigit().footnoteStyle()
                        Image(systemName:"chevron.right").font(.system(size:10,weight:.bold)).foregroundStyle(Color.script)
                    }.contentShape(Rectangle())
                }.buttonStyle(.plain).help("查看工坊和研究条件")
                Text(world.need).footnoteStyle().lineLimit(2)
            } else {
                Text(world.need).foregroundStyle(Color.script).frame(minHeight:39,alignment:.topLeading)
            }
            Spacer(minLength:0)
            HStack {
                Text("城心时刻").smallTitle()
                Text(host.clockText).monospacedDigit().foregroundStyle(Color.script)
                Spacer()
                if host.prefs.clock == .still {
                    Button("继续昼夜") { host.prefs.continueCycle() }
                        .buttonStyle(.plain).foregroundStyle(Color.script)
                } else { Text(host.prefs.clock.rawValue).footnoteStyle() }
            }
            HStack(spacing:10) {
                Image(systemName:"moon.stars.fill")
                Slider(value:Binding(get:{host.sky.hour},set:{ value in
                    host.prefs.preview(hour:value)
                    host.sky = Light(hour:value)
                }),in:0...23.99).controlSize(.small)
                Image(systemName:"sun.max.fill")
            }.foregroundStyle(Color.softPen)
        }
    }
}
