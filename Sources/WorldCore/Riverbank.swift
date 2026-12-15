/// The river is always in the same place. The seeds of the wild plants
/// belong to the land, so a new epoch inherits the same patch of ground.
/// Independent sampling keeps the economic and weather dice untouched.
public enum Riverbank: String, Sendable, CaseIterable {
    case reeds = "芦苇滩"
    case birch = "白桦林"
    case flowers = "花草甸"
}

extension World {
    public var riverbank: Riverbank {
        var flora = Dice(seed:seed ^ 0x1555_7585_8464_CAF5)
        switch flora.pick(3) {
        case 0: return .reeds
        case 1: return .birch
        default: return .flowers
        }
    }
}
