import Foundation

enum APIError: LocalizedError {
    case badStatus(Int)

    var errorDescription: String? {
        switch self {
        case .badStatus(let code): return "Server returned status \(code)"
        }
    }
}

struct SupabaseClient {
    static let shared = SupabaseClient()

    private let decoder: JSONDecoder = {
        let d = JSONDecoder()
        // Supabase timestamps look like 2026-12-12T10:00:00.123456+00:00 (fractional seconds),
        // which the plain .iso8601 strategy can't parse.
        d.dateDecodingStrategy = .custom { decoder in
            let string = try decoder.singleValueContainer().decode(String.self)
            let withFraction = ISO8601DateFormatter()
            withFraction.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            let plain = ISO8601DateFormatter()
            plain.formatOptions = [.withInternetDateTime]
            if let date = withFraction.date(from: string) ?? plain.date(from: string) {
                return date
            }
            throw DecodingError.dataCorrupted(
                .init(codingPath: decoder.codingPath, debugDescription: "Bad date: \(string)"))
        }
        return d
    }()

    private func get<T: Decodable>(_ table: String, query: [URLQueryItem]) async throws -> T {
        var components = URLComponents(string: "\(Config.supabaseURL)/rest/v1/\(table)")!
        components.queryItems = query

        var request = URLRequest(url: components.url!)
        request.setValue(Config.anonKey, forHTTPHeaderField: "apikey")
        request.setValue("Bearer \(Config.anonKey)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: request)
        if let http = response as? HTTPURLResponse, !(200..<300).contains(http.statusCode) {
            throw APIError.badStatus(http.statusCode)
        }
        return try decoder.decode(T.self, from: data)
    }

    func fetchSensors() async throws -> [Sensor] {
        try await get("sensors", query: [URLQueryItem(name: "order", value: "plant_name.asc")])
    }

    /// Most recent reading for a sensor, or nil if none yet.
    func fetchLatest(sensorId: String) async throws -> Reading? {
        let rows: [Reading] = try await get("readings", query: [
            URLQueryItem(name: "sensor_id", value: "eq.\(sensorId)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: "1")
        ])
        return rows.first
    }

    /// Readings since a date, oldest first (ready for charting). Supabase returns at most 1000 rows per request.
    func fetchReadings(sensorId: String, since: Date, limit: Int = 1000) async throws -> [Reading] {
        let sinceString = ISO8601DateFormatter().string(from: since)
        let rows: [Reading] = try await get("readings", query: [
            URLQueryItem(name: "sensor_id", value: "eq.\(sensorId)"),
            URLQueryItem(name: "created_at", value: "gte.\(sinceString)"),
            URLQueryItem(name: "order", value: "created_at.desc"),
            URLQueryItem(name: "limit", value: String(limit))
        ])
        return rows.reversed()
    }
}
