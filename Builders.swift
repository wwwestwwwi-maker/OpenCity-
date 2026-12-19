import SceneKit
import UIKit

extension UIColor {
    convenience init(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat) { self.init(red: r, green: g, blue: b, alpha: 1) }
    static func hex(_ s: String?, _ fallback: UIColor) -> UIColor {
        guard var t = s?.trimmingCharacters(in: .whitespaces) else { return fallback }
        if t.hasPrefix("#") { t.removeFirst() }
        guard t.count == 6, let v = UInt32(t, radix: 16) else { return fallback }
        return UIColor(CGFloat((v >> 16) & 255) / 255, CGFloat((v >> 8) & 255) / 255, CGFloat(v & 255) / 255)
    }
    func mix(_ o: UIColor, _ t: CGFloat) -> UIColor {
        var a: (CGFloat, CGFloat, CGFloat, CGFloat) = (0, 0, 0, 0), b = a
        getRed(&a.0, green: &a.1, blue: &a.2, alpha: &a.3)
        o.getRed(&b.0, green: &b.1, blue: &b.2, alpha: &b.3)
        return UIColor(a.0 + (b.0 - a.0) * t, a.1 + (b.1 - a.1) * t, a.2 + (b.2 - a.2) * t)
    }
}

func material(_ c: UIColor, shiny: CGFloat = 0.1) -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .blinn
    m.diffuse.contents = c
    m.specular.contents = UIColor(white: shiny, alpha: 1)
    return m
}
func shadowMaterial() -> SCNMaterial {
    let m = SCNMaterial()
    m.lightingModel = .constant
    m.diffuse.contents = UIColor.black
    m.transparency = 0.3
    return m
}
func makeNode(_ g: SCNGeometry, _ c: UIColor, at p: SCNVector3 = SCNVector3Zero) -> SCNNode {
    g.materials = [material(c)]
    let n = SCNNode(geometry: g)
    n.position = p
    return n
}

struct Rect {
    var x0: Float, x1: Float, z0: Float, z1: Float
    func contains(_ x: Float, _ z: Float, pad: Float = 0) -> Bool {
        x > x0 - pad && x < x1 + pad && z > z0 - pad && z < z1 + pad
    }
}

struct RNG {
    var s: UInt64
    mutating func next() -> Float {
        s = s &* 6364136223846793005 &+ 1442695040888963407
        return Float((s >> 33) & 0xFFFFFF) / Float(0x1000000)
    }
    mutating func range(_ a: Float, _ b: Float) -> Float { a + (b - a) * next() }
}

// MARK: - Humanoid

final class Humanoid {
    let root = SCNNode()
    let tilt = SCNNode()
    let leftArm = SCNNode(), rightArm = SCNNode(), leftLeg = SCNNode(), rightLeg = SCNNode()
    let shirtMat: SCNMaterial
    var phase: Float = 0

    init(skin: UIColor, hair: UIColor, shirt: UIColor, pants: UIColor, shoes: UIColor,
         hairStyle: String, accessory: String, height: Float) {
        shirtMat = material(shirt)
        root.addChildNode(tilt)

        let sh = SCNCylinder(radius: 0.45, height: 0.01)
        sh.materials = [shadowMaterial()]
        let shn = SCNNode(geometry: sh); shn.position = SCNVector3(0, 0.02, 0)
        root.addChildNode(shn)

        let torsoGeo = SCNBox(width: 0.42, height: 0.62, length: 0.24, chamferRadius: 0.07)
        torsoGeo.materials = [shirtMat]
        let torso = SCNNode(geometry: torsoGeo); torso.position = SCNVector3(0, 1.21, 0)
        tilt.addChildNode(torso)
        tilt.addChildNode(makeNode(SCNBox(width: 0.40, height: 0.22, length: 0.23, chamferRadius: 0.05), pants, at: SCNVector3(0, 0.92, 0)))
        tilt.addChildNode(makeNode(SCNCylinder(radius: 0.05, height: 0.1), skin, at: SCNVector3(0, 1.55, 0)))

        let head = SCNNode(); head.position = SCNVector3(0, 1.69, 0)
        tilt.addChildNode(head)
        let hn = makeNode(SCNSphere(radius: 0.12), skin)
        hn.scale = SCNVector3(0.92, 1.12, 1.0)
        head.addChildNode(hn)
        for s in [Float(-1), Float(1)] {
            head.addChildNode(makeNode(SCNSphere(radius: 0.014), .black, at: SCNVector3(s * 0.04, 0.02, 0.108)))
        }
        head.addChildNode(makeNode(SCNBox(width: 0.04, height: 0.008, length: 0.01, chamferRadius: 0), UIColor(0.6, 0.25, 0.25), at: SCNVector3(0, -0.045, 0.112)))

        switch hairStyle {
        case "short", "long":
            let hg = makeNode(SCNSphere(radius: 0.127), hair, at: SCNVector3(0, 0.045, -0.012))
            hg.scale = SCNVector3(0.95, 0.8, 1.02)
            head.addChildNode(hg)
            if hairStyle == "long" {
                head.addChildNode(makeNode(SCNBox(width: 0.22, height: 0.32, length: 0.07, chamferRadius: 0.02), hair, at: SCNVector3(0, -0.1, -0.09)))
            }
        case "cap":
            head.addChildNode(makeNode(SCNCylinder(radius: 0.13, height: 0.05), hair, at: SCNVector3(0, 0.09, 0)))
            head.addChildNode(makeNode(SCNBox(width: 0.18, height: 0.012, length: 0.12, chamferRadius: 0), hair, at: SCNVector3(0, 0.075, 0.12)))
        default: break
        }

        for (arm, sx) in [(leftArm, Float(1)), (rightArm, Float(-1))] {
            arm.position = SCNVector3(sx * 0.27, 1.48, 0)
            let upperGeo = SCNCapsule(capRadius: 0.052, height: 0.3)
            upperGeo.materials = [shirtMat]
            let upper = SCNNode(geometry: upperGeo); upper.position = SCNVector3(0, -0.12, 0)
            arm.addChildNode(upper)
            arm.addChildNode(makeNode(SCNCapsule(capRadius: 0.045, height: 0.34), skin, at: SCNVector3(0, -0.36, 0)))
            arm.addChildNode(makeNode(SCNSphere(radius: 0.05), skin, at: SCNVector3(0, -0.54, 0)))
            tilt.addChildNode(arm)
        }
        for (leg, sx) in [(leftLeg, Float(1)), (rightLeg, Float(-1))] {
            leg.position = SCNVector3(sx * 0.1, 0.88, 0)
            leg.addChildNode(makeNode(SCNCapsule(capRadius: 0.075, height: 0.8), pants, at: SCNVector3(0, -0.38, 0)))
            leg.addChildNode(makeNode(SCNBox(width: 0.14, height: 0.09, length: 0.28, chamferRadius: 0.03), shoes, at: SCNVector3(0, -0.83, 0.05)))
            tilt.addChildNode(leg)
        }

        if accessory == "glasses" {
            head.addChildNode(makeNode(SCNBox(width: 0.2, height: 0.035, length: 0.012, chamferRadius: 0), UIColor(0.05, 0.05, 0.08), at: SCNVector3(0, 0.025, 0.112)))
        } else if accessory == "backpack" {
            tilt.addChildNode(makeNode(SCNBox(width: 0.3, height: 0.42, length: 0.14, chamferRadius: 0.04), UIColor(0.85, 0.35, 0.1), at: SCNVector3(0, 1.22, -0.19)))
        }
        root.scale = SCNVector3(height / 1.8, height / 1.8, height / 1.8)
    }

    func animate(speed: Float, dt: Float) {
        phase += dt * speed * 1.6
        let amp: Float = speed > 0.2 ? min(speed / 5, 1.2) * 0.8 : 0
        let a = sin(phase) * amp
        let k = min(1, dt * 15)
        leftLeg.eulerAngles.x += (a - leftLeg.eulerAngles.x) * k
        rightLeg.eulerAngles.x += (-a - rightLeg.eulerAngles.x) * k
        leftArm.eulerAngles.x += (-a * 0.8 - leftArm.eulerAngles.x) * k
        rightArm.eulerAngles.x += (a * 0.8 - rightArm.eulerAngles.x) * k
    }

    func setLying(_ t: Float) {
        tilt.eulerAngles.x = -t * .pi / 2
        tilt.position.y = 0.12 * t
    }
}

// MARK: - Car

final class Car {
    let node = SCNNode()
    var x: Float, z: Float, heading: Float
    var speed: Float = 0
    let maxSpeed: Float, accel: Float, turn: Float
    let halfL: Float, halfW: Float
    let name: String

    init(_ m: VehicleMod, x: Float, z: Float, heading: Float) {
        self.x = x; self.z = z; self.heading = heading
        name = m.name ?? m.id
        maxSpeed = Float(min(max(m.maxSpeed ?? 30, 5), 80))
        accel = Float(min(max(m.accel ?? 12, 2), 40))
        turn = Float(min(max(m.turn ?? 1.8, 0.5), 4))
        var L: Float = 4.4, W: Float = 1.9, bh: Float = 0.6, ch: Float = 0.5, cl: Float = 2.2, cz: Float = -0.2
        switch m.style ?? "sedan" {
        case "van": L = 5.0; W = 2.0; bh = 1.1; ch = 0.8; cl = 3.6; cz = -0.3
        case "sport": L = 4.3; W = 1.95; bh = 0.45; ch = 0.4; cl = 1.7; cz = -0.1
        default: break
        }
        halfL = L / 2; halfW = W / 2
        let color = UIColor.hex(m.color, UIColor(0.8, 0.15, 0.15))
        let bodyMat = material(color, shiny: 0.5)
        let body = SCNBox(width: CGFloat(W), height: CGFloat(bh), length: CGFloat(L), chamferRadius: 0.15)
        body.materials = [bodyMat]
        let bn = SCNNode(geometry: body); bn.position = SCNVector3(0, 0.32 + bh / 2, 0)
        node.addChildNode(bn)
        let glass = material(UIColor(0.1, 0.16, 0.22), shiny: 0.8)
        let cab = SCNBox(width: CGFloat(W * 0.88), height: CGFloat(ch), length: CGFloat(cl), chamferRadius: 0.12)
        cab.materials = [glass, glass, glass, glass, bodyMat, glass]
        let cn = SCNNode(geometry: cab); cn.position = SCNVector3(0, 0.32 + bh + ch / 2 - 0.03, cz)
        node.addChildNode(cn)
        for sx in [Float(-1), Float(1)] {
            for sz in [Float(-1), Float(1)] {
                let wn = makeNode(SCNCylinder(radius: 0.35, height: 0.26), UIColor(white: 0.08, alpha: 1),
                                  at: SCNVector3(sx * (W / 2 - 0.1), 0.35, sz * L * 0.32))
                wn.eulerAngles.z = .pi / 2
                node.addChildNode(wn)
            }
            let hl = makeNode(SCNBox(width: 0.35, height: 0.15, length: 0.06, chamferRadius: 0), UIColor.yellow, at: SCNVector3(sx * W * 0.32, 0.32 + bh * 0.55, L / 2))
            hl.geometry?.firstMaterial?.emission.contents = UIColor.yellow
            node.addChildNode(hl)
            let tl = makeNode(SCNBox(width: 0.35, height: 0.12, length: 0.06, chamferRadius: 0), UIColor.red, at: SCNVector3(sx * W * 0.32, 0.32 + bh * 0.55, -L / 2))
            tl.geometry?.firstMaterial?.emission.contents = UIColor.red
            node.addChildNode(tl)
        }
        let sh = SCNBox(width: CGFloat(W * 1.15), height: 0.01, length: CGFloat(L * 1.1), chamferRadius: 0)
        sh.materials = [shadowMaterial()]
        let shn = SCNNode(geometry: sh); shn.position = SCNVector3(0, 0.03, 0)
        node.addChildNode(shn)
        sync()
    }

    func sync() {
        node.position = SCNVector3(x, 0, z)
        node.eulerAngles.y = heading
    }
}

// MARK: - Textures

enum Textures {
    static let facade: UIImage = make(wall: UIColor(white: 0.93, alpha: 1), win: UIColor(0.3, 0.45, 0.6))
    static let lit: UIImage = make(wall: .black, win: UIColor(1, 0.85, 0.5))
    static func make(wall: UIColor, win: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 64, height: 64)).image { ctx in
            wall.setFill(); ctx.fill(CGRect(x: 0, y: 0, width: 64, height: 64))
            win.setFill(); ctx.fill(CGRect(x: 14, y: 12, width: 36, height: 34))
        }
    }
    static func gradient(_ top: UIColor, _ bottom: UIColor) -> UIImage {
        UIGraphicsImageRenderer(size: CGSize(width: 4, height: 256)).image { ctx in
            let g = CGGradient(colorsSpace: CGColorSpaceCreateDeviceRGB(),
                               colors: [top.cgColor, bottom.cgColor] as CFArray, locations: [0, 1])!
            ctx.cgContext.drawLinearGradient(g, start: .zero, end: CGPoint(x: 0, y: 256), options: [])
        }
    }
}

// MARK: - World

final class World {
    let root = SCNNode()
    var colliders: [Rect] = []
    var half: Float = 150
    var spawnX: Float = 0, spawnZ: Float = 0
    var timeOfDay: Float = 14
    var name = "OpenCity"
    private var skyTop: UIColor?
    private var skyBottom: UIColor?
    private var rng = RNG(s: 1)
    private var night = false
    private var sidewalkColor = UIColor(white: 0.62, alpha: 1)
    private var baseY: Float = 0

    init(map: MapMod) {
        let size = Float(max(120, min(map.size ?? 420, 900)))
        name = map.name ?? "OpenCity"
        timeOfDay = Float(max(0, min(map.timeOfDay ?? 14, 24)))
        night = timeOfDay < 5.5 || timeOfDay > 18.5
        if let s = map.skyTop { skyTop = UIColor.hex(s, .blue) }
        if let s = map.skyBottom { skyBottom = UIColor.hex(s, .white) }
        rng = RNG(s: UInt64(abs(map.seed ?? 42)) &+ 1)
        let generate = map.generate ?? true
        let groundC = UIColor.hex(map.groundColor, generate ? UIColor(0.28, 0.5, 0.26) : UIColor(0.36, 0.58, 0.3))
        sidewalkColor = UIColor.hex(map.sidewalkColor, UIColor(white: 0.62, alpha: 1))
        slab(w: 3000, h: 0.1, d: 3000, color: groundC, y: -0.08, x: 0, z: 0)
        if generate {
            generateCity(map: map, roadC: UIColor.hex(map.roadColor, UIColor(white: 0.17, alpha: 1)))
        } else {
            half = size / 2
        }
        if let s = map.spawn { spawnX = Float(s.x); spawnZ = Float(s.z) }
        for b in map.buildings ?? [] {
            let w = Float(min(max(b.w, 2), 80)), d = Float(min(max(b.d, 2), 80)), h = Float(min(max(b.h, 2), 200))
            let c = UIColor.hex(b.color, UIColor(0.75, 0.7, 0.65))
            addBuilding(x: Float(b.x), z: Float(b.z), w: w, d: d, h: h, color: c, roof: UIColor.hex(b.roof, c.mix(.black, 0.3)), baseY: 0)
        }
        for p in map.props ?? [] { addProp(p) }
    }

    @discardableResult
    private func slab(w: Float, h: Float, d: Float, color: UIColor, y: Float, x: Float, z: Float) -> SCNNode {
        let n = makeNode(SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(d), chamferRadius: 0), color, at: SCNVector3(x, y, z))
        root.addChildNode(n)
        return n
    }

    private func generateCity(map: MapMod, roadC: UIColor) {
        let B = Float(min(max(map.blockSize ?? 70, 40), 120))
        let R = Float(min(max(map.roadWidth ?? 14, 8), B - 20))
        let target = Float(max(120, min(map.size ?? 420, 900)))
        let n = max(2, Int(target / B))
        let extent = B * Float(n)
        half = extent / 2
        let origin = -half
        let density = Float(min(max(map.density ?? 0.85, 0.1), 1))
        let maxH = Float(min(max(map.maxHeight ?? 55, 15), 150))
        slab(w: extent, h: 0.1, d: extent, color: roadC, y: -0.05, x: 0, z: 0)
        let lineC = UIColor(0.95, 0.8, 0.2)
        for i in 0...n {
            let p = origin + B * Float(i)
            slab(w: 0.25, h: 0.02, d: extent, color: lineC, y: 0.01, x: p, z: 0)
            slab(w: extent, h: 0.02, d: 0.25, color: lineC, y: 0.011, x: 0, z: p)
        }
        spawnX = origin + B * Float(n / 2)
        spawnZ = spawnX
        let palette: [UIColor] = [UIColor(0.82, 0.78, 0.7), UIColor(0.7, 0.75, 0.82), UIColor(0.8, 0.6, 0.5),
                                  UIColor(0.6, 0.72, 0.65), UIColor(0.85, 0.82, 0.6), UIColor(0.72, 0.7, 0.78),
                                  UIColor(0.9, 0.9, 0.9), UIColor(0.55, 0.6, 0.68), UIColor(0.78, 0.5, 0.45), UIColor(0.5, 0.65, 0.75)]
        let s = B - R
        for i in 0..<n {
            for j in 0..<n {
                let cx = origin + B * (Float(i) + 0.5), cz = origin + B * (Float(j) + 0.5)
                let isCenter = (i == n / 2 && j == n / 2) || (i == n / 2 - 1 && j == n / 2 - 1)
                let park = !isCenter && rng.next() < 0.12
                if park {
                    slab(w: s, h: 0.15, d: s, color: UIColor(0.3, 0.6, 0.28), y: 0.075, x: cx, z: cz)
                    addProp(PropMod(type: "fountain", x: Double(cx), z: Double(cz), scale: 1, color: nil))
                    for _ in 0..<9 {
                        addProp(PropMod(type: "tree", x: Double(cx + rng.range(-s / 2 + 3, s / 2 - 3)), z: Double(cz + rng.range(-s / 2 + 3, s / 2 - 3)), scale: Double(rng.range(0.8, 1.3)), color: nil))
                    }
                    for k in 0..<4 {
                        let a = Float(k) * .pi / 2
                        addProp(PropMod(type: "bench", x: Double(cx + cos(a) * 7), z: Double(cz + sin(a) * 7), scale: 1, color: nil))
                    }
                    continue
                }
                slab(w: s, h: 0.15, d: s, color: sidewalkColor, y: 0.075, x: cx, z: cz)
                let inner = s - 4
                let lot = inner / 2 - 1
                let off = lot / 2 + 0.5
                let dist = min(1.2, hypot(cx, cz) / half)
                for (ox, oz) in [(-off, -off), (off, -off), (-off, off), (off, off)] {
                    if rng.next() > density { continue }
                    let bw = lot * rng.range(0.7, 1.0), bd = lot * rng.range(0.7, 1.0)
                    var h = rng.range(8, 14) + (1 - min(dist, 1)) * rng.range(0, max(1, maxH - 14))
                    h = min(h, maxH)
                    let c = palette[Int(rng.next() * Float(palette.count)) % palette.count]
                    addBuilding(x: cx + ox, z: cz + oz, w: bw, d: bd, h: h, color: c, roof: c.mix(.black, 0.35), baseY: 0.15)
                }
                for sx in [Float(-1), Float(1)] {
                    for sz in [Float(-1), Float(1)] {
                        addProp(PropMod(type: "lamp", x: Double(cx + sx * (s / 2 - 1)), z: Double(cz + sz * (s / 2 - 1)), scale: 1, color: nil))
                    }
                }
                for _ in 0..<4 {
                    let side: Float = rng.next() < 0.5 ? -1 : 1
                    let along = rng.range(-s / 2 + 3, s / 2 - 3)
                    if rng.next() < 0.5 {
                        addProp(PropMod(type: "tree", x: Double(cx + along), z: Double(cz + side * (s / 2 - 1.2)), scale: 0.8, color: nil))
                    } else {
                        addProp(PropMod(type: "tree", x: Double(cx + side * (s / 2 - 1.2)), z: Double(cz + along), scale: 0.8, color: nil))
                    }
                }
            }
        }
    }

    private func facade(_ c: UIColor, rx: Float, ry: Float) -> SCNMaterial {
        let m = SCNMaterial()
        m.lightingModel = .blinn
        m.diffuse.contents = Textures.facade
        m.multiply.contents = c
        m.diffuse.wrapS = .repeat; m.diffuse.wrapT = .repeat
        m.diffuse.contentsTransform = SCNMatrix4MakeScale(rx, ry, 1)
        if night {
            m.emission.contents = Textures.lit
            m.emission.wrapS = .repeat; m.emission.wrapT = .repeat
            m.emission.contentsTransform = SCNMatrix4MakeScale(rx, ry, 1)
        }
        return m
    }

    func addBuilding(x: Float, z: Float, w: Float, d: Float, h: Float, color: UIColor, roof: UIColor, baseY: Float) {
        let box = SCNBox(width: CGFloat(w), height: CGFloat(h), length: CGFloat(d), chamferRadius: 0)
        let fx = facade(color, rx: max(1, w / 4), ry: max(1, h / 3.5))
        let fz = facade(color, rx: max(1, d / 4), ry: max(1, h / 3.5))
        let r = material(roof)
        box.materials = [fx, fz, fx, fz, r, r]
        let n = SCNNode(geometry: box)
        n.position = SCNVector3(x, baseY + h / 2 - 0.02, z)
        root.addChildNode(n)
        colliders.append(Rect(x0: x - w / 2, x1: x + w / 2, z0: z - d / 2, z1: z + d / 2))
    }

    func addProp(_ p: PropMod) {
        let s = Float(min(max(p.scale ?? 1, 0.3), 5))
        let x = Float(p.x), z = Float(p.z)
        let holder = SCNNode(); holder.position = SCNVector3(x, 0, z)
        var ext: (Float, Float)? = nil
        switch p.type {
        case "tree":
            holder.addChildNode(makeNode(SCNCylinder(radius: CGFloat(0.25 * s), height: CGFloat(2.5 * s)), UIColor(0.4, 0.27, 0.15), at: SCNVector3(0, 1.25 * s, 0)))
            holder.addChildNode(makeNode(SCNSphere(radius: CGFloat(1.6 * s)), UIColor.hex(p.color, UIColor(0.2, 0.5, 0.2)), at: SCNVector3(0, 3.6 * s, 0)))
            ext = (0.5 * s, 0.5 * s)
        case "palm":
            let trunk = makeNode(SCNCylinder(radius: CGFloat(0.2 * s), height: CGFloat(6 * s)), UIColor(0.55, 0.4, 0.25), at: SCNVector3(0, 3 * s, 0))
            holder.addChildNode(trunk)
            let crown = SCNNode(); crown.position = SCNVector3(0, 6 * s, 0)
            for i in 0..<6 {
                let hold = SCNNode(); hold.eulerAngles.y = Float(i) * .pi / 3
                let leaf = makeNode(SCNBox(width: CGFloat(3.2 * s), height: 0.06, length: CGFloat(0.8 * s), chamferRadius: 0), UIColor.hex(p.color, UIColor(0.15, 0.55, 0.2)), at: SCNVector3(1.5 * s, -0.2, 0))
                leaf.eulerAngles.z = -0.35
                hold.addChildNode(leaf)
                crown.addChildNode(hold)
            }
            holder.addChildNode(crown)
            ext = (0.4 * s, 0.4 * s)
        case "lamp":
            holder.addChildNode(makeNode(SCNCylinder(radius: 0.1, height: 6), UIColor(white: 0.3, alpha: 1), at: SCNVector3(0, 3, 0)))
            let head = makeNode(SCNSphere(radius: 0.3), UIColor(1, 0.95, 0.7), at: SCNVector3(0, 6.1, 0))
            head.geometry?.firstMaterial?.emission.contents = UIColor(1, 0.9, 0.55)
            holder.addChildNode(head)
        case "bench":
            let wood = UIColor(0.45, 0.3, 0.18)
            holder.addChildNode(makeNode(SCNBox(width: 2, height: 0.1, length: 0.6, chamferRadius: 0), wood, at: SCNVector3(0, 0.5, 0)))
            holder.addChildNode(makeNode(SCNBox(width: 2, height: 0.5, length: 0.08, chamferRadius: 0), wood, at: SCNVector3(0, 0.85, -0.27)))
            for sx in [Float(-0.85), Float(0.85)] {
                holder.addChildNode(makeNode(SCNBox(width: 0.08, height: 0.5, length: 0.5, chamferRadius: 0), UIColor(white: 0.25, alpha: 1), at: SCNVector3(sx, 0.25, 0)))
            }
            ext = (1.1, 0.5)
        case "box":
            holder.addChildNode(makeNode(SCNBox(width: CGFloat(1.2 * s), height: CGFloat(1.2 * s), length: CGFloat(1.2 * s), chamferRadius: 0.03), UIColor.hex(p.color, UIColor(0.7, 0.5, 0.25)), at: SCNVector3(0, 0.6 * s, 0)))
            ext = (0.6 * s, 0.6 * s)
        case "cone":
            holder.addChildNode(makeNode(SCNCone(topRadius: 0.05, bottomRadius: CGFloat(0.35 * s), height: CGFloat(0.8 * s)), UIColor.hex(p.color, UIColor(1, 0.45, 0.1)), at: SCNVector3(0, 0.4 * s, 0)))
        case "fountain":
            holder.addChildNode(makeNode(SCNCylinder(radius: CGFloat(3 * s), height: 0.6), UIColor(white: 0.7, alpha: 1), at: SCNVector3(0, 0.3 + 0.15, 0)))
            let w = makeNode(SCNCylinder(radius: CGFloat(2.6 * s), height: 0.1), UIColor(0.3, 0.6, 0.9), at: SCNVector3(0, 0.77, 0))
            w.geometry?.firstMaterial?.emission.contents = UIColor(0.05, 0.15, 0.3)
            holder.addChildNode(w)
            holder.addChildNode(makeNode(SCNCylinder(radius: 0.3, height: 1.8), UIColor(white: 0.75, alpha: 1), at: SCNVector3(0, 1.4, 0)))
            ext = (3 * s, 3 * s)
        default: return
        }
        root.addChildNode(holder)
        if let e = ext { colliders.append(Rect(x0: x - e.0, x1: x + e.0, z0: z - e.1, z1: z + e.1)) }
    }

    func applyEnvironment(to scene: SCNScene, map: MapMod) {
        let elev = sin((timeOfDay - 6) / 12 * .pi)
        let f = CGFloat(max(0, min(1, (elev + 0.15) / 0.45)))
        let top = skyTop ?? UIColor(0.02, 0.03, 0.09).mix(UIColor(0.3, 0.55, 0.95), f)
        let bottom = skyBottom ?? UIColor(0.10, 0.10, 0.25).mix(UIColor(0.78, 0.9, 1.0), f)
        scene.background.contents = Textures.gradient(top, bottom)
        scene.fogColor = bottom
        scene.fogStartDistance = 90
        scene.fogEndDistance = 300
        let amb = SCNLight(); amb.type = .ambient
        amb.intensity = 250 + 450 * f
        amb.color = UIColor(0.6, 0.65, 0.9).mix(.white, f)
        let an = SCNNode(); an.light = amb
        scene.rootNode.addChildNode(an)
        let sun = SCNLight(); sun.type = .directional
        sun.intensity = 200 + 800 * f
        sun.color = UIColor(0.5, 0.6, 1.0).mix(UIColor(1, 0.97, 0.9), f)
        let sn = SCNNode(); sn.light = sun
        sn.eulerAngles = SCNVector3(-Float.pi / 2.7, 0.7, 0)
        scene.rootNode.addChildNode(sn)
    }
}
