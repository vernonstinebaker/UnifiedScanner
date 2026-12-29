import Foundation
import Security
#if canImport(CryptoKit)
    import CryptoKit
#endif

struct FingerprintTarget: Sendable {
    let device: Device
    let host: String
    let scheme: String
    let port: Int
}

private struct HTTPFingerprintResponse {
    let response: HTTPURLResponse
    let data: Data?
}

final class HTTPFingerprinter: NSObject, URLSessionDelegate {
    /// Accepts self-signed certificates strictly for ephemeral LAN device-fingerprinting probes (no credentials sent).
    private final class Delegate: NSObject, URLSessionDelegate, @unchecked Sendable {
        var serverTrust: SecTrust?

        func urlSession(
            _ session: URLSession,
            didReceive challenge: URLAuthenticationChallenge,
            completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
        ) {
            if
                challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
                let trust = challenge.protectionSpace.serverTrust
            {
                serverTrust = trust
                completionHandler(.useCredential, URLCredential(trust: trust))
            } else {
                completionHandler(.performDefaultHandling, nil)
            }
        }
    }

    private let timeout: TimeInterval

    init(timeout: TimeInterval) {
        self.timeout = timeout
    }

    func fingerprint(target: FingerprintTarget) async -> [String: String] {
        guard let url = buildURL(host: target.host, scheme: target.scheme, port: target.port) else { return [:] }
        let delegate = Delegate()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout
        configuration.waitsForConnectivity = false
        let session = URLSession(configuration: configuration, delegate: delegate, delegateQueue: nil)
        defer { session.invalidateAndCancel() }

        guard let result = await performRequest(session: session, url: url) else { return [:] }
        let response = result.response
        var entries: [String: String] = [:]

        if let serverHeader = response.value(forHTTPHeaderField: "Server"), !serverHeader.isEmpty {
            entries["http.server"] = serverHeader
        }
        if let realm = extractRealm(from: response), !realm.isEmpty {
            entries["http.realm"] = realm
        }
        if
            url.scheme == "https",
            let trust = delegate.serverTrust,
            let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
            let certificate = chain.first,
            let subject = SecCertificateCopySubjectSummary(certificate) as String?,
            !subject.isEmpty
        {
            entries["https.cert.cn"] = subject
        }
        if let title = extractHTMLTitle(bodyData: result.data, response: response) {
            entries["http.title"] = title
        }
        if let favicon = await fetchFavicon(for: target, session: session) {
            entries["http.favicon.sha256"] = favicon.hash
            entries["http.favicon.size"] = String(favicon.size)
        }
        return entries
    }

    private func performRequest(session: URLSession, url: URL) async -> HTTPFingerprintResponse? {
        guard
            let head = await sendRequest(session: session, url: url, method: "HEAD"),
            head.response.statusCode != 405,
            head.response.statusCode != 501 else
        {
            return await sendRequest(session: session, url: url, method: "GET")
        }
        return head
    }

    private func sendRequest(session: URLSession, url: URL, method: String) async -> HTTPFingerprintResponse? {
        var request = URLRequest(url: url, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.httpMethod = method
        request.setValue("UnifiedScanner/1.0", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return nil }
            return HTTPFingerprintResponse(response: http, data: data)
        } catch {
            return nil
        }
    }

    private func extractRealm(from response: HTTPURLResponse) -> String? {
        guard let value = response.value(forHTTPHeaderField: "WWW-Authenticate") else { return nil }
        for component in value.components(separatedBy: ",") {
            if let range = component.range(of: "realm=\"") {
                let remainder = component[range.upperBound...]
                if let closing = remainder.firstIndex(of: "\"") {
                    return String(remainder[..<closing])
                }
            }
        }
        return nil
    }

    private func buildURL(host: String, scheme: String, port: Int, path: String = "/") -> URL? {
        var components = URLComponents()
        components.scheme = scheme
        components.host = host
        let defaultPort = (scheme == "https") ? 443 : 80
        if port != defaultPort { components.port = port }
        components.path = path
        return components.url
    }

    private func extractHTMLTitle(bodyData: Data?, response: HTTPURLResponse) -> String? {
        guard
            let data = bodyData, !data.isEmpty,
            let contentType = response.value(forHTTPHeaderField: "Content-Type")?.lowercased(),
            contentType.contains("text/html"),
            let snippet = String(data: data.prefix(16384), encoding: .utf8) else { return nil }

        let lower = snippet.lowercased()
        guard let titleStart = lower.range(of: "<title") else { return nil }
        let searchRange = titleStart.upperBound ..< lower.endIndex
        guard let closingTag = lower.range(of: "</title>", range: searchRange) else { return nil }
        let tagHeader = snippet[titleStart.upperBound ..< closingTag.lowerBound]
        guard let gtIndex = tagHeader.firstIndex(of: ">") else { return nil }

        let afterStart = snippet.index(after: gtIndex)
        let cleaned = snippet[afterStart ..< closingTag.lowerBound]
            .replacingOccurrences(of: "\n", with: " ")
            .replacingOccurrences(of: "&amp;", with: "&")
            .replacingOccurrences(of: "&lt;", with: "<")
            .replacingOccurrences(of: "&gt;", with: ">")
            .replacingOccurrences(of: "&quot;", with: "\"")
            .replacingOccurrences(of: "&#39;", with: "'")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned.isEmpty ? nil : cleaned
    }

    private func fetchFavicon(for target: FingerprintTarget, session: URLSession) async -> (hash: String, size: Int)? {
        guard
            target.scheme == "http" || target.scheme == "https",
            let faviconURL = buildURL(
                host: target.host,
                scheme: target.scheme,
                port: target.port,
                path: "/favicon.ico"
            ) else { return nil }

        var request = URLRequest(url: faviconURL, cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: timeout)
        request.setValue("UnifiedScanner/1.0", forHTTPHeaderField: "User-Agent")
        do {
            let (data, response) = try await session.data(for: request)
            guard
                let http = response as? HTTPURLResponse, http.statusCode < 400, !data.isEmpty,
                data.count <= 131_072 else
            {
                return nil
            }
            #if canImport(CryptoKit)
                return (Data(SHA256.hash(data: data)).base64EncodedString(), data.count)
            #else
                return (data.base64EncodedString(), data.count)
            #endif
        } catch {
            return nil
        }
    }
}
