import Foundation
import WorldCore

extension Raster {
    /// Three kinds of carpentry. The roof and the body have separate silhouettes
    /// so they still read at 1:1 on a Retina Dock. All poses use the scene clock.
    mutating func localStructure(_ item: Structure, region: Homeland, style: Int, phase: Int,
                                 hour: Double?) -> Bool {
        let x = 36
        switch item {
        case .tent:
            coastShelter(x,region,style,phase)
        case .hut, .yurt, .court, .longhouse:
            let tall = item.era == .kingdom
            let wool = item == .yurt || item == .longhouse
            switch region {
            case .jiangnan: canalHome(x,style,tall,phase)
            case .setouchi: machiya(x,style,tall,phase)
            case .pacific: timberCabin(x,style,tall,phase)
            }
            if wool {
                for i in 0...1 {
                    let u = x+9+i*5
                    box(u,0,6,5-i,P.canvas,P.wood)
                    rect(u+1,2,4,2-i,P.snow)
                    rect(u+2,1,1,4-i,P.cedar)
                }
                rect(x-8,5,16,3,P.sea)
                for dx in [-6,0,6] { dot(x+dx,6,P.honey) }
            }
        case .granary, .woolDepot:
            storehouse(x,region,phase,wool:item == .woolDepot)
        case .gate, .council:
            switch region {
            case .jiangnan: gate(at:x,phase)
            case .setouchi: islandKeep(x,phase)
            case .pacific: guildHall(x,phase)
            }
            if item == .council {
                for dx in [-21,21] {
                    let u = x+dx
                    rect(u,0,1,17,P.bark)
                    rect(u-2,6,5,11,P.sea)
                    rect(u-2,15,5,2,P.honey)
                    rect(u-2,5,5,1,P.gold)
                    blob(u,10,1,2,P.snow)
                }
            }
        case .stonePier, .watchtower, .belfry:
            guard region != .jiangnan else { return false }
            coastalLookout(x,region,phase,item)
        case .terraceHouse:
            railwayHome(x,region,style)
        case .archStation:
            steamTerminal(x,region,phase,hour:hour)
        case .apartments:
            seafront(x,region,style,phase)
        case .northStation:
            electricTerminal(x,region,phase)
        default: return false
        }
        return true
    }

    /// A streamer ripples from the halyard out to its forked tail.
    mutating func carp(_ x: Int, _ top: Int, _ phase: Int, pair: Bool = false) {
        rect(x,top-14,1,15,P.bark)
        rect(x,top,2,2,P.gold)
        for i in 0...(pair ? 1 : 0) {
            let y = top-3-i*6
            let color = i == 0 ? P.coral : P.blue
            line(x,y+1,x+3,y,P.canvas)
            for j in 0...11 {
                let h = y+[0,1,1,0,0,-1,-1,0][(phase/2+16-j/2+i)%8]
                let u = x+j+3
                rect(u,h-1,1,j > 9 ? 1 : 3,color)
                dot(u,h+1,i == 0 ? P.flame : P.aqua)
                if [0,5,8].contains(j) { rect(u,h-1,1,3,P.snow) }
                if j == 2 { dot(u,h,P.bark) }
                if j > 9 {
                    dot(u,h+2,color)
                    dot(u,h-2,color)
                }
            }
        }
    }

    private mutating func coastShelter(_ x: Int, _ region: Homeland, _ v: Int, _ phase: Int) {
        switch region {
        case .jiangnan:
            // Bent bamboo ribs, overlapping reed mats and a lifted bow.
            for j in 0...15 {
                let a = Int((16*sqrt(max(0,1-pow(Double(j)/16,2)))).rounded())
                rect(x-a,3+j,2*a+1,1,P.bark)
                rect(x-a+1,3+j,2*a-1,1,[0x476875,0x385362,0x3e5e69][(j/4+v)%3])
                rect(x-a+2,3+j,3,1,0x8cbeb1)
                if j%4 == 2 { rect(x-a+1,3+j,a,1,P.iron) }
                if j < 13 {
                    let b = Int(sqrt(Double(169-j*j))*0.53)
                    rect(x+6-b,2+j,2*b+1,1,P.canvas)
                    rect(x+7-b,2+j,2*b-1,1,P.wood)
                    rect(x+6-b/2,2+j,b+1,1,P.bark)
                }
            }
            for j in 0...4 {
                rect(x-18-j,j,36+2*j,1,j == 3 ? P.gold : P.wood)
            }
            line(x-22,4,x-25,8,P.cedar)
            line(x+21,4,x+24,8,P.cedar)
            rect(x-18,3,1,20,P.bark)
            trim(x-20,21,9,P.canvas)
            lantern(x-13+(phase/6)%2,17)
            rect(x-9,7,6,5,P.bark)
            for d in [-8,-6,-4] { rect(x+d,8,1,3,P.lamp) }
        case .setouchi:
            for d in [-11,11] { rect(x+d,0,2,11,P.bark) }
            box(x-10,0,20,10,0xb98953,P.wood)
            rect(x-5,0,8,9,P.bark)
            for j in 0..<16 {
                let h = 18-j
                rect(x-h,7+j,h*2,1,P.bark)
                rect(x-h+1,7+j,h-1,1,j%4 == 0 ? P.honey : 0xe9a056)
                rect(x,7+j,h-1,1,j%4 == 0 ? P.cedar : 0xab6640)
                if j%3 == 0 { rect(x-h+3,7+j,2,1,P.canvas) }
            }
            trim(x-5,22,11,P.wood)
            for j in [-1,1] { line(x,21,x+j*5,26,P.bark) }
            carp(x+14,22,phase)
            for j in 0...6 { rect(x-13+4*j,7-(j%2),2,2,P.canvas) }
        case .pacific:
            for j in 0..<21 {
                let a = 15-j*2/3
                rect(x-a,j,a*2+1,1,j%3 == 0 ? P.wood : 0xb7663e)
                rect(x-a-1,j,3,1,P.bark)
                rect(x+a-1,j,4,1,P.bark)
                rect(x-a,j,2,1,P.canvas)
                rect(x+a,j,2,1,P.cedar)
                if j<12 { rect(x-4+j/3,j,9-j*2/3,1,P.edge) }
            }
            for k in 0...2 {
                let u = x-18-k*3
                line(u,0,x-2-k*3,22,P.pine)
                line(u+1,0,x-k*3,22,k == 1 ? P.wood : P.cedar)
            }
            trim(x-9,21,14,P.gold)
            line(x-5,21,x,26,P.wood)
            line(x-1,21,x-6,26,P.wood)
            for dx in [13,19] { line(x+dx,0,x+dx+2,12,P.bark) }
            rect(x+12,10,11,2,P.wood)
            for i in 0...2 { rect(x+14+i*3,6+(i+phase/5)%2,2,4,i%2 == 1 ? P.ice : P.coral) }
        }
    }
}
