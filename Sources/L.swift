import Foundation

enum L {
    static let keys = """
    overview history settings search apps_found disk_ok disk_need disk_give disk_hint refresh checking checked apps version searching clear_cache clear_data uninstall q_cache q_data q_uninstall cancel yes items to_trash forever k_app k_cache k_data k_comp n_app n_id n_launch n_name n_shared n_docs is_open app_failed moved deleted not_removed trash_title trash_text ok dont_show no_history permanent_tag appearance theme system light dark uninstall_section perm_toggle perm_note remind permissions info app_info updates rights
    """.split(separator: " ").map(String.init)

    static let code: String = {
        let file = "/Library/Preferences/com.builder29.alluninstaller.language.plist"
        if let saved = NSDictionary(contentsOfFile: file)?["AULanguage"] as? String { return saved }
        return Locale.preferredLanguages.first ?? "en-US"
    }()

    static var rtl: Bool { ["ar", "he", "fa"].contains(String(code.prefix(2))) }
    static var locale: Locale { Locale(identifier: code) }

    static let table: [String: String] = {
        var blocks: [String: [String]] = [:]
        if let url = Bundle.main.url(forResource: "strings", withExtension: "txt"),
           let text = try? String(contentsOf: url, encoding: .utf8) {
            var current = ""
            for line in text.split(whereSeparator: \.isNewline).map(String.init) {
                if line.hasPrefix("@") { current = String(line.dropFirst()) }
                else { blocks[current, default: []].append(line) }
            }
        }
        var wanted = code
        if code.hasPrefix("zh") {
            wanted = code.contains("HK") ? "zh-Hant-HK" : (code.contains("Hant") || code.contains("TW")) ? "zh-Hant-TW" : "zh-Hans"
        }
        let base = String(wanted.prefix { $0 != "-" })
        var lines = blocks[wanted] ?? blocks[base] ?? blocks["en"] ?? []

        var swaps: [(String, String)] = []
        if ["en-GB", "en-AU", "en-IN"].contains(code) { swaps = [("Trash", "Bin")] }
        if ["es-MX", "es-AR"].contains(code) { swaps = [("a la Papelera", "al Basurero"), ("la Papelera", "el Basurero")] }
        if code == "de-CH" { swaps = [("ß", "ss")] }
        for (old, new) in swaps { lines = lines.map { $0.replacingOccurrences(of: old, with: new) } }

        return Dictionary(uniqueKeysWithValues: zip(keys, lines))
    }()
}

func t(_ key: String, _ values: [String: String] = [:]) -> String {
    values.reduce(L.table[key] ?? key) { $0.replacingOccurrences(of: "{\($1.key)}", with: $1.value) }
}
