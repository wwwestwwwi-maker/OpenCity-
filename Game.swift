import UIKit
import SceneKit
import simd

final class NPC {
    let h: Humanoid
    var x: Float, z: Float, heading: Float = 0
    var tx: Float, tz: Float
    var stun: Float = 0, lying: Float = 0, wait: Float = 0
    init(h: Humanoid, x: Float, z: Float) { self.h = h; self.x = x; self.z = z; tx = x; tz = z }
}

final class Projectile {
    let node: SCNNode
    var x: Float, y: Float, z: Float, vx: Float, vy: Float, vz: Float
    var life: Float
    let color: UIColor
    let tint: Bool
    let stun: Float
    let gravity: Float
    init(node: SCNNode, p: (Float, Float, Float), v: (Float, Float, Float), life: Float, color: UIColor, tint: Bool, stun: Float, gravity: Float) {
        self.node = node; x = p.0; y = p.1; z = p.2; vx = v.0; vy = v.1; vz = v.2
        self.life = life; self.color = color; self.tint = tint; self.stun = stun; self.gravity = gravity
    }
}

final class JoystickView: UIView {
    var value = CGPoint.zero
    private let knob = UIView()
    override init(frame: CGRect) {
        super.init(frame: frame)
        backgroundColor = UIColor.white.withAlphaComponent(0.15)
        layer.borderWidth = 2; layer.borderColor = UIColor.white.withAlphaComponent(0.4).cgColor
        knob.backgroundColor = UIColor.white.withAlphaComponent(0.55)
        addSubview(knob)
    }
    required init?(coder: NSCoder) { fatalError() }
    override func layoutSubviews() {
        super.layoutSubviews()
        layer.cornerRadius = bounds.width / 2
        let k = bounds.width * 0.4
        knob.bounds = CGRect(x: 0, y: 0, width: k, height: k)
        knob.layer.cornerRadius = k / 2
        if value == .zero { knob.center = CGPoint(x: bounds.midX, y: bounds.midY) }
    }
    private func update(_ t: UITouch) {
        let c = CGPoint(x: bounds.midX, y: bounds.midY), p = t.location(in: self)
        var dx = p.x - c.x, dy = p.y - c.y
        let r = bounds.width / 2 - 8
        let len = hypot(dx, dy)
        if len > r { dx = dx / len * r; dy = dy / len * r }
        knob.center = CGPoint(x: c.x + dx, y: c.y + dy)
        value = CGPoint(x: dx / r, y: -dy / r)
    }
    private func reset() { value = .zero; knob.center = CGPoint(x: bounds.midX, y: bounds.midY) }
    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) { if let t = touches.first { update(t) } }
    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent?) { if let t = touches.first { update(t) } }
    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent?) { reset() }
    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent?) { reset() }
}

func lerpAngle(_ a: Float, _ b: Float, _ t: Float) -> Float {
    var d = b - a
    while d > .pi { d -= 2 * .pi }
    while d < -.pi { d += 2 * .pi }
    return a + d * t
}

final class GameViewController: UIViewController {
    private let cfg: GameConfig
    private let scnView = SCNView()
    private let scene = SCNScene()
    private var world: World!
    private var player: Humanoid!
    private var pScale: Float = 1
    private var px: Float = 0, pz: Float = 0, py: Float = 0, pvy: Float = 0, heading: Float = 0
    private var cars: [Car] = []
    private var currentCar: Car?
    private var npcs: [NPC] = []
    private var projectiles: [Projectile] = []
    private let camNode = SCNNode()
    private var camYaw: Float = 0, camPitch: Float = 0.35
    private let camDist: Float = 6.5
    private var lastDrag: CFTimeInterval = 0
    private var link: CADisplayLink?
    private var lastT: CFTimeInterval = 0
    private var firing = false, jumpReq = false, runOn = false
    private var weaponIndex = 0
    private var cooldown: Float = 0

    private let camPad = UIView()
    private let joystick = JoystickView()
    private let hud = UILabel()
    private let toast = UILabel()
    private var fireBtn: UIButton!, jumpBtn: UIButton!, actBtn: UIButton!
    private var runBtn: UIButton!, weapBtn: UIButton!, menuBtn: UIButton!

    init(cfg: GameConfig) {
        self.cfg = cfg
        super.init(nibName: nil, bundle: nil)
        modalPresentationStyle = .fullScreen
    }
    required init?(coder: NSCoder) { fatalError() }
    override var supportedInterfaceOrientations: UIInterfaceOrientationMask { .landscape }
    override var prefersStatusBarHidden: Bool { true }
    override var prefersHomeIndicatorAutoHidden: Bool { true }

    // MARK: setup
    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .black
        setupScene()
        setupUI()
        updateHUD()
        showToast("Добро пожаловать: \(world.name)")
    }

    private func setupScene() {
        world = World(map: cfg.map)
        scene.rootNode.addChildNode(world.root)
        world.applyEnvironment(to: scene, map: cfg.map)
        scnView.frame = view.bounds
        scnView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        scnView.scene = scene
        scnView.antialiasingMode = .multisampling2X
        scnView.preferredFramesPerSecond = 60
        scnView.rendersContinuously = true
        let cam = SCNCamera(); cam.zNear = 0.1; cam.zFar = 400; cam.fieldOfView = 60
        camNode.camera = cam
        scene.rootNode.addChildNode(camNode)
        scnView.pointOfView = camNode
        view.addSubview(scnView)

        let p = cfg.player
        let height = Float(min(max(p.height ?? 1.8, 1.2), 2.4))
        pScale = height / 1.8
        player = Humanoid(skin: .hex(p.skin, UIColor(0.87, 0.7, 0.58)), hair: .hex(p.hair, UIColor(0.25, 0.15, 0.08)),
                          shirt: .hex(p.shirt, UIColor(0.2, 0.45, 0.8)), pants: .hex(p.pants, UIColor(0.2, 0.22, 0.3)),
                          shoes: .hex(p.shoes, UIColor(0.95, 0.95, 0.95)),
                          hairStyle: p.hairStyle ?? "short", accessory: p.accessory ?? "none", height: height)
        scene.rootNode.addChildNode(player.root)
        px = world.spawnX; pz = world.spawnZ
        camYaw = 0

        for (i, v) in cfg.vehicles.prefix(12).enumerated() {
            let x = Float(v.x ?? Double(world.spawnX + (i % 2 == 0 ? 3.5 : -3.5)))
            let z = Float(v.z ?? Double(world.spawnZ + 10 + Float(i) * 9))
            let hd = Float((v.heading ?? 0) * Double.pi / 180)
            let car = Car(v, x: x, z: z, heading: hd)
            scene.rootNode.addChildNode(car.node)
            cars.append(car)
        }
        spawnNPCs()
    }

    private func spawnNPCs() {
        let count = max(0, min(cfg.npcs.count ?? 25, 80))
        let shirts = (cfg.npcs.shirtColors ?? ["#E53935", "#1E88E5", "#43A047", "#FDD835", "#8E24AA", "#FB8C00", "#EEEEEE", "#00ACC1"]).map { UIColor.hex($0, .gray) }
        let skins = (cfg.npcs.skinColors ?? ["#F1C27D", "#E0AC69", "#C68642", "#8D5524", "#FFDBAC"]).map { UIColor.hex($0, .brown) }
        let styles = ["short", "long", "none", "cap"]
        let hairs = [UIColor(0.1, 0.07, 0.05), UIColor(0.35, 0.2, 0.1), UIColor(0.8, 0.65, 0.3), UIColor(0.5, 0.5, 0.5)]
        for _ in 0..<count {
            let h = Humanoid(skin: skins.randomElement() ?? .brown, hair: hairs.randomElement()!, shirt: shirts.randomElement() ?? .gray,
                             pants: [UIColor(0.2, 0.25, 0.4), UIColor(0.25, 0.25, 0.25), UIColor(0.5, 0.4, 0.3)].randomElement()!,
                             shoes: UIColor(0.15, 0.15, 0.15), hairStyle: styles.randomElement()!, accessory: "none",
                             height: Float.random(in: 1.55...1.95))
            var x: Float = 0, z: Float = 0
            for _ in 0..<30 {
                x = Float.random(in: -world.half + 3...world.half - 3); z = Float.random(in: -world.half + 3...world.half - 3)
                if !blocked(x, z, 1) { break }
            }
            let n = NPC(h: h, x: x, z: z)
            scene.rootNode.addChildNode(h.root)
            pickTarget(n)
            npcs.append(n)
        }
    }

    private func circleButton(_ title: String, _ size: CGFloat, _ tint: UIColor) -> UIButton {
        let b = UIButton(type: .custom)
        b.frame = CGRect(x: 0, y: 0, width: size, height: size)
        b.setTitle(title, for: .normal)
        b.titleLabel?.font = .systemFont(ofSize: size * 0.4)
        b.backgroundColor = tint.withAlphaComponent(0.45)
        b.layer.cornerRadius = size / 2
        b.layer.borderWidth = 2
        b.layer.borderColor = UIColor.white.withAlphaComponent(0.5).cgColor
        view.addSubview(b)
        return b
    }

    private func setupUI() {
        camPad.frame = view.bounds
        camPad.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        camPad.addGestureRecognizer(UIPanGestureRecognizer(target: self, action: #selector(panned(_:))))
        view.addSubview(camPad)
        joystick.frame = CGRect(x: 0, y: 0, width: 140, height: 140)
        view.addSubview(joystick)

        fireBtn = circleButton("🎯", 84, .systemRed)
        fireBtn.addTarget(self, action: #selector(fireDown), for: .touchDown)
        fireBtn.addTarget(self, action: #selector(fireUp), for: [.touchUpInside, .touchUpOutside, .touchCancel])
        jumpBtn = circleButton("⬆️", 64, .systemBlue)
        jumpBtn.addTarget(self, action: #selector(jumpDown), for: .touchDown)
        actBtn = circleButton("🚗", 64, .systemGreen)
        actBtn.addTarget(self, action: #selector(actionTapped), for: .touchUpInside)
        runBtn = circleButton("🏃", 56, .systemOrange)
        runBtn.addTarget(self, action: #selector(runTapped), for: .touchUpInside)
        weapBtn = circleButton("🔄", 56, .systemPurple)
        weapBtn.addTarget(self, action: #selector(weaponTapped), for: .touchUpInside)
        menuBtn = circleButton("☰", 44, .black)
        menuBtn.addTarget(self, action: #selector(menuTapped), for: .touchUpInside)

        hud.textColor = .white
        hud.font = .systemFont(ofSize: 14, weight: .semibold)
        hud.numberOfLines = 2
        hud.layer.shadowColor = UIColor.black.cgColor; hud.layer.shadowOpacity = 0.8; hud.layer.shadowRadius = 2; hud.layer.shadowOffset = .zero
        view.addSubview(hud)
        toast.textColor = .white
        toast.font = .systemFont(ofSize: 14, weight: .medium)
        toast.textAlignment = .center
        toast.backgroundColor = UIColor.black.withAlphaComponent(0.55)
        toast.layer.cornerRadius = 12; toast.clipsToBounds = true
        toast.alpha = 0
        view.addSubview(toast)
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let s = view.safeAreaInsets, w = view.bounds.width, h = view.bounds.height
        joystick.frame = CGRect(x: s.left + 30, y: h - s.bottom - 160, width: 140, height: 140)
        let fc = CGPoint(x: w - s.right - 70, y: h - s.bottom - 75)
        fireBtn.center = fc
        jumpBtn.center = CGPoint(x: fc.x - 95, y: fc.y + 10)
        actBtn.center = CGPoint(x: fc.x + 0, y: fc.y - 95)
        weapBtn.center = CGPoint(x: fc.x - 90, y: fc.y - 80)
        runBtn.center = CGPoint(x: joystick.frame.maxX + 45, y: fc.y + 10)
        menuBtn.center = CGPoint(x: w - s.right - 40, y: s.top + 34)
        hud.frame = CGRect(x: s.left + 16, y: s.top + 12, width: 320, height: 40)
        toast.frame = CGRect(x: (w - 380) / 2, y: s.top + 12, width: 380, height: 32)
    }

    // MARK: lifecycle
    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        lastT = CACurrentMediaTime()
        link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link?.add(to: .main, forMode: .common)
    }
    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        link?.invalidate(); link = nil
    }

    // MARK: actions
    @objc private func fireDown() { firing = true }
    @objc private func fireUp() { firing = false }
    @objc private func jumpDown() { jumpReq = true }
    @objc private func runTapped() {
        runOn.toggle()
        runBtn.backgroundColor = UIColor.systemOrange.withAlphaComponent(runOn ? 0.9 : 0.45)
    }
    @objc private func weaponTapped() { weaponIndex = (weaponIndex + 1) % cfg.weapons.count; updateHUD() }
    @objc private func menuTapped() { link?.invalidate(); link = nil; dismiss(animated: true) }
    @objc private func panned(_ g: UIPanGestureRecognizer) {
        let t = g.translation(in: g.view); g.setTranslation(.zero, in: g.view)
        camYaw += Float(t.x) * 0.006
        camPitch = min(max(camPitch + Float(t.y) * 0.004, 0.05), 1.2)
        lastDrag = CACurrentMediaTime()
    }
    @objc private func actionTapped() {
        if let car = currentCar {
            let l = car.halfW + 1.0
            var ex = car.x + cos(car.heading) * l, ez = car.z - sin(car.heading) * l
            if blocked(ex, ez, 0.4) { ex = car.x - cos(car.heading) * l; ez = car.z + sin(car.heading) * l }
            if blocked(ex, ez, 0.4) { ex = car.x; ez = car.z }
            px = ex; pz = ez; py = 0; pvy = 0
            car.speed = 0
            heading = car.heading
            player.root.isHidden = false
            currentCar = nil
            actBtn.setTitle("🚗", for: .normal)
            showToast("Вы вышли из машины")
        } else {
            var best: Car?, bd: Float = 4.5
            for c in cars { let d = hypot(c.x - px, c.z - pz); if d < bd { bd = d; best = c } }
            if let c = best {
                currentCar = c
                player.root.isHidden = true
                actBtn.setTitle("🚪", for: .normal)
                showToast("Вы за рулём: \(c.name)")
            } else { showToast("Рядом нет машины") }
        }
        updateHUD()
    }

    private var weapon: WeaponMod { cfg.weapons[weaponIndex % max(1, cfg.weapons.count)] }
    private func emoji(_ k: String?) -> String {
        switch k ?? "water" { case "paint": return "🎨"; case "stun": return "⚡️"; case "snowball": return "❄️"; case "confetti": return "🎉"; default: return "💦" }
    }
    private func updateHUD() {
        let w = weapon
        hud.text = "\(emoji(w.kind)) \(w.name ?? w.id)  (\(weaponIndex + 1)/\(cfg.weapons.count))\n" + (cfg.activeNames.isEmpty ? "Моды: нет" : "Моды: " + cfg.activeNames.joined(separator: ", "))
    }
    private func showToast(_ s: String) {
        toast.text = s
        toast.layer.removeAllAnimations()
        toast.alpha = 1
        UIView.animate(withDuration: 0.5, delay: 2.2, options: []) { self.toast.alpha = 0 }
    }

    // MARK: collision helpers
    private func blocked(_ x: Float, _ z: Float, _ r: Float) -> Bool {
        for c in world.colliders where c.contains(x, z, pad: r) { return true }
        return false
    }
    private func move(_ x: inout Float, _ z: inout Float, _ dx: Float, _ dz: Float, _ r: Float) {
        let lim = world.half - 1
        var nx = x + dx
        if blocked(nx, z, r) || abs(nx) > lim { nx = x }
        x = nx
        var nz = z + dz
        if blocked(x, nz, r) || abs(nz) > lim { nz = z }
        z = nz
    }

    // MARK: loop
    @objc private func tick(_ l: CADisplayLink) {
        var dt = Float(l.timestamp - lastT)
        lastT = l.timestamp
        dt = min(max(dt, 0.001), 0.1)
        cooldown -= dt
        let jx = Float(joystick.value.x), jy = Float(joystick.value.y)
        if let car = currentCar { drive(car, jx, jy, dt) } else { walk(jx, jy, dt) }
        if firing { tryFire() }
        updateNPCs(dt)
        updateProjectiles(dt)
        updateCamera(dt)
        jumpReq = false
    }

    private func walk(_ jx: Float, _ jy: Float, _ dt: Float) {
        let mag = min(1, hypot(jx, jy))
        let fx = sin(camYaw), fz = cos(camYaw), rx = -cos(camYaw), rz = sin(camYaw)
        var dx = fx * jy + rx * jx, dz = fz * jy + rz * jx
        let len = hypot(dx, dz)
        var sp: Float = 0
        if len > 0.01 && mag > 0.08 {
            dx /= len; dz /= len
            let base = Float(min(max(cfg.player.walkSpeed ?? 4, 1), 20)), run = Float(min(max(cfg.player.runSpeed ?? 8, 2), 30))
            sp = (runOn ? run : base) * mag
            move(&px, &pz, dx * sp * dt, dz * sp * dt, 0.4)
            heading = lerpAngle(heading, atan2(dx, dz), min(1, dt * 12))
        }
        if jumpReq && py <= 0.001 { pvy = Float(min(max(cfg.player.jumpPower ?? 7.5, 3), 20)) }
        pvy -= 22 * dt
        py += pvy * dt
        if py < 0 { py = 0; pvy = 0 }
        player.animate(speed: py > 0.05 ? 0 : sp, dt: dt)
        player.root.position = SCNVector3(px, py, pz)
        player.root.eulerAngles.y = heading
    }

    private func drive(_ car: Car, _ jx: Float, _ jy: Float, _ dt: Float) {
        if jy > 0.05 { car.speed += car.accel * jy * dt }
        else if jy < -0.05 { car.speed += car.accel * jy * 1.4 * dt }
        else { let d = min(abs(car.speed), 6 * dt); car.speed -= car.speed > 0 ? d : -d }
        car.speed = min(max(car.speed, -car.maxSpeed * 0.35), car.maxSpeed)
        let sf = min(1, abs(car.speed) / 6)
        car.heading -= jx * car.turn * sf * dt * (car.speed >= 0 ? 1 : -1)
        let nx = car.x + sin(car.heading) * car.speed * dt, nz = car.z + cos(car.heading) * car.speed * dt
        var hit = abs(nx) > world.half - 2 || abs(nz) > world.half - 2
        if !hit {
            for off in [-car.halfL * 0.8, 0, car.halfL * 0.8] {
                if blocked(nx + sin(car.heading) * off, nz + cos(car.heading) * off, car.halfW * 0.9) { hit = true; break }
            }
        }
        if hit { car.speed *= -0.25 } else { car.x = nx; car.z = nz }
        car.sync()
        px = car.x; pz = car.z
        if abs(car.speed) > 3 {
            for n in npcs where n.stun <= 0 && hypot(n.x - car.x, n.z - car.z) < car.halfW + 1.2 {
                n.stun = 2.0; car.speed *= 0.85
            }
        }
        hud.text = "🚗 \(car.name)  \(Int(abs(car.speed) * 3.6)) км/ч\nДжойстик: газ/тормоз и руль · 🚪 выйти"
    }

    private func updateCamera(_ dt: Float) {
        var tx = px, tz = pz
        var ty = 1.4 * pScale
        var dist = camDist
        if let c = currentCar {
            tx = c.x; tz = c.z; ty = 1.3; dist += 3.5
            if CACurrentMediaTime() - lastDrag > 1.5 && abs(c.speed) > 1 {
                camYaw = lerpAngle(camYaw, c.heading, min(1, dt * 2))
            }
        }
        var d = dist
        var cx: Float = 0, cz: Float = 0
        for _ in 0..<8 {
            cx = tx - sin(camYaw) * cos(camPitch) * d
            cz = tz - cos(camYaw) * cos(camPitch) * d
            if !blocked(cx, cz, 0.3) { break }
            d *= 0.8
        }
        let cy = max(0.6, ty + sin(camPitch) * d)
        camNode.position = SCNVector3(cx, cy, cz)
        camNode.look(at: SCNVector3(tx, ty + 0.2, tz))
    }

    // MARK: NPCs
    private func pickTarget(_ n: NPC) {
        for _ in 0..<12 {
            let a = Float.random(in: 0...(2 * .pi)), d = Float.random(in: 10...35)
            let x = n.x + sin(a) * d, z = n.z + cos(a) * d
            if abs(x) < world.half - 3 && abs(z) < world.half - 3 && !blocked(x, z, 1) { n.tx = x; n.tz = z; return }
        }
        n.tx = n.x; n.tz = n.z
    }

    private func updateNPCs(_ dt: Float) {
        let sp = Float(min(max(cfg.npcs.speed ?? 1.6, 0.5), 6))
        for n in npcs {
            let far = hypot(n.x - px, n.z - pz) > 140
            n.h.root.isHidden = far
            if far { continue }
            if n.stun > 0 {
                n.stun -= dt
                n.lying = min(1, n.lying + dt * 4)
                n.h.animate(speed: 0, dt: dt)
            } else {
                n.lying = max(0, n.lying - dt * 3)
                if n.lying <= 0.01 {
                    if n.wait > 0 { n.wait -= dt; n.h.animate(speed: 0, dt: dt) }
                    else {
                        let dx = n.tx - n.x, dz = n.tz - n.z, d = hypot(dx, dz)
                        if d < 1 { n.wait = Float.random(in: 0.5...3); pickTarget(n) }
                        else {
                            let ox = n.x, oz = n.z
                            move(&n.x, &n.z, dx / d * sp * dt, dz / d * sp * dt, 0.4)
                            if abs(n.x - ox) + abs(n.z - oz) < sp * dt * 0.3 { pickTarget(n) }
                            n.heading = lerpAngle(n.heading, atan2(dx, dz), min(1, dt * 8))
                            n.h.animate(speed: sp, dt: dt)
                        }
                    }
                }
            }
            n.h.setLying(n.lying)
            n.h.root.position = SCNVector3(n.x, 0, n.z)
            n.h.root.eulerAngles.y = n.heading
        }
    }

    // MARK: weapons
    private func tryFire() {
        guard currentCar == nil, cooldown <= 0 else { return }
        let w = weapon
        cooldown = Float(min(max(w.cooldown ?? 0.35, 0.05), 5))
        let range = Float(min(max(w.range ?? 30, 5), 100))
        let speed = Float(min(max(w.speed ?? 28, 8), 100))
        let size = Float(min(max(w.size ?? 0.12, 0.04), 0.5))
        let pellets = max(1, min(w.pellets ?? 1, 30))
        let spread = Float(min(max(w.spread ?? 0, 0), 1))
        let stun = Float(min(max(w.stunSeconds ?? 1.2, 0.2), 10))
        let kind = w.kind ?? "water"
        var dir = SIMD3<Float>(sin(heading), 0, cos(heading))
        let oy = py + 1.3 * pScale
        let origin = SIMD3<Float>(px + dir.x * 0.5, oy, pz + dir.z * 0.5)
        var best: NPC?, bestScore = Float.greatestFiniteMagnitude
        for n in npcs {
            let dx = n.x - px, dz = n.z - pz, d = hypot(dx, dz)
            guard d > 0.5, d < range else { continue }
            var ang = atan2(dx, dz) - heading
            while ang > .pi { ang -= 2 * .pi }
            while ang < -.pi { ang += 2 * .pi }
            let sc = d * (1 + abs(ang))
            if abs(ang) < 0.6 && sc < bestScore { bestScore = sc; best = n }
        }
        if let b = best {
            let dx = b.x - origin.x, dz = b.z - origin.z, d = hypot(dx, dz)
            dir = simd_normalize(SIMD3<Float>(dx / d, (1.1 - oy) / d, dz / d))
        }
        for _ in 0..<pellets {
            var v = dir
            if spread > 0 { v += SIMD3<Float>(Float.random(in: -spread...spread), Float.random(in: -spread...spread) * 0.5, Float.random(in: -spread...spread)); v = simd_normalize(v) }
            let color = projectileColor(w)
            let g = SCNSphere(radius: CGFloat(size))
            let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = color
            g.materials = [m]
            let node = SCNNode(geometry: g)
            node.position = SCNVector3(origin.x, origin.y, origin.z)
            scene.rootNode.addChildNode(node)
            let p = Projectile(node: node, p: (origin.x, origin.y, origin.z), v: (v.x * speed, v.y * speed, v.z * speed),
                               life: range / speed, color: color, tint: kind == "paint" || kind == "confetti",
                               stun: stun, gravity: kind == "stun" ? 0 : 3)
            projectiles.append(p)
        }
    }

    private func projectileColor(_ w: WeaponMod) -> UIColor {
        let rnd = UIColor(hue: CGFloat.random(in: 0...1), saturation: 0.85, brightness: 1, alpha: 1)
        switch w.kind ?? "water" {
        case "paint": return UIColor.hex(w.color, rnd)
        case "confetti": return rnd
        case "snowball": return .white
        case "stun": return UIColor.hex(w.color, UIColor(0.25, 0.9, 1))
        default: return UIColor.hex(w.color, UIColor(0.35, 0.7, 1))
        }
    }

    private func splash(_ x: Float, _ y: Float, _ z: Float, _ c: UIColor) {
        let g = SCNSphere(radius: 0.2)
        let m = SCNMaterial(); m.lightingModel = .constant; m.diffuse.contents = c
        g.materials = [m]
        let n = SCNNode(geometry: g); n.position = SCNVector3(x, y, z)
        scene.rootNode.addChildNode(n)
        n.runAction(.sequence([.group([.scale(to: 2.5, duration: 0.25), .fadeOut(duration: 0.25)]), .removeFromParentNode()]))
    }

    private func updateProjectiles(_ dt: Float) {
        var keep: [Projectile] = []
        for p in projectiles {
            p.x += p.vx * dt; p.y += p.vy * dt; p.z += p.vz * dt
            p.vy -= p.gravity * dt
            p.life -= dt
            var dead = p.life <= 0 || p.y < 0
            if !dead && p.y < 60 && blocked(p.x, p.z, 0) { dead = true }
            if !dead {
                for n in npcs where p.y > 0.1 && p.y < 2.1 && hypot(n.x - p.x, n.z - p.z) < 0.6 {
                    n.stun = max(n.stun, p.stun)
                    if p.tint { n.h.shirtMat.diffuse.contents = p.color }
                    dead = true; break
                }
            }
            if dead { splash(p.x, max(p.y, 0.1), p.z, p.color); p.node.removeFromParentNode() }
            else { p.node.position = SCNVector3(p.x, p.y, p.z); keep.append(p) }
        }
        projectiles = keep
    }
}
