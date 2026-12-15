import SwiftUI
import WorldCore
import PixelArt

private extension Legend {
    var token: Keepsake { Keepsake.allCases.first { $0.tale?.id == id } ?? .copper }
}

struct ReadingMeeting {
    let key: Meeting
    let entry: Entry?
    let exact: Bool
    struct Frame: Identifiable {
        let id: Double
        let caption: String
        let picture: CGImage
    }
    var frames: [Frame] = []

    var moments: [(Double,String)] {
        switch key {
        case .school: [(0.7,"最后一盏灯"),(3.35,"萤火升起来"),(5.42,"雁过屋脊")]
        case .ferry: [(0.24,"雨里来船"),(3.58,"竹竿挑灯"),(8.7,"满船灯火")]
        case .bread: [(0.45,"雪上开市"),(4.7,"摊前的白尾巴"),(7.88,"最后一块面包")]
        case .star: [(0.83,"星过城郊"),(3.23,"星图亮了"),(5.45,entry?.changed == true ? "卫星里的风" : "两声羊铃")]
        }
    }

    var words: String { entry?.text ?? key.text }
    var date: String {
        guard let entry else { return "故事插图" }
        return (exact ? "" : "复原　/　") + "第 \(entry.epoch) 纪　·　第 \(entry.day) 日"
    }
}

extension Host {
    func openMeetings(_ key: Meeting? = nil, from entry: Entry? = nil) {
        disarm()
        let choice = key ?? world.journal.last(where:{ $0.meeting != nil })?.meeting ?? .school
        let actual = entry?.meeting == choice ? entry : world.encounter(choice)
        let town = actual.map { world.recalling($0) } ?? World.showcase(choice.era,seed:world.seed)
        choosePage(.legends)
        var reading = ReadingMeeting(key:choice,entry:actual,exact:actual.map(world.captured) ?? false)
        readingMeeting = reading
        previewWorld = town
        previewStart = now
        previewCamera = World.center(choice.tile)
        previewHour = Light(hour:choice.hour-12+24*previewCamera).hour
        retelling = Retelling(illustration:town,center:previewCamera,hour:previewHour,entry:actual,meeting:choice)
        // Use identical stage coordinates, cast, weather and time. Rasterise
        // only when the page opens, never during the SwiftUI refresh cycle.
        let view = Viewport(artWidth:layout.viewport.width,sky:4)
        let lens = LensProjection(width:view.width,points:182,center:previewCamera,zoom:1)
        var art = Strip()
        for (time,note) in reading.moments {
            guard let frame = memoryFrame(at:time,still:true) else { continue }
            let crop = art.paintLens(frame.0,in:view,input:frame.1,camera:lens)
            reading.frames.append(ReadingMeeting.Frame(id:time,caption:note,picture:crop.image()))
        }
        readingMeeting = reading
    }

    func meetingDestination(_ key: Meeting) {
        disarm()
        choosePage(.watch)
        frameTile(key.visitTile)
    }

    func readTale(_ id: Int) {
        if let entry = world.journal.last(where:{ $0.story == id }) {
            readChapter(entry)
        } else {
            storyEpoch = nil
            previewStoryBranch = false
            legendID = id
            legendEra = readingMeeting?.key.era ?? .camp
            choosePage(.legends)
        }
    }
}

private struct MeetingFrames: View {
    let host: Host
    let reading: ReadingMeeting
    @ObservedObject var reel: MemoryReel

    var body: some View {
        HStack(spacing:12) {
            ForEach(reading.frames) { moment in
                let chosen = abs((reel.cut?.position ?? -1) - moment.id) < MemoryReel.step
                Button { host.pauseMemory(at:moment.id) } label: {
                    VStack(spacing:0) {
                        Image(decorative:moment.picture,scale:1).interpolation(.none).resizable()
                            .frame(height:44).background(Color.stage)
                        HStack(spacing:6) {
                            Image(systemName:chosen ? "pause.fill" : "viewfinder")
                                .font(.system(size:10,weight:.medium))
                            Text(moment.caption).font(.system(size:12,weight:.medium))
                        }.foregroundStyle(chosen ? Color.paper : Color.script)
                            .frame(maxWidth:.infinity).frame(height:26)
                            .background(chosen ? Color.script : Color.parchment)
                    }.clipShape(RoundedRectangle(cornerRadius:7))
                        .overlay(RoundedRectangle(cornerRadius:7).strokeBorder(chosen ? Color.script : .clear,lineWidth:2))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain).help("定格在「" + moment.caption + "」")
                    .accessibilityLabel("定格在" + moment.caption)
            }
        }
    }
}

struct MeetingPage: View {
    @ObservedObject var host: Host
    let selected: ReadingMeeting

    private func link(_ id: Int) -> some View {
        Button { host.readTale(id) } label: {
            HStack(spacing:5) {
                PixelStamp(image:Raster.keepsake(Legend.book[id].token).illuminated().image(),scale:0.6)
                Text(Legend.book[id].title)
                Image(systemName:"arrow.up.right").font(.system(size:10,weight:.medium))
            }
        }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:10,y:5))
    }

    var body: some View {
        let key = selected.key
        let all = Meeting.allCases
        let found = all.filter { host.world.encounter($0) != nil }.count
        HStack(spacing:0) {
            VStack(alignment:.leading,spacing:12) {
                Button { host.choosePage(.legends) } label: {
                    Label("苇湾故事集",systemImage:"chevron.left")
                }.buttonStyle(FlatButton(ink:.script,x:2,y:5))
                Text("两段故事相逢时").font(.system(size:18,weight:.semibold,design:.serif))
                Text("河湾里发生过 \(found) / \(all.count) 篇").footnoteStyle()
                VStack(spacing:5) {
                    ForEach(all) { pair in
                        let event = host.world.encounter(pair)
                        Button { host.openMeetings(pair) } label: {
                            HStack(spacing:8) {
                                PixelStamp(image:Raster.keepsake(Legend.book[pair.stories.0].token).illuminated().image(),scale:0.9)
                                VStack(alignment:.leading,spacing:4) {
                                    Text(pair.title).smallTitle()
                                    Text(event.map { "第 \($0.epoch) 纪 · 第 \($0.day) 日" } ?? "尚未遇见")
                                        .font(.system(size:11)).foregroundStyle(event == nil ? Color.softPen : Color.script)
                                }
                                Spacer(minLength:0)
                            }.padding(10).frame(height:60)
                                .background(key == pair ? Color.paper : .clear,in:RoundedRectangle(cornerRadius:9))
                                .contentShape(Rectangle())
                        }.buttonStyle(.plain)
                    }
                }.padding(.horizontal,-7)
                Spacer()
                Text("试读不会写入编年史。真正相逢后，这里会记下日期。").footnoteStyle().lineSpacing(4)
            }.padding(21).frame(width:230).background(Color.parchment)
            VStack(alignment:.leading,spacing:13) {
                PreviewScene(host:host,badge:selected.date,era:selected.entry?.era ?? key.era)
                Text(key.title).font(.system(size:22,weight:.bold,design:.serif))
                Text(selected.words).font(.system(size:15)).lineSpacing(5).fixedSize(horizontal:false,vertical:true)
                HStack(spacing:11) {
                    link(key.stories.0)
                    Image(systemName:"plus").font(.system(size:11)).foregroundStyle(Color.softPen)
                    link(key.stories.1)
                }
                Spacer(minLength:0)
                MeetingFrames(host:host,reading:selected,reel:host.reel)
                Rectangle().fill(Color.rule).frame(height:1)
                HStack(spacing:20) {
                    VStack(alignment:.leading,spacing:6) {
                        Text(selected.entry == nil ? "怎样遇见他们" : "相逢的地方").smallTitle()
                        Text(selected.entry.map(host.world.name(at:)) ?? key.hint).footnoteStyle().lineSpacing(4)
                            .fixedSize(horizontal:false,vertical:true)
                    }
                    Spacer(minLength:0)
                    if let event = selected.entry {
                        if let cause = event.cause, let why = host.world.journal.first(where:{ $0.id == cause }) {
                            Button { host.reveal(why) } label: {
                                Label("看起因",systemImage:"arrow.turn.up.left")
                            }.buttonStyle(FlatButton(ink:.script,paper:.parchment)).help(why.title)
                        }
                        Button("看当天记录") { host.reveal(event) }
                            .buttonStyle(FlatButton(ink:.script,border:.rule))
                    }
                    Button("去河湾看看") { host.meetingDestination(key) }
                        .buttonStyle(FlatButton(ink:.paper,paper:.pen))
                }
            }.padding(25).frame(maxWidth:.infinity,maxHeight:.infinity,alignment:.topLeading)
        }
    }
}
