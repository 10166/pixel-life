import AppKit
import Foundation

// Test both forms of the mounted Finder background reference with the OS.
// Resolving never presents UI or mounts an extra volume.
let args = CommandLine.arguments
guard args.count == 5, let width = Int(args[3]), let height = Int(args[4]) else { exit(64) }
let expected = URL(fileURLWithPath:args[1]).standardizedFileURL
let scratch = URL(fileURLWithPath:args[2],isDirectory:true)
let classic = try Data(contentsOf:scratch.appendingPathComponent("alias.bin"))
let bookmark = try Data(contentsOf:scratch.appendingPathComponent("bookmark.bin"))
guard let legacy = CFURLCreateBookmarkDataFromAliasRecord(nil,classic as CFData)?.takeRetainedValue() else {
    print("FAIL Finder alias conversion")
    exit(1)
}
for item in [legacy as Data,bookmark] {
    var stale = false
    let url = try URL(resolvingBookmarkData:item,options:[.withoutUI,.withoutMounting],
                      relativeTo:nil,bookmarkDataIsStale:&stale)
    guard url.standardizedFileURL.path == expected.path else { print("FAIL Finder background URL"); exit(1) }
}
let size = NSSize(width:width,height:height)
guard let artwork = NSImage(contentsOf:expected),artwork.size == size,artwork.representations.count == 2 else {
    print("FAIL Finder image size"); exit(1)
}
for density in [1,2] {
    guard artwork.representations.contains(where:{ rep in
        rep.size == size && rep.pixelsWide == width*density && rep.pixelsHigh == height*density
    }) else { print("FAIL missing \(density)× TIFF data"); exit(1) }
}
print("PASS macOS resolves the alias and bookmark · \(width) × \(height) pt · 1× + 2×")
