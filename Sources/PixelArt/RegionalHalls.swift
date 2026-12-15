import Foundation
import WorldCore

extension Raster {
    mutating func islandKeep(_ x: Int, _ phase: Int) {
        // Broad stone foot, three layers of plaster, dormers and gold ridge tips.
        for j in 0...7 {
            let w = 23-j/2
            rect(x-w,j,2*w+1,1,P.slate)
            for i in stride(from:-w+1+j%2,to:w-2,by:5) {
                rect(x+i,j,4,1,j%3 == 0 ? P.iron : 0x788c96)
            }
        }
        for j in 0...2 {
            let y = 7+j*8, a = 17-j*5
            box(x-a,y,2*a+1,7,P.snow,P.dark)
            rect(x+a-4,y+1,4,5,P.pale)
            for d in stride(from:-a+3,to:a-1,by:5) { rect(x+d,y+2,2,3,P.window) }
            islandRoof(x,y+5,a+4,4)
            if j<2 {
                let u = x+(j == 0 ? -6 : 2)
                for k in 0...4 {
                    rect(u+k-5,y+5+k,11-k*2,1,P.dark)
                    rect(u+k-3,y+5+k,7-k*2,1,P.snow)
                }
                rect(u-1,y+5,3,2,P.window)
            }
        }
        for side in [-1,1] {
            rect(x+side*6,32,1,3,P.gold)
            rect(x+side*7,33,2,2,P.honey)
        }
        box(x-6,0,13,10,P.wood,P.bark)
        rect(x-4,0,9,8,P.edge)
        trim(x-8,9,17,P.cedar)
        carp(x+20,24,phase,pair:true)
        rect(x+20,1,1,11,P.bark)
    }

    mutating func guildHall(_ x: Int, _ phase: Int) {
        for i in [-1,1] {
            let u = x+i*16
            box(u-8,0,17,13,0xca6743,P.bark)
            for j in 0...5 { rect(u-7,j*2+1,15,1,0xec965a) }
            for d in [-5,1] { sash(u+d,3,5,7) }
            trim(u-10,11,21,P.canvas)
            for j in 0...5 {
                rect(u-10+j,13+j,21-2*j,1,P.edge)
                rect(u-9+j,13+j,10-j,1,0x497976)
            }
            rect(u+i*6,0,2,11,P.canvas)
        }
        box(x-11,0,23,18,P.brick,P.bark)
        for dx in [-9,-5,4,8] {
            rect(x+dx,1,2,15,P.snow)
            trim(x+dx-1,14,4,P.canvas)
        }
        rect(x-3,1,7,11,P.bark)
        rect(x-2,2,2,8,P.wood)
        rect(x-2,8,5,2,P.window)
        trim(x-13,0,27,P.pale)
        trim(x-13,15,27,P.snow)
        for i in 0...5 {
            rect(x-13+i*2,17+i,27-i*4,1,P.bark)
            rect(x-10+i*2,17+i,21-i*4,1,P.canvas)
        }
        box(x-6,20,13,10,P.snow,P.wood)
        circle(x,24,4,P.bark)
        circle(x,24,3,P.lamp)
        rect(x,24,1,3,P.edge)
        line(x,24,x+2,23,P.dark)
        trim(x-8,28,17,P.ice)
        for j in 0...4 { rect(x-6+j,30+j,13-2*j,1,j%2 == 0 ? P.pine : 0x3d8f81) }
        for sign in [-1,1] {
            let u = x+sign*22
            rect(u,17,1,6,P.wood)
            let b = phase/5%2
            rect(u-2,22+b,5,1,P.wood)
            rect(u-2,21+b,2,3,P.gold)
        }
    }

    mutating func coastalLookout(_ x: Int, _ region: Homeland, _ phase: Int, _ item: Structure) {
        let dock = item == .stonePier
        let y = dock ? 10 : 19
        trim(x-15,0,31,dock ? P.iron : P.cedar)
        for side in [-1,1] {
            let d = x+side*7
            rect(d-1,0,3,y,P.bark)
            rect(d,1,1,y,P.cedar)
            line(d,2,x-side*6,y-1,P.wood)
            line(d,3,x-side*6,y,P.canvas)
        }
        trim(x-12,y-2,25,P.canvas)
        box(x-8,y,17,7,region == .setouchi ? P.snow : 0xd46c47,P.bark)
        for i in -1...1 { box(x-2+i*5,y+1,5,5,P.window,P.wood) }
        if region == .setouchi {
            islandRoof(x,y+6,12,5)
            carp(x-14,y+9,phase)
            rect(x-14,0,1,y-4,P.bark)
        } else {
            for k in 0...6 {
                let a = 12-k
                rect(x-a,y+6+k,2*a+1,1,k%3 == 0 ? P.dark : P.pine)
                rect(x-a,y+6+k,2,1,P.pale)
            }
            trim(x-6,y+12,13,P.ice)
            for d in [-1,1] { rect(x+d*10,0,1,y,P.canvas) }
        }
        if item == .belfry {
            rect(x,13,1,4,P.wood)
            let u = x+(phase%12 == 1 ? 1 : 0)
            box(u-3,8,7,7,P.gold,P.bark)
            rect(u-2,10,2,4,P.honey)
            trim(u-5,7,11,P.canvas)
        } else if dock {
            for i in 0..<3 { box(x-11+i*5,1,6,5,P.cedar,P.wood) }
        } else { rect(x-1,y+2,2,3,P.lamp) }
    }

    mutating func railwayHome(_ x: Int, _ region: Homeland, _ v: Int) {
        switch region {
        case .jiangnan:
            rowhouse(at:x,v)
            for i in 0...1 {
                let u = x-17+i*17, y = 17 + ((i+v)%2)*4
                for j in 0...2 {
                    rect(u+2*j-1,y+2*j,4,3,P.canvas)
                    trim(u+2*j-2,y+2*j+3,6,P.slate)
                }
                trim(u,9,18,P.ice)
                lantern(u+1,4)
            }
        case .setouchi:
            box(x-15,0,31,19,0xbc7b50,P.wood)
            for y in [3,12] {
                for i in -2...2 { sash(x+i*6-2,y,5,6,i == v-2) }
                trim(x-17,y+5,35,P.slate)
            }
            brickWall(x+8,18,5,11)
            islandRoof(x,19,18,5+v%2)
            box(x-4,0,9,9,P.wood,P.bark)
            rect(x-3,6,7,2,P.lamp)
            for dx in [-18,16] { rect(x+dx,0,2,10,P.bark) }
            trim(x-20,9,40,P.iron)
            for i in 0...6 { rect(x-16+5*i,7+i%2,4,3,i%2 == 0 ? P.sea : P.canvas) }
        case .pacific:
            for i in 0...1 {
                let u = x-9+i*17, y = 18+((v+i)%3)*2
                let body: Ink = [0xb14b3d,0x357472,0xc7903d,0x63658e][(i+v)%4]
                box(u-8,0,17,y,body,P.bark)
                for j in stride(from:1,to:y,by:3) { rect(u-7,j,15,1,body.mixed(P.canvas,42)) }
                for dx in [-6,1] { sash(u+dx,y-9,5,7) }
                rect(u-8,0,2,y,P.canvas)
                box(u-5,0,6,9,P.wood,P.bark)
                sash(u+1,2,5,6)
                trim(u-9,9,19,P.canvas)
                trim(u-10,y-1,20,P.snow)
                for j in 0...6 {
                    rect(u-8+j,y+j,17-j*2,1,P.dark)
                    rect(u-6+j,y+j,13-j*2,1,body)
                }
                box(u-2,y+1,5,4,P.window,P.canvas)
            }
        }
    }

    mutating func steamTerminal(_ x: Int, _ region: Homeland, _ phase: Int, hour: Double?) {
        if region == .jiangnan {
            archStation(at:x,phase,hour:hour)
            for side in [-1,1] {
                let u = x+side*24
                brickWall(u-4,16,9,10)
                sash(u-2,18,5,7)
                trim(u-6,25,13,P.canvas)
                for i in 0...4 { rect(u-6+i,27+i,13-2*i,1,i%2 == 0 ? P.slate : P.edge) }
                lantern(u,10)
            }
            return
        }
        let timber = region == .setouchi
        for i in -2...2 {
            let u = x+i*11
            if timber {
                box(u-5,0,11,20,P.canvas,P.wood)
                for d in [-5,5] { rect(u+d,1,1,20,P.bark) }
                sash(u-3,11,7,8)
            } else {
                brickWall(u-5,0,11,22)
                sash(u-3,12,7,8)
                trim(u-5,20,11,P.canvas)
            }
            rect(u-3,1,7,9,P.edge)
            rect(u-2,6,5,3,P.window)
        }
        if timber {
            islandRoof(x,20,31,7)
            for i in -2...2 { rect(x+i*11,1,2,12,P.wood) }
            trim(x-32,12,65,P.iron)
            for d in [-16,16] { box(x+d-4,10,9,4,P.lamp,P.bark) }
        } else {
            for i in 0...4 { rect(x-27+i,22+i,55-2*i,1,i%2 == 0 ? P.pine : P.slate) }
            trim(x-30,10,61,P.canvas)
            for d in [-22,22] {
                brickWall(x+d-4,19,9,10)
                trim(x+d-5,27,11,P.canvas)
                rect(x+d-1,21,3,5,P.window)
            }
        }
        box(x-9,11,19,17,timber ? 0x895037 : P.brick,P.bark)
        for j in 0...5 { rect(x-12+2*j,27+j,25-4*j,1,j%2 == 0 ? P.dark : P.slate) }
        trim(x-11,25,23,P.canvas)
        terminalClock(x,21,hour:hour,phase:phase)
    }
}
