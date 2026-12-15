import Foundation
import Darwin
import Security

/// A prepared update lives on the same volume as its destination. Until
/// commit() the running app is completely untouched.
public struct StagedUpdate: Sendable {
    public let destination: URL
    public let directory: URL
    let candidate: URL
    private let original: Installation
    private let identity: UInt64
    private let release: Release

    public static func preflight(_ url: URL, current: Installation) throws {
        let fm = FileManager.default
        let volume = try url.resourceValues(forKeys:[.volumeIsReadOnlyKey,.isSymbolicLinkKey,.isDirectoryKey])
        guard url.isFileURL, url.pathExtension == "app", volume.isDirectory == true, volume.isSymbolicLink != true,
              !url.pathComponents.contains("AppTranslocation"), volume.volumeIsReadOnly != true,
              fm.isWritableFile(atPath:url.deletingLastPathComponent().path) else { throw UpdateIssue.location }
        guard try Installation(at:url) == current else { throw UpdateIssue.replaced }
    }

    private static func inode(_ url: URL) throws -> UInt64 {
        let attributes = try FileManager.default.attributesOfItem(atPath:url.path)
        guard let number = attributes[.systemFileNumber] as? NSNumber else { throw UpdateIssue.replaced }
        return number.uint64Value
    }

    public init(archive: Data, release: Release, replacing url: URL, current: Installation) throws {
        guard release.supported else { throw UpdateIssue.incompatible }
        guard release.succeeds(current) else { throw UpdateIssue.replaced }
        try release.verify(archive)
        try Self.preflight(url,current:current)
        let fm = FileManager.default
        let scratch = url.deletingLastPathComponent().appendingPathComponent(".PixelLife-"+UUID().uuidString,isDirectory:true)
        let zip = scratch.appendingPathComponent("update.zip")
        let input = scratch.appendingPathComponent("unpacked",isDirectory:true)
        let product = input.appendingPathComponent("一寸文明.app",isDirectory:true)
        let fileID = try Self.inode(url)
        do { try fm.createDirectory(at:scratch,withIntermediateDirectories:false,attributes:[.posixPermissions:0o700]) }
        catch { throw UpdateIssue.location }
        do {
            try archive.write(to:zip,options:.withoutOverwriting)
            // The archive is authenticated before the system extractor sees it.
            let ditto = Process()
            ditto.executableURL = URL(fileURLWithPath:"/usr/bin/ditto")
            ditto.arguments = ["-x","-k",zip.path,input.path]
            ditto.standardError = FileHandle.nullDevice
            try ditto.run()
            ditto.waitUntilExit()
            guard ditto.terminationStatus == 0 else { throw UpdateIssue.archive }
            try Self.validate(product,release:release)
            try fm.removeItem(at:zip)
        } catch {
            try? fm.removeItem(at:scratch)
            throw error
        }
        original = current
        identity = fileID
        self.release = release
        directory = scratch
        candidate = product
        destination = url
    }

    private static func validate(_ app: URL, release: Release) throws {
        let fm = FileManager.default
        let attributes = try app.resourceValues(forKeys:[.isDirectoryKey,.isSymbolicLinkKey])
        let executable = app.appendingPathComponent("Contents/MacOS/PixelLife")
        guard attributes.isDirectory == true, attributes.isSymbolicLink != true,
              fm.isExecutableFile(atPath:executable.path),
              let info = try? Installation(at:app), info.version == release.version,
              info.build == release.metadata.build,
              try Release.digest(Data(contentsOf:executable,options:.mappedIfSafe)) == release.metadata.executableSHA256
        else { throw UpdateIssue.bundle }
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue:kSecCSCheckAllArchitectures | kSecCSStrictValidate)
        guard SecStaticCodeCreateWithPath(app as CFURL,[],&code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code,flags,nil) == errSecSuccess else { throw UpdateIssue.bundle }
    }

    /// On APFS the two names are exchanged atomically. A volume without
    /// RENAME_SWAP retains a backup until both the move and relaunch succeed.
    static func exchange(_ installed: URL, _ staged: URL, backup: URL, trySwap: Bool = true) throws {
        if trySwap && renamex_np(installed.path,staged.path,UInt32(RENAME_SWAP)) == 0 { return }
        let fm = FileManager.default
        try fm.moveItem(at:installed,to:backup)
        do { try fm.moveItem(at:staged,to:installed) }
        catch {
            do { try fm.moveItem(at:backup,to:installed) }
            catch { throw UpdateIssue.retained(backup) }
            throw error
        }
        do { try fm.moveItem(at:backup,to:staged) }
        catch {
            do {
                try fm.moveItem(at:installed,to:staged)
                try fm.moveItem(at:backup,to:installed)
            } catch { throw UpdateIssue.retained(backup) }
            throw error
        }
    }

    /// A save barrier immediately precedes this call. Don't remove the old
    /// bundle until LaunchServices has started the application at its new path.
    public func commit() throws {
        try Self.preflight(destination,current:original)
        guard try Self.inode(destination) == identity else { throw UpdateIssue.replaced }
        try Self.validate(candidate,release:release)
        try Self.exchange(destination,candidate,backup:directory.appendingPathComponent("original.app"))
        do { try Self.validate(destination,release:release) }
        catch { try restore(); throw error }
    }

    public func restore() throws {
        do {
            guard try Installation(at:candidate) == original else { throw UpdateIssue.bundle }
            try Self.exchange(destination,candidate,backup:directory.appendingPathComponent("failed.app"))
        } catch {
            throw UpdateIssue.retained(directory)
        }
    }

    public func discard() {
        try? FileManager.default.removeItem(at:directory)
    }
}
