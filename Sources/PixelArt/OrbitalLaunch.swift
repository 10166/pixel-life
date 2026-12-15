import Foundation

extension Raster {
    /// The reusable pad stays at x=36, y=5, exactly where the SpriteKit
    /// animation takes over. Scaffolding retracts before the first flight frame.
    mutating func gantry(at x: Int, _ phase: Int, launched: Bool, assembly: Double) {
        for i in 0...4 {
            let w = 24-i*2
            rect(x-w,i,2*w+1,1,i<2 ? Port.dusk : Port.alloy)
            if i==4 { rect(x-w,i,2*w+1,1,Port.white) }
        }
        rect(x-10,1,21,2,Port.dusk)
        for dx in stride(from:-9,through:9,by:4) { rect(x+dx,2,2,1,P.lamp) }
        for j in 0...4 {
            let y = 5+j*5
            let a = x-21+j/2
            rect(a,y,10,5,Port.alloy)
            line(a+1,y,a+8,y+4,Port.orange)
            line(a+1,y+4,a+8,y,Port.ember)
            rect(a,y,2,5,Port.dusk)
            rect(a+1,y,1,5,Port.white)
            rect(a+8,y,2,5,Port.ember)
            rect(a-1,y,13,1,Port.shade)
        }
        trim(x-21,29,14,Port.white,shadow:Port.alloy)
        rect(x-15,30,1,4,Port.alloy)
        dot(x-15,34,phase%12<4 ? P.lamp : P.red)
        let reach = launched ? 4 : 10
        for y in [12,22,28] {
            rect(x-12,y,reach,2,Port.ember)
            rect(x-12,y+1,reach,1,Port.orange)
            rect(x-13+reach,y-1,2,3,Port.shell)
        }
        let lift = 5+abs((phase%48)-24)*5/6
        box(x-22,lift,5,4,P.lamp,Port.alloy)
        if !launched {
            var rocket = Raster.rocket
            let height = min(30,7+Int(max(0,assembly)*26))
            if height<30 {
                rocket.keepLowestRows(height)
                rect(x-9,4+height,19,2,Port.alloy)
                rect(x-8,5+height,17,1,Port.orange)
                let spark = x+abs(phase%24-12)-6
                rect(spark-1,6+height,3,1,P.lamp)
                if phase%4<2 { dot(spark+1,8+height,P.signal) }
            }
            stamp(rocket,x:x-7,y:5)
        } else {
            // An orbital clock replaces the departing craft. Its satellite
            // passes behind a little blue globe, then crosses in front of it.
            let u = x+4
            rect(u-2,5,5,10,Port.alloy)
            rect(u-1,6,2,9,Port.tide)
            halo(u,19,13,4,tilt:5,phase:phase,front:false,accent:P.signal)
            circle(u,19,9,Port.dusk)
            circle(u,19,8,Port.sea)
            circle(u-1,20,7,Port.tide)
            blob(u-4,21,3,3,0x6bc47f)
            blob(u-2,18,2,3,0x93d786)
            blob(u+4,20,3,2,0x4db48a)
            rect(u+2,19,3,4,0x90d77a)
            rect(u-4,25,7,1,Port.light)
            rect(u-3,26,6,1,Port.white)
            rect(u-6,23,3,1,Port.white)
            rect(u-3,12,6,1,Port.shade)
            halo(u,19,13,4,tilt:5,phase:phase,front:true,accent:P.signal)
            module(u-10,4,21,7,accent:P.lamp)
        }
        let u = x+19
        rect(u,4,2,14,Port.alloy)
        rect(u-1,5,1,11,Port.white)
        rect(u,16,1,6,Port.shade)
        dot(u,22,P.red)
        module(u-8,1,17,9,accent:P.lamp)
        trim(u-5,12,11,Port.shell)
        rect(u-3,10,7,3,Port.sea)
        rect(u-2,11,5,1,P.signal)
    }

    /// The flight sprite is also drawn without the scene's lighting, so use
    /// actual RGB values for the cabin and the polished ceramic boosters.
    public static let rocket: Raster = {
        var r = Raster(width:15,height:30)
        for dx in [0,11] {
            r.rect(dx,2,4,12,Port.dusk)
            r.rect(dx+1,3,2,11,Port.orange)
            r.rect(dx+1,4,1,10,Port.white)
            r.rect(dx+1,14,2,2,Port.shell)
            r.rect(dx,5,4,3,Port.ember)
            r.rect(dx,0,4,2,Port.alloy)
        }
        for j in 2...29 {
            let a = j<21 ? 4 : (29-j+1)/2
            r.rect(7-a,j,2*a+1,1,Port.dusk)
            if a>0 { r.rect(8-a,j,a,1,Port.white) }
            r.rect(8,j,a-1,1,Port.shade)
            if j>24 { r.rect(7-a,j,2*a+1,1,Port.ember) }
        }
        r.rect(4,7,7,2,Port.ember)
        r.rect(4,18,7,2,Port.orange)
        r.rect(4,20,7,1,Port.ember)
        r.circle(7,14,3,Port.dusk)
        r.circle(7,14,2,Port.tide)
        r.rect(6,15,3,1,Port.light)
        r.rect(5,4,5,2,Port.alloy)
        r.rect(5,0,5,4,Port.dusk)
        r.rect(4,0,7,1,Port.shade)
        r.rect(6,2,3,1,Port.orange)
        return r
    }()
}
