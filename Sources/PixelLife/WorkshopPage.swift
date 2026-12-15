import SwiftUI
import PixelArt
import WorldCore

/// Unlike AppKit's animated progress indicator this fills immediately, even
/// in an inactive utility window or just after a tab change.
struct WorkMeter: View {
    let value: Double
    var body: some View {
        GeometryReader { area in
            let filled = min(1,max(0,value))
            ZStack(alignment:.leading) {
                Color.rule
                Color.script.frame(width:area.size.width * filled)
            }.clipShape(RoundedRectangle(cornerRadius:1))
        }.frame(height:5)
            .accessibilityElement(children:.ignore)
            .accessibilityLabel("研究进度")
            .accessibilityValue(Text("\(Int(min(1,max(0,value))*100))%"))
    }
}

extension StudyStatus {
    fileprivate var symbol: String {
        switch self {
        case .learned: "checkmark.circle.fill"
        case .inProgress: "gearshape.2.fill"
        case .available: "circle"
        case .waiting: "hourglass"
        case .future: "lock"
        case .suspended: "pause.circle"
        }
    }

    fileprivate var ink: Color {
        switch self {
        case .inProgress: .tangerine
        case .learned, .available: .script
        default: .softPen
        }
    }
}

/// The same projects and conditions drive both the villagers' work and this
/// view. Looking around never queues a project or changes the branch.
struct WorkshopPage: View {
    @ObservedObject var host: Host
    private var world: World { host.world }
    private var economy: Economy { world.economy }
    private var project: Technology {
        host.studySelection ?? economy.studying ?? economy.known.last ?? .knots
    }
    private var status: StudyStatus { world.state(of:project) }
    private var focus: Era { project.era }

    private func name(_ era: Era) -> String {
        era.title(for:world.route)
    }

    private func landmark(_ era: Era) -> Structure {
        switch era {
        case .camp: .tent
        case .village: world.route == .pasture ? .woolDepot : .granary
        case .kingdom: world.route == .pasture ? .council : .gate
        case .steam: .archStation
        case .electric: .northStation
        case .orbital: .gantry
        }
    }

    private func inspect(_ era: Era) {
        if economy.studying?.era == era { host.studySelection = nil; return }
        let group = Technology.allCases.filter { $0.era == era }
        host.studySelection = group.first { world.state(of:$0) != .learned } ?? group.first
    }

    private var header: some View {
        VStack(spacing:11) {
            HStack(spacing:14) {
                Text("河湾工坊").font(.system(size:20,weight:.semibold,design:.serif))
                    .foregroundStyle(Color.paper)
                Text("第 \(world.epoch) 纪  ·  已掌握 \(economy.known.count) / \(Technology.allCases.count) 项")
                    .foregroundStyle(Color.lagoon).monospacedDigit()
                Spacer()
                if let task = economy.studying, world.disaster == nil {
                    Button { host.studySelection = nil } label: {
                        Label("正在研究　" + task.label(in:world),systemImage:"scope")
                    }.buttonStyle(FlatButton(ink:.gold,paper:.white.opacity(0.07),y:6))
                        .help("跟随当前研究")
                } else {
                    Text(world.disaster == nil ? world.need : "工匠们留下了旧日的图纸")
                        .foregroundStyle(Color.gold)
                }
            }.frame(height:30)
            HStack(spacing:0) {
                ForEach(Era.allCases) { era in
                    Button { inspect(era) } label: {
                        VStack(spacing:6) {
                            PixelStamp(image:landmark(era).sprite(phase:3,homeland:world.homeland).illuminated(at:16).image(),scale:1.5)
                                .opacity(era > world.era && era != focus ? 0.5 : 1)
                            HStack(spacing:0) {
                                segment(visible:era != .camp,complete:era <= world.era)
                                Circle().fill(era == focus ? Color.gold : era <= world.era ? .lagoon : .stage)
                                    .frame(width:8,height:8)
                                    .overlay(Circle().stroke(era == focus ? Color.gold : .lagoon,lineWidth:1))
                                    .padding(.horizontal,4)
                                segment(visible:era != .orbital,complete:era < world.era)
                            }
                            Text(name(era)).fontWeight(era == focus ? .semibold : .regular)
                                .foregroundStyle(era == focus ? Color.gold : Color.paper.opacity(era <= world.era ? 1 : 0.68))
                        }
                        .padding(.vertical,8)
                        .background(era == focus ? Color.white.opacity(0.085) : .clear,in:RoundedRectangle(cornerRadius:10))
                        .contentShape(Rectangle())
                    }.buttonStyle(.plain)
                        .accessibilityLabel(name(era) + (era == world.era ? "，当前时代" : ""))
                        .accessibilityAddTraits(era == focus ? .isSelected : [])
                }
            }
        }.padding(.horizontal,24).frame(height:182).background(Color.stage)
    }

    private func segment(visible: Bool, complete: Bool) -> some View {
        Rectangle().fill(Color.lagoon.opacity(visible ? (complete ? 0.66 : 0.19) : 0)).frame(height:1)
    }

    private var directory: some View {
        let available = Technology.allCases.filter { $0.era == focus }
        return VStack(alignment:.leading,spacing:5) {
            HStack {
                Text(name(focus)).smallTitle()
                Spacer()
                Text("\(available.count) 项手艺").footnoteStyle()
            }.padding(.horizontal,12).padding(.bottom,9)
            ForEach(available) { item in
                let state = world.state(of:item)
                Button { host.studySelection = item } label: {
                    HStack(spacing:9) {
                        Image(systemName:state.symbol).frame(width:18).foregroundStyle(state.ink)
                        Text(item.label(in:world)).smallTitle()
                        Spacer()
                        Text(state.rawValue).font(.system(size:11)).foregroundStyle(state.ink)
                    }.padding(.horizontal,12).frame(height:48)
                        .background(item == project ? Color.paper : .clear,in:RoundedRectangle(cornerRadius:9))
                        .contentShape(Rectangle())
                }.buttonStyle(.plain)
                    .accessibilityAddTraits(item == project ? .isSelected : [])
            }
            Spacer(minLength:0)
            Text(world.route == .undecided ? "居民在观察两岸的水土" : "本纪生计　" + world.route.rawValue)
                .footnoteStyle().padding(.horizontal,12)
        }.padding(.vertical,22).padding(.horizontal,13)
            .frame(width:266).background(Color.parchment)
    }

    private var dependencies: some View {
        HStack(spacing:8) {
            Text("前置手艺").footnoteStyle()
            if project.prerequisites.isEmpty {
                Text("这一纪从这里起步").smallTitle()
            } else {
                ForEach(project.prerequisites) { item in
                    let acquired = economy.known.contains(item)
                    Button { host.studySelection = item } label: {
                        Label(item.label(in:world),systemImage:acquired ? "checkmark.circle" : "arrow.turn.up.left")
                    }.buttonStyle(FlatButton(ink:acquired ? .script : .pen,paper:.parchment,y:6))
                }
            }
        }.frame(height:29)
    }

    private var meter: some View {
        let work = status == .learned ? project.cost : economy.studying == project ? economy.research : 0
        return VStack(alignment:.leading,spacing:10) {
            HStack(spacing:13) {
                Text("投入工时").footnoteStyle()
                WorkMeter(value:Double(work)/Double(project.cost))
                Text("\(work) / \(project.cost)").monospacedDigit().smallTitle()
            }
            Text(world.report(on:project)).font(.system(size:13)).lineSpacing(3)
                .frame(maxWidth:.infinity,minHeight:38,alignment:.topLeading)
        }
    }

    private var actions: some View {
        let place = project.place(in:world)
        return HStack(spacing:10) {
            Button {
                host.frameTile(place)
                host.choosePage(.watch)
            } label: {
                Label("去看" + world.tiles[place].name,systemImage:"binoculars")
            }.buttonStyle(FlatButton(ink:.paper,paper:.script))
            if let event = world.discovery(of:project) {
                Button {
                    host.reveal(event)
                } label: {
                    Label("翻看当日记录",systemImage:"book")
                }.buttonStyle(FlatButton(ink:.script,border:.rule))
            }
            Spacer()
            if let next = project.opens {
                Button { inspect(next) } label: {
                    Label("通往" + name(next),systemImage:"arrow.right")
                }.buttonStyle(FlatButton(ink:.script,x:3))
            }
        }
    }

    private var detail: some View {
        VStack(alignment:.leading,spacing:11) {
            HStack(spacing:13) {
                Text(project.label(in:world)).font(.system(size:23,weight:.semibold,design:.serif))
                Label(status.rawValue,systemImage:status.symbol)
                    .font(.system(size:12,weight:.medium)).foregroundStyle(status.ink)
                Spacer()
                Text("第 \(world.day) 日").monospacedDigit().footnoteStyle()
            }
            Text(project.use(in:world) + "。").font(.system(size:15)).lineSpacing(3)
            dependencies
            Rectangle().fill(Color.rule).frame(height:1).padding(.vertical,4)
            meter
            HStack(alignment:.top,spacing:8) {
                Image(systemName:"lightbulb").font(.system(size:13)).foregroundStyle(Color.script)
                Text(world.clue(for:project)).footnoteStyle().lineSpacing(3)
            }.padding(.vertical,8).padding(.horizontal,10)
                .frame(maxWidth:.infinity,alignment:.leading)
                .background(Color.parchment.opacity(0.7),in:RoundedRectangle(cornerRadius:6))
            Spacer(minLength:0)
            actions
        }.padding(.horizontal,30).padding(.vertical,23)
    }

    var body: some View {
        VStack(spacing:0) {
            header
            HStack(spacing:0) {
                directory
                detail
            }
        }
    }
}
