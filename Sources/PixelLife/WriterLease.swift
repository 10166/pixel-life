import Darwin
import Foundation

/// A queue serializes writes within one app. A second copy of the app can be
/// started through Xcode or open -n, so arbitrate across processes as well.
/// Keep the lock file in place: deleting it while locked would create two inodes.
final class WriterLease {
    enum Issue: Error { case busy }
    private let descriptor: Int32

    init(_ directory: URL) throws {
        try FileManager.default.createDirectory(at:directory,withIntermediateDirectories:true)
        let path = directory.appendingPathComponent(".bay.lock").path
        let fd = Darwin.open(path,O_RDWR | O_CREAT | O_CLOEXEC | O_NOFOLLOW,0o600)
        guard fd >= 0 else { throw POSIXError(POSIXErrorCode(rawValue:errno) ?? .EIO) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let issue = errno
            Darwin.close(fd)
            if issue == EWOULDBLOCK { throw Issue.busy }
            throw POSIXError(POSIXErrorCode(rawValue:issue) ?? .EIO)
        }
        descriptor = fd
    }
    deinit { Darwin.close(descriptor) }
}
