import CryptoKit
import Foundation

public enum UpdateIssue: Error, LocalizedError, Sendable, Equatable {
    case response, signature, manifest, archive, incompatible, bundle, location, replaced, failedLaunch
    case retained(URL)

    public var errorDescription: String? {
        switch self {
        case .response: "没有从 GitHub 收到完整的更新。请稍后重试。"
        case .signature: "无法确认更新来自一寸文明，已停止更新。"
        case .manifest: "更新信息有误，请查看发布页。"
        case .archive: "下载的文件未通过完整性校验。请重新下载。"
        case .incompatible: "这次更新需要更高版本的 macOS。"
        case .bundle: "应用身份、版本或代码签名未通过检查。"
        case .location: "当前位置无法替换应用。请先把一寸文明拖入「应用程序」，再从那里打开。"
        case .replaced: "应用已被移动或更新。请重新打开后再检查。"
        case .failedLaunch: "新版启动失败，已恢复原版本。"
        case .retained(let folder): "系统未能完成替换。原版保留在 \(folder.path)。"
        }
    }
}

struct Version: Comparable, Sendable {
    let components: [Int]

    init?(_ value: String) {
        let parts = value.split(separator:".",omittingEmptySubsequences:false)
        guard (2...3).contains(parts.count), parts.allSatisfy({
            (1...6).contains($0.count) && $0.utf8.allSatisfy { (48...57).contains($0) } &&
            ($0.count == 1 || $0.first != "0")
        }) else { return nil }
        components = parts.compactMap { Int($0) } + Array(repeating:0,count:3-parts.count)
    }

    static func <(lhs: Self, rhs: Self) -> Bool { lhs.components.lexicographicallyPrecedes(rhs.components) }
}

public struct Installation: Equatable, Sendable {
    public let version: String
    public let build: Int

    public init?(info: [String:Any]) {
        guard info["CFBundleIdentifier"] as? String == Release.bundleIdentifier,
              info["CFBundleExecutable"] as? String == "PixelLife",
              info["CFBundlePackageType"] as? String == "APPL",
              let text = info["CFBundleShortVersionString"] as? String, Version(text) != nil,
              let revision = info["CFBundleVersion"] as? String, let number = Int(revision), number>0 else { return nil }
        version = text
        build = number
    }

    public init(at url: URL) throws {
        let plist = try Data(contentsOf:url.appendingPathComponent("Contents/Info.plist"))
        guard let info = try PropertyListSerialization.propertyList(from:plist,format:nil) as? [String:Any],
              let app = Self(info:info) else { throw UpdateIssue.bundle }
        self = app
    }
}

/// Only verified, schema-checked manifests can create a Release. The feed can
/// neither specify an arbitrary download URL nor supply executable commands.
public struct Release: Sendable {
    public static let bundleIdentifier = "com.pixel-life.weibay"
    public static let releases = URL(string:"https://github.com/10166/pixel-life/releases")!
    public static let latest = releases.appendingPathComponent("latest/download/Pixel-Life-Update.json")
    static let signingKey = "jSwcZEW/XdS+1TKFum/1FBE2whwd6bZOUaglnVc/R+U="

    struct Envelope: Codable { let payload, signature: Data }
    struct Metadata: Codable, Sendable {
        let schema: Int
        let bundleID, version, minimumOS: String
        let build, bytes: Int
        let sha256, executableSHA256, summary: String
    }

    let metadata: Metadata
    public var version: String { metadata.version }
    public var size: Int { metadata.bytes }
    public var minimumOS: String { metadata.minimumOS }
    public var summary: String { metadata.summary }
    public var notes: URL { Self.releases.appendingPathComponent("tag/v"+version) }
    public var archive: URL { Self.releases.appendingPathComponent("download/v\(version)/Pixel-Life-\(version)-macOS.zip") }

    public init(signed data: Data) throws {
        try self.init(signed:data,key:Self.signingKey)
    }

    init(signed data: Data, key: String) throws {
        guard data.count <= 65_536, let root = Data(base64Encoded:key),
              let signer = try? Curve25519.Signing.PublicKey(rawRepresentation:root),
              let envelope = try? JSONDecoder().decode(Envelope.self,from:data),
              signer.isValidSignature(envelope.signature,for:envelope.payload) else { throw UpdateIssue.signature }
        guard let m = try? JSONDecoder().decode(Metadata.self,from:envelope.payload),
              m.schema == 1, m.bundleID == Self.bundleIdentifier, m.build > 0,
              Version(m.version) != nil, Version(m.minimumOS) != nil,
              (1...80_000_000).contains(m.bytes), m.summary.count <= 600,
              [m.sha256,m.executableSHA256].allSatisfy({ hash in
                  hash.utf8.count == 64 && hash.utf8.allSatisfy { (48...57).contains($0) || (97...102).contains($0) }
              })
        else { throw UpdateIssue.manifest }
        metadata = m
    }

    public func succeeds(_ installation: Installation) -> Bool {
        metadata.build > installation.build && Version(version)! > Version(installation.version)!
    }

    public var supported: Bool {
        let parts = Version(minimumOS)!.components
        return ProcessInfo.processInfo.isOperatingSystemAtLeast(
            OperatingSystemVersion(majorVersion:parts[0],minorVersion:parts[1],patchVersion:parts[2]))
    }

    static func digest(_ bytes: Data) -> String {
        SHA256.hash(data:bytes).map { String(format:"%02x",$0) }.joined()
    }

    public func verify(_ bytes: Data) throws {
        guard bytes.count == size, Self.digest(bytes) == metadata.sha256
        else { throw UpdateIssue.archive }
    }
}
