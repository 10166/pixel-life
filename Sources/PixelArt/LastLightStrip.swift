import Foundation
import WorldCore

/// The same route and signposts condensed to a transparent, 40-pixel strip.
/// No horizon, vignette, fog plane or rain above the normal desktop band.
struct LastLightStrip {
    private var panel: Raster?
    private var key: Identity?
    private struct Identity: Equatable {
        let width, height, lamps: Int
        let region: Homeland
        let dawn: SafeHaven?
    }

    mutating func paint(_ place: LastLight, view: Viewport, input: SceneInput) -> Raster {
        let w = view.width, h = input.groundOnly ? view.band : view.height
        let identity = Identity(width:w,height:h,lamps:place.rescued.count,region:place.region,dawn:place.ending)
        if key != identity {
            panel = Raster.ruinedStrip(place,w,h)
            key = identity
        }
        var r = panel!
        let frame = input.reduced ? 0 : Int(max(0,input.time)*12)%864_000
        let focus = Int((place.position(fraction:input.radioFraction)*Double(w)/Double(LastLight.length)).rounded())
        for site in Refuge.allCases {
            let x = site.position*w/LastLight.length
            let y = site == .relay ? 38 : (site == .garden ? 31 : 26)
            let ready = place.rescued.contains(site) || (site == place.target && place.phase == .escort)
            let bright = ready || input.reduced || (frame/3)%4 < 2
            r.rect(x-1,y-1,3,2,bright ? (ready ? 0xc6f898 : 0xffae4e) : 0x97392c)
            if bright { r.halo(x,y,7,ready ? 0xbaff85 : 0xff8635,143) }
        }
        let origin = LastLight.shelter*w/LastLight.length
        if place.ending == .passage {
            let age = input.reduced ? 190 : min(place.age,190)
            r.rescueBoat(origin-87+age/5,5,phase:frame/2)
        }
        if place.ending == nil {
            // Short rain strokes are restricted to opaque surfaces.
            for i in 0..<(w/11) {
                let f = fleck(i*747+41)
                let u = f%w, v = 38-((f/541+frame*(2+i%3))%37)
                for dv in 0...1 {
                    let c = r.read(u,v+dv)
                    if c != 0 { r.dot(u,v+dv,c.mixed(0xbad9cb,64)) }
                }
            }
        }
        let u = focus + max(0,11-abs(focus-origin)/2)
        r.miniatureRescue(place,at:u,frame:frame)
        r.keepLowestRows(view.band)
        return r
    }
}

private extension Raster {
    mutating func miniatureRescue(_ place: LastLight, at x: Int, frame: Int) {
        let side = place.west ? -1 : 1
        let step = frame*2/3
        if place.phase == .escort, let site = place.target {
            for i in 0..<site.group {
                let u = x-side*(11+10*i)
                let traveler = Raster.pedestrian(color:[0x72a8b7,0xf07d55,0xbcc769][i],layer:false,phase:step+i)
                stamp(traveler,x:u-5,y:5,flip:place.west)
            }
        }
        let light = Raster.pedestrian(color:0xffba42,layer:true,phase:place.walking ? step : 0)
        let buddy = x+side*(place.phase == .searching ? 14+abs(step%12-6) : 13)
        var dog = Raster(width:12,height:9)
        dog.box(2,2,8,4,0xc48542,Patina.night)
        dog.rect(7,4,4,4,Patina.night)
        dog.rect(8,5,2,2,0xe4a151)
        dog.rect(9,4,3,1,Patina.lamp)
        dog.line(3,3,0,6+step%3,Patina.white)
        dog.rect(7,3,2,1,0xe9562f)
        for i in [3,8] { dog.rect(i,place.walking && (step+i)%2 == 0 ? 1 : 0,1,2,Patina.white) }
        stamp(dog,x:buddy-6,y:4,flip:place.west)
        stamp(light,x:x-5,y:4,flip:place.west)
        halo(x+4*side,11,4,Patina.lamp,93)
    }

    static func pedestrian(color: Ink, layer: Bool, phase: Int) -> Raster {
        var p = Raster(width:11,height:16)
        let d = Patina.night, bob = phase%4 > 1 ? 1 : 0
        let s = 1+phase%3
        for i in [-1,1] {
            p.line(5+i,5,5+i*s,0,d)
            p.line(5+i,3,5+i*s,1,0x935534)
            p.rect(5+i*s,0,2,1,d)
        }
        p.box(2,3+bob,7,8,color,d)
        p.box(3,8+bob,7,7,color,d)
        p.rect(5,9+bob,5,4,d)
        p.rect(6,9+bob,3,3,0xffcb83)
        p.dot(8,10+bob,d)
        p.rect(5,13+bob,3,1,color.mixed(Patina.white,111))
        p.rect(3,8+bob,4,1,0xb64625)
        if layer {
            p.box(0,4+bob,4,6,0x704329,d)
            p.rect(0,7+bob,3,1,0xe3974b)
            p.rect(6,5+bob,4,2,d)
            p.rect(9,6+bob,2,2,Patina.white)
        }
        return p
    }

    static func ruinedStrip(_ place: LastLight, _ w: Int, _ h: Int) -> Raster {
        var r = Raster(width:w,height:h)
        let safe = LastLight.shelter*w/LastLight.length
        let wreck = Refuge.tram.position*w/LastLight.length
        let garden = Refuge.garden.position*w/LastLight.length
        let mast = Refuge.relay.position*w/LastLight.length
        let stops = [safe,wreck,garden,mast]
        let d = Patina.night
        r.rect(0,0,w,4,0x263b39)
        r.rect(0,4,w,1,0x69805c)
        for i in stride(from:1,to:w,by:7) {
            r.rect(i,1+fleck(i)%3,3,1,0x466461)
            if fleck(i+1)%3 == 0 { r.thicket(i,5,4,2,Patina.moss) }
        }
        var x = 12
        var building = 0
        while x < w-7 {
            let f = fleck(x*487)
            let y = 12+(f%18)
            if stops.allSatisfy({ abs(x-$0) > 36 }) {
                if building%4 == 2 {
                    r.waysideTree(x,5,15+f%10)
                } else {
                    r.rect(x-10,5,21,y,d)
                    r.rect(x-9,6,19,y-1,0x405350)
                    r.rect(x-9,6,6,y-1,0x2b3d3f)
                    for i in stride(from:6,to:y,by:6) {
                        for j in [-8,-2,4] {
                            r.rect(x+j,i+1,4,4,d)
                            if fleck(x+i+j)%3 == 0 { r.rect(x+j,i+3,2,2,0x87a096) }
                        }
                        r.rect(x-10,i,21,1,0x637260)
                    }
                    r.rect(x+5,y+5,1,4,d)
                    r.ivy(x-10,y+4,8,min(y,13))
                    r.ivy(x+4,y+3,6,7,Patina.moss)
                    r.thicket(x+9,6,5,3)
                    if building%3 == 0 { r.looseWire(x-26,17,x-9,y+3,sag:5,ink:d) }
                }
                building += 1
            } else if stops.allSatisfy({ abs(x-$0)>17 }) {
                r.thicket(x,7,9,6)
            }
            x += 22+(f>>4)%19
        }
        r.strandedTram(wreck,5,compact:true)
        r.box(safe-19,5,39,16,0x734930,d)
        r.rect(safe-5,5,11,12,d)
        r.rect(safe-3,5,7,10,0xf4ae53)
        for j in [-13,9] {
            r.box(safe+j,9,6,8,place.rescued.isEmpty ? Patina.glass : Patina.lamp,d)
        }
        let roof: Ink = place.region == .pacific ? 0xae4e30 : 0x345055
        for i in 0...4 { r.rect(safe-21+i*2,19+i,43-i*4,1,roof) }
        r.rect(safe-23,18,47,1,d)
        r.box(safe-6,21,13,13,0xc78c4c,d)
        r.box(safe-4,23,9,9,Patina.lamp,d)
        r.line(safe-1,25,safe+2,29,d)
        for i in 0...2 { r.rect(safe-8+i*2,33+i,17-i*4,1,roof) }
        switch place.region {
        case .jiangnan:
            for side in [-1,1] {
                r.rect(safe+side*18-1,13,3,5,0xff692b)
                r.line(safe+side*23,22,safe+side*19,19,d)
            }
        case .setouchi:
            r.rect(safe+14,20,1,18,d)
            r.rect(safe+15,33,7,3,0xdc5535)
            r.rect(safe+15,28,6,3,0x78b1bd)
        case .pacific:
            r.box(safe-19,23,9,8,0x935039,d)
            r.rect(safe-20,31,11,2,0x677163)
        }
        r.ivy(safe-21,20,8,8)
        r.ivy(safe+9,22,6,7)
        r.rect(safe-2,3,5,1,0xc77a3c)
        r.halo(safe,10,11,0xf09a43,94)
        r.box(garden-18,5,37,12,Patina.glass,d)
        for j in [-14,-7,1,10] { r.rect(garden+j,7,5,6,d) }
        for q in [-8,8] {
            for j in -8...8 {
                r.rect(garden+q+j,16,1,12-abs(j)/2,j%5==0 ? d : 0x597961)
                r.dot(garden+q+j,27-abs(j)/2,0xb7c078)
            }
            r.ivy(garden+q-5,19,10,7,Patina.moss)
        }
        r.rect(garden,24,1,8,d)
        r.box(mast-18,5,16,13,0x8d6038,d)
        r.ivy(mast-17,18,9,7)
        for side in [-1,1] {
            r.line(mast+side*9,5,mast,37,d)
            for i in 0...3 {
                r.line(mast+side*(8-i*2),6+i*7,mast-side*(6-i*2),13+i*7,0xad5c3d)
            }
        }
        for j in [13,20,27] { r.rect(mast-8,j,17,2,d) }
        r.rect(mast,28,1,11,d)
        if place.ending == .lights {
            for u in stride(from:16,to:w,by:42) {
                r.rect(u,8,2,3,Patina.lamp)
                r.halo(u,9,7,0xff9636,143)
            }
        }
        return r
    }
}
