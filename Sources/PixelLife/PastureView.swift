import SwiftUI
import PixelArt
import WorldCore

extension Host {
    func follow(_ animal: PastureAnimal) {
        guard world.disaster == nil else { return }
        let x: Double
        switch animal {
        case .dog:
            guard let dog = world.dog else { return }
            x = presentation.dog ?? dog.x
        case .sheep(let id):
            guard world.flock.indices.contains(id) else { return }
            x = presentation.flock.indices.contains(id) ? presentation.flock[id] : world.flock[id].x
        }
        disarm()
        followTrain = false
        subject = .animal(animal)
        selection = World.tile(at:x)
        camera = x
    }
}

struct FlockMenu: View {
    @ObservedObject var host: Host
    var body: some View {
        Menu {
            if let dog = host.world.dog {
                Button(dog.name + "　·　牧羊犬") { host.follow(.dog) }
            }
            if let herder = host.world.shepherd {
                Button(herder.name + "　·　牧人") {
                    host.disarm()
                    host.followTrain = false
                    host.selectedResident = herder.id
                }
            }
            if let index = (0..<3).first(where:{ host.bird(at:$0) != nil }),
               let flight = host.bird(at:index) {
                Button(flight.kind.rawValue + "　·　跟着鸟群飞") { host.followBird(index) }
            }
            Divider()
            ForEach(host.world.flock) { sheep in
                let key = PastureAnimal.sheep(sheep.id)
                Button(host.world.name(of:key) + (sheep.id == 0 ? "　·　领头羊" : "")) { host.follow(key) }
            }
        } label: {
            HStack(spacing:4) {
                PixelStamp(image:Raster.sheep(phase:0,bell:true).illuminated().image(),scale:1)
                    .padding(2).background(Color.stage,in:RoundedRectangle(cornerRadius:4))
                Text("\(host.world.flock.count) 只羊").smallTitle()
            }
        }.menuStyle(.borderlessButton).fixedSize()
            .accessibilityLabel("牧人、鸟群与小动物").help("跟随牧人、鸟群、牧羊犬或一只羊")
    }
}

struct PastureView: View {
    @ObservedObject var host: Host
    let animal: PastureAnimal
    private var world: World { host.world }
    private var portrait: Raster {
        if animal == .dog {
            return .dog(coat:world.dog?.coat ?? 0,phase:1,running:false,sitting:true)
        }
        return .sheep(phase:0,bell:animal == .sheep(0) && world.era == .camp)
    }
    private var title: String {
        switch animal {
        case .dog: return "牧羊犬  ·  " + (world.dog?.task.rawValue ?? "守着羊群")
        case .sheep(let id):
            let role = id == 0 ? "领头羊" : "羊群"
            if world.dog?.escort == id { return role + "  ·  正在归队" }
            if world.flock.indices.contains(id) {
                let sheep = world.flock[id]
                if world.weather.isWet || world.tiles[World.tile(at:sheep.x)].rain > 0 { return role + "  ·  树下避雨" }
                if sheep.grazing { return role + "  ·  低头吃草" }
            }
            return role + "  ·  寻找新草"
        }
    }

    var body: some View {
        VStack(alignment:.leading,spacing:9) {
            HStack(spacing:12) {
                PixelStamp(image:portrait.illuminated().image(),scale:2)
                    .frame(width:58,height:43).background(Color.stage,in:RoundedRectangle(cornerRadius:8))
                VStack(alignment:.leading,spacing:4) {
                    Text(world.name(of:animal)).font(.system(size:17,weight:.semibold))
                    Text(title).footnoteStyle()
                }
                Spacer()
                Button { host.subject = nil } label: { Image(systemName:"xmark") }
                    .buttonStyle(.plain).accessibilityLabel("停止跟随")
            }
            Text(world.flockDescription(animal)).lineSpacing(3).lineLimit(2)
            HStack(spacing:9) {
                Text("牧人 " + world.shepherdName).footnoteStyle()
                if let dog = world.dog {
                    Text("带羊归队 \(dog.broughtHome) 次").footnoteStyle().monospacedDigit()
                    if let record = world.journal.first(where:{ $0.id == dog.firstReturn }) {
                        Button("第一次归队") { host.reveal(record) }.buttonStyle(.plain)
                            .font(.system(size:12,weight:.medium)).foregroundStyle(Color.script)
                    }
                }
            }
            Spacer(minLength:0)
            HStack {
                Label("跟随至" + world.tiles[host.selection].name,systemImage:"scope").footnoteStyle()
                Spacer()
                if animal == .dog {
                    let other = PastureAnimal.sheep(world.dog?.escort ?? 0)
                    Button("去看" + world.name(of:other)) { host.follow(other) }
                        .buttonStyle(.plain).foregroundStyle(Color.script).font(.system(size:12,weight:.semibold))
                } else if let dog = world.dog {
                    Button("去看" + dog.name) { host.follow(.dog) }
                        .buttonStyle(.plain).foregroundStyle(Color.script).font(.system(size:12,weight:.semibold))
                }
                if let shepherd = world.shepherd {
                    Button("去看牧人") { host.selectedResident = shepherd.id }
                        .buttonStyle(.plain).foregroundStyle(Color.script).font(.system(size:12,weight:.semibold))
                }
            }
        }
    }
}
