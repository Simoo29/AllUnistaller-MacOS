import Foundation

struct AppInfo: Identifiable, Hashable, Sendable {
    let url: URL
    let name: String
    let bundleID: String
    let version: String
    var id: String { url.path }
}

enum Kind: String, Sendable {
    case app = "k_app"
    case cache = "k_cache"
    case data = "k_data"
    case component = "k_comp"
}

struct Item: Identifiable, Sendable {
    let url: URL
    let kind: Kind
    let size: Int64
    let certain: Bool
    let note: String
    var id: String { url.path }
}

struct LogEntry: Codable, Identifiable {
    var id = UUID()
    let date: Date
    let app: String
    let action: String
    let permanent: Bool
    let files: [String]
    let bytes: Int64
}

enum Action: String {
    case cache = "clear_cache"
    case data = "clear_data"
    case uninstall = "uninstall"

    func includes(_ kind: Kind) -> Bool {
        switch self {
        case .cache: return kind == .cache
        case .data: return kind == .data
        case .uninstall: return true
        }
    }

    var question: String {
        switch self {
        case .cache: return t("q_cache")
        case .data: return t("q_data")
        case .uninstall: return t("q_uninstall")
        }
    }
}
