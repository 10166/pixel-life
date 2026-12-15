import Foundation
import WorldCore

extension Raster {
    /// A secondary livelihood beside the main farm. Its tiny buildings use
    /// the same materials as their neighbours, from wicker to ceramic shells.
    public static func market(_ era: Era, wheat: Bool, work: Int = 2,
                              trading: Bool = false, phase k: Int = 0) -> Raster {
        var r = Raster(width:39,height:30)
        let blue: Ink = 0x66c4ee
        let white: Ink = 0xffedc5
        let walnut: Ink = 0x81483a
        let metal = era >= .electric
        let base = metal ? P.slate : P.bark
        let rail = metal ? P.pale : P.cedar
        r.trim(4,0,31,rail,shadow:base)
        if work < 2 || era == .camp {
            for i in 0...3 {
                let x = 6+i*9
                r.rect(x,0,2,4+2*work,base)
                r.dot(x,4+2*work,white)
            }
            if work > 0 {
                r.rect(6,4,29,1,rail)
                r.line(8,3,14,10,base)
                r.line(14,10,21,3,base)
            }
            if wheat { r.ears(from:20,ground:2,count:4,phase:k/4,young:true) }
            else { r.fleece(x:19,y:2,young:true) }
            return r
        }
        switch era {
        case .camp: break
        case .village:
            if wheat {
                r.rect(5,2,29,2,0x9e613c)
                r.ears(from:7,ground:4,count:7,phase:k/3)
                r.rect(10,6,1,13,walnut)
                r.line(7,16,13,18,P.wood)
                r.line(13,18,16,18+k%2,white)
                r.rect(6,14,7,2,P.wood)
                r.rect(9,13,3,4,P.canvas)
            } else {
                for x in [5,14,23,32] { r.rect(x,2,2,12,walnut) }
                r.rect(4,13,31,2,P.cedar)
                for i in 0...2 {
                    let x = 7+9*i
                    r.rect(x,6+i%2,6,8,white)
                    r.rect(x,11,6,1,i == 0 ? P.coral : 0xe0b563)
                    r.rect(x+(i+k/3)%2,5,5,1,P.canvas)
                }
                r.fleece(x:27,y:2,young:false)
            }
        case .kingdom:
            r.rect(7,2,3,13,P.brick)
            r.rect(30,2,3,13,P.brick)
            r.box(5,3,29,4,walnut,P.bark)
            let fabric: Ink = wheat ? 0x17677a : 0x984e39
            for i in 0..<6 {
                let y = 12+i
                let d = i+i/3
                r.rect(3+d,y,33-2*d,1,fabric)
                for j in 0...3 { r.rect(6+d/2+j*(8-i/2),y,2,1,white) }
            }
            r.rect(3,11,33,1,P.bark)
            for x in [5,11,17,23,29] {
                r.rect(x,9,4,3,fabric)
                r.rect(x+1,10,2,2,P.honey)
            }
            r.flag(24,16,color:wheat ? P.aqua : P.coral,phase:k)
            if wheat { r.ears(from:10,ground:5,count:5,phase:k/3,young:true) }
            else {
                r.fleece(x:14,y:6,young:true)
                r.fleece(x:24,y:6,young:true)
                // A hanging skein and a spindle identify the cloth shop.
                r.rect(8,16,1,6,P.wood)
                r.rect(5,18,7,3,P.snow)
                r.rect(8,18,1,3,P.brick)
                r.line(5,19,2,14,P.honey)
            }
        case .steam:
            // A pair of cranks turn in opposition to drive the sorting belt.
            r.box(5,1,13,17,P.brick,P.bark)
            r.trim(3,17,17,P.slate)
            r.rect(8,12,7,3,P.window)
            r.rect(11,12,1,3,P.wood)
            r.box(17,2,17,7,walnut,P.edge)
            let a = Double(k)*Double.pi/6
            for (x,s) in [(12,1),(28,-1)] {
                r.blob(x,6,5,5,P.slate)
                r.blob(x,6,4,4,P.gold)
                r.blob(x,6,3,3,P.iron)
                let tip = (x+s*Int((cos(a)*3).rounded()),6+s*Int((sin(a)*3).rounded()))
                r.line(x,6,tip.0,tip.1,P.snow)
                r.dot(x,6,P.bark)
            }
            r.trim(17,10,18,P.iron)
            if wheat { r.ears(from:21,ground:12,count:4,phase:k/4) }
            else { r.fleece(x:22+k%7,y:12,young:false) }
        case .electric where !wheat:
            r.box(5,2,28,10,0x406179,P.edge)
            r.rect(6,9,26,1,P.window)
            r.trim(3,12,32,0xe5eddf)
            r.blob(12,15,6,6,P.slate)
            r.blob(12,15,5,5,P.pale)
            r.blob(12,15,3,3,0x295d72)
            let pos = Double(k)*Double.pi/6
            let eye = (Int((cos(pos)*3).rounded()),Int((sin(pos)*3).rounded()))
            r.line(12-eye.0,15-eye.1,12+eye.0,15+eye.1,P.coral)
            r.rect(21,14,6,9,P.iron)
            r.trim(20,22,8,P.snow)
            r.rect(25,10,2,10,P.pale)
            r.rect(20,15,7,1,P.signal)
            for x in [12,20,28] { r.fleece(x:x,y:3,young:true) }
            r.rect(7+k%16,10,4,1,P.lamp)
        case .electric:
            r.box(5,2,29,13,0x2a6077,P.edge)
            r.rect(6,12,27,2,P.glass)
            r.rect(7,3,23,6,0x417e85)
            for x in [7,15,23,31] { r.rect(x,2,1,13,0xdbe7ce) }
            r.ears(from:9,ground:3,count:6,phase:k/3)
            r.trim(2,15,35,P.ice)
            r.rect(8,17,12,3,P.slate)
            r.rect(22,17,8,1,P.pale)
            r.rect(9,18,9,1,blue)
            r.rect(4,2,2,10,P.iron)
            r.rect(32,2,2,10,P.iron)
        case .orbital where !wheat:
            r.trim(7,3,25,P.pale)
            for x in [9,28] {
                r.rect(x,4,2,12,P.violet)
                r.rect(x,7,1,8,P.signal)
            }
            let lift = [0,1,2,3,3,2,1,0][k%8]
            let y = 11+lift
            r.blob(19,y,12,6,0x6b6195)
            r.rect(8,y-2,23,5,0x305275)
            r.trim(6,y-4,27,P.ice)
            r.rect(13,y-4,12,1,P.signal)
            r.fleece(x:19,y:y-2,young:false)
            r.trim(7,y+5,25,P.snow)
            r.rect(13,y+7,12,2,P.violet)
            r.rect(17,y+8,4,1,P.neon)
        case .orbital:
            for x in [10,26] {
                r.rect(x-1,1,3,8,P.violet)
                r.rect(x,3,1,5,P.signal)
            }
            let u = (k/3)%2
            for i in 0...1 {
                let x = i == 0 ? 11 : 26
                let y = i == 0 ? 11+u : 14-u
                r.blob(x,y,8,8,0x27526c)
                r.blob(x,y,6,7,0x3a9c91)
                r.rect(x-5,y+4,3,1,P.ice)
                r.ears(from:x-4,ground:y-4,count:3,phase:k/4,young:true)
                r.trim(x-8,y-6,17,0xd7e7e3)
                r.rect(x-6,y-4,11,1,P.signal)
                r.rect(x-4,y+7,8,2,P.pale)
                r.rect(x-2,y+8,5,1,P.neon)
            }
        }
        if trading {
            let u = 3+(k/4)%2
            r.rect(u,4,1,13,base)
            r.rect(u-2,12,5,5,0xdb623a)
            r.rect(u-1,13,3,3,P.lamp)
            r.rect(u,9,1,3,P.coral)
        }
        return r
    }

    private mutating func ears(from start: Int, ground y: Int, count: Int, phase: Int, young: Bool = false) {
        for i in 0..<count {
            let x = start+4*i
            let top = y+(young ? 4 : 6)+i%2
            let tip = x+(phase+i/3)%2
            line(x,y,tip,top,0x67b970)
            line(x,y+1,x-2,y+3,P.lime)
            rect(tip-1,top-1,3,3,0x3494c0)
            rect(tip,top,1,3,P.ice)
            dot(tip+1,top-1,P.aqua)
        }
    }

    private mutating func fleece(x: Int, y: Int, young: Bool) {
        let w = young ? 3 : 5
        blob(x,y+2,w,2,0xf2cd93)
        blob(x,y+4,w-1,2,P.snow)
        rect(x-1,y+1,2,5,0xb46945)
        rect(x-1,y+5,2,1,P.honey)
    }
}

