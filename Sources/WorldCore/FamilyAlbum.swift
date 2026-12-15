import Foundation

/// A read-only album of one household. Keep a copy of the existing frame
/// references for as long as the reader has this book open. Later births or
/// journal pruning cannot change the page under the reader's finger.
public struct FamilyAlbum: Sendable {
    public let epoch: Int
    public let household: Int
    public let pages: [Page]

    public struct Page: Sendable, Identifiable {
        public let image: Memory
        public let entry: Entry?
        public let person: Resident
        public var id: Int { image.id }
        public var day: Int { 1 + (image.tick-image.dawn)/World.ticksPerDay }
        public var tile: Int { World.tile(at:person.x) }
        public var name: String { image.tiles[tile].name }
        public var current: Bool { image.id == 0 }
        public var heading: String {
            if current { return "翻开手艺簿时" }
            return entry?.title ?? image.era.title(for:image.route)
        }

        public var note: String {
            let scene = image.scene()
            let assignment = person.task(in:scene)
            let work = person.name + "在" + name + assignment + "。"
            let second: String
            if !person.lastEvent.isEmpty && person.lastEvent.count <= 49 {
                second = person.lastEvent
            } else {
                second = person.reason(in:scene).trimmingCharacters(in:CharacterSet(charactersIn:"。")) + "。"
            }
            return work + second
        }
    }

    /// Only true photographs within this epoch are eligible. A reconstructed
    /// era or a new epoch can happen to contain the same numeric slot.
    public init?(_ world: World, household id: Int) {
        guard world.people.indices.contains(id), world.disaster == nil else { return nil }
        epoch = world.epoch
        household = id
        var snapshots = [Page]()
        for frame in world.memories where frame.epoch == world.epoch && frame.people.indices.contains(id) {
            let entry = world.journal.first { $0.id == frame.id && $0.frameID == frame.id && $0.tick == frame.tick }
            let photo = Page(image:frame,entry:entry,person:frame.people[id])
            // Leave one date per age and era. When several miracles happened
            // on the same day, prefer the milestone over the last small cast.
            if let last = snapshots.last, last.day == photo.day && last.image.era == photo.image.era &&
               last.person.generation == photo.person.generation {
                if last.entry?.kind.important != true && photo.entry?.kind.important == true {
                    snapshots[snapshots.count-1] = photo
                }
            } else {
                snapshots.append(photo)
            }
        }
        let now = Memory(id:0,world:world)
        snapshots.append(Page(image:now,entry:nil,person:world.people[id]))
        pages = snapshots
    }

    public var generations: Int { Set(pages.map(\.person.generation)).count }
}

