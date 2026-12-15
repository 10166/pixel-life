import Foundation
import WorldCore

extension Raster {
    /// A tiny patch of riverbank at the golden hour, drawn on a 128-dot icon grid.
    public static func emblem() -> Raster {
        var r = Raster(width:128,height:128)
        let light = Sunlight(hour:13,weather:.clear)
        for y in 0..<128 {
            let tone = Ink(0x153040).mixed(0x29545c,(125-y)*2)
            r.rect(0,y,128,1,tone)
        }
        for (x,y) in [(27,86),(33,99),(53,105),(80,96),(98,71),(100,89),(22,65),(64,91)] {
            let wide = x == 27 || x == 80
            let t: Ink = wide ? 0xfbea98 : 0x96ccbd
            r.rect(x-1,y-1,2,2,t)
            if wide { r.rect(x-3,y,7,1,t); r.rect(x,y-3,1,7,t) }
        }
        let daylight = Orb(sun:true,view:Viewport(width:100,band:20),light:.init(hour:12),weather:.clear)
        let sun = daylight.image()
        r.stamp(sun,x:77,y:68,scale:1)
        for j in 0..<3 {
            let color: Ink = [0x265257,0x26726a,0x309075][j]
            for x in 0..<128 {
                let h = 31 + Int(6*sin(Double(x)/12+Double(j)*3)) + (2-j)*6
                r.rect(x,0,1,h,color)
            }
        }
        // The same forked poles and vermilion streamer can be found in the camp.
        let tent = Structure.tent.sprite(variant:1)
        var inked = Raster(width:72,height:35)
        inked.place(tent,36,0,light)
        r.stamp(inked,x:-9,y:35,scale:2)
        r.place(.fir(1,snowy:false),25,35,light)
        r.place(.hedge(14),31,35,light)
        r.place(.hedge(10),101,34,light)
        r.rect(0,32,128,4,0xb7ce67)
        r.rect(0,30,128,2,0x418f64)
        for x in stride(from:0,to:127,by:3) {
            let height = fleck(x+756)%6
            r.rect(x,29,2,height,0x7db35c)
        }
        for y in 0..<26 {
            r.rect(0,y,128,1,0x197181)
            for i in 0..<4 {
                let n = fleck(y*8+i)
                if y%3==0 { r.rect(n%128,y,6+n%16,1,n%2 == 0 ? 0x55c2b2 : 0x255671) }
            }
        }
        var sheep = Raster(width:19,height:12)
        sheep.place(.sheep(phase:2,bell:true),9,0,light,flip:true)
        r.stamp(sheep,x:67,y:28,scale:2)
        r.rect(73,32,4,2,0xffb73c)
        for (x,y) in [(26,36),(32,38),(36,35),(55,33)] {
            r.rect(x,y,2,3,0xffde74)
            r.rect(x-1,y+1,4,1,0xffcd57)
        }
        var icon = Raster(width:128,height:128)
        for y in 10...117 {
            for x in 10...117 {
                let dx = abs(Double(x)-63.5)/54.4
                let dy = abs(Double(y)-63.5)/54.4
                let edge = pow(dx,4.7)+pow(dy,4.7)
                if edge > 1 { continue }
                let c = r.read(x,y)
                icon.dot(x,y,edge > 0.90 ? c.mixed(y>50 ? 0x98d4c8 : 0x1b3434,100) : c)
            }
        }
        return icon
    }
}
