import UIKit
import UniformTypeIdentifiers

func makeMenuButton(_ title: String, _ color: UIColor) -> UIButton {
    let b = UIButton(type: .system)
    b.setTitle(title, for: .normal)
    b.setTitleColor(.white, for: .normal)
    b.titleLabel?.font = .systemFont(ofSize: 18, weight: .semibold)
    b.backgroundColor = color
    b.layer.cornerRadius = 16
    b.heightAnchor.constraint(equalToConstant: 52).isActive = true
    return b
}

final class MenuViewController: UIViewController {
    private let status = UILabel()
    private let gradient = CAGradientLayer()

    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }

    override func viewDidLoad() {
        super.viewDidLoad()
        gradient.colors = [UIColor(0.1, 0.2, 0.45).cgColor, UIColor(0.9, 0.5, 0.3).cgColor]
        view.layer.addSublayer(gradient)

        let title = UILabel()
        title.text = "OpenCity"
        title.font = .systemFont(ofSize: 52, weight: .heavy)
        title.textColor = .white
        title.textAlignment = .center
        let sub = UILabel()
        sub.text = "Открытый город · без насилия · моды"
        sub.font = .systemFont(ofSize: 15, weight: .medium)
        sub.textColor = UIColor.white.withAlphaComponent(0.85)
        sub.textAlignment = .center
        status.font = .systemFont(ofSize: 13)
        status.textColor = UIColor.white.withAlphaComponent(0.8)
        status.textAlignment = .center

        let play = makeMenuButton("▶  Играть", UIColor(0.2, 0.7, 0.4))
        let mods = makeMenuButton("🧩  Моды и дополнения", UIColor(0.3, 0.4, 0.9))
        let docs = makeMenuButton("📋  Скопировать документацию для ИИ", UIColor(0.5, 0.3, 0.7))
        play.addTarget(self, action: #selector(playTapped), for: .touchUpInside)
        mods.addTarget(self, action: #selector(modsTapped), for: .touchUpInside)
        docs.addTarget(self, action: #selector(docsTapped), for: .touchUpInside)

        let stack = UIStackView(arrangedSubviews: [title, sub, status, play, mods, docs])
        stack.axis = .vertical; stack.spacing = 12
        stack.setCustomSpacing(18, after: status)
        stack.translatesAutoresizingMaskIntoConstraints = false
        view.addSubview(stack)
        NSLayoutConstraint.activate([
            stack.centerXAnchor.constraint(equalTo: view.centerXAnchor),
            stack.centerYAnchor.constraint(equalTo: view.centerYAnchor),
            stack.widthAnchor.constraint(equalToConstant: 340)
        ])
    }
    override func viewDidLayoutSubviews() { super.viewDidLayoutSubviews(); gradient.frame = view.bounds }
    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        let n = ModManager.shared.enabled.filter { id in ModManager.shared.installed.contains { $0.mod.id == id } }.count
        status.text = "Активных модов: \(n)"
    }

    @objc private func playTapped() {
        present(GameViewController(cfg: ModManager.shared.buildConfig()), animated: true)
    }
    @objc private func modsTapped() {
        let nav = UINavigationController(rootViewController: ModsViewController())
        nav.modalPresentationStyle = .formSheet
        nav.presentationController?.delegate = nil
        present(nav, animated: true) { }
    }
    @objc private func docsTapped() {
        var text = ""
        if let d = Bundle.main.url(forResource: "Docs", withExtension: nil)?.appendingPathComponent("MODDING.md"),
           let s = try? String(contentsOf: d, encoding: .utf8) { text = s }
        UIPasteboard.general.string = text
        let a = UIAlertController(title: text.isEmpty ? "Документация не найдена" : "Скопировано",
                                  message: "Вставьте текст в нейросеть и опишите, какой мод хотите. Готовый JSON скопируйте и нажмите в «Моды» → «Установить из буфера».",
                                  preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "ОК", style: .default))
        present(a, animated: true)
    }
}

final class ModsViewController: UITableViewController, UIDocumentPickerDelegate {
    private var catalog: [CatalogEntry] = []
    private var catalogStatus = ""
    private var mgr: ModManager { ModManager.shared }

    init() { super.init(style: .insetGrouped) }
    required init?(coder: NSCoder) { fatalError() }

    override func viewDidLoad() {
        super.viewDidLoad()
        title = "Моды"
        navigationItem.rightBarButtonItem = UIBarButtonItem(title: "Готово", style: .done, target: self, action: #selector(close))
        loadCatalog()
    }
    @objc private func close() { dismiss(animated: true) }

    private func loadCatalog() {
        catalogStatus = "Загрузка каталога…"
        tableView.reloadData()
        mgr.fetchCatalog { [weak self] r in
            guard let self = self else { return }
            switch r {
            case .success(let c): self.catalog = c; self.catalogStatus = c.isEmpty ? "Каталог пуст" : ""
            case .failure(let e): self.catalog = []; self.catalogStatus = "Каталог недоступен: \(e.localizedDescription)"
            }
            self.tableView.reloadData()
        }
    }
    private func alert(_ t: String, _ m: String) {
        let a = UIAlertController(title: t, message: m, preferredStyle: .alert)
        a.addAction(UIAlertAction(title: "ОК", style: .default))
        present(a, animated: true)
    }

    override func numberOfSections(in tableView: UITableView) -> Int { 3 }
    override func tableView(_ tableView: UITableView, titleForHeaderInSection section: Int) -> String? {
        ["Установленные", "Каталог (скачать)", "Добавить свой мод"][section]
    }
    override func tableView(_ tableView: UITableView, titleForFooterInSection section: Int) -> String? {
        switch section {
        case 1: return catalogStatus
        case 2: return "Файлы .ocmod можно также положить в Файлы → На iPhone → OpenCity → Mods."
        default: return nil
        }
    }
    override func tableView(_ tableView: UITableView, numberOfRowsInSection section: Int) -> Int {
        switch section { case 0: return max(1, mgr.installed.count); case 1: return catalog.count + 1; default: return 3 }
    }
    override func tableView(_ tableView: UITableView, cellForRowAt ip: IndexPath) -> UITableViewCell {
        let c = UITableViewCell(style: .subtitle, reuseIdentifier: nil)
        c.detailTextLabel?.numberOfLines = 2
        c.detailTextLabel?.textColor = .secondaryLabel
        switch ip.section {
        case 0:
            if mgr.installed.isEmpty { c.textLabel?.text = "Пока нет модов"; c.selectionStyle = .none; return c }
            let i = mgr.installed[ip.row]
            c.textLabel?.text = i.mod.name + (i.builtIn ? " · встроенный" : "")
            c.detailTextLabel?.text = [i.mod.author, i.mod.description].compactMap { $0 }.joined(separator: " — ")
            let sw = UISwitch(); sw.isOn = mgr.isEnabled(i.mod.id); sw.tag = ip.row
            sw.addTarget(self, action: #selector(toggled(_:)), for: .valueChanged)
            c.accessoryView = sw; c.selectionStyle = .none
        case 1:
            if ip.row == catalog.count { c.textLabel?.text = "↻ Обновить каталог"; return c }
            let e = catalog[ip.row]
            let have = mgr.installed.contains { $0.mod.id == e.id }
            c.textLabel?.text = e.name
            c.detailTextLabel?.text = [e.author, e.description].compactMap { $0 }.joined(separator: " — ")
            c.accessoryType = have ? .checkmark : .none
            if !have { let l = UILabel(); l.text = "⬇︎"; l.sizeToFit(); c.accessoryView = l }
        default:
            c.textLabel?.text = ["📥 Импорт из файла…", "📋 Установить из буфера обмена (JSON от ИИ)", "🌐 Адрес каталога…"][ip.row]
        }
        return c
    }

    @objc private func toggled(_ s: UISwitch) {
        mgr.setEnabled(mgr.installed[s.tag].mod.id, s.isOn)
    }

    override func tableView(_ tableView: UITableView, didSelectRowAt ip: IndexPath) {
        tableView.deselectRow(at: ip, animated: true)
        switch ip.section {
        case 1:
            if ip.row == catalog.count { loadCatalog(); return }
            let e = catalog[ip.row]
            mgr.download(e) { [weak self] r in
                switch r {
                case .success(let m): self?.tableView.reloadData(); self?.alert("Установлено", "«\(m.name)» установлен и включён.")
                case .failure(let err): self?.alert("Ошибка", err.localizedDescription)
                }
            }
        case 2:
            switch ip.row {
            case 0:
                let p = UIDocumentPickerViewController(forOpeningContentTypes: [.json, .data], asCopy: true)
                p.delegate = self; p.allowsMultipleSelection = true
                present(p, animated: true)
            case 1:
                let text = ModManager.cleanJSON(UIPasteboard.general.string ?? "")
                do {
                    let m = try mgr.install(data: Data(text.utf8))
                    tableView.reloadData(); alert("Установлено", "«\(m.name)» установлен и включён.")
                } catch { alert("Не удалось установить", error.localizedDescription) }
            default:
                let a = UIAlertController(title: "Адрес каталога", message: "Ссылка на catalog.json", preferredStyle: .alert)
                a.addTextField { $0.text = self.mgr.catalogURL; $0.autocapitalizationType = .none; $0.keyboardType = .URL }
                a.addAction(UIAlertAction(title: "Отмена", style: .cancel))
                a.addAction(UIAlertAction(title: "Сохранить", style: .default) { _ in
                    self.mgr.catalogURL = a.textFields?.first?.text ?? ModManager.defaultCatalog
                    self.loadCatalog()
                })
                present(a, animated: true)
            }
        default: break
        }
    }

    func documentPicker(_ controller: UIDocumentPickerViewController, didPickDocumentsAt urls: [URL]) {
        var ok: [String] = [], bad: [String] = []
        for u in urls {
            let acc = u.startAccessingSecurityScopedResource()
            defer { if acc { u.stopAccessingSecurityScopedResource() } }
            do { ok.append(try mgr.install(data: try Data(contentsOf: u)).name) }
            catch { bad.append("\(u.lastPathComponent): \(error.localizedDescription)") }
        }
        tableView.reloadData()
        alert(bad.isEmpty ? "Готово" : "Часть файлов не установлена",
              (ok.isEmpty ? "" : "Установлено: " + ok.joined(separator: ", ") + "\n") + bad.joined(separator: "\n"))
    }

    override func tableView(_ tableView: UITableView, canEditRowAt ip: IndexPath) -> Bool {
        ip.section == 0 && !mgr.installed.isEmpty && !mgr.installed[ip.row].builtIn
    }
    override func tableView(_ tableView: UITableView, commit style: UITableViewCell.EditingStyle, forRowAt ip: IndexPath) {
        if style == .delete { mgr.remove(id: mgr.installed[ip.row].mod.id); tableView.reloadData() }
    }
}
