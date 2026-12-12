import SwiftUI
import Charts

// MARK: - Plant list

struct PlantListView: View {
    @State private var sensors: [Sensor] = []
    @State private var isLoading = false
    @State private var errorMessage: String?

    var body: some View {
        NavigationStack {
            List(sensors) { sensor in
                NavigationLink(value: sensor) {
                    PlantRow(sensor: sensor)
                }
            }
            .navigationTitle("My Plants")
            .navigationDestination(for: Sensor.self) { sensor in
                PlantDetailView(sensor: sensor)
            }
            .overlay {
                if sensors.isEmpty && !isLoading {
                    ContentUnavailableView(
                        "No sensors yet",
                        systemImage: "leaf",
                        description: Text(errorMessage ?? "Add a row to the sensors table in Supabase.")
                    )
                }
            }
            .refreshable { await load() }
            .task { await load() }
        }
    }

    private func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            sensors = try await SupabaseClient.shared.fetchSensors()
            errorMessage = nil
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}

// MARK: - One row in the list

struct PlantRow: View {
    let sensor: Sensor
    @State private var latest: Reading?

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(sensor.displayName).font(.headline)
                if let room = sensor.room {
                    Text(room).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            if let latest {
                VStack(alignment: .trailing, spacing: 2) {
                    Text("\(sensor.moisturePercent(raw: latest.raw))%")
                        .font(.title2).bold()
                    Text("\(latest.createdAt, style: .relative) ago")
                        .font(.caption).foregroundStyle(.secondary)
                }
            } else {
                Text("No data").foregroundStyle(.secondary)
            }
        }
        .task {
            latest = try? await SupabaseClient.shared.fetchLatest(sensorId: sensor.sensorId)
        }
    }
}

// MARK: - Detail with history chart

struct PlantDetailView: View {
    let sensor: Sensor

    enum TimeRange: String, CaseIterable, Identifiable {
        case day = "24h", week = "7d", month = "30d"
        var id: String { rawValue }
        var seconds: TimeInterval {
            switch self {
            case .day: return 86_400
            case .week: return 604_800
            case .month: return 2_592_000
            }
        }
    }

    @State private var range: TimeRange = .day
    @State private var readings: [Reading] = []
    @State private var errorMessage: String?

    var body: some View {
        VStack {
            Picker("Range", selection: $range) {
                ForEach(TimeRange.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .padding()

            if readings.isEmpty {
                ContentUnavailableView(
                    "No readings",
                    systemImage: "chart.xyaxis.line",
                    description: Text(errorMessage ?? "Nothing recorded in this time range.")
                )
            } else {
                Chart(readings) { reading in
                    LineMark(
                        x: .value("Time", reading.createdAt),
                        y: .value("Moisture %", sensor.moisturePercent(raw: reading.raw))
                    )
                }
                .chartYScale(domain: 0...100)
                .padding()
            }
            Spacer()
        }
        .navigationTitle(sensor.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task(id: range) { await load() }
    }

    private func load() async {
        do {
            readings = try await SupabaseClient.shared.fetchReadings(
                sensorId: sensor.sensorId,
                since: Date().addingTimeInterval(-range.seconds)
            )
            errorMessage = nil
        } catch {
            readings = []
            errorMessage = error.localizedDescription
        }
    }
}
