extension Raster {
    /// The herders gather and bale wool under a double canvas roof. Its painted
    /// band repeats on the taller timber hall of the later confederation.
    mutating func woolDepot(at x: Int, _ phase: Int) {
        for i in [-23,-8,6,21] {
            rect(x+i,0,3,15,P.bark)
            rect(x+i,1,1,13,P.cedar)
        }
        for j in [-12,11] {
            for y in 0...8 {
                let half = 15-y
                let u = x+j
                rect(u-half,13+y,2*half+1,1,P.wood)
                rect(u-half+1,13+y,2*half-1,1,y<2 ? P.sea : P.canvas)
                rect(u-half+2,13+y,half,1,y<2 ? P.blue : P.snow)
                if y > 3 { rect(u+2,13+y,2,1,P.coral) }
            }
            trim(x+j-6,21,13,P.gold)
            rect(x+j-1,22,3,3,P.bark)
        }
        rect(x-25,11,50,2,P.wood)
        for j in -2...2 {
            let u = x+9*j
            rect(u-3,7,6,5,j%2 == 0 ? P.blue : P.coral)
            rect(u-2,6+((phase+j+3)%3)/2,4,2,P.honey)
        }
        for i in -2...2 {
            let u = x+i*9
            box(u-4,0,9,7,i%3==0 ? P.canvas : P.snow,P.bark)
            rect(u-3,1,7,2,0xd49a68)
            rect(u-1,1,2,5,P.cedar)
        }
        flag(x,18,color:P.sea,phase:phase)
    }

    mutating func longhouse(at x: Int, _ v: Int) {
        let roof: Ink = [0x9e4d3f,0xb06740,0x38677b,0x387469][v]
        box(x-17,0,35,13,P.canvas,P.bark)
        for j in -2...2 {
            let u = x+j*7
            rect(u-2,1,2,11,P.cedar)
            box(u,4,5,6,P.window,P.bark)
            rect(u+2,4,1,6,P.wood)
        }
        trim(x-18,10,37,P.gold)
        for j in 0...9 {
            let half = 20-j
            rect(x-half,12+j,half*2,1,P.bark)
            rect(x-half+1,12+j,half*2-2,1,roof)
            rect(x-half+2,12+j,half,1,j%3==0 ? P.canvas : P.cedar)
        }
        trim(x-11,21,23,P.honey)
        for side in [-1,1] {
            line(x+side*9,20,x+side*15,25,P.bark)
            line(x+side*10,20,x+side*16,25,P.canvas)
        }
        box(x-3,0,8,11,P.wood,P.bark)
        rect(x-2,8,6,2,roof)
        rect(x,2,1,6,P.gold)
        if v == 3 { lantern(x+12,7) }
    }

    mutating func council(at x: Int, _ phase: Int) {
        for dx in [-30,23] {
            rect(x+dx,0,2,24,P.wood)
            flag(x+dx,21,color:dx<0 ? P.coral : P.sea,phase:phase)
            rect(x+dx+2,12,3,12,P.coral)
            rect(x+dx+2,16,3,2,P.gold)
        }
        for y in 0...5 { trim(x-23+y,y,46-2*y,P.iron) }
        box(x-18,5,37,13,0xd7915c,P.wood)
        for j in -2...2 {
            let q = x+j*7
            box(q-2,8,5,8,P.window,P.bark)
            rect(q,8,1,7,P.wood)
            rect(q-4,6,2,11,P.snow)
        }
        for y in 0...11 {
            let w = 22-Int(Double(y*y)/8)
            rect(x-w,17+y,2*w+1,1,P.wood)
            rect(x-w+1,17+y,2*w-1,1,0xc37d52)
            rect(x-w+2,17+y,w+2,1,P.canvas)
            rect(x-w+2,17+y,4,1,P.snow)
            if y < 3 { rect(x-w+1,17+y,2*w-1,1,y == 1 ? P.aqua : P.sea) }
            for j in [-1,0,1] where y > 2 {
                rect(x+j*(w/2),17+y,2,1,P.coral)
            }
        }
        trim(x-8,28,17,P.gold)
        rect(x-2,29,5,4,P.sea)
        blob(x,33,2,1,P.gold)
        box(x-5,3,11,14,P.wood,P.bark)
        rect(x,4,1,11,P.gold)
        for side in [-1,1] { lantern(x+side*12,12) }
    }
}
