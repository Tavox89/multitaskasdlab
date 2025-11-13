import SwiftUI
import SwiftData

/// Detalle de una tarea con checklist, historial y control de temporizador.
@MainActor
struct TaskDetailView: View {
    @Environment(\.dismiss) private var dismiss
    @EnvironmentObject private var timerService: TimerService

    @Bindable var task: Task
    private let interactor: TaskListBusinessLogic

    @State private var selectedMode: TimerMode
    @State private var countdownMinutes: Double
    @State private var showingCommitSheet = false

    init(task: Task, interactor: TaskListBusinessLogic) {
        self.interactor = interactor
        _task = Bindable(task)
        let settings = TimerSettingsStore.shared
        _selectedMode = State(initialValue: settings.defaultModeIsProgressive ? .progressive : .regressive)
        _countdownMinutes = State(initialValue: settings.defaultCountdownMinutes)
    }

    var body: some View {
        NavigationStack {
            List {
                estadoSection
                notasSection
                checklistSection
                timerSection
                historySection
            }
            .navigationTitle(task.title)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cerrar") { dismiss() }
                }
            }
        }
        .sheet(isPresented: $showingCommitSheet) {
            CommitMessageView(contextTitle: task.title) { message in
                timerService.stopTimer(commitMessage: message)
                showingCommitSheet = false
            } onCancel: {
                showingCommitSheet = false
            }
        }
    }

    private var estadoSection: some View {
        Section("Estado") {
            Toggle("Completada", isOn: completionBinding)
            Text("Tiempo total: \(totalTimeText)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
    }

    private var notasSection: some View {
        Section("Notas") {
            if let notes = task.notes, !notes.isEmpty {
                Text(notes)
                    .frame(maxWidth: .infinity, alignment: .leading)
            } else {
                Text("Sin notas")
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var checklistSection: some View {
        Section("Checklist") {
            if task.checkList.isEmpty {
                Text("No hay elementos de checklist")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(task.checkList) { item in
                    Toggle(item.title, isOn: Binding(
                        get: { item.isCompleted },
                        set: { _ in interactor.toggleCheckListItem(item) }
                    ))
                }
            }
        }
    }

    private var timerSection: some View {
        Section("Temporizador") {
            Picker("Modo", selection: $selectedMode) {
                Text("Progresivo").tag(TimerMode.progressive)
                Text("Regresivo").tag(TimerMode.regressive)
            }
            .pickerStyle(.segmented)

            if selectedMode == .regressive {
                Stepper(value: $countdownMinutes, in: 1...240, step: 1) {
                    Text("Cuenta regresiva: \(Int(countdownMinutes)) min")
                }
            }

            if let timerState {
                VStack(alignment: .leading, spacing: 6) {
                    Text(timerState.displayText)
                        .font(.caption)
                        .monospacedDigit()
                    if let progress = timerState.progress {
                        ProgressView(value: progress)
                            .progressViewStyle(.linear)
                            .tint(.orange)
                    }
                    HStack(spacing: 12) {
                        if timerState.isPaused {
                            Button("Reanudar") { timerService.resumeTimer() }
                        } else {
                            Button("Pausar") { timerService.pauseTimer() }
                        }
                        Button(role: .destructive) {
                            showingCommitSheet = true
                        } label: {
                            Text("Detener")
                        }
                    }
                }
            } else {
                Button {
                    startTimer()
                } label: {
                    Label("Iniciar temporizador", systemImage: "timer")
                }
                .buttonStyle(.borderedProminent)
            }
        }
    }

    private var historySection: some View {
        Section("Historial") {
            if historyGroups.isEmpty {
                Text("Aún no hay actividad registrada")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(historyGroups) { group in
                    VStack(alignment: .leading, spacing: 6) {
                        Text(group.title)
                            .font(.subheadline)
                        ForEach(group.items) { item in
                            HStack(alignment: .top, spacing: 8) {
                                Image(systemName: item.icon)
                                    .foregroundStyle(item.iconColor)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(item.title)
                                        .font(.callout)
                                    Text(item.detail)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                }
                            }
                        }
                        Divider()
                    }
                }
            }
        }
    }

    private var completionBinding: Binding<Bool> {
        Binding(
            get: { task.status == .completed },
            set: { _ in interactor.toggleTaskCompletion(task) }
        )
    }

    private var totalTimeText: String {
        TimeFormatter.humanizedString(from: task.timeEntries.reduce(0) { $0 + $1.duration })
    }

    private var timerState: TaskTimerState? {
        guard let activeTask = timerService.currentTask,
              activeTask.persistentModelID == task.persistentModelID,
              timerService.isRunning || timerService.isPaused else {
            return nil
        }
        return TaskTimerState(
            mode: timerService.currentTimerMode,
            elapsed: timerService.elapsedTime,
            remaining: timerService.remainingTime,
            plannedDuration: timerService.plannedDuration,
            isPaused: timerService.isPaused
        )
    }

    private var historyGroups: [HistoryGroup] {
        let items = task.timeEntries.map { HistoryItem.timeEntry($0) } + task.commits.map { HistoryItem.commit($0) }
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: items) { calendar.startOfDay(for: $0.date) }
        return grouped.map { element in
            HistoryGroup(date: element.key, items: element.value.sorted { $0.date > $1.date })
        }
        .sorted { $0.date > $1.date }
    }

    private func startTimer() {
        guard let project = task.project else { return }
        switch selectedMode {
        case .progressive:
            timerService.startTimer(for: project, task: task, mode: .progressive, duration: nil)
        case .regressive:
            timerService.startTimer(
                for: project,
                task: task,
                mode: .regressive,
                duration: countdownMinutes * 60
            )
        }
    }
}

private struct TaskTimerState {
    let mode: TimerMode
    let elapsed: TimeInterval
    let remaining: TimeInterval
    let plannedDuration: TimeInterval?
    let isPaused: Bool

    var progress: Double? {
        guard let plannedDuration, plannedDuration > 0 else { return nil }
        switch mode {
        case .progressive:
            return min(max(elapsed / plannedDuration, 0), 1)
        case .regressive:
            return 1 - min(max(remaining / plannedDuration, 0), 1)
        }
    }

    var displayText: String {
        switch mode {
        case .progressive:
            return "Transcurrido: " + TimeFormatter.detailedString(from: elapsed)
        case .regressive:
            return "Restante: " + TimeFormatter.detailedString(from: remaining)
        }
    }
}

private struct HistoryGroup: Identifiable {
    let id = UUID()
    let date: Date
    let items: [HistoryItem]

    var title: String {
        date.formatted(date: .abbreviated, time: .omitted)
    }
}

private enum HistoryItem: Identifiable {
    case timeEntry(TimeEntry)
    case commit(CommitLog)

    var id: String {
        switch self {
        case .timeEntry(let entry):
            return "time-\(entry.persistentModelID.hashValue)"
        case .commit(let commit):
            return "commit-\(commit.persistentModelID.hashValue)"
        }
    }

    var date: Date {
        switch self {
        case .timeEntry(let entry):
            return entry.end ?? entry.start
        case .commit(let commit):
            return commit.timestamp
        }
    }

    var title: String {
        switch self {
        case .timeEntry(let entry):
            let duration = TimeFormatter.humanizedString(from: entry.duration)
            let mode = entry.mode == .regressive ? "Regresivo" : "Progresivo"
            return "Tiempo \(duration) - \(mode)"
        case .commit:
            return "Commit"
        }
    }

    var detail: String {
        switch self {
        case .timeEntry(let entry):
            return "\(entry.start.formatted(date: .omitted, time: .shortened)) - \((entry.end ?? entry.start).formatted(date: .omitted, time: .shortened))"
        case .commit(let commit):
            return commit.message
        }
    }

    var icon: String {
        switch self {
        case .timeEntry:
            return "clock"
        case .commit:
            return "tray.full"
        }
    }

    var iconColor: Color {
        switch self {
        case .timeEntry:
            return .accentColor
        case .commit:
            return .purple
        }
    }
}
