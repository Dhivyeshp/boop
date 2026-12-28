import Foundation

/// A version of Boop on GitHub.
public struct Release: Equatable, Sendable {
    public let version: String
    public let zip: URL
    /// SHA-256 of the zip, as GitHub worked it out.
    public let digest: String
    public let page: URL

    /// Reads GitHub's answer. Anything missing or pointing elsewhere means no update.
    public init?(_ data: Data, repository: String) {
        struct Answer: Decodable {
            struct Asset: Decodable { let name: String, browser_download_url: URL, digest: String? }
            let tag_name: String, html_url: URL, draft: Bool, prerelease: Bool, assets: [Asset]
        }
        guard let answer = try? JSONDecoder().decode(Answer.self, from: data), !answer.draft, !answer.prerelease,
              answer.tag_name.hasPrefix("v"), Self.parts(String(answer.tag_name.dropFirst())) != nil,
              let asset = answer.assets.first(where: { $0.name == "Boop.zip" }),
              asset.browser_download_url.absoluteString.hasPrefix("https://github.com/\(repository)/releases/download/"),
              answer.html_url.absoluteString.hasPrefix("https://github.com/\(repository)/"),
              let digest = asset.digest, digest.hasPrefix("sha256:"), digest.count == 71 else { return nil }
        version = String(answer.tag_name.dropFirst())
        zip = asset.browser_download_url
        self.digest = String(digest.dropFirst(7)).lowercased()
        page = answer.html_url
    }

    private static func parts(_ version: String) -> [Int]? {
        let parts = version.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        return parts.count == 3 && !parts.contains(nil) ? parts.compactMap { $0 } : nil
    }

    public static func isNewer(_ version: String, than current: String) -> Bool {
        guard let new = parts(version), let old = parts(current) else { return false }
        return old.lexicographicallyPrecedes(new)
    }
}
