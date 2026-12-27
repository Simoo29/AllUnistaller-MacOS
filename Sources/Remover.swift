import Foundation

enum Remover {
    static let fm = FileManager.default

    static func remove(_ urls: [URL], permanent: Bool) -> [URL] {
        var blocked: [URL] = []
        for url in urls {
            do {
                if permanent { try fm.removeItem(at: url) }
                else { try fm.trashItem(at: url, resultingItemURL: nil) }
            } catch {
                blocked.append(url)
            }
        }
        if blocked.isEmpty { return [] }
        runAsAdmin(blocked, permanent: permanent)
        return blocked.filter { exists($0) }
    }

    private static func exists(_ url: URL) -> Bool {
        (try? fm.attributesOfItem(atPath: url.path)) != nil
    }

    private static func quote(_ s: String) -> String {
        "'" + s.replacingOccurrences(of: "'", with: "'\\''") + "'"
    }

    private static func runAsAdmin(_ urls: [URL], permanent: Bool) {
        let trash = fm.homeDirectoryForCurrentUser.appendingPathComponent(".Trash")
        let commands = urls.map { url -> String in
            if permanent { return "/bin/rm -rf -- " + quote(url.path) }
            let unique = String(UUID().uuidString.prefix(6))
            let ext = url.pathExtension.isEmpty ? "" : "." + url.pathExtension
            let name = url.deletingPathExtension().lastPathComponent + " " + unique + ext
            let target = trash.appendingPathComponent(name).path
            return "/bin/mv -n -- " + quote(url.path) + " " + quote(target)
                + " && /usr/sbin/chown -R \(getuid()) " + quote(target)
        }
        let shell = commands.joined(separator: "; ")
        let escaped = shell.replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        var error: NSDictionary?
        NSAppleScript(source: "do shell script \"\(escaped)\" with administrator privileges")?
            .executeAndReturnError(&error)
    }
}
