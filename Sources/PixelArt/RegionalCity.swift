import Foundation
import WorldCore

extension Raster {
    mutating func seafront(_ x: Int, _ region: Homeland, _ v: Int, _ phase: Int) {
        switch region {
        case .jiangnan:
            let floors = 4+v%2
            let h = 6*floors
            box(x-11,0,24,h,0x96b5bb,P.slate)
            rect(x-10,1,4,h-1,P.ice)
            for i in 0..<floors {
                let y = h-6*i, offset = i%2
                let u = x-15+offset*4
                box(u,y-6,25,7,0x326081,P.slate)
                for j in 0...3 { rect(u+2+j*6,y-5,4,4,(i+j+v)%3 == 1 ? P.window : P.glass) }
                rect(u+1,y-2,22,1,0x8ec6d2)
                trim(u-1,y-1,27,P.snow)
                rect(u-1,y-4,3,5,P.ice)
                if offset == 0 { rect(u+4,y-5,6,1,P.aqua) }
            }
            box(x-6,h+1,13,4,P.glass,P.iron)
            rect(x-1,h+2,2,3,P.snow)
            rect(x+7,0,5,h,P.slate)
            rect(x+8,1,1,h-1,P.aqua)
            rect(x+8,1+abs(phase%40-20),3,3,P.lamp)
            trim(x+6,h-1,8,P.snow)
        case .setouchi:
            apartment(at:x,v)
            let u = x+12, h = 16+v*2
            box(u,0,8,h,0x738e93,P.slate)
            for j in 0..<h/5 {
                rect(u+1,j*5+1,5,3,P.window)
                rect(u+1,j*5+3,5,1,P.ice)
                rect(u,j*5,9,1,P.coral)
            }
            trim(u-1,h,10,P.snow)
            box(x-14,0,15,8,P.glass,P.slate)
            for i in -2...1 { rect(x-5+i*4,6,4,2,i%2 == 0 ? P.sea : P.ice) }
            rect(x-14,4,14,1,P.signal)
        case .pacific:
            let h = 26+v*2
            for j in 0...2 {
                let u = x-16+j*10, top = h-abs(v%3-j)*6
                box(u,0,12,top,0x477f99,P.slate)
                for i in 0..<(top-1)/4 {
                    let y = top-i*4-4
                    rect(u+1,y,10,3,(i+j)%3 == 0 ? P.window : P.glass)
                    rect(u+2,y,2,3,0x6db4c2)
                    rect(u+5,y,1,3,P.slate)
                    rect(u,y-1,12,1,P.pale)
                }
                rect(u,1,2,top-1,j == 0 ? P.coral : P.iron)
                trim(u-1,top-1,14,P.snow)
                rect(u+4,top+1,5,2,P.iron)
            }
            box(x-10,0,24,8,0x606879,P.slate)
            rect(x-8,2,19,4,P.window)
            trim(x-12,6,28,P.coral)
            for u in [-4,2,8] { rect(x+u,1,1,6,P.pale) }
        }
    }

    mutating func electricTerminal(_ x: Int, _ region: Homeland, _ phase: Int) {
        northStation(at:x,phase)
        // Start at the common glass boarding area, retaining the exact door line.
        switch region {
        case .jiangnan:
            for i in -34...34 {
                let h = 25+abs(i*i)/151
                let u = x+i
                rect(u,25,1,h-23,P.sea)
                rect(u,h,1,3,P.ice)
                dot(u,h+2,P.snow)
                if i%4 == 0 { rect(u,25,1,h-25,P.glass) }
            }
            for u in [-17,17] { line(x+u,11,x+2*u,31,P.pale) }
            trim(x-6,28,13,P.signal)
        case .setouchi:
            for i in -2...2 {
                let u = x+i*12
                for j in 0...4 {
                    rect(u-5+j,28+j,11-j*2,1,j == 4 ? P.snow : 0x6299b0)
                    rect(u-6+j,28+j,2,1,P.ice)
                    rect(u+5-j,28+j,1,1,P.snow)
                }
            }
            rect(x-32,25,65,2,P.coral)
            for j in [-27,27] {
                rect(x+j-1,2,3,24,P.slate)
                rect(x+j,2,1,24,P.ice)
            }
        case .pacific:
            for i in -34...34 {
                let h = 29+Int(5*sqrt(max(0,1-Double(i*i)/1156)))
                rect(x+i,25,1,h-24,P.slate)
                rect(x+i,26,1,h-27,i%6 == 0 ? P.iron : P.glass)
                dot(x+i,h,P.coral)
                dot(x+i,h-1,P.gold)
            }
            for side in [-1,1] {
                for i in 0...2 { line(x+side*(27+i),11,x+side*(18+i),32,P.coral) }
            }
        }
    }

    /// Extra spans and river customs live outside the track cache, since
    /// they have their own shadows and the ferry can replace the entire span.
    mutating func waterfront(_ world: World, _ path: Corridor, _ light: Sunlight, phase: Int) {
        let era = world.era
        guard era >= .village, !world.ferryOnly else { return }
        let a = path.riverStart, b = path.riverEnd
        let span = b-a
        guard span >= 27 else { return }
        let y = (era == .steam ? 6 : (era >= .electric || era == .kingdom ? 12 : 7))
        switch world.homeland {
        case .jiangnan:
            if era == .kingdom || era >= .electric {
                let x = a+3+(phase*max(1,span-7)/96)
                let h = 2+phase/6%2
                rect(x-3,h,7,1,light.color(P.cedar))
                rect(x-2,h+1,5,2,light.color(P.coral))
                rect(x-1,h+2,3,2,light.color(P.lamp))
                rect(x-1,0,3,1,light.color(P.gold))
            }
            if era < .electric {
                for x in [a,b] {
                    rect(x,y,1,10,light.color(P.wood))
                    rect(x-3,y+9,7,1,light.color(P.canvas))
                    blob(x,y+6,2,2,light.color(P.coral))
                    rect(x,y+5,1,3,light.color(P.lamp))
                }
            }
        case .setouchi:
            if era < .steam {
                for j in 0...span {
                    let k = j*(span-j)*18/(span*span)
                    rect(a+j,y+2+k,1,2,light.color(P.coral))
                    if j%6 == 1 { rect(a+j,y,1,k+3,light.color(P.brick)) }
                }
            }
            if era <= .electric {
                var pennant = Raster(width:19,height:24)
                pennant.rect(2,0,1,9,P.bark)
                pennant.carp(2,21,phase,pair:true)
                place(pennant,a+7,y,light)
            } else {
                for i in stride(from:a+1,to:b,by:8) {
                    let k = (phase/2+(i-a)/8)%6
                    rect(i,8+k/2,4,1,light.color(k == 2 ? P.lamp : P.signal))
                }
            }
        case .pacific:
            guard era >= .kingdom else {
                for j in stride(from:a,to:b,by:7) { rect(j,7,2,6,light.color(P.wood)) }
                rect(a,12,span,2,light.color(P.cedar))
                return
            }
            let top = era >= .steam ? 34 : 23
            let depth = max(4,top-y-6)
            let color = light.color(era == .kingdom ? P.cedar : P.coral)
            let edge = light.color(era == .kingdom ? P.wood : P.brick)
            for j in 0...span {
                let u = a+j, h = top-1-j*(span-j)*4*depth/(span*span)
                rect(u,h,1,2,color)
                if j%7 == 0 { rect(u,y+1,1,h-y-1,edge) }
            }
            for u in [a,b] {
                rect(u-2,4,5,top-1,edge)
                rect(u-1,5,2,top-2,color)
                for j in stride(from:y+2,to:top,by:6) { rect(u-2,j,5,2,edge) }
                trim(u-3,top+1,7,color,shadow:edge)
                dot(u,top+3,light.color(P.lamp))
            }
            rect(a,y-1,span,1,color)
        }
    }
}
