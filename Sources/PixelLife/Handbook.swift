import SwiftUI
import PixelArt
import WorldCore

enum HandbookChapter: Int, CaseIterable {
    case arrival, spells, memory, desktop, cinema, homeland, receiver
    var label: String { ["第一次来","施法与互市","前世今生","桌面陪伴","留影与放映","河湾风土","北门长夜"][rawValue] }

    var title: String {
        switch self {
        case .receiver: "北门还有一盏灯"
        case .homeland: "一座新家，一种风土"
        case .arrival: "沿着羊铃声走一程"
        case .spells: "第一场雨，落在哪里？"
        case .memory: "北门站曾是一座城门"
        case .desktop: "把一座小城留在桌边"
        case .cinema: "把一船灯火带回家"
        }
    }

    var caption: String {
        switch self {
        case .receiver: "一位守夜人、一只狗，三处未熄的信号。"
        case .homeland: "屋檐变了，老手稿里的日子还在。"
        case .arrival: "六个人，两只羊，一条向东的河。"
        case .spells: "改变一块土地，等他们自己做决定。"
        case .memory: "隔了几代人，钟声还能认出来。"
        case .desktop: "不必一直开着近景，偶尔望一眼就好。"
        case .cinema: "那天的雨，后来有了怎样的下文？"
        }
    }
}

enum HandbookLink: CaseIterable {
    case tour, flock, workshop, pasture, riverside, market, customs, magic, family, bell, relic, screen, clocks, sound, duet, encounter, plays, search, region, gathering, radioHistory
}

@MainActor
extension Host {
    func readHandbook() {
        disarm()
        preferencesPage = 6
        choosePage(.settings)
    }

    /// A link may select a tool. It never changes the simulation or executes
    /// a command, even if the village reaches another era during a click.
    func handbookLink(_ link: HandbookLink) {
        disarm()
        switch link {
        case .tour:
            choosePage(.watch)
            startTour()
        case .flock:
            choosePage(.watch)
            if world.disaster == nil && !world.flock.isEmpty { follow(.sheep(0)) }
            else { frameTile(world.economy.campTile) }
        case .workshop: choosePage(.workshop)
        case .region:
            preferencesPage = 7
            choosePage(.settings)
        case .gathering:
            choosePage(.watch)
            frameTile(world.threat?.tile ?? world.disaster?.origin ?? world.homeland.gatheringPlace)
        case .pasture, .riverside:
            choosePage(.watch)
            frameTile(link == .pasture ? 2 : 8)
            if pendingImpact == nil { toggleLensSpell(.rain) }
        case .market:
            choosePage(.watch)
            if let site = world.marketSite { visitMarket(site) }
            else { frameTile(8) }
        case .customs:
            choosePage(.watch)
            frameTile(3)
            if pendingImpact == nil && world.disaster == nil { toggleLensSpell(.wind) }
        case .family:
            if world.people.indices.contains(0),world.disaster == nil {
                choosePage(.watch)
                readFamily(0)
            } else { choosePage(.journal) }
        case .bell:
            if let entry = world.journal.last(where:{ $0.story == 0 }) { readChapter(entry) }
            else {
                legendID = 0
                legendEra = .camp
                previewStoryBranch = false
                storyEpoch = nil
                choosePage(.legends)
            }
        case .relic: browseKeepsakes()
        case .encounter: openMeetings(.ferry)
        case .plays: openScreening()
        case .search: choosePage(.journal)
        case .radioHistory:
            choosePage(.journal)
            if let entry = world.journal.last(where:{ $0.radio != nil }) { showEntry(entry) }
        case .duet:
            if canSing { startDuet() }
            else { choosePage(.watch); frameTile(ValleySong.tile) }
        case .screen,.clocks,.magic,.sound:
            preferencesPage = link == .screen ? 0 : link == .clocks ? 1 : link == .magic ? 2 : 3
            choosePage(.settings)
        }
    }
}

struct Handbook: View {
    @ObservedObject var host: Host
    private var chapter: HandbookChapter { host.handbookChapter }
    private var world: World { host.world }

    /// Cache native scenes so a handbook page has no running simulation.
    private static let illustrations: [CGImage] = HandbookChapter.allCases.map { page in
        if page == .receiver {
            var bay = World.nightPreview(seed:1206,homeland:.jiangnan)
            bay.radio(.answer)
            var camera = LastLightCinema()
            var inset = Raster(width:148,height:45)
            if let place = bay.listening {
                inset.stamp(camera.frame(place,time:2.4,town:bay),x:-139,y:-7)
            }
            return inset.image()
        }
        let era: Era = [.camp,.village,.electric,.orbital,.kingdom,.kingdom][page.rawValue]
        let tile = [7,8,14,21,World.fordTile,4][page.rawValue]
        let view = Viewport(artWidth:1032,sky:0)
        let world = World.showcase(era,homeland:page == .homeland ? .setouchi : nil)
        let center = World.center(tile)
        var input = SceneInput(time:2.4,light:Light(hour:24*center + (page == .desktop ? 8 : 0)))
        input.vehicle = center
        input.closeUp = true
        input.weather = page == .spells ? .rain : .clear
        input.groundOnly = true
        if page == .homeland { input.ceremony = CeremonyFrame(.homecoming,age:4.4,tile:tile) }
        if page == .cinema {
            input.light = Light(hour:24*center+9)
            input.meeting = MeetingFrame(.ferry,age:6.72)
            input.weather = .rain
        }
        var strip = Strip()
        let picture = strip.paint(world,in:view,input:input)
        let start = min(view.width-148,Int(center*Double(view.width))-74)
        return picture.slice(start..<(start+148)).image()
    }

    var body: some View {
        VStack(alignment:.leading,spacing:0) {
            HStack(spacing:5) {
                ForEach(HandbookChapter.allCases,id:\.rawValue) { page in
                    Button(page.label) { host.handbookChapter = page }
                        .buttonStyle(FlatButton(ink:chapter == page ? .paper : .script,
                                                paper:chapter == page ? .script : .parchment,x:10,y:7))
                }
            }.padding(.bottom,14)
            HStack(spacing:0) {
                VStack(alignment:.leading,spacing:8) {
                    Text(chapter.title).font(.system(size:18,weight:.bold,design:.serif)).foregroundStyle(Color.paper)
                    Text(chapter.caption).font(.system(size:12)).foregroundStyle(Color.lagoon)
                }.padding(.leading,18)
                Spacer(minLength:8)
                PixelStamp(image:Self.illustrations[chapter.rawValue],scale:2)
            }.frame(maxWidth:.infinity).frame(height:90)
                .background(Color.stage,in:RoundedRectangle(cornerRadius:11))
                .clipShape(RoundedRectangle(cornerRadius:11))
            switch chapter {
            case .arrival:
                row("先跟着镜头走","默认 1×，每 90 秒过一天。想快看六代文明，可以选「十分钟漫游」。手动拖动画面就能接过镜头。","自动取景",.tour)
                row("认识一只羊","点居民、羊、牧羊犬或飞鸟，镜头就跟着它走。点小地图换个地方，也可以等铁路通车后直接随车。","找领头羊",.flock)
                row(world.era < .steam ? "他们什么时候能造出火车？" : "蒸汽机是怎么造出来的？","工坊里能看研究条件、还差多少工时，以及哪天学会了哪门手艺。口粮告急或需要救火时，工匠得先去帮忙。","去工坊",.workshop)
            case .receiver:
                row("从街灯熄灭开始","电气或航天时代，电网、太阳风暴或 AI 预警若未解除，可能进入「余灯」。在第 15 格北门站先聚雨再落雷，能触发过载。及时庇护可阻止。","风土与变迁",.region)
                row("跟着牧羊犬走","到北门选一站。到站后，把指针拖进亮区，稍等就能读到留言，带走一件信物。即使错过，牧羊犬也能找到人。","声音设置",.sound)
                row("把人带回北门","关窗后队伍继续走在 Dock 上。八人到齐后选点灯保护住宅或发报接收口粮。无人操作时会自动点灯。天亮后回到原街区，在编年史中找结局可存为短片。","翻编年史",.radioHistory)
            case .homeland:
                row("从「"+world.homeland.locality+"」出发","每一纪都会换一种风土。喜欢眼前的房子，就到「风土与变迁」里固定。点近景里的地名，和居民一起"+world.homeland.gathering+"。","去河岸",.gathering)
                row("哪一天会有风波？","随时可能收到预警，快进也会减速。1× 下有 25 秒可从菜单栏或近景救援，0.5× 下有 50 秒。想安心看风景，可选「平静岁月」。","风土与变迁",.region)
                row("找回失去的年代","遇灾可能倒退一两代，照着手稿重学更快。若开启新纪，卫星还会过境。编年史分开保留陨星和随机灾变的灾前存档。","翻编年史",.search)
            case .spells:
                if world.disaster != nil {
                    row("等草木回来","地面还留着灰烬。用聚雨或生长加快复绿，然后等鸟、羊和下一批居民回来。","去河边聚雨",.riverside)
                } else if world.marketSite == nil {
                    row("去牧场还是去河边？","给西边的草地浇水，牧人更想留下羊群。给河畔浇水，他们更愿意挖渠种麦。选好位置后还要亲自点一下。","去牧场",.pasture,second:("去河边",.riverside))
                } else {
                    row("让农人和牧人做邻居",world.economy.market == nil ?
                        world.marketHint + "等有人腾出手搭好摊位，每六日可以交换一次。" :
                        "从近景右边的生计菜单回看最初那场雨。" + world.marketHint,
                        world.economy.market == nil ? "去聚雨" : "看互市",.market)
                }
                row("让一个地方记住你","在同一块地连续施三次同样的法术，留下一段地名和节庆。试试让老树下的风再大些。","去起风",.customs)
                    .disabled(world.disaster != nil)
                row("掌握分寸","点按落雷，横扫聚雨。明确选中陨星，原地按满 1.5 秒再松手才会灭世。右键或 Esc 取消，灾前会自动存档。","施法设置",.magic)
            case .memory:
                row("翻翻家里的旧照片","在近景点人，再点「手艺簿」。看看他小时候的模样，找一找几代人之间传下来的手艺。",world.disaster == nil ? "看手艺簿" : "读编年史",.family)
                row("听见同一枚铜铃","换牧和耕作会写出不同的章节。想对照同一条街的新旧样子，去编年史开启「今昔对照」，拖动分界线。","读铜铃",.bell)
                row("让下一代带走一件东西","把庇护放在你珍惜的地方。大陨星之后，找到的旧物会留下线索。已经入轨的卫星也会继续过境。","旧物图录",.relic)
            case .cinema:
                row("在回忆里停一停","点往事画面右上角的暂停键，拖动时间线或前后挪一帧。河湾照常生活。点窗口右上角的分享键，就能把这一刻存成明信片。","翻编年史",.search)
                row("找一找交错的故事","在王朝以后的渡口下一场雨。翻开「四篇相逢」，点下面的小画格，挑一挑哪盏河灯最亮。","去看渡船",.encounter)
                row("放映一段自己的历史","编年史的「河湾三幕」只选取亲历的记录。可以从头连放，也可以存成有声短片。影片的声音全部来自游戏。","河湾三幕",.plays)
            case .desktop:
                row("留出工作的位置","地面平时会让点击穿过去。怕遮挡窗口，就开启「只在桌面空处显示」。要调位置，从菜单栏点「显示器与高度」。","调显示",.screen)
                row("半边清晨，半边黄昏","拖动城心时刻只会改变光照和作息。在近景按住日期旁的时间环可暂停，向右拖动临时快进。","调时间",.clocks)
                row("点一支曲子","播放本地音乐，居民会跳舞。也可以和守夜人接一拍，第四盏灯亮时按空格。静音也能玩。","去点歌",.sound,second:("接一拍",.duet))
            }
        }
    }

    private func row(_ title: String,_ explanation: String,_ label: String,_ link: HandbookLink,
                     second: (String,HandbookLink)? = nil) -> some View {
        VStack(spacing:0) {
            HStack(alignment:.center,spacing:24) {
                VStack(alignment:.leading,spacing:5) {
                    Text(title).font(.system(size:14,weight:.semibold))
                    Text(explanation).footnoteStyle().lineSpacing(4).fixedSize(horizontal:false,vertical:true)
                }
                Spacer(minLength:0)
                VStack(spacing:6) {
                    Button(label) { host.handbookLink(link) }
                    if let (name,target) = second {
                        Button(name) { host.handbookLink(target) }
                    }
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:12,y:7))
            }.frame(minHeight:88)
            Rectangle().fill(Color.rule).frame(height:1)
        }
    }
}
