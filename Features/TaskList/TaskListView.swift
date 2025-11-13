import SwiftUI
import SwiftData

/// Lista de tareas pertenecientes a un proyecto.
@MainActor
struct TaskListView: View {
    let project: Project

    @Environment(\.modelContext) private var modelContext
    @EnvironmentObject private var timerService: TimerService
    @StateObject private var presenter: TaskListPresenter
    @StateObject private var interactor: TaskListInteractor
    @ObservedObject private var settings = TimerSettingsStore.shared

    @State private var showingNewTask = false
    @State private var selectedTask: Task?
    @State private var showingCommitSheet = false
    @State private var commitContextTitle = ""

    init(project: Project) {
        self.project = project
        let presenter = TaskListPresenter()
        _presenter = StateObject(wrappedValue: presenter)
        _interactor = StateObject(wrappedValue: TaskListInteractor(presenter: presenter, project: project))
    }

    var body: some View {
        VStack(spacing: 0) {
            List {
                if presenter.tasks.isEmpty {
                    ContentUnavailableView(
                        L10n.noTasksTitle,
                        systemImage: "square.and.pencil",
                        description: Text(L10n.noTasksSubtitle)
                    )
                    .listRowBackground(Color.clear)
                } else {
                    ForEach(presenter.tasks) { viewModel in
                        TaskRowView(
                            viewModel: viewModel,
                            timerState: timerState(for: viewModel),
                            toggleCompletion: {
                                interactor.toggleTaskCompletion(viewModel.task)
                            },
                            startTimer: {
                                startQuickTimer(for: viewModel.task)
                            },
                            pauseTimer: {
                                timerService.pauseTimer()
                            },
                            resumeTimer: {
                                timerService.resumeTimer()
                            },
                            stopTimer: {
                                commitContextTitle = viewModel.title
                                showingCommitSheet = true
                            }
                        )
                        .contentShape(Rectangle())
                        .onTapGesture {
                            selectedTask = viewModel.task
                        }
                        .swipeActions(edge: .trailing) {
                            Button(role: .destructive) {
                                interactor.deleteTask(viewModel.task)
                            } label: {
                                Label("Eliminar", systemImage: "trash")
                            }
                        }
                        .contextMenu {
                            Button("Iniciar temporizador") {
                                startQuickTimer(for: viewModel.task)
                            }
                            Button("Marcar como completada") {
                                interactor.toggleTaskCompletion(viewModel.task)
                            }
                        }
                    }
                    .onMove { source, destination in
                        interactor.moveTasks(from: source, to: destination)
                    }
                }
            }
        }
        .navigationTitle(project.name)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    showingNewTask = true
                } label: {
                    Label(L10n.addTask, systemImage: "plus")
                }
            }
#if !os(macOS)
            ToolbarItem(placement: .automatic) {
                EditButton()
            }
#endif
        }
        .sheet(isPresented: $showingNewTask) {
            NewTaskView(project: project, interactor: interactor) {
                showingNewTask = false
            }
        }
        .sheet(item: $selectedTask) { task in
            TaskDetailView(task: task, interactor: interactor)
                .environmentObject(timerService)
        }
        .sheet(isPresented: $showingCommitSheet) {
            CommitMessageView(contextTitle: commitContextTitle) { message in
                timerService.stopTimer(commitMessage: message)
                showingCommitSheet = false
            } onCancel: {
                showingCommitSheet = false
            }
        }
        .onAppear {
            interactor.updateContext(modelContext)
            interactor.setProject(project)
            interactor.fetchTasks()
        }
        .onChange(of: modelContext) { newContext in
            interactor.updateContext(newContext)
            interactor.fetchTasks()
        }
        .onChange(of: project.persistentModelID) { _ in
            interactor.setProject(project)
            interactor.fetchTasks()
        }
    }

    private func timerState(for viewModel: TaskListModels.TaskViewModel) -> TaskRowTimerState? {
        guard let activeTask = timerService.currentTask,
              activeTask.persistentModelID == viewModel.id,
              timerService.isRunning || timerService.isPaused else {
            return nil
        }
        return TaskRowTimerState(
            mode: timerService.currentTimerMode,
            elapsed: timerService.elapsedTime,
            remaining: timerService.remainingTime,
            plannedDuration: timerService.plannedDuration,
            isPaused: timerService.isPaused
        )
    }

    private func startQuickTimer(for task: Task) {
        let parentProject = task.project ?? project
        if settings.defaultModeIsProgressive {
            timerService.startTimer(for: parentProject, task: task, mode: .progressive, duration: nil)
        } else {
            timerService.startTimer(
                for: parentProject,
                task: task,
                mode: .regressive,
                duration: settings.defaultCountdownDuration
            )
        }
    }
}

private struct TaskRowView: View {
    let viewModel: TaskListModels.TaskViewModel
    let timerState: TaskRowTimerState?
    let toggleCompletion: () -> Void
    let startTimer: () -> Void
    let pauseTimer: () -> Void
    let resumeTimer: () -> Void
    let stopTimer: () -> Void

    private var completionBinding: Binding<Bool> {
        Binding(
            get: { viewModel.isCompleted },
            set: { _ in toggleCompletion() }
        )
    }

    var body: some View {
        HStack(spacing: 12) {
            Toggle("", isOn: completionBinding)
                .toggleStyle(.checkbox)
                .labelsHidden()
                .frame(width: 24)

            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text(viewModel.title)
                        .font(.headline)
                        .strikethrough(viewModel.isCompleted, color: .secondary)
                    if timerState != nil {
                        Image(systemName: "timer")
                            .foregroundStyle(.orange)
                    }
                }

                Text(viewModel.totalTimeText)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                Text(viewModel.checklistSummary)
                    .font(.caption2)
                    .foregroundStyle(.secondary)

                if let progress = viewModel.checklistProgress {
                    ProgressView(value: progress)
                        .progressViewStyle(.linear)
                        .tint(.accentColor)
                }

                if let notes = viewModel.notesPreview {
                    Text(notes)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                }

                if let timerState {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(timerState.displayText)
                            .font(.caption2)
                            .foregroundStyle(.primary)
                            .monospacedDigit()
                        if let progress = timerState.progress {
                            ProgressView(value: progress)
                                .progressViewStyle(.linear)
                                .tint(.orange)
                        }
                    }
                }
            }

            Spacer(minLength: 16)

            if let timerState {
                HStack(spacing: 8) {
                    if timerState.isPaused {
                        Button(action: resumeTimer) {
                            Image(systemName: "play.circle")
                        }
                        .help("Reanudar")
                    } else {
                        Button(action: pauseTimer) {
                            Image(systemName: "pause.circle")
                        }
                        .help("Pausar")
                    }

                    Button(role: .destructive, action: stopTimer) {
                        Image(systemName: "stop.circle")
                    }
                    .help("Detener y registrar")
                }
                .buttonStyle(.borderless)
                .imageScale(.large)
            } else {
                Button(action: startTimer) {
                    Image(systemName: "play.circle")
                        .imageScale(.large)
                }
                .buttonStyle(.borderless)
                .help("Iniciar temporizador")
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityDescription)
    }

    private var accessibilityDescription: Text {
        var components: [String] = [viewModel.title, viewModel.totalTimeText]
        if viewModel.isCompleted {
            components.append("completada")
        }
        if let timerState {
            components.append(timerState.displayText)
        }
        return Text(components.joined(separator: ", "))
    }
}

private struct TaskRowTimerState {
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
