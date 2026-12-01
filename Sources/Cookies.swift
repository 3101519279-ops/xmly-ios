import Foundation

/// 本机保存的登录态：k=v，全部来自 passport 的 Set-Cookie 或用户手动粘贴
final class CookieJar {
    static let shared = CookieJar()

    private let key = "xmly.cookies.v1"
    private(set) var map: [String: String] = [:]

    init() {
        if let d = UserDefaults.standard.dictionary(forKey: key) as? [String: String] {
            map = d
        }
    }

    var header: String {
        map.map { "\($0.key)=\($0.value)" }.sorted().joined(separator: "; ")
    }

    var isEmpty: Bool { map.isEmpty }
    var count: Int { map.count }
    var loggedIn: Bool {
        map["1&_token"] != nil || map["ximalaya_uid"] != nil || map["1_l_flag"] != nil
    }

    func merge(_ cookies: [HTTPCookie]) {
        for c in cookies where c.domain.contains("ximalaya.com") || c.domain.contains("xmcdn.com") {
            if c.expiresDate.map({ $0 < Date() }) == true {
                map.removeValue(forKey: c.name)
            } else {
                map[c.name] = c.value
            }
        }
        persist()
    }

    func merge(raw: String) {
        var s = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if s.lowercased().hasPrefix("cookie:") {
            s = String(s.dropFirst(7))
        }
        for part in s.split(separator: ";") {
            let kv = part.split(separator: "=", maxSplits: 1, omittingEmptySubsequences: false)
            guard kv.count == 2 else { continue }
            let k = kv[0].trimmingCharacters(in: .whitespaces)
            let v = kv[1].trimmingCharacters(in: .whitespaces)
            if !k.isEmpty { map[k] = v }
        }
        persist()
    }

    func clear() {
        map = [:]
        persist()
    }

    private func persist() {
        UserDefaults.standard.set(map, forKey: key)
    }
}