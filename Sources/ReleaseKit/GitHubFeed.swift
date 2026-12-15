import Foundation

/// Ephemeral, anonymous GitHub requests. Redirects to the release CDN are
/// expected; reject cleartext, user info, unrelated hosts and custom ports.
final class GitHubRedirects: NSObject, URLSessionTaskDelegate, Sendable {
    static func allows(_ url: URL?) -> Bool {
        guard let url, url.scheme?.lowercased() == "https", url.user == nil, url.password == nil,
              url.port == nil || url.port == 443, let host = url.host?.lowercased() else { return false }
        switch host {
        case "github.com": return url.path.hasPrefix("/10166/pixel-life/releases/")
        case "release-assets.githubusercontent.com", "objects.githubusercontent.com", "github-releases.githubusercontent.com":
            return true
        default: return false
        }
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(Self.allows(request.url) ? request : nil)
    }
}

public enum GitHubFeed {
    public static func check() async throws -> Release {
        try await Release(signed:fetch(Release.latest,limit:65_536))
    }

    public static func download(_ release: Release, progress: @escaping @Sendable (Double) -> Void) async throws -> Data {
        let bytes = try await fetch(release.archive,limit:release.size,progress:progress)
        try release.verify(bytes)
        return bytes
    }

    private static func fetch(_ url: URL, limit: Int, progress: (@Sendable (Double) -> Void)? = nil) async throws -> Data {
        let config = URLSessionConfiguration.ephemeral
        config.httpCookieStorage = nil
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.requestCachePolicy = .reloadIgnoringLocalCacheData
        config.httpAdditionalHeaders = ["User-Agent":"PixelLife-macOS","Accept":"application/octet-stream"]
        config.timeoutIntervalForRequest = 20
        config.timeoutIntervalForResource = progress == nil ? 35 : 300
        let session = URLSession(configuration:config,delegate:GitHubRedirects(),delegateQueue:nil)
        defer { session.invalidateAndCancel() }
        let (bytes,response) = try await session.bytes(from:url)
        guard let http = response as? HTTPURLResponse, http.statusCode == 200,
              GitHubRedirects.allows(http.url), response.expectedContentLength <= Int64(limit) else {
            throw UpdateIssue.response
        }
        var data = Data()
        data.reserveCapacity(min(limit,8_388_608))
        for try await byte in bytes {
            guard data.count < limit else { throw UpdateIssue.response }
            data.append(byte)
            if data.count % 65_536 == 0 {
                try Task.checkCancellation()
                progress?(Double(data.count)/Double(limit))
            }
        }
        try Task.checkCancellation()
        progress?(1)
        return data
    }
}
