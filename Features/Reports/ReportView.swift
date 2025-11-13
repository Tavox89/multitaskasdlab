import SwiftUI
import SwiftData
import Charts
import AppKit

/// Visualiza métricas agregadas y registros exportables.
struct ReportView: View {
    enum RangeOption: String, CaseIterable, Identifiable {
        case week
        case month

        var id: String { rawValue }
        var title: String {
            switch self {
            case .week: return "Última semana"
            case .month: return "Último mes"
            }
        }

        var value: Int {
            switch self {
            case .week: return -7
            case .month: return -30
            }
        }
    }

    @Query(sort: \Project.name) private var projects: [Project]
    @State private var selectedRange: RangeOption = .week
    @State private var exportStatus: String?

    private let logsURL = FileManager.default.homeDirectoryForCurrentUser
        .appendingPathComponent("Documents")
        .appendingPathComponent("MultiTaskASDLab")
        .appendingPathComponent("logs")

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 24) {
                Picker("Rango", selection: $selectedRange) {
                    ForEach(RangeOption.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
                .pickerStyle(.segmented)

                summarySection

                if chartData.isEmpty {
                    Text("Aún no hay datos suficientes para mostrar el gráfico.")
                        .foregroundStyle(.secondary)
                } else {
                    Chart(chartData) { item in
                        BarMark(
                            x: .value("Horas", item.totalHours),
                            y: .value("Proyecto", item.projectName)
                        )
                        .annotation(position: .trailing) {
                            Text(String(format: "%.1f h", item.totalHours))
                                .font(.caption2)
                        }
                    }
                    .frame(height: max(200, CGFloat(chartData.count) * 44))
                    .chartYAxisLabel("Proyectos")
                    .chartXAxisLabel("Horas invertidas")
                }

                heatmapSection
                commitsSection

                Button {
                    NSWorkspace.shared.open(logsURL)
                } label: {
                    Label("Abrir registros en Finder", systemImage: "folder")
                }

                Button {
                    exportAggregatedCSV()
                } label: {
                    Label("Exportar reporte CSV", systemImage: "square.and.arrow.down")
                }

                if let exportStatus {
                    Text(exportStatus)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("Reportes")
    }

    private var chartData: [ProjectChartEntry] {
        let startDate = Calendar.current.date(byAdding: .day, value: selectedRange.value, to: Date()) ?? Date().addingTimeInterval(-7 * 24 * 3600)
        return projects.map { project in
            let totalSeconds = project.timeEntries
                .filter { $0.start >= startDate }
                .reduce(0) { $0 + $1.duration }
            return ProjectChartEntry(projectName: project.name, totalSeconds: totalSeconds)
        }
        .filter { $0.totalSeconds > 0 }
    }

    private var commitsSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Commits registrados")
                .font(.headline)
            if commitGroups.isEmpty {
                Text("No hay commits registrados todavía.")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(commitGroups) { group in
                    DisclosureGroup(group.projectName) {
                        ForEach(group.entries) { entry in
                            DisclosureGroup(entry.title) {
                                ForEach(entry.commits) { commit in
                                    VStack(alignment: .leading, spacing: 2) {
                                        Text(commit.message)
                                        Text(commit.timestamp.formatted(date: .omitted, time: .shortened))
                                            .font(.caption2)
                                            .foregroundStyle(.secondary)
                                    }
                                    .padding(.vertical, 2)
                                }
                            }
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    private var summarySection: some View {
        let metrics = summaryMetrics
        return HStack(spacing: 16) {
            SummaryCard(title: "Horas", value: String(format: "%.1f", metrics.totalHours))
            SummaryCard(title: "Tareas completadas", value: "\(metrics.completedTasks)")
            SummaryCard(title: "Sesiones", value: "\(metrics.sessions)")
        }
    }

    private var heatmapSection: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Mapa de calor semanal")
                .font(.headline)

            let data = heatmapData
            if data.isEmpty {
                Text("Aún no hay actividad para mostrar.")
                    .foregroundStyle(.secondary)
            } else {
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(minimum: 10), spacing: 4), count: 7), spacing: 4) {
                    ForEach(data) { entry in
                        RoundedRectangle(cornerRadius: 3)
                            .fill(heatmapColor(for: entry.totalSeconds))
                            .frame(height: 14)
                            .accessibilityLabel("\(entry.date.formatted(date: .abbreviated, time: .omitted)): \(Int(entry.totalSeconds / 60)) minutos")
                    }
                }
            }
        }
    }

    private var commitGroups: [ProjectCommitGroup] {
        projects.compactMap { project -> ProjectCommitGroup? in
            guard !project.commits.isEmpty else { return nil }
            let calendar = Calendar.current
            let groupedByDay = Dictionary(grouping: project.commits) { calendar.startOfDay(for: $0.timestamp) }
            let entries = groupedByDay.map { element in
                ProjectCommitGroup.DayEntry(
                    date: element.key,
                    commits: element.value.sorted { $0.timestamp > $1.timestamp }
                )
            }
            .sorted { $0.date > $1.date }
            return ProjectCommitGroup(projectName: project.name, entries: entries)
        }
    }

    private var summaryMetrics: SummaryMetrics {
        let startDate = Calendar.current.date(byAdding: .day, value: selectedRange.value, to: Date()) ?? Date()
        var totalSeconds: TimeInterval = 0
        var sessions = 0
        var completedTasks = 0
        for project in projects {
            let entries = project.timeEntries.filter { $0.start >= startDate }
            totalSeconds += entries.reduce(0) { $0 + $1.duration }
            sessions += entries.count
            completedTasks += project.tasks.filter { $0.status == .completed }.count
        }
        return SummaryMetrics(totalHours: totalSeconds / 3600, completedTasks: completedTasks, sessions: sessions)
    }

    private var heatmapData: [HeatmapEntry] {
        let calendar = Calendar.current
        let startDate = calendar.date(byAdding: .day, value: selectedRange.value, to: Date()) ?? Date()
        var bucket: [Date: TimeInterval] = [:]
        projects.forEach { project in
            project.timeEntries.filter { $0.start >= startDate }.forEach { entry in
                let key = calendar.startOfDay(for: entry.start)
                bucket[key, default: 0] += entry.duration
            }
        }
        return bucket.map { HeatmapEntry(date: $0.key, totalSeconds: $0.value) }
            .sorted { $0.date < $1.date }
    }

    private func heatmapColor(for seconds: TimeInterval) -> Color {
        let hours = seconds / 3600
        switch hours {
        case 0:
            return Color.gray.opacity(0.2)
        case 0..<1:
            return Color.green.opacity(0.3)
        case 1..<3:
            return Color.green.opacity(0.6)
        default:
            return Color.green
        }
    }

    private func exportAggregatedCSV() {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd-HH-mm-ss"
        let fileName = "report-\(formatter.string(from: Date())).csv"
        let exportDirectory = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents/MultiTaskASDLab/dist", isDirectory: true)
        do {
            try FileManager.default.createDirectory(at: exportDirectory, withIntermediateDirectories: true)
            let fileURL = exportDirectory.appendingPathComponent(fileName)
            var rows = ["project,total_seconds,total_hours"]
            for entry in chartData {
                rows.append("\(entry.projectName),\(Int(entry.totalSeconds)),\(String(format: "%.2f", entry.totalHours))")
            }
            try rows.joined(separator: "\n").write(to: fileURL, atomically: true, encoding: .utf8)
            exportStatus = "Reporte guardado en \(fileURL.path)"
        } catch {
            exportStatus = "No se pudo exportar: \(error.localizedDescription)"
        }
    }
}

private struct ProjectChartEntry: Identifiable {
    let id = UUID()
    let projectName: String
    let totalSeconds: TimeInterval

    var totalHours: Double { totalSeconds / 3600 }
}

private struct HeatmapEntry: Identifiable {
    let id = UUID()
    let date: Date
    let totalSeconds: TimeInterval
}

private struct ProjectCommitGroup: Identifiable {
    struct DayEntry: Identifiable {
        let id = UUID()
        let date: Date
        let commits: [CommitLog]

        var title: String {
            date.formatted(date: .abbreviated, time: .omitted)
        }
    }

    let id = UUID()
    let projectName: String
    let entries: [DayEntry]
}

private struct SummaryMetrics {
    let totalHours: Double
    let completedTasks: Int
    let sessions: Int
}

private struct SummaryCard: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value)
                .font(.title2)
                .bold()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(.quaternary.opacity(0.2), in: RoundedRectangle(cornerRadius: 12))
    }
}
