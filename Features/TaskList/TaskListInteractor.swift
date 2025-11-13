import Foundation
import SwiftData

/// Operaciones disponibles para la vista y las hojas asociadas.
@MainActor
protocol TaskListBusinessLogic: AnyObject {
    func updateContext(_ context: ModelContext)
    func setProject(_ project: Project)
    func fetchTasks()
    func createTask(for project: Project, title: String, notes: String?, checklist: [String])
    func deleteTask(_ task: Task)
    func toggleTaskCompletion(_ task: Task)
    func moveTasks(from source: IndexSet, to destination: Int)
    func toggleCheckListItem(_ item: CheckListItem)
}

/// Interactor encargado de persistir las tareas y comunicar resultados al presenter.
@MainActor
final class TaskListInteractor: ObservableObject, TaskListBusinessLogic {
    private weak var presenter: TaskListPresentationLogic?
    private var modelContext: ModelContext?
    private var project: Project?
    private var cachedTasks: [Task] = []

    init(presenter: TaskListPresentationLogic?, project: Project? = nil, modelContext: ModelContext? = nil) {
        self.presenter = presenter
        self.project = project
        self.modelContext = modelContext
    }

    func updateContext(_ context: ModelContext) {
        modelContext = context
    }

    func setProject(_ project: Project) {
        self.project = project
    }

    func fetchTasks() {
        guard let project else { return }
        var tasks: [Task] = []
        if let context = modelContext {
            let projectID = project.persistentModelID
            let descriptor = FetchDescriptor<Task>(
                predicate: #Predicate { task in
                    task.project?.persistentModelID == projectID
                },
                sortBy: [
                    SortDescriptor(\Task.order, order: .forward),
                    SortDescriptor(\Task.title, order: .forward)
                ]
            )
            tasks = (try? context.fetch(descriptor)) ?? project.tasks
        } else {
            tasks = project.tasks
        }

        tasks.sort { lhs, rhs in
            if lhs.order == rhs.order {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhs.order < rhs.order
        }

        cachedTasks = tasks
        presenter?.presentTasks(.init(tasks: tasks))
    }

    func createTask(for project: Project, title: String, notes: String?, checklist: [String]) {
        guard let context = modelContext else { return }
        let trimmedTitle = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedTitle.isEmpty else { return }

        self.project = project

        let nextOrder = (cachedTasks.map { $0.order }.max() ?? -1) + 1
        let cleanedNotes = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let task = Task(
            title: trimmedTitle,
            notes: cleanedNotes?.isEmpty == true ? nil : cleanedNotes,
            order: nextOrder,
            status: .pending,
            project: project
        )

        let items = checklist
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { CheckListItem(title: $0, task: task) }
        context.insert(task)
        items.forEach { context.insert($0) }
        persistChanges(using: context)
    }

    func deleteTask(_ task: Task) {
        guard let context = modelContext else { return }
        context.delete(task)
        persistChanges(using: context)
    }

    func toggleTaskCompletion(_ task: Task) {
        guard let context = modelContext else { return }
        task.status = task.status == .completed ? .pending : .completed
        persistChanges(using: context)
    }

    func moveTasks(from source: IndexSet, to destination: Int) {
        guard let context = modelContext else { return }
        var tasks = cachedTasks
        tasks.move(fromOffsets: source, toOffset: destination)
        for (index, task) in tasks.enumerated() {
            task.order = index
        }
        cachedTasks = tasks
        persistChanges(using: context)
    }

    func toggleCheckListItem(_ item: CheckListItem) {
        guard let context = modelContext else { return }
        item.isCompleted.toggle()
        persistChanges(using: context)
    }

    private func persistChanges(using context: ModelContext) {
        do {
            try ModelController.shared.save(context)
            fetchTasks()
        } catch {
            print("No se pudo guardar el cambio en tareas: \(error)")
        }
    }
}
