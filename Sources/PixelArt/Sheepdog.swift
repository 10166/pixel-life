import WorldCore

extension Raster {
    /// Three coats. A collie's white blaze, low tail and coloured neckerchief
    /// make it distinct from the fox even on the narrow desktop band.
    public static func dog(coat: Int, phase: Int, running: Bool, sitting: Bool = false,
                           attentive: Bool = false) -> Raster {
        let index = max(0,min(2,coat))
        let fur: Ink = [0xba633b,0xd2a66b,0x344265][index]
        let back: Ink = [0x7d3e36,0xa97549,0x202139][index]
        let lit: Ink = [0xf2984c,0xffdf96,0x617897][index]
        let sock: Ink = 0xfff3cd, shadow: Ink = 0xcfb496
        var r = Raster(width:25,height:19)
        let frame = phase%8, perch = sitting && !running
        let y = running ? [0,0,1,2,2,1,0,0][frame] : 0
        let height = y + (perch ? 0 : 1)
        let wag = (attentive || !running) ? [0,1,2,1,0,-1,-1,0][frame] : [0,0,1,1,1,0,-1,-1][frame]
        let tail = (perch ? 4 : 8)+height+wag
        for i in 0...2 {
            r.line(8,height+5+i,3,tail-1+i,i == 0 ? back : fur)
            r.line(3,tail-1+i,1,tail+i,i == 0 ? shadow : sock)
        }
        if !perch {
            // Diagonal pairs exchange support. Far feet leave the ground first.
            for near in [false,true] {
                let stride = (frame+(near ? 0 : 4))%8
                let reach = running ? [-2,-1,1,3,3,2,0,-1][stride] : (near ? 0 : 1)
                let pickup = running ? [0,0,1,2,2,1,0,0][stride] : (near ? 0 : 1)
                let offset = near ? 0 : 1
                let fore = 14+offset, hind = 7+offset
                let toe = fore + reach
                r.line(hind,5+y,hind-reach-1,2+pickup,near ? fur : back)
                r.line(hind+1,5+y,hind-reach,2+pickup,back)
                r.rect(hind-reach-1,pickup,2,2,near ? sock : shadow)
                r.line(fore,5+y,toe,1+pickup,near ? sock : back)
                r.line(fore+1,5+y,toe+1,1+pickup,near ? shadow : back)
                r.rect(toe,pickup,3,1,near ? sock : shadow)
            }
            r.blob(11,5+y,6,3,back)
            r.rect(6,4+y,11,4,fur)
            r.rect(6,7+y,9,2,back)
            r.rect(7,8+y,8,1,lit)
            r.rect(10,3+y,5,1,shadow)
            r.line(5,5+y,8,7+y,lit)
        } else {
            r.blob(10,4,5,4,back)
            r.blob(10,4,4,3,fur)
            r.rect(7,3,3,3,lit)
            r.rect(7,0,6,1,shadow)
            r.rect(10,0,3,1,sock)
            r.rect(11,3,6,6,back)
            r.rect(12,3,3,6,fur)
            r.rect(14,0,2,6,sock)
            r.rect(16,1,2,6,shadow)
            r.rect(14,0,4,1,sock)
        }
        let neck = height+(perch ? 2 : 0)
        r.rect(14,3+neck,4,5,sock)
        r.rect(14,5+neck,1,3,shadow)
        r.rect(13,7+neck,5,2,P.coral)
        r.rect(13,8+neck,4,1,0xff8451)
        r.rect(12,6+neck,2,2,P.brick)
        r.dot(17,6+neck,P.honey)
        let look = neck + (attentive ? 1 : 0)
        r.rect(14,9+look,7,4,back)
        r.rect(15,8+look,6,4,fur)
        r.rect(15,11+look,6,1,lit)
        r.rect(14,11+look,2,4,back)
        r.dot(16,13+look,back)
        r.rect(19,12+look,2,2,back)
        r.rect(16,8+look,2,5,sock)
        r.rect(16,8+look,6,2,sock)
        r.rect(21,9+look,2,1,sock)
        r.rect(22,9+look,2,2,P.edge)
        if phase%27 != 23 || running || attentive { r.dot(19,10+look,P.edge) }
        if !running && !attentive && phase%14 > 5 { r.rect(20,7+look,1,2,P.pink) }
        return r
    }
}
