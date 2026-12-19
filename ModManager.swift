import Foundation

struct CatalogEntry: Codable {
    var id: String
    var name: String
    var author: String?
    var description: String?
    var url: String
    var version: Int?
}
struct CatalogFile: Codable { var mods: [CatalogEntry] }
struct InstalledMod { var mod: Mod; var builtIn: Bool; var fileURL: URL }

enum ModError: LocalizedError {
    case invalid(String)
    var errorDescription: String? { if case .invalid(let s) = self { return s }; return nil }
}

final class ModManager {
    static let shared = ModManager()
    static let defaultCatalog = "https://raw.githubusercontent.com/YOUR_NAME/OpenCity/main/catalog.json"

    private(set) var installed: [InstalledMod] = []
    let userDir: URL

    init() {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        userDir = docs.appendingPathComponent("Mods", isDirectory: true)
        try? FileManager.default.createDirectory(at: userDir, withIntermediateDirectories: true)
        reload()
    }

    var enabled: [String] {
        get { UserDefaults.standard.stringArray(forKey: "enabledMods") ?? [] }
        set { UserDefaults.standard.set(newValue, forKey: "enabledMods") }
    }
    func isEnabled(_ id: String) -> Bool { enabled.contains(id) }
    func setEnabled(_ id: String, _ on: Bool) {
        var e = enabled.filter { $0 != id }
        if on { e.append(id) }
        enabled = e
    }
    var catalogURL: String {
        get { UserDefaults.standard.string(forKey: "catalogURL") ?? ModManager.defaultCatalog }
        set { UserDefaults.standard.set(newValue, forKey: "catalogURL") }
    }

    func reload() {
        installed = []
        var seen = Set<String>()
        func scan(_ dir: URL, _ builtIn: Bool) {
            let files = (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            for f in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
                guard ["ocmod", "json"].contains(f.pathExtension.lowercased()) else { continue }
                if let data = try? Data(contentsOf: f), let m = try? ModManager.parse(data), seen.insert(m.id).inserted {
                    installed.append(InstalledMod(mod: m, builtIn: builtIn, fileURL: f))
                }
            }
        }
        scan(userDir, false)
        if let b = Bundle.main.url(forResource: "Mods", withExtension: nil) { scan(b, true) }
    }

    static func cleanJSON(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "```json", with: "").replacingOccurrences(of: "```", with: "")
        if let a = t.firstIndex(of: "{"), let b = t.lastIndex(of: "}"), a <= b { t = String(t[a...b]) }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    static func parse(_ data: Data) throws -> Mod {
        let m: Mod
        do { m = try JSONDecoder().decode(Mod.self, from: data) }
        catch let e as DecodingError {
            switch e {
            case .keyNotFound(let k, _): throw ModError.invalid("Нет обязательного поля «\(k.stringValue)»")
            case .typeMismatch(_, let c), .valueNotFound(_, let c):
                throw ModError.invalid("Неверный тип значения: \(c.codingPath.map { $0.stringValue }.joined(separator: "."))")
            default: throw ModError.invalid("Файл не является корректным JSON мода")
            }
        }
        guard m.format == "opencity-mod" else { throw ModError.invalid("Поле format должно быть \"opencity-mod\"") }
        guard m.version == 1 else { throw ModError.invalid("Поддерживается только version = 1") }
        let ok = !m.id.isEmpty && m.id.range(of: "^[a-z0-9_-]+$", options: .regularExpression) != nil
        guard ok else { throw ModError.invalid("id должен состоять из a-z, 0-9, _ и -") }
        return m
    }

    @discardableResult
    func install(data: Data) throws -> Mod {
        let m = try ModManager.parse(data)
        try data.write(to: userDir.appendingPathComponent("\(m.id).ocmod"), options: .atomic)
        reload()
        setEnabled(m.id, true)
        return m
    }

    func remove(id: String) {
        if let i = installed.first(where: { $0.mod.id == id && !$0.builtIn }) {
            try? FileManager.default.removeItem(at: i.fileURL)
        }
        setEnabled(id, false)
        reload()
    }

    func buildConfig() -> GameConfig {
        var cfg = GameConfig()
        for id in enabled {
            if let i = installed.first(where: { $0.mod.id == id }) { cfg.apply(i.mod) }
        }
        return cfg
    }

    func fetchCatalog(_ done: @escaping (Result<[CatalogEntry], Error>) -> Void) {
        guard let url = URL(string: catalogURL) else {
            done(.failure(ModError.invalid("Неверный адрес каталога"))); return
        }
        var req = URLRequest(url: url); req.cachePolicy = .reloadIgnoringLocalCacheData; req.timeoutInterval = 15
        URLSession.shared.dataTask(with: req) { data, _, err in
            DispatchQueue.main.async {
                if let err = err { done(.failure(err)); return }
                guard let data = data, let c = try? JSONDecoder().decode(CatalogFile.self, from: data) else {
                    done(.failure(ModError.invalid("Каталог не удалось прочитать"))); return
                }
                done(.success(c.mods))
            }
        }.resume()
    }

    func download(_ e: CatalogEntry, _ done: @escaping (Result<Mod, Error>) -> Void) {
        guard let base = URL(string: catalogURL), let url = URL(string: e.url, relativeTo: base)?.absoluteURL else {
            done(.failure(ModError.invalid("Неверная ссылка мода"))); return
        }
        URLSession.shared.dataTask(with: url) { data, _, err in
            DispatchQueue.main.async {
                if let err = err { done(.failure(err)); return }
                do { done(.success(try self.install(data: data ?? Data()))) } catch { done(.failure(error)) }
            }
        }.resume()
    }
}
