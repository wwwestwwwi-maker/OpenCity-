import UIKit

struct Vec2Mod: Codable { var x: Double; var z: Double }

struct PlayerMod: Codable {
    var name: String?
    var height: Double?
    var skin: String?
    var hair: String?
    var hairStyle: String?
    var shirt: String?
    var pants: String?
    var shoes: String?
    var accessory: String?
    var walkSpeed: Double?
    var runSpeed: Double?
    var jumpPower: Double?
}

struct WeaponMod: Codable {
    var id: String
    var name: String?
    var kind: String?
    var color: String?
    var range: Double?
    var cooldown: Double?
    var speed: Double?
    var size: Double?
    var pellets: Int?
    var spread: Double?
    var stunSeconds: Double?
}

struct BuildingMod: Codable {
    var x: Double; var z: Double; var w: Double; var d: Double; var h: Double
    var color: String?
    var roof: String?
}

struct PropMod: Codable {
    var type: String
    var x: Double
    var z: Double
    var scale: Double?
    var color: String?
}

struct MapMod: Codable {
    var name: String?
    var size: Double?
    var groundColor: String?
    var roadColor: String?
    var sidewalkColor: String?
    var skyTop: String?
    var skyBottom: String?
    var timeOfDay: Double?
    var generate: Bool?
    var seed: Int?
    var blockSize: Double?
    var roadWidth: Double?
    var density: Double?
    var maxHeight: Double?
    var spawn: Vec2Mod?
    var buildings: [BuildingMod]?
    var props: [PropMod]?
}

struct VehicleMod: Codable {
    var id: String
    var name: String?
    var style: String?
    var color: String?
    var maxSpeed: Double?
    var accel: Double?
    var turn: Double?
    var x: Double?
    var z: Double?
    var heading: Double?
}

struct NPCMod: Codable {
    var count: Int?
    var speed: Double?
    var shirtColors: [String]?
    var skinColors: [String]?
}

struct Mod: Codable {
    var format: String
    var version: Int
    var id: String
    var name: String
    var author: String?
    var description: String?
    var player: PlayerMod?
    var weapons: [WeaponMod]?
    var map: MapMod?
    var vehicles: [VehicleMod]?
    var npcs: NPCMod?
}

enum Defaults {
    static let weapons: [WeaponMod] = [
        WeaponMod(id: "water", name: "Водяной пистолет", kind: "water", color: "#5AB8FF", range: 30, cooldown: 0.25, speed: 30, size: 0.1, pellets: 1, spread: 0, stunSeconds: 1.2)
    ]
    static let vehicles: [VehicleMod] = [
        VehicleMod(id: "sedan", name: "Седан", style: "sedan", color: "#D32F2F", maxSpeed: 30, accel: 12, turn: 1.8),
        VehicleMod(id: "van", name: "Фургон", style: "van", color: "#ECEFF1", maxSpeed: 24, accel: 9, turn: 1.5),
        VehicleMod(id: "sport", name: "Спорткар", style: "sport", color: "#FBC02D", maxSpeed: 40, accel: 16, turn: 2.0)
    ]
}

@inline(__always) func take<T>(_ a: inout T?, _ b: T?) { if let b = b { a = b } }

struct GameConfig {
    var player = PlayerMod()
    var weapons: [WeaponMod] = Defaults.weapons
    var map = MapMod()
    var vehicles: [VehicleMod] = Defaults.vehicles
    var npcs = NPCMod()
    var activeNames: [String] = []

    mutating func apply(_ m: Mod) {
        if let p = m.player {
            take(&player.name, p.name); take(&player.height, p.height)
            take(&player.skin, p.skin); take(&player.hair, p.hair); take(&player.hairStyle, p.hairStyle)
            take(&player.shirt, p.shirt); take(&player.pants, p.pants); take(&player.shoes, p.shoes)
            take(&player.accessory, p.accessory)
            take(&player.walkSpeed, p.walkSpeed); take(&player.runSpeed, p.runSpeed); take(&player.jumpPower, p.jumpPower)
        }
        for w in m.weapons ?? [] {
            if let i = weapons.firstIndex(where: { $0.id == w.id }) { weapons[i] = w } else { weapons.append(w) }
        }
        if let mp = m.map {
            take(&map.name, mp.name); take(&map.size, mp.size)
            take(&map.groundColor, mp.groundColor); take(&map.roadColor, mp.roadColor); take(&map.sidewalkColor, mp.sidewalkColor)
            take(&map.skyTop, mp.skyTop); take(&map.skyBottom, mp.skyBottom); take(&map.timeOfDay, mp.timeOfDay)
            take(&map.generate, mp.generate); take(&map.seed, mp.seed)
            take(&map.blockSize, mp.blockSize); take(&map.roadWidth, mp.roadWidth)
            take(&map.density, mp.density); take(&map.maxHeight, mp.maxHeight); take(&map.spawn, mp.spawn)
            map.buildings = (map.buildings ?? []) + (mp.buildings ?? [])
            map.props = (map.props ?? []) + (mp.props ?? [])
        }
        for v in m.vehicles ?? [] {
            if let i = vehicles.firstIndex(where: { $0.id == v.id }) { vehicles[i] = v } else { vehicles.append(v) }
        }
        if let n = m.npcs {
            take(&npcs.count, n.count); take(&npcs.speed, n.speed)
            take(&npcs.shirtColors, n.shirtColors); take(&npcs.skinColors, n.skinColors)
        }
        activeNames.append(m.name)
    }
}
