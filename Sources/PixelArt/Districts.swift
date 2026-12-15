import Foundation
import WorldCore

extension Structure {
    /// White Tail Lane and Stone Steps retain their local building traditions.
    /// Public services, the rail alignment and central station have fixed sites.
    static func neighbourhood(era: Era, land: Riverbank) -> Structure? {
        switch (era,land) {
        case (.steam,.reeds): .canalLoft
        case (.steam,.birch): .lodge
        case (.electric,.reeds): .gardenFlats
        case (.electric,.birch): .twins
        case (.orbital,.reeds): .biosphere
        case (.orbital,.birch): .sunSpire
        default: nil
        }
    }
}

extension Raster {
    /// Flood marks are visible below the arches. A pulley lifts linen to the
    /// high door of the former boathouse converted into workers' rooms.
    mutating func canalLoft(_ x: Int, _ v: Int, phase: Int) {
        let top = 23 + v%2*2
        brickWall(x-16,0,33,top,0xb45b3b)
        for j in -1...1 {
            let u = x+j*10
            blob(u,6,4,4,P.canvas)
            blob(u,5,3,4,P.bark)
            rect(u-3,0,7,6,P.dark)
            rect(u-2,0,4,6,P.wood)
            rect(u+1,2,1,2,P.lamp)
            sash(u-3,14,6,6,j == v-2)
            trim(u-4,13,8,P.canvas)
        }
        trim(x-17,10,35,P.pale)
        trim(x-17,top-1,35,P.wood)
        trim(x-16,top+1,33,P.cedar)
        for i in 0...2 {
            let a = x-7+i*2
            brickWall(a,top+3+i*2,15-i*4,2)
        }
        box(x-3,top-2,7,9,P.wood,P.bark)
        line(x-2,top-1,x+2,top+4,P.canvas)
        line(x+2,top-1,x-2,top+4,P.canvas)
        rect(x-3,top+7,12,1,P.bark)
        rect(x+6,top+6,3,2,P.iron)
        let lift = abs(phase%24-12)/2
        rect(x+8,15+lift,1,top-8-lift,P.gold)
        box(x+5,13+lift,7,5,P.canvas,P.wood)
        rect(x+7,14+lift,1,3,P.brick)
        rect(x-14,top+2,4,5,P.brick)
        trim(x-15,top+6,6,P.slate)
    }

    /// Timber boarding house beneath two steep slate roofs.
    mutating func lodge(_ x: Int, _ v: Int, phase: Int) {
        for i in 0...1 {
            let u = x-9+i*17
            let h = i == v%2 ? 20 : 16
            brickWall(u-8,0,17,h,0x9f5039)
            for y in stride(from:2,to:h,by:4) { rect(u-7,y,15,1,P.wood) }
            for k in 0...8 {
                rect(u-9+k,h+k,19-2*k,1,P.dark)
                rect(u-8+k,h+1+k,17-2*k,1,P.iron)
                if k < 7 { rect(u-6+k,h+k,13-2*k,1,P.cedar) }
            }
            rect(u-1,h+1,3,3,P.window)
            trim(u-4,h-1,9,P.canvas)
            for sign in [-1,1] { sash(u+sign*4-2,h-8,5,6,sign == 1) }
            box(u-5,0,11,8,P.wood,P.dark)
            rect(u-4,4,9,3,P.window)
            rect(u,1,1,6,P.bark)
            trim(u-7,8,15,P.cedar)
            if i == v%2 {
                brickWall(u+5,h+3,4,7)
                trim(u+4,h+9,6,P.dark)
                let t = (phase/2)%6
                if t < 4 { rect(u+6+t/2,h+11+t,2+t/2,1,P.pale) }
            }
        }
    }

    /// Flood-side apartments step away from the river. Each setback carries
    /// its own planting strip, water rail and an illuminated glass balustrade.
    mutating func gardenFlats(_ x: Int, _ v: Int, phase: Int) {
        box(x+8,0,8,31,0x50718c,P.slate)
        rect(x+12,1,2,29,P.glass)
        rect(x+11,2+abs(phase%48-24),4,3,P.window)
        for i in 0..<5 {
            let u = x-18+i*4, y = i*6, size = 27-i*4
            box(u,y,size,7,P.pale,P.slate)
            rect(u+1,y+2,size-2,4,0x396479)
            for j in 0..<(size-2)/5 {
                rect(u+2+j*5,y+3,4,3,(i+j+v)%3 == 0 ? P.window : P.glass)
            }
            trim(u-2,y+5,size+3,P.snow)
            rect(u-1,y+1,size-3,1,P.aqua)
            let h = 2+(i+v)%3
            rect(u,y+7,3,h,P.pine)
            rect(u+1,y+6+h,2,2,P.leaf)
            dot(u+1,y+8+h,P.lime)
        }
        trim(x+7,30,10,P.snow)
        rect(x+9,32,5,2,P.iron)
    }

    /// Two narrow curtain-wall blocks share a glazed passage and a moving lift.
    mutating func twins(_ x: Int, _ v: Int, phase: Int) {
        for i in 0...1 {
            let u = x-16+i*20
            let h = i == v%2 ? 32 : 25
            box(u,0,13,h,0x356087,P.slate)
            rect(u+1,1,2,h-2,0xa2d5d7)
            for j in 0..<(h-1)/4 {
                let a = u+4, y = h-4-j*4
                rect(a,y,7,3,P.glass)
                rect(a+(j+i)%2*4,y,3,3,j%3 == 0 ? P.window : 0x235572)
                rect(u,y-1,14,1,0x87a9bc)
            }
            trim(u-1,h-1,15,P.snow)
            rect(u+2,h+1,8,2,P.iron)
        }
        box(x-4,16,9,7,P.glass,P.slate)
        trim(x-5,22,11,P.ice)
        rect(x-4,18,9,2,P.window)
        rect(x-3,0,6,14,P.iron)
        rect(x-2,1,3,13,P.slate)
        rect(x-2,2+abs(phase%24-12),4,3,P.honey)
        trim(x-5,14,11,P.pale)
    }

    /// A tall observatory garden and its open lattice balcony.
    mutating func biosphere(_ x: Int, _ v: Int, phase: Int) {
        for sign in [-1,1] {
            line(x+sign*11,2,x+sign*6,16,Port.shell)
            rect(x+sign*11-3,0,7,4,Port.alloy)
        }
        module(x-14,3,29,10)
        bubble(x,15,15,17,v)
        for sign in [-1,1] {
            for k in 0...16 {
                let dx = Int(7*sqrt(max(0,1-pow(Double(k)/17,2))))
                dot(x+sign*dx,15+k,Port.shade)
            }
        }
        trim(x-6,31,13,Port.white)
        rect(x-3,33,7,1,Port.orange)
        module(x-20,10,41,8,accent:P.lamp)
        let u = x+abs(phase%48-24)-12
        rect(u-2,13,5,3,Port.ember)
        rect(u-1,14,3,1,P.lamp)
    }

    /// A mast, offset living capsules and a sun-following panel sail.
    mutating func sunSpire(_ x: Int, _ v: Int, phase: Int) {
        let side = v%2 == 0 ? 1 : -1
        box(x-4,0,9,32,Port.alloy,Port.dusk)
        rect(x-2,0,2,32,Port.white)
        rect(x+2,0,1,32,Port.tide)
        for sign in [-1,1] {
            let u = x+sign*10
            line(u,2,x,14,Port.alloy)
            line(u+1,2,x+1,14,Port.shell)
            module(u-8,2,17,9,accent:P.lamp)
            let y = side == sign ? 18 : 11
            module(u-10,y,21,11)
            roofGarden(u-6,y+10,12,v)
        }
        let pivot = 2+abs((phase/2)%16-8)/3
        for i in 0...16 {
            let u = x-side*(3+i)
            let h = 23+(16-i)*pivot/12
            rect(u,h,1,5,Port.alloy)
            rect(u,h+1,1,3,i%4 == 0 ? Port.shade : P.blue)
            dot(u,h+4,Port.white)
        }
        rect(x-2,31,5,2,Port.orange)
        dot(x,33,P.lamp)
    }
}
