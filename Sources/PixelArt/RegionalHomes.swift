import WorldCore

extension Raster {
    /// Whitewashed gable ends extend above a dark, low roof. The wall steps
    /// are left unoutlined inside to keep the silhouette quiet at Dock scale.
    mutating func canalHome(_ x: Int, _ v: Int, _ tall: Bool, _ phase: Int) {
        let w = 12+v, h = (tall ? 16 : 10)+(v%2)*2
        box(x-w,0,w*2+1,h+1,P.snow,P.slate)
        rect(x+w-4,1,4,h-1,0xc4d3c8)
        trim(x-w-1,0,w*2+3,P.iron)
        for side in [-1,1] {
            let u = x+side*8
            box(u-2,h-8,5,6,P.window,P.wood)
            rect(u,h-7,1,4,P.cedar)
            rect(u-1,h-5,3,1,P.wood)
            if tall {
                rect(u-3,2,6,4,P.pale)
                for d in -1...1 { rect(u+d*2,2,1,4,P.wood) }
            }
        }
        box(x-3,1,7,8,P.bark,P.wood)
        rect(x-2,2,2,6,P.cedar)
        dot(x+1,4,P.gold)
        if tall {
            box(x-4,9,9,6,P.window,P.bark)
            for i in -1...1 { rect(x+2*i,9,1,6,P.cedar) }
            trim(x-w-2,7,2*w+5,P.slate)
            rect(x-3,7,8,1,P.wood)
        }
        for y in 0...5 {
            rect(x-w-1+y,h+y,2*(w-y)+3,1,y%2 == 0 ? P.edge : P.slate)
            for i in stride(from:-w+2+y,to:w-y,by:5) { dot(x+i,h+y,0x728a91) }
        }
        trim(x-w-3,h-1,2*w+7,0x758a8d)
        trim(x-w+4,h+5,2*w-7,P.iron)
        for side in [-1,1] {
            for j in 0...2 {
                let u = x+(w-j*2)*side
                rect(u-1,h+j*2,3,4,P.snow)
                trim(u-2,h+2+j*2,5,P.iron)
            }
        }
        let dx = phase%24 >= 14 ? 1 : 0
        lantern(x-w-1-dx,h-5)
        if tall { lantern(x+w+1+dx,h-5) }
    }

    func plankColor(_ v: Int) -> Ink { [0x92513b,0x9c4d3a,0x71504b,0x9f6941][v%4] }

    mutating func machiya(_ x: Int, _ v: Int, _ tall: Bool, _ phase: Int) {
        let w = 13+v, h = (tall ? 18 : 11)+v%2
        box(x-w,0,w*2+1,h+1,plankColor(v),P.bark)
        for floor in 0..<(tall ? 2 : 1) {
            let y = floor*8+2
            rect(x-w+2,y,2*w-3,6,floor == 1 ? P.canvas : P.window)
            for i in stride(from:-w+2,to:w,by:2) { rect(x+i,y,1,6,P.bark) }
            for i in stride(from:-w+1,to:w,by:6) { rect(x+i,y-1,1,8,P.cedar) }
            rect(x-w+2,y+2,2*w-3,1,P.wood)
        }
        box(x-5,0,11,10,P.dark,P.bark)
        for i in -2...2 { rect(x+i*2,1,1,7,P.wood) }
        for i in -1...1 {
            let flap = (phase/4+i+3)%4 == 1 ? 1 : 0
            rect(x+4*i-1,5+flap,3,5-flap,i == 0 ? P.coral : P.sea)
            dot(x+4*i,8,P.snow)
        }
        trim(x-w-2,9,2*w+5,0x78949b)
        if tall { rect(x-w-1,11,w*2+3,1,P.slate) }
        islandRoof(x,h,w+3,5)
        if v%2 == 0 || tall { carp(x+w+1,h+6,phase,pair:tall) }
        else { box(x-w-2,3,5,7,P.lamp,P.bark) }
    }

    mutating func islandRoof(_ x: Int, _ y: Int, _ w: Int, _ levels: Int) {
        for j in 0..<levels {
            let a = w-j*(w-4)/levels
            rect(x-a,y+j,2*a+1,1,P.edge)
            rect(x-a+1,y+j,a,1,j%2 == 1 ? P.slate : 0x394761)
            rect(x-a+2,y+j,3,1,0x8096a9)
            if j%2 == 0 { rect(x+2,y+j,a-3,1,0x34425b) }
        }
        trim(x-w-1,y-1,2*w+3,0x718798)
        trim(x-5,y+levels,11,P.pale)
        for side in [-1,1] {
            line(x+side*(w-4),y,x+side*(w+1),y+2,P.slate)
            dot(x+side*(w+1),y+3,P.pale)
        }
    }

    /// Timber siding and a covered porch. The cabin grows a loft and a bay
    /// window before the railways replace it with painted boarding houses.
    mutating func timberCabin(_ x: Int, _ v: Int, _ tall: Bool, _ phase: Int) {
        let w = 12+v, h = tall ? 16 : 10
        box(x-w,0,2*w+1,h,plankColor(v),P.bark)
        for j in 0..<(h/2) {
            rect(x-w,j*2+1,w*2+1,1,j%2 == 0 ? P.cedar : 0xcb844a)
            rect(x-w+2,j*2,1,2,P.canvas)
        }
        box(x+w-6,h-2,5,13,P.brick,P.bark)
        trim(x+w-7,h+10,7,P.pale)
        for j in 0...10 {
            let a = (11-j)*(w+2)/11
            rect(x-a,h+j,2*a+1,1,0xce8850)
            for dx in [-1,1] {
                rect(x+dx*a-2,h+j,5,1,P.bark)
                rect(x+dx*a-1,h+j+1,3,1,v%2 == 0 ? P.pine : P.brick)
                dot(x+dx*a,h+j,P.canvas)
            }
        }
        box(x-2,h+1,5,5,P.window,P.bark)
        rect(x,h+2,1,3,P.canvas)
        for dx in [-1,1] {
            sash(x+dx*8-2,2,5,6)
            if tall { sash(x+dx*8-2,10,5,5) }
            rect(x+dx*w,0,2,9,P.bark)
            rect(x+dx*w,0,1,9,P.canvas)
        }
        box(x-3,0,7,9,P.wood,P.bark)
        rect(x-1,5,3,3,P.window)
        trim(x-w-2,8,w*2+6,P.canvas)
        rect(x-w-3,10,2*w+7,1,P.pine)
        rect(x+4,5,2,3,P.lamp)
        if v == 1 || tall {
            let u = x-w, y = h+5
            rect(u,h,1,10,P.bark)
            line(u-3,y+2,u+4,y+2,P.bark)
            rect(u+(phase%32 < 16 ? 2 : -3),y+1,2,3,P.coral)
        }
    }

    mutating func storehouse(_ x: Int, _ region: Homeland, _ phase: Int, wool: Bool) {
        switch region {
        case .jiangnan:
            box(x-16,0,33,18,P.snow,P.slate)
            for i in -2...2 {
                let u = x+i*6
                rect(u-2,1,4,9,P.wood)
                rect(u,1,1,8,P.cedar)
                box(u-2,11,5,5,P.window,P.bark)
                rect(u,12,1,3,P.cedar)
            }
            rect(x-17,8,35,2,P.slate)
            trim(x-18,9,37,P.canvas)
            eaves(x,17,21,7)
            lantern(x-17,12)
            box(x-5,10,11,7,P.brick,P.wood)
            rect(x-3,13,7,1,P.gold)
            rect(x,11,1,5,P.honey)
        case .setouchi:
            for dx in [-13,-5,5,13] { rect(x+dx-1,0,3,16,P.bark) }
            box(x-16,4,33,13,P.canvas,P.wood)
            for i in stride(from:-15,to:16,by:4) { rect(x+i,4,2,13,P.wood) }
            trim(x-18,4,37,P.cedar)
            for j in 0...8 {
                let a = 20-j
                rect(x-a,15+j,2*a+1,1,P.bark)
                rect(x-a+1,15+j,2*a-1,1,j%2 == 0 ? P.cedar : P.gold)
                rect(x+1,15+j,a-1,1,j%2 == 0 ? P.wood : P.cedar)
            }
            trim(x-13,23,27,P.canvas)
            for i in [-8,0,8] { line(x+i-3,21,x+i+2,26,P.bark) }
            box(x-5,5,11,10,P.wood,P.bark)
            rect(x-4,10,9,4,P.sea)
            dot(x,11,P.snow)
            for j in 0...4 { rect(x-5+j,4-j,11,1,P.cedar) }
            carp(x-22,26,phase,pair:true)
            rect(x-22,0,1,13,P.bark)
        case .pacific:
            box(x-20,0,8,17,0xcac6b1,P.slate)
            blob(x-16,17,4,3,P.pale)
            trim(x-21,14,10,P.iron)
            for j in 0...25 {
                let a = j<14 ? 15 : (j<21 ? 15-(j-13)/2 : (26-j)*2)
                rect(x-a,j,2*a+1,1,0xab4032)
                for i in stride(from:-a+1,to:a,by:3) { rect(x+i,j,1,1,P.coral) }
                for side in [-1,1] {
                    let u = x+a*side
                    rect(u-1,j,3,1,j<13 ? P.canvas : P.slate)
                    if j>=13 { dot(u,j+1,P.snow) }
                }
            }
            trim(x-16,12,33,P.snow)
            box(x-7,0,15,13,P.brick,P.canvas)
            line(x-6,1,x+6,11,P.snow)
            line(x-6,11,x+6,1,P.snow)
            rect(x,0,1,12,P.canvas)
            box(x-3,15,7,6,P.window,P.snow)
            rect(x,15,1,6,P.canvas)
            rect(x,25,1,7,P.wood)
            line(x-3,29,x+3,29,P.wood)
            rect(x+(phase/12%2 == 0 ? 2 : -3),28,2,3,P.gold)
        }
        if wool {
            rect(x+21,0,2,15,P.bark)
            trim(x+12,13,18,P.cedar)
            for i in 0...3 {
                let u = x-22+i*8
                box(u,0,9,6,P.snow,P.wood)
                rect(u+1,1,7,2,P.canvas)
                rect(u+4,1,1,5,P.cedar)
            }
        } else { trim(x+10,16,10,P.cedar) }
    }
}
