import Foundation

enum AppConnectionMode: String, CaseIterable, Identifiable {
    case local = "local"
    case remoteServer = "remote"

    var id: String { rawValue }
}

/// Standalone on-device configuration (Apple Speech + Local encrypted store).
/// Never hangs on startup or tries to reach localhost/unreachable remote servers.
enum APIConfig {
    static var connectionMode: AppConnectionMode {
        get { .local }
        set { _ = newValue }
    }

    static var isLocalMode: Bool { true }

    static var baseURLString: String {
        get { "http://127.0.0.1:8080" }
        set { _ = newValue }
    }

    static var baseURL: URL {
        URL(string: "http://127.0.0.1:8080")!
    }
}
