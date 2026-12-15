import Foundation
import Testing
@testable import WorldCore
@testable import PixelArt

private func armed(_ world: World, _ event: Calamity, _ outcome: Consequence,
                   remaining: Int = 1) -> World {
    var w = world
    w.setCrisisRate(.usual)
    let tile = event == .flood ? World.fordTile : World.stationTile
    let cause = w.record(.crisis,"预警 · "+event.rawValue,event.sign,at:tile,capture:true,calamity:event)
    w.crisis?.omen = Threat(kind:event,tile:tile,consequence:outcome)
    w.crisis?.cause = cause
    w.crisis?.remaining = remaining
    return w
}

private func restored(_ w: World) throws -> World {
    let bytes = try PropertyListEncoder().encode(GameFile(world:w))
    return try SaveStore.decode(bytes).world
}

@Suite("每一纪的风土")
struct HomelandTests {
    @Test("每隔三纪走遍三地，使命运与日常随机数独立", arguments: [UInt64(0),1,10,1206,UInt64.max])
    func itinerary(_ seed: UInt64) throws {
        let regions = (1...30).map { Homeland.chosen(seed:seed,epoch:$0) }
        for i in 0..<28 { #expect(Set(regions[i...i+2]).count == 3) }
        var w = World(seed:seed)
        let initial = w.homeland
        var pinned = World(seed:seed,homeland:.setouchi)
        for _ in 0..<900 { w.step(); pinned.step() }
        #expect(w.people == pinned.people)
        #expect(w.tiles == pinned.tiles)
        #expect(w.economy == pinned.economy)
        for _ in 0...2 {
            let prior = w.homeland
            for _ in 0..<Disaster.recovery {
                if w.disaster == nil {
                    w.perform(Cast(.meteor,tile:3,held:1.5))
                    pinned.perform(Cast(.meteor,tile:3,held:1.5))
                }
                w.step()
                pinned.step()
            }
            #expect(w.homeland != prior)
            #expect(pinned.homeland == .setouchi)
        }
        #expect(w.homeland == initial)
        #expect(try restored(w) == w)
        #expect(try restored(pinned) == pinned)
    }

    @Test("航天港满员工班各有轮廓，进站时让出视线，仍能选中跟拍")
    func orbitalPlatform() {
        let uniforms = (0..<4).map { id in
            Raster.person(era:.orbital,pose:.walking,phase:2,job:.work,variant:id)
                .pixels.map { $0 != 0 }
        }
        #expect(Set(uniforms).count == 4)
        var town = World.showcase(.orbital,population:48)
        for width in [640,1344,2644] {
            let center = Corridor(width:width).station
            for id in town.people.indices {
                town.people[id].x = Double(center+3*(id-24))/Double(width)
            }
            let layout = StreetLayout(town,width:width,selected:24)
            let line = layout.visible.map { layout.people[$0] }.sorted()
            #expect(line.count >= 4)
            for (a,b) in zip(line,line.dropFirst()) where abs(a-center) < 90 && abs(b-center) < 90 {
                #expect(b-a >= 25)
            }
            #expect(layout.nearest(to:Double(layout.people[24])/Double(width)) == 24)
        }
    }

    @Test("居民衣饰和客船各有轮廓，通勤船驶过桥底不会触到轨道", arguments:Era.allCases)
    func localTravel(_ era: Era) {
        var outfits = Set<[Bool]>()
        var boats = Set<[Bool]>()
        for region in Homeland.allCases {
            let outfit = Raster.person(era:era,pose:.walking,phase:0,job:.work,variant:4,homeland:region)
            #expect(outfits.insert(outfit.pixels.map { $0 != 0 }).inserted)
            guard era >= .village else { continue }
            var frames = Set<[UInt32]>()
            for k in 0..<8 {
                let r = Raster.boat(era,phase:k,homeland:region)
                if k == 0 { #expect(boats.insert(r.pixels.map { $0 != 0 }).inserted) }
                if era >= .electric {
                    #expect(r.pixels.prefix(r.width*(r.height-9)).allSatisfy { $0 == 0 })
                }
                frames.insert(r.pixels)
            }
            #expect(frames.count >= 3)
        }
    }

    @Test("桥面连续且台阶和鞋底同高，选中标记留在地面以内", arguments:[Era.kingdom,.electric,.orbital])
    func walks(_ era: Era) {
        let level = era == .kingdom ? 5 : 3
        for width in [320,422,539,540,1017,1344,2688,3201] {
            let path = Corridor(width:width)
            var plate = Raster(width:width,height:30)
            plate.track(era)
            var previous = level
            for x in (path.riverStart-27)...(path.riverEnd+27) {
                let y = path.walkHeight(x,era:era,shore:level)
                #expect(abs(y-previous)<=1)
                if y>level { #expect(plate.read(x,y-1) != 0) }
                #expect(y+24<40)
                previous = y
            }
            #expect(previous == level)
            if let rail = Rail(era:era) {
                #expect(path.walkHeight(path.center(World.fordTile),era:era) == rail.deck)
            }
        }
    }

    @Test("换风土后旧手稿仍保有原来的房屋，丢失的照片按当时风土重绘")
    func oldFrames() throws {
        var w = World.showcase(.kingdom,homeland:.pacific)
        let entry = try #require(w.journal.first)
        w.chooseHomeland(.setouchi)
        let new = try #require(w.journal.last)
        #expect(w.homeland == .setouchi)
        #expect(w.recalling(entry).homeland == .pacific)
        #expect(w.recalling(new).homeland == .setouchi)
        w.chooseHomeland(.jiangnan)
        w.memories = []
        #expect(w.recalling(entry).homeland == .pacific)
        #expect(w.recalling(new).homeland == .setouchi)
        #expect(w.homeland == .jiangnan)
        w.chooseHomeland(nil)
        #expect(w.fixedHomeland == nil)
        #expect(try restored(w) == w)
    }

    @Test("更换地域和复用场景不会串图，六代住宅各有三种轮廓", arguments:Era.allCases)
    func roof(_ era: Era) {
        let home: Structure = [.tent,.hut,.court,.terraceHouse,.apartments,.habitat][era.rawValue]
        let shapes = Homeland.allCases.map { home.sprite(phase:5,homeland:$0).pixels.map { $0 != 0 } }
        #expect(Set(shapes).count == 3)
        var cache = Strip()
        var direct = Strip(reuseScenery:false)
        for style in Homeland.allCases {
            let world = World.showcase(era,homeland:style)
            for j in 0...2 {
                var scene = SceneInput(time:2.14,light:Light(hour:Double(1+8*j)))
                scene.showSun = false
                scene.showMoon = false
                scene.weather = [Weather.snow,.rain,.clear][j]
                let v = Viewport(width:1322,band:[20,28,36][j])
                let a = cache.paint(world,in:v,input:scene)
                let b = direct.paint(world,in:v,input:scene)
                let identical = a.pixels == b.pixels
                #expect(identical, "Direct/cached render of \(era), \(style), weather \(j)")
                #expect(a.pixels.prefix(v.width*v.sky).allSatisfy { $0 == 0 })
            }
        }
    }
}

@Suite("风波、抢险和重建")
struct CrisisTests {
    @Test("警报在 96× 也留足时间，离线、重启和暂停不会吃掉救援窗口")
    func timing() throws {
        var w = World.showcase(.orbital)
        w.setCrisisRate(.usual)
        w.crisis?.remaining = CrisisClock.warning+4
        var driver = Driver()
        let entered = driver.advance(&w,elapsed:0.5,pace:.sixteen,momentary:.ninetySix,crises:.usual)
        #expect(entered == 4)
        #expect(w.warningTicks == CrisisClock.warning)
        #expect(w.threat != nil)
        #expect(driver.beforeCrisis == nil)
        let prior = w
        #expect(w.offline(seconds:7200) == 0)
        #expect(try restored(w) == prior)
        #expect(driver.advance(&w,elapsed:0.5,pace:.normal,momentary:.hold,crises:.usual) == 0)
        #expect(w == prior)
        for _ in 0..<124 { driver.advance(&w,elapsed:0.2,pace:.tour,momentary:.ninetySix,crises:.usual) }
        #expect(w.expectsCrisis)
        let before = w
        driver.advance(&w,elapsed:0.2,pace:.four,crises:.usual)
        #expect(driver.beforeCrisis == before)
        #expect(w.crisisTrace?.kind == prior.threat?.kind)
        #expect(w.tick == prior.tick+125)
        #expect(try restored(w) == w)
    }

    @Test("八种预警可用建议的神迹或守护解除，误点远处无效", arguments:Calamity.allCases)
    func help(_ kind: Calamity) throws {
        let before = World.showcase(.orbital)
        for remedy in Set([kind.remedy, Spell.shield]) {
            var w = armed(before,kind,.extinction,remaining:28)
            let target = try #require(w.threat?.tile)
            w.perform(Cast(remedy,tile:0))
            #expect(w.threat?.sheltered == false)
            w.perform(Cast(remedy,tile:target))
            #expect(w.threat?.sheltered == true)
            w = try restored(w)
            for _ in 0..<28 { w.step(crises:.usual) }
            #expect(w.crisisTrace?.consequence == .saved)
            #expect(w.era == .orbital)
            #expect(w.disaster == nil)
            #expect(w.journal.last { $0.kind == .rescue }?.calamity == kind)
        }
    }

    @Test("和平模式不抽取事件，关闭预警后不会再触发旧事件")
    func quiet() {
        var base = World(seed:123)
        var control = base
        for _ in 0..<1800 { base.step(); control.step(crises:.peaceful) }
        #expect(control == base)
        control = armed(base,.quake,.extinction)
        control.step(crises:.peaceful)
        #expect(control.threat == nil && control.crisis == nil && control.disaster == nil)
        #expect(Preferences().pace == .normal)
        #expect(Preferences().crises == .usual)
        #expect(Pace.half.multiplier(control) == 0.5)
    }

    @Test("所有时代均可重开，衰退遵循当前的科技范围和地块类型", arguments:Era.allCases)
    func regress(_ era: Era) throws {
        var base = World.showcase(era,homeland:.jiangnan)
        for kind in Calamity.allCases {
            #expect(kind.possible(in:base) == (era >= kind.earliest && (kind != .runawayAI || era >= .orbital)))
        }
        if era == .electric {
            base.economy.known.append(.computation)
            #expect(Calamity.runawayAI.possible(in:base))
        }
        for outcome in [Consequence.damage,.retreat,.collapse,.extinction] where outcome.lost <= era.rawValue {
            var w = armed(base,.quake,outcome)
            let before = w
            w.step(crises:.usual)
            #expect(w.activeTrace?.consequence == outcome)
            #expect(w.homeland == before.homeland)
            #expect(try restored(w) == w)
            if outcome == .extinction {
                #expect(w.disaster?.calamity == .quake)
                #expect(w.people.isEmpty)
                for _ in 0..<Disaster.recovery { w.step(crises:.usual) }
                #expect(w.epoch == before.epoch+1 && w.era == .camp)
                #expect(!w.people.isEmpty && w.homeland == .jiangnan)
            } else if outcome.lost > 0 {
                #expect(w.era.rawValue == era.rawValue-outcome.lost)
                #expect(w.people.map(\.id) == before.people.map(\.id))
                #expect(w.economy.known.allSatisfy { $0.era < w.era || $0 == .conductors })
                #expect(w.economy.rebuilding)
                #expect(!w.hasLaunched && !w.launchReady)
                #expect(Renewal(from:before,departure:3).valid(for:w))
                for tile in w.tiles where tile.site != nil {
                    #expect(Structure.resolve(tile,era:w.era,route:w.route)?.era == w.era)
                }
                let old = try #require(w.journal.last { $0.consequence == outcome })
                var memory = Retelling(old,in:w,width:1440)
                let (photo,scene) = memory.frame(at:1.1,in:w,width:1440)
                #expect(photo.era == w.era && scene.renewal?.previous.era == era)
            }
            #expect(w.isConsistent)
        }
    }


    @Test("恢复航天后继续用本纪的卫星，回放和倒带不会制造陨石坑")
    func orbitalReturn() throws {
        var w = World.showcase(.orbital)
        w.finish(.payload)
        w.launch()
        let old = w.homeland
        #expect(w.hasLaunched)
        w = armed(w,.runawayAI,.collapse)
        w.step(crises:.usual)
        #expect(w.era == .steam && !w.hasLaunched && w.satellites == [1])
        for _ in 0..<(210*World.ticksPerDay) {
            if w.hasLaunched { break }
            w.step()
        }
        #expect(w.hasLaunched && w.era == .orbital)
        #expect(w.satellites == [1])
        #expect(w.homeland == old)
        #expect(try restored(w) == w)
        w = armed(w,.solar,.extinction)
        w.step(crises:.usual)
        let injury = try #require(w.journal.last { $0.kind == .extinction })
        #expect(injury.calamity == .solar)
        let source = w
        var replay = Retelling(injury,in:w,width:1120)
        for t in [0.2,3.3,9.8,1.3,2.5,0.2] {
            let (seen,scene) = replay.frame(at:t,in:w,width:1120)
            #expect(scene.playback == nil)
            if t < 5.8 { #expect(scene.calamity?.kind == .solar) }
            if t >= 1.2 { #expect(seen.disaster?.calamity == .solar) }
            #expect(seen.tiles[injury.tile].crater == 0)
        }
        #expect(source == w)
        for _ in 0..<Disaster.recovery { w.step() }
        #expect(w.homeland != old && w.epoch == 2 && w.satellites == [1])
        #expect(w.recalling(injury).homeland == old)
        #expect(try restored(w) == w)
    }

    @Test("并行编码仍按灾前、备份、主档的顺序保存，四种后果都能回到前一步",
          arguments:[Consequence.damage,.retreat,.collapse,.extinction])
    func pairedWrite(_ outcome: Consequence) throws {
        let root = testFolder()
        defer { try? FileManager.default.removeItem(at:root) }
        let disk = SaveStore(folder:root)
        let base = GameFile(world:World.showcase(.orbital,homeland:.pacific))
        try disk.write(base)
        var before = base
        before.world = armed(base.world,.quake,outcome)
        var after = before
        after.world.step(crises:.usual)
        try disk.write(after,beforeCrisis:before)
        #expect(try disk.read(.current) == after)
        #expect(try disk.read(.backup) == base)
        #expect(try disk.read(.beforeCrisis) == before)
        var safe = try disk.rollback(from:after,slot:.beforeCrisis)
        safe.world.step(crises:.usual)
        #expect(safe.world.crisisTrace?.consequence == .saved)
        #expect(safe.world.era == .orbital && safe.world.disaster == nil)
    }

    @Test("跨步、跨河湾和无效的双快照均不覆盖原文件")
    func rejectWrongPair() throws {
        let root = testFolder()
        defer { try? FileManager.default.removeItem(at:root) }
        let disk = SaveStore(folder:root)
        let prior = GameFile(world:World.showcase(.electric))
        try disk.write(prior)
        try disk.write(prior,as:.beforeCrisis)
        let before = GameFile(world:armed(prior.world,.quake,.retreat))
        var after = before
        after.world.step(crises:.usual)
        var later = after
        later.world.step(crises:.usual)
        let other = GameFile(world:armed(.showcase(.electric,seed:99),.quake,.retreat))
        let different = GameFile(world:armed(prior.world,.fire,.retreat))
        var invalid = after
        invalid.timetable.trainSeconds = -1
        for (point,result) in [(before,later),(other,after),(different,after),(before,invalid)] {
            #expect(throws:SaveFailure.self) { try disk.write(result,beforeCrisis:point) }
            #expect(try disk.read(.current) == prior)
            #expect(try disk.read(.beforeCrisis) == prior)
            #expect(!disk.exists(.backup))
        }
    }

    @Test("灾前两槽互不覆盖，回档不会重复遭灾")
    func checkpoint() throws {
        let root = testFolder()
        defer { try? FileManager.default.removeItem(at:root) }
        let disk = SaveStore(folder:root)
        let base = World.showcase(.electric)
        try disk.write(GameFile(world:base),as:.beforeImpact)
        var w = armed(base,.war,.collapse)
        try disk.write(GameFile(world:w),as:.beforeCrisis)
        w.step(crises:.usual)
        var live = GameFile(world:w)
        live.preferences.band = 36
        live.preferences.crisisRate = .frequent
        try disk.write(live)
        let prior = try disk.rollback(from:live,slot:.beforeCrisis)
        #expect(try disk.read(.backup) == live)
        #expect(prior.preferences == live.preferences)
        #expect(prior.world.threat?.sheltered == true)
        var safe = prior.world
        safe.step(crises:.frequent)
        #expect(safe.crisisTrace?.consequence == .saved)
        #expect(safe.era == base.era && safe.disaster == nil)
        #expect(try disk.read(.beforeImpact).world == base)
        #expect(try disk.read(.beforeCrisis).world.expectsCrisis)
    }

    @Test("拒绝无法出现的预警和无效地块")
    func badSave() {
        var w = armed(World(seed:88),.solar,.damage)
        #expect(!w.isConsistent)
        w.crisis?.omen = Threat(kind:.quake,tile:-2,consequence:.damage)
        #expect(!w.isConsistent)
        w.crisis?.omen = Threat(kind:.quake,tile:3,consequence:.collapse)
        #expect(!w.isConsistent)
        w.crisis?.omen = Threat(kind:.quake,tile:3,consequence:.damage)
        #expect(w.isConsistent)
        w.crisis?.remaining = 0
        #expect(!w.isConsistent)
    }

    @Test("同一镜头有八种独立征兆，减少动态效果时冻结姿态并保持天空透明")
    func warnings() throws {
        let base = World.showcase(.orbital)
        var strip = Strip()
        var images = Set<[Ink]>()
        let view = Viewport(width:540,band:36)
        for kind in Calamity.allCases {
            let w = armed(base,kind,.damage)
            var s = SceneInput(time:1)
            s.reduced = true
            s.showMoon = false
            s.showSun = false
            s.vehicle = 0
            let image = strip.paint(w,in:view,input:s)
            #expect(image.pixels.prefix(view.width*view.sky).allSatisfy { $0 == 0 })
            s.time = 4
            let next = strip.paint(w,in:view,input:s)
            let x = Int(World.center(w.threat!.tile)*Double(view.width))
            let left = max(0,x-22)
            let right = min(view.width,x+22)
            for j in 24..<40 {
                let a = (left..<right).map { image.read($0,j) }
                let b = (left..<right).map { next.read($0,j) }
                #expect(a == b)
            }
            images.insert(image.pixels)
        }
        #expect(images.count == Calamity.allCases.count)
    }
}

@Suite("河灯、风鲤与小帆")
struct FolkTests {
    @Test("同一风土一天一页，三种节日同样可以在营地举行", arguments:Homeland.allCases)
    func festivals(_ region: Homeland) throws {
        var world = World(seed:1673,homeland:region)
        let first = world.gatherAtHome()
        let record = try #require(first)
        #expect(record.homeland == region && record.ceremony == .homecoming)
        #expect(record.tile == region.gatheringPlace)
        let repeated = world.gatherAtHome()
        #expect(repeated?.id == record.id)
        let copy = try restored(world)
        #expect(copy == world)
        var film = Retelling(record,in:world,width:1164)
        var projector = Strip()
        var atTime = [Double:[Ink]]()
        let view = Viewport(artWidth:1164,sky:14)
        for t in [1.3,3.7,5.6,3.7,1.3] {
            let (stage,s) = film.frame(at:t,in:world,width:1164,sun:false,moon:false)
            #expect(s.ceremony?.actor(in:stage) != nil)
            #expect(stage.homeland == region)
            let art = projector.paint(stage,in:view,input:s)
            var neutral = s
            neutral.ceremony = nil
            let almost = projector.paint(stage,in:view,input:neutral)
            let visible = art.pixels != almost.pixels
            #expect(visible)
            #expect(art.pixels.prefix(view.width*view.sky).allSatisfy { $0 == 0 })
            if let old = atTime[t] {
                let matched = old == art.pixels
                #expect(matched)
            }
            atTime[t] = art.pixels
        }
        #expect(copy == world)
        for _ in 0..<World.ticksPerDay { world.step() }
        let later = world.gatherAtHome()
        #expect(later?.id != record.id)
        world = armed(world,.fire,.damage)
        let cancelled = world.gatherAtHome()
        #expect(cancelled == nil)
    }
}
