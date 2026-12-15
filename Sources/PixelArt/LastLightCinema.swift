import Foundation
import WorldCore

extension Refuge {
    // The coat and belongings follow each person from their original
    // shelter to the walk home and their place beside the clock.
    var travelers: [Int] {
        switch self { case .tram: [1,2,3]; case .garden: [4,5]; case .relay: [6] }
    }
}

/// A 2× window onto a continuous line. The foreground, rain and party move
/// independently from the cached city. Only one city plate is kept at a time.
public struct LastLightCinema: Sendable {
    public static let width = 427, height = 148
    private var plate: Raster?
    private var region: Homeland?
    private var windows = -1
    private var ending: SafeHaven?
    private var city: Raster?
    private var origin: Nightfall?

    public init() {}

    public mutating func frame(_ place: LastLight, time: Double, fraction: Double = 0,
                               center: Int? = nil, reduced: Bool = false, town: World? = nil,
                               light: Light = Light(hour:17.5)) -> Raster {
        if plate == nil || region != place.region || windows != place.rescued.count ||
                ending != place.ending || origin != place.origin {
            origin = place.origin
            city = nil
            plate = .abandoned(place,street:town?.beforeNight(place))
            region = place.region
            windows = place.rescued.count
            ending = place.ending
        }
        let focus = Int(place.position(fraction:fraction).rounded())
        let middle = center ?? focus
        let start = min(LastLight.length-Self.width,max(0,middle-Self.width/2))
        var r = plate!.slice(start..<(start+Self.width))
        let frame = reduced ? 0 : Int(max(0,time)*12)%864_000
        let phase = frame/2
        // Glass, signal lights and the slow glow above the hearth.
        let station = LastLight.shelter-start
        let base = 19
        if station > -116 && station < r.width+116 {
            r.halo(station,base+11,21,0xfca446,54+abs(8-phase%16)*4)
            for i in 0..<9 {
                let age = (frame+11*i)%67
                let x = station-33 + age/4 + Int((3*sin(Double(frame+7*i)/14)).rounded())
                let y = base+43+age/3
                let c = r.read(x,y).mixed(0xb7c8ac,99-age)
                r.rect(x,y,4+age/12,2+age/26,c)
            }
            if place.ending == .passage {
                let age = reduced ? 190 : min(190,place.age)
                let boat = station-155+age/3
                for i in 0..<7 {
                    let dx = (phase/2+i*4)%31
                    r.rect(boat-16-dx,26-i%4,4+i%3,1,0xe6b777)
                }
                r.rescueBoat(boat,29+(phase%9>6 ? 1 : 0),phase:phase)
            }
            let seats = [0,-62,-47,-31,40,55,72,-15]
            // The keeper stays behind to tend the fire while we collect
            // the other six. At dawn all eight are visible in one shot.
            let waiting = [7]+place.rescued.flatMap(\.travelers)
            for i in waiting {
                let dx = seats[i]
                let pic = Raster.wanderer(place,kind:i,phase:phase/2+5*i,walking:false)
                r.rect(station+dx-6,18,14,1,Patina.night)
                r.stamp(pic,x:station+dx-10,y:19,flip:dx>0)
            }
        }
        for site in Refuge.allCases {
            let u = site.position-start
            if u < -75 || u > r.width+75 { continue }
            let beacon: (Int,Int)
            switch site {
            case .tram: beacon = (u+37,42)
            case .garden: beacon = (u+2,93)
            case .relay: beacon = (u+5,134)
            }
            let (x,y) = beacon
            let safe = place.rescued.contains(site) || (place.phase == .escort && place.target == site)
            let bright = safe || reduced || [0,1,4,6,7].contains(phase%14)
            r.rect(x-1,y,3,2,bright ? (safe ? 0xb8ef9c : 0xff9c57) : 0xa9452e)
            if bright { r.halo(x,y,9,safe ? 0xb8ff87 : 0xff6a2f,157) }
            if site == .tram {
                for i in 0..<12 {
                    let f = fleck(i*636+5)
                    let q = u-56+(f+phase/3)%103, row = 21+f%6
                    let gain = abs((i*5+phase)%20-10)*11
                    r.rect(q,row,2+i%6,1,r.read(q,row).mixed(0xbcdcc0,gain))
                }
            }
            if !safe {
                let west = site.position < LastLight.shelter
                for (i,kind) in site.travelers.enumerated() {
                    let dx = (west ? -1 : 1)*(19+14*i)
                    let stranded = Raster.wanderer(place,kind:kind,phase:phase+3*i,walking:false)
                    r.stamp(stranded,x:u+dx-10,y:18,flip:!west)
                }
                if place.inRange && place.target == site { r.halo(u+(west ? -19 : 19),32,19,0xffc45d,121) }
            }
        }
        r.distantLife(origin:start,phase:phase,quiet:reduced)
        let actor = focus-start
        r.expedition(place,at:actor,ground:14,frame:frame)
        if place.ending == nil {
            r.drizzle(frame,origin:start,still:reduced)
        } else {
            for i in 0..<48 {
                let f = fleck(i*1293)
                let x = (f%456+frame/(2+f%5))%456-14
                let y = 14+((f/71+frame/5)%90)
                if (phase+i)%16 < 10 { r.dot(x,y,0xfad58a) }
            }
        }
        r.underbrush(start:start,phase:phase)
        if let progress = place.wave(fraction,reduced:reduced), abs(station-r.width/2) <= 30 {
            if city == nil {
                let source = town ?? World.filmTown(place)
                let former = source.beforeNight(place)
                let street = place.restoring ? source :
                    (place.origin?.prior == former.era ? former : World.filmTown(place))
                city = Raster.litStation(street,place:place,light:light)
            }
            if let city {
                let fault = place.restoring ? World.stationTile : (place.origin?.fault ?? World.stationTile)
                let x = min(r.width-1,max(0,r.width/2 + (fault-World.stationTile)*99))
                return r.outage(city,progress:progress,origin:x,restoring:place.restoring)
            }
        }
        return r
    }
}

extension Raster {
    /// Bright oilskin, bedroll, pale reflector, patched boots. The two
    /// halves of the stride trade weight and each foot pauses on contact.
    static func wanderer(_ story: LastLight, kind: Int, phase: Int, walking: Bool) -> Raster {
        let stage = story.origin?.stages[kind] ?? (kind == 2 ? .child : .adult)
        let child = stage == .child
        let person = story.origin?.crew[kind] ?? kind
        let skin = Self.complexion(person)
        let scarf = Self.familyScarf(person)
        var p = Raster(width:20,height:25)
        let coat: [Ink] = [0xe99b36,0x447e85,0xb2513c,0x89905d,0xc2834e,0x589775,0x626984,0x883e2b]
        let shade: [Ink] = [0x804023,0x234448,0x69332a,0x404932,0x74442d,0x244643,0x343747,0x502c27]
        let rim: [Ink] = [0xffde7b,0x84afae,0xf19561,0xc0be7d,0xfac271,0xbdd87c,0xb4b9c7,0xef9566]
        let d = Patina.night
        let a = min(kind,7)
        let step = walking ? phase%8 : 0
        let dy = (walking && [1,2,5,6].contains(step)) || (!walking && phase%23 > 18) ? 1 : 0
        let top = (child ? 5 : 7)+dy
        for leg in 0...1 {
            let side = leg == 0 ? -1 : 1
            let ankle = side*(walking ? [1,0,-2,-3,-4,-2,-1,1][step] : 2)
            let knee = 10+ankle/2+(leg == 1 && step>4 ? 2 : 0)
            let lift = walking && ((step+4*leg)%8==1 || (step+4*leg)%8==2) ? 2 : 0
            for u in 0...2 {
                p.line(9+u,top,knee+u-1,top/2,d)
                p.line(knee+u-1,top/2,9+u+ankle,lift,d)
            }
            p.rect(9+ankle,lift,4,2,d)
            p.rect(9+ankle,lift+1,3,1,0x795238)
            p.rect(knee-1,top/2,2,2,0x40504b)
        }
        let head = top+(child ? 5 : 7)
        p.rect(6,top-1,9,head-top+3,d)
        p.rect(7,top,7,head-top+2,shade[a])
        p.rect(10,top+1,4,head-top,coat[a])
        p.rect(8,top,6,1,coat[a])
        if !child {
            p.box(3,top,6,9,0x493e2f,d)
            p.rect(3,top+5,5,2,0x937043)
            p.rect(4,top+2,2,2,0xc58e52)
            p.rect(2,top+7,6,2,0x25474a)
            p.rect(3,top+9,5,1,0x77937b)
            p.rect(5,top+6,1,4,0x392d23)
        }
        p.rect(8,head,8,8,d)
        p.rect(9,head+8,6,1,d)
        p.rect(7,head+2,2,4,d)
        p.rect(8,head+1,5,5,coat[a])
        p.rect(9,head+3,7,4,coat[a])
        p.rect(10,head+7,5,1,rim[a])
        p.rect(8,head+5,2,1,rim[a])
        p.rect(11,head+1,5,5,0x483429)
        p.rect(12,head+1,4,4,skin.mixed(0x71322a,95))
        p.rect(13,head+2,3,3,skin)
        p.dot(14,head+3,d)
        p.rect(12,head+5,5,1,shade[a])
        p.rect(8,head,6,1,scarf)
        if stage == .elder {
            p.rect(11,head+2,1,3,0xd8d3b7)
            p.rect(13,head+1,3,1,0xeee2cf)
        } else if stage == .apprentice {
            p.rect(6,head-1,3,2,scarf)
        }
        p.rect(9,top+3,2,4,shade[a])
        p.rect(10,top+4,1,3,rim[a])
        p.rect(9,top+2,4,3,coat[a])
        let hand = kind == 0 ? 15 : 12+(step%3)
        p.rect(12,top+2,hand-11,2,0x663e33)
        if kind == 0 {
            p.rect(13,top+3,5,2,d)
            p.rect(17,top+3,2,2,0xffe298)
            p.rect(7,top+1,4,1,0xe8bd69)
        } else if kind == 1 {
            p.rect(9,head+6,9,1,0x9ec2bb)
            p.rect(8,head-1,5,2,0xe4cd8d)
        } else if kind == 2 {
            p.box(10,head+7,4,4,0xf8b951,d)
            p.rect(9,head+5,7,2,0xe48542)
        } else if kind == 3 {
            p.rect(12,head+1,4,1,0xc6bc9e)
            p.rect(10,head,5,2,0x97a598)
        } else if kind == 4 {
            p.rect(6,head+5,13,2,d)
            p.rect(7,head+6,11,1,0xe5bd75)
            p.rect(7,top+1,6,3,0x405c53)
        } else if kind == 5 {
            p.line(4,top+8,3,head+6,0x52613e)
            p.rect(1,head+4,3,2,0x93ba69)
            p.rect(4,head+2,2,3,0xa7cb62)
            p.rect(6,head,3,3,0x8d4329)
        } else if kind == 6 {
            p.rect(4,top+9,1,8,d)
            p.dot(4,top+16,Patina.lamp)
            p.rect(8,head+1,3,5,d)
            p.rect(9,head+2,2,3,0xaba181)
        } else if kind == 7 {
            p.rect(8,head+1,3,5,0x956e58)
            p.rect(9,head+5,4,2,0xc9b398)
            p.rect(15,top+3,2,2,d)
            p.box(14,top-1,4,5,Patina.lamp,d)
        }
        return p
    }

    static func trailDog(_ phase: Int, moving: Bool) -> Raster {
        var p = Raster(width:19,height:14)
        let ink = Patina.night, coat: Ink = 0xcb8343, cream: Ink = 0xffdb95
        let k = moving ? phase%6 : 0
        for i in 0..<4 {
            let u = [4,6,11,13][i]
            let v = moving ? [0,2,2,0,-1,-2][(k+3*i)%6] : 0
            p.line(u,4,u+v,0,ink)
            p.line(u+1,4,u+1+v,1,coat)
            p.rect(u+v,0,2,1,cream)
        }
        let y = moving && k%3 == 1 ? 1 : 0
        p.rect(3,3+y,12,5,ink)
        p.rect(4,4+y,10,3,coat)
        p.rect(6,6+y,7,2,0x6b3d28)
        p.rect(9,4+y,5,2,cream)
        p.rect(12,6+y,5,5,ink)
        p.rect(13,7+y,4,3,coat)
        p.rect(13,10+y,1,3,ink)
        p.rect(16,10+y,1,2,ink)
        p.rect(15,7+y,4,2,cream)
        p.dot(18,8+y,ink)
        p.dot(15,9+y,ink)
        p.rect(12,6+y,3,1,0xd04226)
        p.line(3,5+y,0,9+(phase%5)/2,cream)
        p.line(4,6+y,1,9+(phase%5)/2,coat)
        return p
    }

    mutating func expedition(_ story: LastLight, at x: Int, ground y: Int, frame: Int) {
        let left = story.west, direction = left ? -1 : 1
        let stride = story.walking && frame != 0
        let phase = frame*2/3
        if story.phase == .escort, let site = story.target {
            for i in (0..<site.group).reversed() {
                let u = x-direction*(18+i*14)
                let person = Raster.wanderer(story,kind:site.travelers[i],phase:phase+3*i,walking:stride)
                rect(u-8,y-1,16,1,Patina.night)
                stamp(person,x:u-10,y:y+1,flip:left)
            }
        }
        let ahead = story.phase == .searching ? 19+abs(phase%24-12) : 20
        let dog = x+direction*ahead
        let youth = Raster.wanderer(story,kind:0,phase:phase,walking:stride)
        do {
            // Warm spill is clipped by walls, road and existing props.
            let beam = y+11
            for i in 0..<40 {
                let u = x+direction*(8+i)
                for q in (-i/5)...(i/5) {
                    let v = beam-i/7+q
                    let c = read(u,v)
                    if c != 0 { dot(u,v,c.mixed(0xffdf83,110-2*i)) }
                }
            }
            for k in 1...11 {
                for i in -7...7 {
                    let pixel = youth.read(10+direction*i,k)
                    let u = x+i+(fleck(frame/3+k)%3)-1
                    if pixel != 0 { dot(u,y-k,read(u,y-k).mixed(pixel,83)) }
                }
            }
        }
        if stride && story.ending == nil {
            let progress = phase%4
            let heel = x-direction*(4+progress*2)
            let shine = read(heel,y-1).mixed(0x8bb7b5,150-36*progress)
            rect(heel,y-1,3+progress,1,shine)
            dot(heel-direction*2,y+[0,1,2,0][progress],shine)
            dot(dog-direction*8,y+1+progress%2,shine)
        }
        rect(dog-8,y,16,1,Patina.night)
        stamp(.trailDog(phase, moving:stride || story.phase == .searching),x:dog-9,y:y+1,flip:left)
        rect(x-8,y-1,17,1,Patina.night)
        stamp(youth,x:x-10,y:y,flip:left)
        halo(x+8*direction,y+11,5,Patina.lamp,96)
    }

    mutating func rescueBoat(_ x: Int, _ y: Int, phase: Int) {
        rect(x-24,y,48,4,Patina.dark)
        rect(x-20,y-2,37,2,0x9a492d)
        rect(x-18,y+4,25,2,0xc79551)
        box(x-12,y+5,15,10,0x864b2d,Patina.dark)
        rect(x-10,y+8,11,5,Patina.lamp)
        rect(x-4,y+8,1,5,Patina.dark)
        rect(x-16,y+15,22,2,Patina.night)
        rect(x-9,y+16,1,17,Patina.night)
        rect(x-8,y+28,8,4,0xc7472d)
        rect(x+12,y+4,4,10,0xd88b35)
        line(x+15,y+11,x+19,y+14+(phase%3-1),Patina.dark)
        rect(x+11,y+13,5,4,0xd9934c)
        halo(x-5,y+9,11,0xffbd54,91)
    }

    mutating func distantLife(origin: Int, phase: Int, quiet: Bool) {
        let p = phase%127
        for i in 0...4 {
            let x = (phase*2+1_126+i*7-origin/2)%523-44
            let y = 118+Int(5*sin(Double(p)/12))+i*3
            let d = quiet ? 2 : [0,2,1,-1,-2,-1][(phase+i)%6]
            line(x-2,y+d,x,y,0x2e4c48)
            line(x,y,x+2,y+d,0x2e4c48)
        }
        let u = 477-origin
        if u > -16 && u < width+16 {
            let color: Ink = 0x372f26
            for k in [0,4,13,15] { line(u+k,23,u+k+(k%3-1),17,color) }
            rect(u,22,16,5,color)
            rect(u+1,25,14,2,0x765236)
            rect(u,26,3,2,0xe3c79a)
            let bend = quiet ? 0 : max(0,min(10,2*min(p,39-p)))
            let y = 33-bend
            line(u+13,25,u+17,y,color)
            line(u+14,25,u+18,y,0x6b452e)
            rect(u+15,y-1,6,3,color)
            line(u+16,y,u+14,y+5,color)
            line(u+17,y+1,u+19,y+6,color)
            dot(u+18,y,0xdacf8c)
        }
    }

    mutating func drizzle(_ frame: Int, origin: Int, still: Bool) {
        let t = still ? 0 : frame
        for i in 0..<208 {
            let f = fleck(123*i+4), speed = 3+f%4
            let u = ((f%472 + 866_000 - origin - t/4)%470)-18
            let v = height+12-((f/921 + t*speed)%(height+20))
            let c = read(u,v)
            if c != 0 {
                let rain = c.mixed(0xb7d8d6,32+(i%5)*11)
                line(u,v,u+1,v+speed,rain)
            }
        }
        for i in 0..<60 {
            let f = fleck(i*317)
            let k = (f+t)%25
            guard k < 5 else { continue }
            let u = (f%460 + 1_840-origin) % 460
            let y = 2+(f>>8)%12
            let c = read(u,y).mixed(0xa9d0c4,100-k*15)
            rect(u-k,y,2*k+1,1,c)
            if k < 3 { dot(u+1,y+2,c) }
        }
    }

    mutating func underbrush(start: Int,phase: Int) {
        // Close fronds pass the lens slightly faster than the buildings.
        let shift = start*6/5
        let fg: [Ink] = [0x08191e,0x0e2525,0x17372c,0x244632,0x37603f,0x5e7b45]
        for n in 0..<24 {
            let u = n*67-shift + fleck(n)%23
            guard u > -55, u < width+55 else { continue }
            let k = fleck(n*11)%9
            thicket(u,0,23+k,5+k,fg)
            for i in 0...6 {
                let side = (i%2 == 0 ? -1 : 1)
                let x = u+i*6-14
                let len = 6+fleck(i+n)%11
                let bend = side*(4+len/3)+phase%28/16
                line(x,0,x+bend,len,fg[2])
                for j in stride(from:2,to:len,by:3) {
                    let dx = x+j*bend/len
                    line(dx,j,dx+3,j+3,fg[1+j%3])
                    line(dx,j,dx-4,j+2,fg[2])
                }
            }
        }
    }
}
