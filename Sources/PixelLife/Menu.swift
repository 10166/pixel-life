import SwiftUI
import AppKit
import WorldCore
import PixelArt

@MainActor
final class ActionItem: NSMenuItem {
    let actionBlock: () -> Void
    init(_ title: String, _ symbol: String? = nil, key: String = "", checked: Bool = false,
         perform: @escaping () -> Void) {
        actionBlock = perform
        super.init(title:title,action:#selector(run),keyEquivalent:key)
        target = self
        if let symbol { image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil) }
        state = checked ? .on : .off
    }
    required init(coder: NSCoder) { fatalError("No nib") }
    @objc private func run() { actionBlock() }
}

@MainActor
extension Host {
    func installStatus() {
        status = NSStatusBar.system.statusItem(withLength:NSStatusItem.squareLength)
        status.button?.toolTip = "一寸文明 · Pixel Life"
        status.button?.setAccessibilityLabel("一寸文明")
        menu.delegate = self
        status.menu = menu
        audio.changed = { [weak self] in
            self?.updateStatusIcon()
            self?.objectWillChange.send()
        }
        updateStatusIcon()
    }

    func updateStatusIcon() {
        guard let button = status?.button else { return }
        let listening = audio.rhythm.engaged
        button.toolTip = listening ? "一寸文明 · 系统节拍已开启，点此关闭" : "一寸文明 · Pixel Life"
        if !listening, let release = updates.release { button.toolTip = "一寸文明 · 可更新至 " + release.version }
        button.setAccessibilityLabel(listening ? "一寸文明 · 系统节拍" : (updates.release == nil ? "一寸文明" : "一寸文明 · 有新版本"))
        if targeting != nil {
            button.image = NSImage(systemSymbolName:"wand.and.stars",accessibilityDescription:"取消施法")
        } else if listening {
            button.image = NSImage(systemSymbolName:"waveform",accessibilityDescription:"一寸文明 · 系统节拍")
        } else if let warning = world.threat, !warning.sheltered {
            button.toolTip = world.warningMessage
            button.setAccessibilityLabel(world.warningMessage ?? "河岸预警")
            button.image = NSImage(systemSymbolName:"exclamationmark.triangle.fill",accessibilityDescription:"河岸预警")
        } else if let signal = world.listening {
            let title = "北门 · 余灯　"+signal.title
            button.toolTip = title
            button.setAccessibilityLabel(title)
            button.image = NSImage(systemSymbolName:"antenna.radiowaves.left.and.right",accessibilityDescription:title)
        } else if prefs.pause || prefs.hidden {
            button.image = NSImage(systemSymbolName:prefs.pause ? "pause.circle" : "eye.slash",accessibilityDescription:"一寸文明")
        } else {
            var r = Raster(width:36,height:34)
            var shape = [
                "      ##          ",
                "  #        #      ",
                "    ####          ",
                "   ######    #    ",
                "## ######   ###   ",
                "   ######  #####  ",
                "    ####    ###   ",
                "  #         ###   ",
                "      ##   #####  ",
                "     #### ####### ",
                "    ######   #    ",
                "   ###  ###  #    ",
                "  ###    ##  #    ",
                "##################",
                "##################"
            ]
            if updates.release != nil {
                // The sun becomes a small pixel download arrow. No badge window or alert.
                let arrow = ["    ##    ","    ##    ","    ##    ","##  ##  ##"," ######## ","  ######  ","   ####   ","    ##    ","          "]
                for i in arrow.indices { shape[i] = arrow[i]+String(shape[i].dropFirst(10)) }
            }
            for (y,row) in shape.enumerated() {
                for (x,c) in row.enumerated() where c == "#" { r.rect(x*2,30-y*2,2,2,0x000000) }
            }
            let image = NSImage(cgImage:r.image(),size:NSSize(width:18,height:17))
            image.isTemplate = true
            button.image = image
        }
    }

    func submenu(_ title: String, symbol: String, items: [NSMenuItem]) {
        let entry = NSMenuItem(title:title,action:nil,keyEquivalent:"")
        entry.image = NSImage(systemSymbolName:symbol,accessibilityDescription:nil)
        let child = NSMenu(title:title)
        for i in items { child.addItem(i) }
        entry.submenu = child
        menu.addItem(entry)
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        guard menu === self.menu else { return }
        menu.removeAllItems()
        showTownSummary()
        if let signal = world.listening {
            radioMenu(signal)
        } else {
            valleyMenu()
        }
        sharedMenu()
    }

    private func showTownSummary() {
        let night = world.listening
        let heading = NSMenuItem()
        let summary = MenuHeadline(era:world.era, title:world.title, region:world.homeland, epoch:world.epoch, day:world.day,
                                   population:world.people.count,
                                   forecast:night.map { $0.ending == nil ? .rain : .clear } ?? weatherOverride ?? world.weather,
                                   project:night?.title ?? world.economy.studying?.label(in:world),
                                   progress:night.map { Double($0.atHome)/8 } ?? world.economy.progress,
                                   disaster:world.disaster?.stage)
        let view = NSHostingView(rootView:summary)
        view.frame = NSRect(x:0,y:0,width:262,height:78)
        heading.view = view
        menu.addItem(heading)
    }

    private func valleyMenu() {
        if let danger = world.threat, !danger.sheltered {
            menu.addItem(ActionItem(danger.kind.rawValue+"预警 · "+danger.kind.remedy.rawValue+"救援",danger.kind.symbol) {
                [weak self] in self?.protectValley()
            })
        }
        if !saveProblem.isEmpty || !caution.isEmpty {
            menu.addItem(ActionItem("存档或设置需要注意","exclamationmark.triangle") { [weak self] in self?.open(.settings) })
        }
        menu.addItem(.separator())
        menu.addItem(ActionItem("观察苇湾…","binoculars",key:"o") { [weak self] in self?.open(.watch) })
        if world.nightWarning {
            let line = NSMenuItem()
            line.title = "北门即将停电 · 及时庇护可避免"
            line.isEnabled = false
            menu.addItem(line)
        }
        if pendingImpact == nil && world.disaster == nil && world.threat == nil && storeHealthy {
            menu.addItem(ActionItem(world.homeland.locality+" · "+world.homeland.gathering+"…",world.homeland.symbol) {
                [weak self] in self?.inviteNeighbours()
            })
        }
        if let music = input.music, world.people.indices.contains(music.player),world.disaster == nil {
            let title = "听" + world.people[music.player].name + "演奏" + music.instrument(world.era) + "…"
            menu.addItem(ActionItem(title,"music.note") { [weak self] in
                guard let self else { return }
                self.open(.watch)
                self.frameTile(music.tile)
                if self.input.music?.player == music.player { self.selectedResident = music.player }
            })
        }
        menu.addItem(ActionItem("编年史…","clock.arrow.circlepath",key:"j") { [weak self] in self?.open(.journal) })
        if savedLaunch {
            menu.addItem(ActionItem("回看第一次升空","sparkles") { [weak self] in self?.replayLaunch() })
        }
        if targeting != nil {
            menu.addItem(ActionItem("取消施法","xmark.circle") { [weak self] in self?.disarm() })
        } else {
            submenu("施法",symbol:"wand.and.stars",items:Spell.allCases.map { spell in
                let item = ActionItem(spell.rawValue,spell.symbol) { [weak self] in
                    DispatchQueue.main.async { self?.beginCast(spell) }
                }
                item.toolTip = spell.hint
                return item
            })
        }
        menu.addItem(.separator())
        menu.addItem(ActionItem(prefs.pause ? "继续文明" : "暂停文明",prefs.pause ? "play" : "pause",key:"p") {
            [weak self] in self?.prefs.pause.toggle()
        })
        let normalAfterLaunch = prefs.pace == .tour && world.hasLaunched && world.disaster == nil
        submenu("进度　" + (normalAfterLaunch ? "升空后 1×" : prefs.pace.rawValue),symbol:"speedometer",items:Pace.allCases.map { speed in
            ActionItem(speed.rawValue,checked:prefs.pace == speed) { [weak self] in
                self?.prefs.pace = speed
                self?.prefs.pause = false
            }
        })
    }

    private func sharedMenu() {
        if filmExport.running {
            menu.addItem(ActionItem("取消保存《" + filmExport.title + "》","film") { [weak self] in self?.filmExport.cancel() })
        }
        if audio.rhythm.engaged {
            menu.addItem(ActionItem("关闭系统节拍","waveform.slash") { [weak self] in self?.audio.stopRhythm() })
        }
        menu.addItem(ActionItem("工作中","moon",checked:prefs.quiet) { [weak self] in self?.prefs.quiet.toggle() })
        menu.addItem(ActionItem(prefs.hidden ? "显示文明" : "隐藏文明",prefs.hidden ? "eye" : "eye.slash") {
            [weak self] in self?.prefs.hidden.toggle()
        })
        var screens: [NSMenuItem] = NSScreen.screens.map { screen in
            ActionItem(screen.localizedName,checked:screen.displayID == layout.id) { [weak self] in
                self?.prefs.displayID = screen.displayID
            }
        }
        screens += [.separator()]
        screens += [20,28,36].map { height in
            ActionItem("\(height) pt",checked:height == prefs.band) { [weak self] in self?.prefs.band = height }
        }
        screens.append(.separator())
        screens.append(ActionItem("贴合 Dock 上沿","dock.rectangle") { [weak self] in self?.fitDock() })
        if world.listening == nil {
            screens.append(ActionItem("试放与定位…","arrow.up.and.down") { [weak self] in self?.showTrial() })
        }
        submenu("显示器与高度",symbol:"display",items:screens)
        menu.addItem(ActionItem("风土与变迁…","mountain.2") { [weak self] in
            self?.preferencesPage = 7
            self?.open(.settings)
        })
        menu.addItem(.separator())
        if showTestMenu {
            menu.addItem(ActionItem("开发试验场…","hammer") { [weak self] in self?.open(.lab) })
        }
        menu.addItem(ActionItem("漫游手册…","questionmark.circle",key:"?") { [weak self] in
            self?.open(.settings)
            self?.readHandbook()
        })
        menu.addItem(ActionItem(updates.menuTitle,updates.release == nil ? "arrow.triangle.2.circlepath" : "arrow.down.circle.fill") {
            [weak self] in self?.openUpdates()
        })
        menu.addItem(ActionItem("设置…","gearshape",key:",") { [weak self] in self?.open(.settings) })
        menu.addItem(ActionItem("退出一寸文明",nil,key:"q") { NSApp.terminate(nil) })
    }

    func replayLaunch() {
        guard let event = world.journal.last(where:{ $0.kind == .launch }) else {
            open(.journal)
            return
        }
        if event.epoch == world.epoch && world.era == .orbital && world.hasLaunched &&
           world.disaster == nil && play(.launch,manual:true) {
            scheduleBell(delay:4.82,contact:true)
        } else {
            reveal(event)
            open(.journal)
        }
        savedLaunch = false
        persist()
    }

    func beginCast(_ spell: Spell) {
        guard world.listening == nil else { return }
        inspector?.orderOut(nil)
        arm(spell)
    }

    func dismissHelp() {
        helpPanel?.orderOut(nil)
        helpPanel?.close()
        helpPanel = nil
        trialEnds = 0
        previousDrag = nil
        updateGroundOrder()
    }

    func helper<V: View>(_ contents: V, width: Double, height: Double) {
        dismissHelp()
        let panel = GlassPanel(frame:layout.pad(width:width,height:height))
        panel.level = NSWindow.Level(rawValue:NSWindow.Level.floating.rawValue+3)
        panel.ignoresMouseEvents = false
        panel.contentView = NSHostingView(rootView:contents.frame(width:width,height:height))
        panel.orderFrontRegardless()
        helpPanel = panel
    }

    func showCastHelp(_ spell: Spell) {
        helper(Bubble {
            Image(systemName:spell.symbol).foregroundStyle(Color.yellow)
            VStack(alignment:.leading,spacing:3) {
                Text(spell.hint).font(.system(size:12, weight:.semibold))
                Text("在下方地面施法　·　右键或 Esc 退出").font(.system(size:11)).foregroundStyle(.white.opacity(0.7))
            }
            Spacer(minLength:4)
            Button("取消") { self.disarm() }.buttonStyle(.borderless)
        },width:spell == .meteor ? 445 : 366,height:67)
    }

    func showTrial() {
        guard !inactive && !sample.fullScreen else { return }
        let intro = prefs.firstRun && world.route == .undecided && world.disaster == nil
        if prefs.firstRun { prefs.firstRun = false }
        if prefs.hidden { prefs.hidden = false }
        disarm()
        let width = min(layout.usable.width, intro ? 512.0 : 424.0)
        let height = intro ? 86.0 : 72.0
        helper(TrialView(host:self,introduction:intro),width:width,height:height)
        trialEnds = now+15
        updateGroundOrder()
    }
}

struct Bubble<Contents: View>: View {
    @ViewBuilder var contents: () -> Contents
    var body: some View {
        HStack(spacing:13) { contents() }
            .padding(.horizontal,16)
            .frame(maxWidth:.infinity,maxHeight:.infinity)
            .foregroundStyle(.white)
            .background(Color(red:0.078,green:0.135,blue:0.17),in:RoundedRectangle(cornerRadius:15))
            .overlay(RoundedRectangle(cornerRadius:15).stroke(.white.opacity(0.13),lineWidth:1))
            .padding(2)
            .environment(\.colorScheme,.dark)
    }
}

struct TrialView: View {
    let host: Host
    let introduction: Bool

    private func rain(on tile: Int) {
        host.dismissHelp()
        host.frameTile(tile)
        host.cast(Cast(.rain,tile:tile))
    }

    var body: some View {
        Bubble {
            Image(systemName:"arrow.up.and.down")
                .font(.system(size:15,weight:.semibold)).foregroundStyle(.yellow)
                .frame(width:32,height:38)
                .background(.white.opacity(0.09),in:RoundedRectangle(cornerRadius:8))
                .gesture(DragGesture(minimumDistance:1,coordinateSpace:.global)
                    .onChanged { _ in
                        let y = NSEvent.mouseLocation.y
                        if let previous = host.previousDrag {
                            host.prefs.baseline = max(-10,min((host.prefs.baseline + y-previous).rounded(),240))
                            if let panel = host.helpPanel {
                                panel.setFrame(host.layout.pad(width:panel.frame.width,height:panel.frame.height),display:true)
                            }
                        }
                        host.previousDrag = y
                        host.trialEnds = host.now + 15
                    }.onEnded { _ in host.previousDrag = nil })
                .accessibilityLabel("拖动调整地面高度")
            VStack(alignment:.leading,spacing:4) {
                Text(introduction ? "一寸文明　·　河岸初晴" : "一寸文明　·　苇湾")
                    .font(.system(size:14,weight:.semibold))
                if introduction {
                    Text("第一场雨落在哪里，会改变他们的去向。")
                        .font(.system(size:12)).foregroundStyle(Color.lagoon)
                }
                Text("拖动箭头调位置　·　从菜单栏的小屋再回来")
                    .font(.system(size:11)).foregroundStyle(.white.opacity(0.76))
            }
            Spacer(minLength:0)
            if introduction {
                HStack(spacing:7) {
                    Button { rain(on:2) } label: { Label("牧场",systemImage:"leaf") }
                        .buttonStyle(FlatButton(ink:.stage,paper:.lagoon,x:9))
                        .help("让雨落在牧场，给羊群添一片新草")
                    Button { rain(on:8) } label: { Label("河湾",systemImage:"water.waves") }
                        .buttonStyle(FlatButton(ink:.stage,paper:.gold,x:9))
                        .help("让雨落在河湾，帮农人开出第一道渠")
                }
            } else {
                Button("近景") { host.dismissHelp(); host.open(.watch) }
            }
            Button { host.dismissHelp() } label: { Image(systemName:"xmark") }
                .buttonStyle(.plain).help("收起试放，继续自行演进").accessibilityLabel("关闭试放")
        }
    }
}

struct MenuHeadline: View {
    let era: Era
    let title: String
    let region: Homeland
    let epoch, day, population: Int
    let forecast: Weather
    let project: String?
    let progress: Double
    let disaster: String?
    var body: some View {
        HStack(spacing:10) {
            Image(decorative:Raster.person(era:era,pose:.idle,phase:0,job:.sheep,variant:1,close:true,homeland:region).illuminated().image(),scale:1)
                .interpolation(.none).resizable().frame(width:47,height:47)
                .background(.quaternary,in:RoundedRectangle(cornerRadius:10))
            VStack(alignment:.leading,spacing:4) {
                HStack(spacing:6) {
                    Text(region.locality).bold()
                    Text("·").foregroundStyle(.tertiary)
                    Text(disaster ?? title).fontWeight(.medium)
                    Spacer()
                    Image(systemName:forecast.symbol)
                }
                Text("第 \(epoch) 纪　\(day) 日　\(population) 位居民").font(.caption).foregroundStyle(.secondary)
                if let project, disaster == nil {
                    HStack {
                        Text(project).font(.caption2)
                        ProgressView(value:progress).controlSize(.mini).tint(.teal)
                    }
                }
            }
        }.padding(.horizontal,15).frame(width:262,height:78)
    }
}
