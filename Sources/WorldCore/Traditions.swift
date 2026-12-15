import Foundation

extension Legend {
    /// Local hour, converted to the city clock only when looking at a memory.
    public var localHour: Double { [7,18.5,5.5,16,21,11,7,15,10,22,0,20.5][id] }

    public func location(in world: World, changed: Bool = false) -> Int {
        switch id {
        case 0:
            switch world.era {
            case .camp: return world.flock.first.map { World.tile(at:$0.x) } ?? world.economy.campTile
            case .village: return changed ? 17 : 12
            case .kingdom: return 12
            case .steam, .electric: return World.stationTile
            case .orbital: return World.launchTile
            }
        case 2: return changed ? 21 : 2
        case 3: return changed ? (world.tiles.first { $0.crater > 0 }?.id ?? 10) : 10
        case 5: return changed ? 8 : 1
        case 7: return changed ? 6 : 16
        case 9: return ValleySong.tile
        case 10: return world.era == .camp ? world.economy.campTile : 20
        case 11: return changed ? (world.tiles.first { $0.crater > 0 }?.id ?? 9) : 9
        default: return [3,6,2,10,6,1,22,16,8,12,21,9][id]
        }
    }

    public var keepsake: String {
        ["缺口铜片","系船石","一根蓝线","篱笆小门","旧灯座","风向标",
         "三孔灯罩","旧车辙","卷云陶罐","空了一拍的谱子","星图石","书屋门牌"][id]
    }

    // In a changed timeline, a chapter describes what actually happened. The full
    // conditional from the design manuscript is reserved for the storybook hint.
    static let branches: [[String]] = [
        [
            "雾被风吹散。阿弥把羊铃交给了爱追风的孩子。",
            "孩子把铜铃挂上磨坊。麦浪一翻，铃就响了。",
            "钟楼朝着西风口开了一扇小窗。风来时，整座城都听见麦浪。",
            "司机把汽笛调成了磨坊转动时的长短声。",
            "北门站的报站声里，能听见风掠过旧麦田。",
            "第一颗卫星发回了一阵有风的麦浪声。"
        ],[
            "急雨卷走了浅滩上的树枝。牧人把羊皮筏拴在河边的石头上。",
            "木桥被雨水冲走。渡娘教女儿辨认旋涡，河上多了一条小船。",
            "新桥合龙，老船夫却没收桨。他的孙子把第一条夜航线画进城图。",
            "行李牌上印着一把桨。哪怕末班车误了点，岸边也总有人等。",
            "地图上有条蓝色虚线。每过一站，夜班渡船就把其中一截点亮。",
            "返回舱溅起的浪花散了。河湾的摆渡人把飞行员和她的行李一起送回家。"
        ],[
            "风把三只雁送去了海滩。阿弥在它们的脚印里尝到了一点咸。",
            "盐粒装满一小船。每逢第一群雁起飞，河湾就派人去海边。",
            "写在蓝线上的信到了港口。驿官第一次把船期也抄进了信里。",
            "汽笛在海雾里停了半刻，雁群从起重机之间穿过去。",
            "港口每天静默两分钟。回来的人隔着玻璃也能听清雁叫。",
            "沿海飞行的观测器把一排小小的脚印传回了盐滩。"
        ],[
            "陨石截断了小径。白尾狐绕着新坑走了一圈，身后多出两行小脚印。",
            "篱笆拐了一个弯。巡田的人总能在坑沿捡到狐狸落下的白毛。",
            "石匠在城边搭了座只到膝盖的桥。夜里，桥面有轻轻的脚步声。",
            "铺轨工多留一座矮桥，白尾狐在第一列火车下面安然走过。",
            "护栏边的计数器每天亮两次，一次出门，一次回家。",
            "第一只被星图标出来的小动物，仍走着那条绕开陨石坑的路。"
        ],[
            "风从水面折回来。孩子追着一片逆流的叶子，找到一眼泉。",
            "泉水从石缝里涌出。今晚第一盏灯从这里出发。",
            "灯会上，卖灯的人总把最小的一盏留给山泉。",
            "修渠的工人绕开一眼泉，让小灯先从水闸过去。",
            "渡船把起点站改名叫泉眼。乘客在夜里看见灯从船尾追上来。",
            "给温室送去的第一瓶水取自泉边。瓶盖上画着一盏小灯。"
        ],[
            "红风筝忽然没了风，落在刚发芽的麦子里。小满带回一副竹骨架。",
            "一场雨落进绑在骨架上的小碗。孩子用炭笔画下第一格水位。",
            "观测员把红色雨滴刻在量筒边，每次写信都照着画一枚。",
            "厂房屋檐挂满了量雨器，工人从滴答声里听出了雨量。",
            "气象台的红色水滴亮了。通勤的人还来得及回家拿伞。",
            "轨道气象站的舱门上，留着一滴由风筝变来的红雨。"
        ],[
            "暴雨盖住了海里的声音。守火的人举起一根火把，把后半句唱完。",
            "孩子把灯罩钻了三个孔，潮水退去时，灯光在河口跳了三次。",
            "守望台学会用三束光报平安。船夫说，海里有谁一直在听。",
            "煤气灯点了又熄，第三次亮起时，蒸汽船边浮出一条鲸。",
            "码头把探照灯转向湾外。值夜的人看见浪花跟着闪了三次。",
            "探测器离开港口，和灯塔互闪了三次。鲸歌的后半句传到了很远的地方。"
        ],[
            "大雪封住山口。牧人踩着冻硬的河面，带回半袋盐。",
            "冰上有了第一排摊位。开春后，小车的辙印消失在水里。",
            "年关开市，盐商把最热的面包送给第一个走过冰桥的人。",
            "炉火把冰面照成橙色，工人排着队买刚出炉的咸面包。",
            "冬天第一班列车抵达前，河边的冰上市集已经开张。",
            "从轨道看下去，湾里多了两排灯。又到卖热面包的季节了。"
        ],[
            "火烧过河岸。阿禾从灰里挑出一小把没坏的蓝麦。",
            "剩下的种子只够种一排。孩子沿着墙根走，替每株麦子浇水。",
            "绘制城图的人把蓝麦涂成一条细线。大家从此认得旧城的边。",
            "铁路从蓝线旁经过。每个车窗都轮流映出一小段麦浪。",
            "温室里有一条没有铺砖的路，蓝麦还沿着旧墙的方向生长。",
            "发射场旁，那条蓝线像一把尺，送走了最后一车种子。"
        ],[
            "有人在空拍上轻轻敲了地面。坐在河边的孩子也跟着敲了一下。",
            "每到该停顿的地方，打谷的人就抬头，等一声从孩子那头传来的回应。",
            "钟楼留出一拍。街巷里亮起灯笼，像是整座城在回答。",
            "汽笛停了一下，工人用扳手在栏杆上敲出了那个音。",
            "值夜班的人在站台敲了一下地砖。街对面的窗灯一起亮了。",
            "接收机在空拍上亮了一瞬，远处有人学会了回答。"
        ],[
            "石头上有六个圆孔，旁边还空着一个位置。孩子说，那儿也许住过一颗星。",
            "播种时，大家把第七粒麦子放在石头旁边，等它自己回答。",
            "画星图的人没有填上那块空白。有人把一支笔留在了图边。",
            "工匠磨好一枚钻头，又把它收回盒子。第七颗星还没有出现。",
            "计算机画出一条能绕过河湾的轨道。孩子拿着石头等在楼下。",
            "第一颗卫星升起时，最后一个小孔钻好了。光刚好从里面穿过去。"
        ],[
            "雨把旧坑灌成小池塘。入夜后，第一点萤火从水边升起来。",
            "孩子把识字用的木片带到池塘边。萤火虫落在还没学过的字上。",
            "先生把课桌搬出院门。露天的第一堂课，讲的是陨星怎么落下。",
            "工人下了夜班，沿着绿光走到水边，把今天学会的字写在沙上。",
            "城里每晚留出一圈暗处，灯熄下来，池塘边的晚课就开始了。",
            "飞行员把星图铺在池边。萤火落在图上，添了几颗没有名字的星。"
        ]
    ]
}

extension World {
    /// An illustrated chapter is an independent value. In particular it cannot
    /// advance the real clock or add a satellite to the live civilization.
    public func illustrating(_ story: Int, era: Era, entry: Entry? = nil, changed: Bool = false) -> Self {
        var picture = entry.map { recalling($0) } ?? World.showcase(era,seed:seed,route:route == .pasture ? .pasture : .fields)
        if story == 0 {
            picture.alternateBell = changed
            if era == .camp {
                let x = Self.center(picture.economy.campTile)
                if !picture.flock.isEmpty { picture.flock[0].x = x+0.012 }
                if !picture.people.isEmpty { picture.people[0].x = x-0.009 }
                picture.weather = changed ? .wind : .mist
            }
            if era == .orbital {
                picture.hasLaunched = true
                if picture.satellites.isEmpty { picture.satellites.append(picture.epoch) }
            }
        } else if Legend.book.indices.contains(story) {
            picture.localLegend = story
            picture.alternateLegend = changed
            if story == 7 && changed { picture.weather = .snow }
            if story == 5 && !changed { picture.weather = .wind }
            if story == 11 && changed {
                let place = Legend.book[story].location(in:picture,changed:true)
                picture.tiles[place].crater = 12
                picture.tiles[place].moisture = 98
            }
        }
        return picture
    }
}
