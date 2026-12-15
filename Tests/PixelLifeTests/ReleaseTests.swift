import Foundation
import Testing
import CryptoKit
import WorldCore
@testable import ReleaseKit

@Suite("贴合 Dock 与安全更新")
struct ReleaseTests {
    private static let fixture = Data("一寸文明".utf8)
    private let key = Curve25519.Signing.PrivateKey()

    private func application(version: String = "1.0", build: String = "1") -> Installation {
        Installation(info:["CFBundleIdentifier":Release.bundleIdentifier, "CFBundlePackageType":"APPL",
                           "CFBundleExecutable":"PixelLife", "CFBundleShortVersionString":version,
                           "CFBundleVersion":build])!
    }

    private func envelope(version: String = "1.0.1", build: Int = 2,
                          id: String = Release.bundleIdentifier, os: String = "14.0",
                          bytes: Int = Self.fixture.count, corrupt: Bool = false) throws -> Data {
        let digest = Release.digest(Self.fixture)
        let metadata = Release.Metadata(schema:1,bundleID:id,version:version,minimumOS:os,build:build,
                                        bytes:bytes,sha256:digest,executableSHA256:digest,summary:"测试更新")
        let payload = try JSONEncoder().encode(metadata)
        var signature = try key.signature(for:payload)
        if corrupt { signature[0] ^= 1 }
        return try JSONEncoder().encode(Release.Envelope(payload:payload,signature:signature))
    }

    private func read(_ data: Data) throws -> Release {
        try Release(signed:data,key:key.publicKey.rawRepresentation.base64EncodedString())
    }

    @Test("原存档没有新字段时仍能按 Dock 定位，保留微调")
    func oldGame() throws {
        let data = try PropertyListEncoder().encode(Preferences())
        let source = try #require(PropertyListSerialization.propertyList(from:data,format:nil) as? [String:Any])
        #expect(source["screenWidth"] == nil)
        var restored = try PropertyListDecoder().decode(Preferences.self,from:data)
        #expect(restored.screenWidth != true)
        restored.baseline = -2
        restored.sanitize()
        #expect(restored.baseline == -2)
        restored.baseline = -90
        restored.sanitize()
        #expect(restored.baseline == -10)
        restored.screenWidth = true
        let encoded = try PropertyListEncoder().encode(restored)
        #expect(try PropertyListDecoder().decode(Preferences.self,from:encoded) == restored)
    }

    @Test("旧默认漫游只迁移一次，保留明确选择，半速一天三分钟")
    func slowerLife() throws {
        var prefs = Preferences()
        #expect(prefs.pace == .normal)
        prefs.pace = .tour
        let bytes = try PropertyListEncoder().encode(prefs)
        var old = try #require(PropertyListSerialization.propertyList(from:bytes,format:nil) as? [String:Any])
        old.removeValue(forKey:"paceRevision")
        let legacy = try PropertyListSerialization.data(fromPropertyList:old,format:.binary,options:0)
        var upgraded = try PropertyListDecoder().decode(Preferences.self,from:legacy)
        upgraded.sanitize()
        #expect(upgraded.pace == .normal)
        upgraded.pace = .tour
        upgraded.sanitize()
        #expect(upgraded.pace == .tour)
        var world = World(), driver = Driver()
        for _ in 0..<360 { driver.advance(&world,elapsed:0.5,pace:.half) }
        #expect(world.tick == World.ticksPerDay)
    }

    @Test("签名、长度、内容与应用名均要匹配")
    func signature() throws {
        let encoded = try envelope()
        let good = try read(encoded)
        try good.verify(Self.fixture)
        #expect(throws:UpdateIssue.signature) { try Release(signed:encoded) }
        #expect(throws:UpdateIssue.signature) { try read(envelope(corrupt:true)) }
        #expect(throws:UpdateIssue.signature) { try read(Data(repeating:0,count:65_537)) }
        #expect(throws:UpdateIssue.manifest) { try read(envelope(id:"example.other")) }
        #expect(throws:UpdateIssue.manifest) { try read(envelope(bytes:80_000_001)) }
        #expect(throws:UpdateIssue.archive) { try good.verify(Self.fixture.dropLast()) }
        var bad = Self.fixture
        bad[0] ^= 1
        #expect(throws:UpdateIssue.archive) { try good.verify(bad) }
        #expect(good.archive.absoluteString == "https://github.com/10166/pixel-life/releases/download/v1.0.1/Pixel-Life-1.0.1-macOS.zip")
        #expect(Release.latest.absoluteString == "https://github.com/10166/pixel-life/releases/latest/download/Pixel-Life-Update.json")
    }

    @Test("只接受可比较的正式版本号", arguments:["", "1", "1.02", ".2", "1..0", "1.3-beta", "2/../1.0", "1.2.3.4", "１０.０", "1.-1", "1.0000005"])
    func malformed(version: String) throws {
        #expect(throws:UpdateIssue.manifest) { try read(envelope(version:version)) }
    }

    @Test("按数值比较，拒绝回退和重复安装")
    func versions() throws {
        let next = try read(envelope(version:"1.10",build:11))
        #expect(next.succeeds(application(version:"1.9.9",build:"10")))
        #expect(!next.succeeds(application(version:"1.10.0",build:"10")))
        #expect(!next.succeeds(application(version:"2.0",build:"1")))
        #expect(!next.succeeds(application(version:"1.9",build:"11")))
        #expect(!next.succeeds(application(version:"1.9",build:"12")))
        #expect(next.supported)
        #expect(try !read(envelope(os:"999.0")).supported)
    }

    @Test("只允许指定的 GitHub 发布地址和 HTTPS 资源服务器")
    func redirects() {
        #expect(GitHubRedirects.allows(Release.latest))
        #expect(GitHubRedirects.allows(URL(string:"https://release-assets.githubusercontent.com/1/a.zip?sig=opaque")))
        for bad in ["http://github.com/10166/pixel-life/releases/latest", "https://github.com/10166/other/releases/",
                    "https://github.com.example.org/10166/pixel-life/releases/", "https://user@github.com/10166/pixel-life/releases/",
                    "https://objects.githubusercontent.com:5555/a"] {
            #expect(!GitHubRedirects.allows(URL(string:bad)))
        }
    }

    @Test("不支持原子交换的文件系统可以提交、回退并从中途失败恢复")
    func fallbackSwap() throws {
        let fm = FileManager.default
        let base = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try fm.createDirectory(at:base,withIntermediateDirectories:false)
        defer { try? fm.removeItem(at:base) }
        let target = base.appendingPathComponent("苇湾.app")
        let incoming = base.appendingPathComponent("incoming.app")
        let backup = base.appendingPathComponent("backup.app")
        try Data([1]).write(to:target)
        try Data([2]).write(to:incoming)
        for attempt in [2,1] {
            try StagedUpdate.exchange(target,incoming,backup:backup,trySwap:false)
            #expect(try Data(contentsOf:target) == Data([UInt8(attempt)]))
            #expect(!fm.fileExists(atPath:backup.path))
        }
        try fm.removeItem(at:incoming)
        #expect(throws:(any Error).self) { try StagedUpdate.exchange(target,incoming,backup:backup,trySwap:false) }
        #expect(try Data(contentsOf:target) == Data([1]))
        #expect(!fm.fileExists(atPath:backup.path))
    }
}
