import Foundation

/// Servicio para mantener registros CSV por proyecto.
final class LoggingService {
    static let shared = LoggingService()

    private let fileManager = FileManager.default
    private let isoFormatter: ISO8601DateFormatter
    private let dayFormatter: DateFormatter

    private init() {
        isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]

        dayFormatter = DateFormatter()
        dayFormatter.calendar = Calendar(identifier: .iso8601)
        dayFormatter.locale = Locale(identifier: "es_ES")
        dayFormatter.dateFormat = "yyyy-MM-dd"
    }

    func logTimeEntry(_ entry: TimeEntry, commit: CommitLog?) {
        let projectName = entry.project?.name ?? "Proyecto"
        do {
            let directory = try ensureDirectory(for: projectName)
            let fileURL = directory.appendingPathComponent(dayFormatter.string(from: entry.start)).appendingPathExtension("csv")
            try prepareFileIfNeeded(at: fileURL)
            let line = csvLine(for: entry, commit: commit)
            try append(line: line, to: fileURL)
        } catch {
            print("No se pudo escribir el log: \(error)")
        }
    }

    func retrieveLogs(for projectName: String) -> [URL] {
        let directory = directoryURL(for: projectName)
        guard fileManager.fileExists(atPath: directory.path) else { return [] }
        let files = (try? fileManager.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil, options: [.skipsHiddenFiles])) ?? []
        return files.sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    private func ensureDirectory(for projectName: String) throws -> URL {
        let directory = directoryURL(for: projectName)
        if !fileManager.fileExists(atPath: directory.path) {
            try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        }
        return directory
    }

    private func directoryURL(for projectName: String) -> URL {
        let base = fileManager.homeDirectoryForCurrentUser
            .appendingPathComponent("Documents")
            .appendingPathComponent("MultiTaskASDLab")
            .appendingPathComponent("logs")
        let sanitized = projectName
            .replacingOccurrences(of: " ", with: "_")
            .replacingOccurrences(of: "/", with: "-")
        return base.appendingPathComponent(sanitized)
    }

    private func prepareFileIfNeeded(at url: URL) throws {
        guard !fileManager.fileExists(atPath: url.path) else { return }
        let header = "start_iso,end_iso,duration,mode,task,commit\n"
        try header.write(to: url, atomically: true, encoding: .utf8)
    }

    private func append(line: String, to url: URL) throws {
        guard let data = (line + "\n").data(using: .utf8) else { return }
        let handle = try FileHandle(forWritingTo: url)
        defer { try? handle.close() }
        try handle.seekToEnd()
        try handle.write(contentsOf: data)
    }

    private func csvLine(for entry: TimeEntry, commit: CommitLog?) -> String {
        let start = isoFormatter.string(from: entry.start)
        let end = isoFormatter.string(from: entry.end ?? Date())
        let mode = entry.mode.rawValue
        let task = entry.task?.title ?? "Sin tarea"
        let commitMessage = commit?.message ?? ""
        let columns = [start, end, String(entry.duration), mode, task, commitMessage]
        return columns.map { escapeForCSV($0) }.joined(separator: ",")
    }

    private func escapeForCSV(_ value: String) -> String {
        let sanitized = value.replacingOccurrences(of: "\"", with: "'")
        return "\"\(sanitized)\""
    }
}
