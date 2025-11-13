import Foundation
import Combine
import SwiftData
import UserNotifications

/// Servicio encargado de manejar temporizadores progresivos y regresivos.
@available(macOS 14, *)
@MainActor
final class TimerService: ObservableObject {
    static let shared = TimerService()

    @Published private(set) var currentTimerMode: TimerMode = .progressive
    @Published private(set) var currentProject: Project?
    @Published private(set) var currentTask: Task?
    @Published private(set) var remainingTime: TimeInterval = 0
    @Published private(set) var elapsedTime: TimeInterval = 0
    @Published private(set) var isRunning: Bool = false
    @Published private(set) var isPaused: Bool = false
    @Published private(set) var plannedDuration: TimeInterval?

    private var timerCancellable: AnyCancellable?
    private var startDate: Date?
    private var accumulatedTime: TimeInterval = 0
    private var notificationSoundName: String?
    private var shouldPlaySound = true
    private var didFireCompletionNotification = false
    private let settings = TimerSettingsStore.shared
    private var lastProjectUUID: UUID?
    private var lastTaskUUID: UUID?

    private init() {}

    func startTimer(
        for project: Project,
        task: Task?,
        mode: TimerMode,
        duration: TimeInterval? = nil,
        notificationSoundName: String? = nil
    ) {
        stopAndResetState()
        NotificationHelper.requestAuthorization()

        currentProject = project
        currentTask = task
        currentTimerMode = mode
        let resolvedDuration: TimeInterval?
        if mode == .regressive {
            resolvedDuration = duration ?? settings.defaultCountdownDuration
        } else {
            resolvedDuration = duration
        }
        plannedDuration = resolvedDuration
        remainingTime = mode == .regressive ? (resolvedDuration ?? 0) : 0
        elapsedTime = 0
        accumulatedTime = 0
        shouldPlaySound = settings.soundEnabled && settings.soundOption != .none
        let resolvedSound = notificationSoundName ?? settings.soundOption.soundFileName
        self.notificationSoundName = resolvedSound
        didFireCompletionNotification = false
        isPaused = false
        isRunning = true
        captureLastContext(project: project, task: task)

        startDate = Date()
        startTicker()
    }

    func pauseTimer() {
        guard isRunning, !isPaused else { return }
        pauseCurrentTimer()
    }

    func resumeTimer() {
        guard isRunning, isPaused else { return }
        startDate = Date()
        isPaused = false
    }

    func stopTimer(commitMessage: String? = nil) {
        finalizeTimer(commitMessage: commitMessage)
    }

    private func startTicker() {
        timerCancellable?.cancel()
        timerCancellable = Timer.publish(every: 1, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self else { return }
                self.tick()
            }
    }

    private func tick() {
        guard isRunning, !isPaused, let startDate else { return }

        let now = Date()
        let currentElapsed = now.timeIntervalSince(startDate) + accumulatedTime
        elapsedTime = currentElapsed

        if currentTimerMode == .regressive {
            guard let plannedDuration else { return }
            remainingTime = max(plannedDuration - currentElapsed, 0)

            if remainingTime <= 0 {
                triggerCountdownCompletion()
            }
        }
    }

    private func refreshElapsedValues() {
        guard isRunning, let startDate else { return }
        let now = Date()
        let currentElapsed = now.timeIntervalSince(startDate) + accumulatedTime
        elapsedTime = currentElapsed

        if currentTimerMode == .regressive, let plannedDuration {
            remainingTime = max(plannedDuration - currentElapsed, 0)
        }
    }

    private func triggerCountdownCompletion() {
        guard !didFireCompletionNotification else { return }
        didFireCompletionNotification = true

        let projectName = currentProject?.name ?? "Proyecto"
        NotificationHelper.scheduleNotification(
            title: "Temporizador completado",
            body: "El contador de \(projectName) ha terminado.",
            timeInterval: 0.1,
            soundName: notificationSoundName,
            playSound: shouldPlaySound
        )

        finalizeTimer(commitMessage: nil)
    }

    private func finalizeTimer(commitMessage: String?) {
        guard isRunning else { return }

        refreshElapsedValues()
        timerCancellable?.cancel()
        timerCancellable = nil

        guard let project = currentProject else {
            stopAndResetState()
            return
        }

        let endDate = Date()
        let finalDuration: TimeInterval
        let currentElapsed = elapsedTime
        if currentTimerMode == .regressive, let planned = plannedDuration {
            finalDuration = min(max(currentElapsed, 0), planned)
        } else {
            finalDuration = max(currentElapsed, 0)
        }

        let context = ModelController.shared.mainContext
        let entry = TimeEntry(
            start: startDate ?? endDate,
            end: endDate,
            isCountdown: currentTimerMode == .regressive,
            duration: finalDuration,
            mode: currentTimerMode,
            project: project,
            task: currentTask
        )
        context.insert(entry)

        var commit: CommitLog?
        if let message = commitMessage?.trimmingCharacters(in: .whitespacesAndNewlines), !message.isEmpty {
            let newCommit = CommitLog(
                message: message,
                timestamp: endDate,
                project: project,
                task: currentTask
            )
            context.insert(newCommit)
            commit = newCommit
        }

        do {
            try ModelController.shared.save(context)
            LoggingService.shared.logTimeEntry(entry, commit: commit)
        } catch {
            print("Error al guardar la sesión de tiempo: \(error)")
        }

        stopAndResetState()
    }

    func toggleFromShortcut() {
        if isRunning {
            stopTimer(commitMessage: nil)
        } else {
            startFromShortcut(projectUUID: lastProjectUUID)
        }
    }

    func startFromShortcut(projectUUID: UUID?) {
        let context = ModelController.shared.mainContext
        guard let project = fetchProject(uuid: projectUUID, in: context) ?? fetchFirstProject(in: context) else {
            print("No se encontró un proyecto para iniciar el temporizador.")
            return
        }
        let candidateTask = fetchTask(uuid: lastTaskUUID, in: context)
        let task: Task?
        if let candidateTask, candidateTask.project?.uuid == project.uuid {
            task = candidateTask
        } else {
            task = project.tasks.sorted { $0.order < $1.order }.first
        }
        let mode: TimerMode = settings.defaultModeIsProgressive ? .progressive : .regressive
        switch mode {
        case .progressive:
            startTimer(for: project, task: task, mode: .progressive, duration: nil)
        case .regressive:
            startTimer(for: project, task: task, mode: .regressive, duration: settings.defaultCountdownDuration)
        }
    }

    private func pauseCurrentTimer() {
        guard let startDate else { return }
        isPaused = true
        accumulatedTime += Date().timeIntervalSince(startDate)
        self.startDate = nil
    }

    private func stopAndResetState() {
        timerCancellable?.cancel()
        timerCancellable = nil
        isRunning = false
        isPaused = false
        currentProject = nil
        currentTask = nil
        currentTimerMode = .progressive
        startDate = nil
        accumulatedTime = 0
        elapsedTime = 0
        remainingTime = 0
        plannedDuration = nil
        notificationSoundName = nil
        didFireCompletionNotification = false
        shouldPlaySound = true
    }

    /// Texto listo para UI con el tiempo actual.
    var activeTimeLabel: String? {
        guard isRunning || isPaused else { return nil }
        let value = currentTimerMode == .regressive ? remainingTime : elapsedTime
        return TimeFormatter.detailedString(from: value)
    }

    var accessibilityStatusText: String {
        if let project = currentProject, let timeLabel = activeTimeLabel {
            let taskName = currentTask?.title ?? "Sin tarea"
            return "Temporizador activo en \(project.name), tarea \(taskName), tiempo \(timeLabel)"
        } else {
            return "Temporizador inactivo"
        }
    }

    private func captureLastContext(project: Project, task: Task?) {
        lastProjectUUID = project.uuid
        lastTaskUUID = task?.uuid
    }

    private func fetchProject(uuid: UUID?, in context: ModelContext) -> Project? {
        guard let uuid else { return nil }
        var descriptor = FetchDescriptor<Project>(
            predicate: #Predicate { $0.uuid == uuid }
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func fetchTask(uuid: UUID?, in context: ModelContext) -> Task? {
        guard let uuid else { return nil }
        var descriptor = FetchDescriptor<Task>(
            predicate: #Predicate { $0.uuid == uuid }
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }

    private func fetchFirstProject(in context: ModelContext) -> Project? {
        var descriptor = FetchDescriptor<Project>(
            sortBy: [SortDescriptor(\Project.name, order: .forward)]
        )
        descriptor.fetchLimit = 1
        return try? context.fetch(descriptor).first
    }
}
