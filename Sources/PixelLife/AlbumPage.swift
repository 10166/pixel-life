import SwiftUI
import PixelArt
import WorldCore

extension Host {
    var albumPhoto: FamilyAlbum.Page? {
        guard section == .journal, let album, album.pages.indices.contains(albumIndex) else { return nil }
        return album.pages[albumIndex]
    }

    func readFamily(_ id: Int) {
        guard let book = FamilyAlbum(world,household:id) else { return }
        choosePage(.journal)
        album = book
        showFamilyPhoto(book.pages.count-1)
    }

    func showFamilyPhoto(_ index: Int) {
        guard let book = album, book.pages.indices.contains(index) else { return }
        albumIndex = index
        let photo = book.pages[index]
        let scene = photo.image.scene()
        previewWorld = scene
        retelling = nil
        let width = layout.viewport.width
        let street = StreetLayout(scene,width:width,selected:book.household)
        previewCamera = Double(street.people[book.household])/Double(width)
        let hour = photo.person.job == .watch ? 19.8 : (photo.person.stage == .child ? 9.6 : 15.7)
        previewHour = Light(hour:hour - 12 + 24*previewCamera).hour
        previewStart = now
    }

    func visitFamily() {
        let id = album?.household
        let epoch = album?.epoch
        choosePage(.watch)
        followTrain = false
        if let id, world.epoch == epoch, world.people.indices.contains(id) {
            selectedResident = id
        } else { subject = nil }
    }
}

struct AlbumPage: View {
    @ObservedObject var host: Host
    let book: FamilyAlbum
    let photo: FamilyAlbum.Page

    private func row(_ moment: FamilyAlbum.Page, number: Int) -> some View {
        let p = moment.person
        let art = Raster.person(era:moment.image.era,pose:.idle,phase:0,job:p.job,
                                variant:p.id,child:p.child,close:true,stage:p.stage,homeland:moment.image.homeland ?? Homeland.chosen(seed:moment.image.seed,epoch:moment.image.epoch)).illuminated()
        return Button { host.showFamilyPhoto(number) } label: {
            HStack(spacing:12) {
                PixelStamp(image:art.image(),scale:2)
                    .frame(width:46,height:43)
                    .background(Color.stage,in:RoundedRectangle(cornerRadius:6))
                VStack(alignment:.leading,spacing:6) {
                    HStack(spacing:8) {
                        Text(p.name).smallTitle()
                        Text("第 \(p.generation) 代").footnoteStyle()
                        Spacer()
                        if moment.current {
                            Text("开卷时").font(.system(size:11,weight:.medium)).foregroundStyle(Color.script)
                        }
                    }
                    Text("第 \(moment.day) 日  ·  " + p.stage.rawValue + "  ·  " + moment.image.era.title(for:moment.image.route))
                        .footnoteStyle().lineLimit(1)
                }
            }.padding(.horizontal,11).frame(height:62)
                .background(number == host.albumIndex ? Color.paper : Color.clear,in:RoundedRectangle(cornerRadius:8))
                .contentShape(Rectangle())
        }.buttonStyle(.plain).id(number)
    }

    private var index: some View {
        VStack(alignment:.leading,spacing:13) {
            VStack(alignment:.leading,spacing:6) {
                Label("手艺簿　/　" + photo.person.craft,systemImage:"person.text.rectangle")
                    .font(.system(size:17,weight:.bold,design:.serif)).foregroundStyle(Color.pen)
                Text("第 \(book.epoch) 纪　·　\(book.generations) 代人　·　\(book.pages.count) 个片段").footnoteStyle()
            }.padding(.horizontal,21).padding(.top,21)
            ScrollViewReader { reader in
                ScrollView {
                    LazyVStack(spacing:3) {
                        ForEach(Array(book.pages.enumerated()),id:\.offset) { i, moment in
                            row(moment,number:i)
                        }
                    }.padding(.horizontal,10).padding(.bottom,10)
                }
                .defaultScrollAnchor(.bottom)
                .task(id:host.albumIndex) {
                    await Task.yield()
                    if !Task.isCancelled { reader.scrollTo(host.albumIndex,anchor:.center) }
                }
            }
        }.frame(width:282).background(Color.parchment)
    }

    private var footer: some View {
        HStack(spacing:10) {
            if let entry = photo.entry,host.world.journal.contains(where:{ $0.id == entry.id }) {
                Button { host.reveal(entry) } label: {
                    Label("那天的往事",systemImage:"clock.arrow.circlepath")
                }.buttonStyle(FlatButton(ink:.script,paper:.parchment))
            }
            Spacer()
            let canVisit = host.world.epoch == book.epoch && host.world.people.indices.contains(book.household)
            Button(canVisit ? "回到" + host.world.people[book.household].name + "身边" : "回到河湾") {
                host.visitFamily()
            }.buttonStyle(FlatButton(ink:.paper,paper:.pen,x:17,y:9))
        }
    }

    private func turn(_ step: Int) -> some View {
        let destination = host.albumIndex+step
        let allowed = book.pages.indices.contains(destination)
        return Button {
            host.showFamilyPhoto(destination)
        } label: {
            Image(systemName:step < 0 ? "chevron.left" : "chevron.right")
                .frame(width:15,height:16)
        }.buttonStyle(FlatButton(ink:.script,paper:.parchment,x:7,y:5))
            .disabled(!allowed).opacity(allowed ? 1 : 0.35)
            .accessibilityLabel(step < 0 ? "上一个片段" : "下一个片段")
    }

    var body: some View {
        let p = photo.person
        HStack(spacing:0) {
            index
            VStack(alignment:.leading,spacing:13) {
                PreviewScene(host:host,badge:"第 \(photo.day) 日　·　" + photo.name,era:photo.image.era)
                HStack(spacing:8) {
                    Text(photo.heading).font(.system(size:13,weight:.medium)).foregroundStyle(Color.script)
                        .lineLimit(1)
                    Spacer()
                    turn(-1)
                    Text("\(host.albumIndex+1) / \(book.pages.count)").footnoteStyle().monospacedDigit()
                    turn(1)
                }
                HStack(alignment:.firstTextBaseline,spacing:12) {
                    Text(p.name).font(.system(size:23,weight:.bold,design:.serif)).foregroundStyle(Color.pen)
                    Text(p.stage.rawValue + "　·　" + p.habit).footnoteStyle()
                }
                Text(photo.note).font(.system(size:15)).lineSpacing(5).lineLimit(4)
                    .foregroundStyle(Color.pen).fixedSize(horizontal:false,vertical:true)
                HStack(spacing:7) {
                    Image(systemName:"arrow.triangle.branch")
                    Text(p.lineage ?? "第一代，在" + photo.image.tiles[p.home].name + "安家。")
                        .lineLimit(1)
                    if photo.image.people.indices.contains(p.friend) {
                        Spacer()
                        Image(systemName:"person.2")
                        Text("好友 " + photo.image.people[p.friend].name)
                    }
                }.footnoteStyle()
                Spacer(minLength:0)
                footer
            }.padding(.horizontal,25).padding(.vertical,21)
        }
    }
}

