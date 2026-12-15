import Foundation
import WorldCore

extension Raster {
    mutating func inhabitants(_ world: World, _ s: SceneInput, _ weather: Weather, phase: Int, costume: Era) {
        let w = width
        let path = Corridor(width:w)
        func tone(_ x: Int) -> Sunlight {
            var light = Sunlight(hour:s.uniformNoon ? 12 : s.light.local(at:Double(x)/Double(w)), weather:weather)
            // Night shifts must remain legible against the train and doorways.
            // Keep lamp colours but lift local contrast on faces and white wool.
            if light.day < 120 { light.day += (120-light.day)/2 }
            if let music = s.music, abs(x-music.center(w)) < 50 {
                // The lamps illuminate only participating pixels, never the sky.
                light.day = max(light.day,Int((168+music.attack*26)*music.ease))
                light.amber = max(light.amber,Int(music.ease*20))
            }
            return light
        }
        let view: StreetLayout
        if let street = s.street, street.width == w && street.people.count == world.people.count &&
            street.flock.count == world.flock.count {
            view = street
        } else {
            view = StreetLayout(world,width:w,selected:s.resident,animal:s.animal,ceremony:s.ceremony,reduced:s.reduced,music:s.music,meeting:s.meeting)
        }
        for id in view.visible where id != view.actor && id != s.witness?.actor {
            let p = world.people[id], x = view.people[id]
            if !s.intersects(x,margin:30) { continue }
            let promenade = costume >= .electric && x >= path.west && x < path.east
            let y = path.walkHeight(x,era:costume,shore:promenade ? 3 : 5)
            let light = tone(x)
            if costume == .village && world.ferryOnly && x > path.riverStart && x < path.riverEnd {
                trim(x-9,3,19,light.color(P.wood))
                rect(x-7,5,15,2,light.color(P.canvas))
                rect(x-7,7,15,1,light.color(P.bark))
            }
            let watch = s.hover.map { abs($0*Double(w)-Double(x)) < 42 } ?? false
            let audience = view.gathering?.direction(at:x)
            let pose: Pose
            if s.reduced { pose = .idle }
            else if p.job == .hide { pose = .fleeing }
            else if view.concert != nil && audience != nil && !watch { pose = .dancing }
            else if watch || audience != nil || p.job == .observe || s.launch { pose = .looking }
            else if s.beat > 0.36 && (10...15).contains(World.tile(at:p.x)) { pose = .dancing }
            else if p.walking { pose = .walking }
            else { pose = p.job == .watch ? .idle : .working }
            let frame: Int
            if pose == .dancing, let music = view.concert {
                frame = music.count*4 + id%2 + min(3,Int(music.sinceHit*12))
            } else { frame = p.id*3 + (p.walking ? phase*2 : phase) }
            let right = watch ? ((s.hover ?? 0)*Double(w)>Double(x)) : (audience ?? p.facingRight)
            // Faces high enough to cross the roof line are fully detailed in
            // both views. Magnifying the scene must not repaint the skyline.
            let art = Raster.person(era:costume, pose:pose, phase:frame, job:p.job,
                                    variant:p.id, child:p.child, close:s.closeUp || y>5, night:light.lit, stage:p.stage,homeland:world.homeland)
            place(art,x,y,light,flip:!right)
            let wet = weather.isWet || world.tiles[World.tile(at:p.x)].rain>0
            if watch && !s.reduced && pose == .looking {
                let side = right ? 1 : -1
                let wave = [0,1,2,1,0,-1,-2,-1][frame%8]
                let palm = x+(6+wave)*side
                let h = y+(p.child ? 9 : 11)
                line(x+5*side,h-4,palm,h+1,light.color(P.wood))
                rect(palm-1,h+1,3,2,light.color(P.canvas))
            } else if wet && (p.id%4 == 1 || p.child) && pose != .fleeing && !s.launch &&
                        (!promenade || x<path.west+24 || x>path.east-24) {
                umbrella(at:x,y:y,age:costume,phase:phase,person:p,right:right,light:light)
            } else if !wet && p.child && p.job == .play && light.lit {
                let u = x+(right ? 11 : -11)+Int(sin(s.time*1.55)*4)
                let h = y+10+Int(cos(s.time*2.15)*5)
                dot(u,h,0xfff991)
                if frame%7 < 4 { dot(u+1,h,0xc3ffa9); dot(u,h-1,0xb8ed4f) }
            }
            if s.resident == p.id && s.closeUp {
                let hat = y + (p.child ? 17 : 20) + (phase%8 < 4 ? 0 : 1)
                for d in 0...3 { rect(x-d,hat+d,2*d+1,1,P.edge) }
                for d in 0...2 { rect(x-d,hat+1+d,2*d+1,1,P.honey) }
            }
        }
        for subject in view.animals.reversed() {
            guard let u = view.position(of:subject), s.intersects(u,margin:24) else { continue }
            let watch = s.hover.map { abs($0*Double(w)-Double(u)) < 40 } ?? false
            let facing = (s.hover ?? 0)*Double(w) > Double(u)
            let feet = world.disaster == nil ? path.walkHeight(u,era:costume) : 5
            switch subject {
            case .sheep(let id):
                if id < 2 && s.witness?.action == .pasture { continue }
                let sheep = world.flock[id]
                let wet = weather.isWet || world.tiles[World.tile(at:sheep.x)].rain > 0
                let grazing = sheep.grazing && !wet && !watch
                place(.sheep(phase:phase+id*3,grazing:grazing,bell:id == 0 && costume == .camp),
                      u,feet,tone(u),flip:watch ? !facing : !sheep.facingRight)
            case .dog:
                if let dog = world.dog {
                    let running = !s.reduced && dog.moving && !watch
                    let frame = running ? Int(s.time*11) : phase
                    let resting = dog.task == .waiting || dog.task == .sheltering
                    place(.dog(coat:dog.coat,phase:frame,running:running,sitting:resting,
                               attentive:watch || dog.task == .fetching),u,feet,tone(u),
                          flip:watch ? !facing : !dog.facingRight)
                }
            }
            if s.animal == subject && s.closeUp {
                let h = min(36,feet + (subject == .dog ? 21 : 16) + (phase%8 < 4 ? 0 : 1))
                for d in 0...3 { rect(u-d,h+d,2*d+1,1,P.edge) }
                for d in 0...2 { rect(u-d,h+1+d,2*d+1,1,P.honey) }
            }
        }
        if let music = view.concert {
            let u = music.center(w), x = view.people[music.player]
            let player = world.people[music.player]
            if s.intersects(x,margin:20) {
                let approach = music.progress < 0.82
                let feet = path.walkHeight(x,era:costume)
                let person = Self.person(era:costume,pose:approach ? .walking : .dancing,
                                         phase:approach ? phase*2 : music.count*4 + min(3,Int(music.sinceHit*12)),
                                         job:player.job,variant:player.id,close:s.closeUp || feet>5,night:tone(x).lit,stage:player.stage,homeland:world.homeland)
                place(person,x,feet,tone(x),flip:approach && x > u)
                if s.closeUp && player.id == s.resident {
                    let marker = min(36,feet+22)
                    for d in 0...3 { rect(x-d,marker+d,2*d+1,1,P.edge) }
                    for d in 0...2 { rect(x-d,marker+1+d,2*d+1,1,P.honey) }
                }
            }
            if s.intersects(u,margin:36) {
                place(.instrument(costume,music:music),u,5,tone(u))
            }
        }
        if s.vignette?.id != 3 && world.disaster == nil && (world.localLegend == 3 || (phase % 96 < 14 && world.day % 5 == 0)) {
            let u = path.center(9) + Int(cos(s.time/4)*42)
            place(.fox(phase),u,5,tone(u),flip:sin(s.time/4)>0)
        }
        // Someone visibly performs the era's craft even when all other workers are en route.
        if costume != .camp && world.disaster == nil {
            let id = [0,8,14,18,14,21][costume.rawValue]
            let x = path.center(id) - min(30, w/50)
            guard s.intersects(x,margin:22), !view.visible.contains(where: { abs(view.people[$0]-x) < 15 }) else { return }
            let sprite = Raster.person(era:costume,pose:s.reduced ? .idle : .working,
                                       phase:phase,job:.work,variant:4,close:s.closeUp,night:tone(x).lit,homeland:world.homeland)
            place(sprite,x,costume >= .electric && id < 20 ? 3 : 5,tone(x))
        }
    }

    mutating func fauna(_ world: World, _ s: SceneInput, _ weather: Weather, phase: Int) {
        let w = width, t = s.reduced ? 1 : s.time
        for i in 0..<3 {
            if let flight = BirdFlight.position(i,world:world,scene:s,width:w),
               s.intersects(flight.x,margin:10) {
                // Keep every wing tip aligned with the magnifier. Only
                // narrow worlds use the shared seven-pixel silhouette.
                let at = Double(flight.x)/Double(w)
                let hour = s.uniformNoon ? 12 : s.light.local(at:at)
                let dark = hour < 5.5 || hour >= 18
                bird(flight,close:w >= 640,night:dark)
                if world.tiles[World.tile(at:at)].ground.water {
                    let u = flight.x
                    let length = flight.gliding ? 4 : 2+flight.stroke%3
                    let ripple = (phase/2+i)%3-1
                    rect(u-length-ripple,2,2*length+1,1,dark ? 0x345378 : 0x255370)
                    rect(u+ripple,1,3,1,dark ? 0x8eabc8 : 0x88d7dd)
                }
            }
        }
        if s.vignette?.id != 6 && world.disaster == nil && (world.localLegend == 6 || world.day%6 == 0) {
            let x = Int(Double(w)*0.949)
            let y = Int(4*cos(t/4))
            if y > -2 {
                blob(x,y,14,4,0x204665)
                rect(x-6,y+4,11,1,0x4995a1)
                line(x+12,y,x+19,y+7,P.sea)
                rect(x+16,y+6,7,2,P.sea)
                if y >= 3 {
                    for i in -2...2 { line(x-7,7,x-7+i*3,14+abs(i)+phase%4,0x97ecf2) }
                }
            }
        }
        if (world.disaster?.age ?? 500) >= 300 && !s.uniformNoon && (s.light.local(at:0.34) > 18 || s.light.local(at:0.34) < 5) {
            for i in 0..<6 {
                let x = Int(0.34*Double(w)) + Int(sin(Double(i)*3.4 + t/3)*39)
                let y = 10 + Int((1+cos(t*0.9+Double(i)))*8)
                if (phase/3+i)%4 != 0 { dot(x,y,0xfff588); dot(x+1,y,0x9cea6d) }
            }
        }
    }

    mutating func streetLife(_ world: World, _ s: SceneInput, _ weather: Weather, phase: Int) {
        let w = width, route = Corridor(width:w)
        let lit = !s.uniformNoon
        for i in 9...19 {
            let u = w*i/24 + 5
            let tone = Sunlight(hour:lit ? s.light.local(at:Double(u)/Double(w)) : 12, weather:weather)
            let pulse = s.beat > 0.5 && i%2 == 0
            if world.era >= .steam {
                let h = world.era == .steam ? 16 : 11
                rect(u,4,1,h-3,tone.color(P.slate))
                switch world.era {
                case .steam:
                    box(u-2,h-2,5,5,tone.color(P.lamp),tone.color(P.dark))
                    rect(u-1,h+3,3,1,tone.color(P.slate))
                case .electric:
                    rect(u,h,5,1,tone.color(P.iron))
                    rect(u+1,h-1,4,1,pulse ? 0xff8e82 : tone.color(tone.lit ? P.lamp : P.pale))
                default:
                    rect(u-1,h-3,3,5,tone.color(P.plum))
                    rect(u,h-2,1,3,pulse ? 0xff9dab : tone.color(P.signal))
                }
            }
        }
        let u = route.center(17)
        if world.era == .steam {
            let count = s.load > 0.6 ? 6 : 3
            for k in 0..<count {
                let age = (phase + 3*k)%11
                let x = u - 17 + (k%2)*11 + age
                let y = 34 + age/3 - (k%2)*4
                blob(x, y, 1+age/4, 1, age < 6 ? 0x9b938d : 0xbbbdba)
            }
        } else if world.era == .electric || world.era == .orbital {
            for j in 0..<6 {
                if (phase*(1+Int(s.load*3))+j*5)%8 < 4 {
                    dot(u-12+j*3,13,world.era == .electric ? 0xffbe69 : 0x74f7ed)
                }
            }
        } else if world.era == .camp && s.load > 0.48 {
            let x = route.center(world.tiles.first(where: { $0.site == .landmark })?.id ?? 12)
            for i in 0..<4 { dot(x + (phase+i*2)%9-4,21+(phase+i*3)%9,0xffbb43) }
        }
        if s.renewal == nil { crafts(world,s,weather,phase:phase) }
    }
}
