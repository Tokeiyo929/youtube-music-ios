import Foundation
import Network

/// Loopback reverse proxy that injects Bilibili's mandatory Referer and
/// User-Agent into AVPlayer's media requests. AVURLAssetHTTPHeaderFieldsKey
/// is undocumented and silently dropped by AVPlayer on real devices, so
/// AVPlayer-based open-source clients route media through a local server like
/// this one instead: the player asks the proxy, the proxy fetches the CDN URL
/// with the right headers, and Range requests pass straight through for
/// seeking.
final class StreamProxyServer {
    static let shared = StreamProxyServer()

    static let injectedHeaders = [
        "Referer": "https://www.bilibili.com/",
        // Bilibili's CDN edge hard-rejects unknown User-Agents with the
        // non-standard 781 status regardless of Referer or Range (verified
        // against the live API: a browser-like UA passes the edge while
        // youtube-music-ios/1.0 gets 781), so the relay must present a
        // browser UA. URLSession follows the edge's cross-host redirect and
        // re-applies these headers to the redirected request.
        "User-Agent": "Mozilla/5.0 (iPhone; CPU iPhone OS 17_0 like Mac OS X) AppleWebKit/605.1.15 (KHTML, like Gecko) Version/17.0 Mobile/15E148 Safari/604.1",
    ]

    /// CDN hosts Bilibili hands out in playurl responses (overseas mirrors sit
    /// on akamaized). Anything else is refused so the proxy stays a helper for
    /// this app only.
    private static let allowedHostSuffixes = [
        "bilivideo.com", "bilivideo.cn", "bilibili.com", "akamaized.net", "hdslb.com",
    ]

    /// Hop-by-hop headers a relay must not forward; everything else from the
    /// CDN response is passed through untouched.
    private static let hopByHopHeaders: Set<String> = [
        "connection", "keep-alive", "proxy-authenticate", "proxy-authorization",
        "te", "trailer", "transfer-encoding", "upgrade",
    ]

    private static let unreservedCharacters: CharacterSet = {
        var characters = CharacterSet.alphanumerics
        characters.insert(charactersIn: "-._~")
        return characters
    }()

    private let queue = DispatchQueue(label: "stream.proxy.server")
    private let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.timeoutIntervalForRequest = 8
        configuration.httpCookieStorage = nil
        configuration.timeoutIntervalForResource = 600
        return URLSession(configuration: configuration)
    }()
    private var listener: NWListener?
    private var boundPort: UInt16 = 0

    /// Loopback URL the AVPlayers should load, or nil until started.
    var baseURL: URL? {
        queue.sync {
            guard boundPort != 0 else { return nil }
            return URL(string: "http://127.0.0.1:\(boundPort)")
        }
    }

    /// Wraps a CDN URL so AVPlayer can request it without custom headers.
    /// The target is encoded with unreserved characters only so it survives
    /// the query round trip byte for byte.
    func proxyURL(for remote: URL) -> URL? {
        guard let base = baseURL else { return nil }
        let encoded = remote.absoluteString.addingPercentEncoding(withAllowedCharacters: Self.unreservedCharacters) ?? remote.absoluteString
        return URL(string: "\(base.absoluteString)/stream?target=\(encoded)")
    }

    /// Starts the listener if needed and waits until it can serve requests.
    func start() async {
        spawnIfNeeded()
        for _ in 0..<40 {
            if Task.isCancelled || baseURL != nil { return }
            try? await Task.sleep(nanoseconds: 50_000_000)
        }
    }

    private func spawnIfNeeded() {
        queue.sync {
            guard listener == nil else { return }
            let parameters = NWParameters.tcp
            parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
            guard let listener = try? NWListener(using: parameters) else { return }
            listener.stateUpdateHandler = { [weak self, weak listener] state in
                guard let self, let listener else { return }
                switch state {
                case .ready:
                    // Handlers run on the listener queue, which is our queue.
                    self.boundPort = listener.port?.rawValue ?? 0
                case .failed:
                    self.listener = nil
                    self.boundPort = 0
                    listener.cancel()
                default:
                    break
                }
            }
            listener.newConnectionHandler = { [weak self] connection in
                self?.serve(connection)
            }
            self.listener = listener
            listener.start(queue: queue)
        }
    }

    // MARK: - Request handling

    private func serve(_ connection: NWConnection) {
        connection.start(queue: queue)
        receiveHead(connection, accumulated: Data())
    }

    private func receiveHead(_ connection: NWConnection, accumulated: Data) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16 * 1024) { [weak self] data, _, isComplete, error in
            guard let self, error == nil, !isComplete, let data else { connection.cancel(); return }
            let accumulated = accumulated + data
            if let headEnd = accumulated.range(of: Data("\r\n\r\n".utf8)) {
                let head = String(decoding: accumulated[..<headEnd.lowerBound], as: UTF8.self)
                self.dispatch(head, connection)
            } else if accumulated.count > 32 * 1024 {
                connection.cancel()
            } else {
                self.receiveHead(connection, accumulated: accumulated)
            }
        }
    }

    private func dispatch(_ head: String, _ connection: NWConnection) {
        let lines = head.components(separatedBy: "\r\n")
        let requestLine = lines.first?.split(separator: " ") ?? []
        var headers: [String: String] = [:]
        for line in lines.dropFirst() {
            guard let colon = line.firstIndex(of: ":") else { continue }
            headers[String(line[..<colon]).trimmingCharacters(in: .whitespaces).lowercased()] =
                String(line[line.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        }
        guard requestLine.count >= 2,
              requestLine[0] == "GET" || requestLine[0] == "HEAD",
              let target = resolvedTarget(String(requestLine[1])) else {
            Task {
                try? await self.reply(connection, status: 400, headers: ["Content-Length": "0"])
                await self.finish(connection)
            }
            return
        }
        let method = String(requestLine[0])

        var outbound = URLRequest(url: target)
        outbound.httpMethod = method
        outbound.setValue("identity", forHTTPHeaderField: "Accept-Encoding")
        for (key, value) in Self.injectedHeaders { outbound.setValue(value, forHTTPHeaderField: key) }
        if let range = headers["range"] { outbound.setValue(range, forHTTPHeaderField: "Range") }

        Task {
            do {
                let (bytes, response) = try await session.bytes(for: outbound)
                guard let http = response as? HTTPURLResponse else { connection.cancel(); return }
                var relayed: [String: String] = [:]
                for (key, value) in http.allHeaderFields {
                    let name = "\(key)".lowercased()
                    if !Self.hopByHopHeaders.contains(name) { relayed[name] = "\(value)" }
                }
                if http.statusCode == 200 { relayed["accept-ranges"] = relayed["accept-ranges"] ?? "bytes" }
                try await reply(connection, status: http.statusCode, headers: relayed)
                if method != "HEAD" {
                    var buffered = Data()
                    for try await chunk in bytes {
                        buffered.append(chunk)
                        if buffered.count >= 32 * 1024 {
                            try await send(connection, buffered)
                            buffered.removeAll(keepingCapacity: true)
                        }
                    }
                    if !buffered.isEmpty { try await send(connection, buffered) }
                }
                await finish(connection)
            } catch {
                connection.cancel()
            }
        }
    }

    private func resolvedTarget(_ rawPath: String) -> URL? {
        guard let marker = rawPath.range(of: "target=") else { return nil }
        guard let encoded = String(rawPath[marker.upperBound...]).removingPercentEncoding,
              let url = URL(string: encoded), Self.permits(url) else { return nil }
        return url
    }

    static func permits(_ url: URL) -> Bool {
        guard let host = url.host?.lowercased() else { return false }
        #if DEBUG
        if url.scheme == "http", host == "127.0.0.1" { return true }
        #endif
        guard url.scheme == "https", url.user == nil, url.password == nil else { return false }
        return allowedHostSuffixes.contains { host == $0 || host.hasSuffix("." + $0) }
    }

    // MARK: - Response plumbing

    private func reply(_ connection: NWConnection, status: Int, headers: [String: String]) async throws {
        var head = "HTTP/1.1 \(status) \(Self.reasonPhrase(status))\r\n"
        for (key, value) in headers.sorted(by: { $0.key < $1.key }) { head += "\(key): \(value)\r\n" }
        head += "Connection: close\r\n\r\n"
        try await send(connection, Data(head.utf8))
    }

    private func send(_ connection: NWConnection, _ data: Data) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            connection.send(content: data, completion: .contentProcessed { error in
                if let error { continuation.resume(throwing: error) } else { continuation.resume() }
            })
        }
    }

    private func finish(_ connection: NWConnection) async {
        // Drains queued bytes before dropping the connection; we advertise
        // Connection: close, so every fresh request opens a fresh connection.
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            connection.send(content: nil, completion: .contentProcessed { _ in
                connection.cancel()
                continuation.resume()
            })
        }
    }

    private static func reasonPhrase(_ code: Int) -> String {
        switch code {
        case 200: return "OK"
        case 206: return "Partial Content"
        case 301: return "Moved Permanently"
        case 302: return "Found"
        case 304: return "Not Modified"
        case 400: return "Bad Request"
        case 403: return "Forbidden"
        case 404: return "Not Found"
        case 416: return "Range Not Satisfiable"
        case 500: return "Internal Server Error"
        case 502: return "Bad Gateway"
        default: return "Status \(code)"
        }
    }
}
