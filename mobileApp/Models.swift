import Foundation

struct Sensor: Codable, Identifiable, Hashable {
    let sensorId: String
    let plantName: String?
    let room: String?
    let dryValue: Int
    let wetValue: Int

    var id: String { sensorId }
    var displayName: String { plantName ?? sensorId }

    enum CodingKeys: String, CodingKey {
        case sensorId = "sensor_id"
        case plantName = "plant_name"
        case room
        case dryValue = "dry_value"
        case wetValue = "wet_value"
    }

    /// Converts a raw sensor reading to 0-100% using this sensor's calibration.
    func moisturePercent(raw: Int) -> Int {
        guard dryValue != wetValue else { return 0 }
        let fraction = Double(dryValue - raw) / Double(dryValue - wetValue)
        return Int((min(max(fraction, 0), 1) * 100).rounded())
    }
}

struct Reading: Codable, Identifiable {
    let id: Int
    let sensorId: String
    let raw: Int
    let createdAt: Date

    enum CodingKeys: String, CodingKey {
        case id, raw
        case sensorId = "sensor_id"
        case createdAt = "created_at"
    }
}
