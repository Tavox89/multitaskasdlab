import Foundation
import SwiftData

/// Protocolo que recibe el interactor para enviar datos listos para mostrar.
protocol TaskListPresentationLogic: AnyObject {
    func presentTasks(_ response: TaskListModels.TaskResponse)
}

/// Presenter que prepara la información de tareas para la vista.
final class TaskListPresenter: ObservableObject, TaskListPresentationLogic {
    @Published private(set) var tasks: [TaskListModels.TaskViewModel] = []

    func presentTasks(_ response: TaskListModels.TaskResponse) {
        let orderedTasks = response.tasks.sorted { lhs, rhs in
            if lhs.order == rhs.order {
                return lhs.title.localizedCaseInsensitiveCompare(rhs.title) == .orderedAscending
            }
            return lhs.order < rhs.order
        }

        tasks = orderedTasks.map { task in
            let totalDuration = task.timeEntries.reduce(0) { $0 + $1.duration }
            let rawNotes = task.notes?.trimmingCharacters(in: .whitespacesAndNewlines)
            let notesPreview = rawNotes?.isEmpty == true ? nil : rawNotes
            let (summary, progress) = checklistSummary(for: task)

            return TaskListModels.TaskViewModel(
                id: task.persistentModelID,
                task: task,
                title: task.title,
                isCompleted: task.status == .completed,
                notesPreview: notesPreview,
                totalTimeText: format(duration: totalDuration),
                checklistSummary: summary,
                checklistProgress: progress
            )
        }
    }

    private func checklistSummary(for task: Task) -> (String, Double?) {
        let total = task.checkList.count
        guard total > 0 else {
            return ("Checklist pendiente", nil)
        }
        let completed = task.checkList.filter { $0.isCompleted }.count
        let progress = Double(completed) / Double(total)
        let summary = "Checklist: \(completed)/\(total)"
        return (summary, progress)
    }

    private func format(duration: TimeInterval) -> String {
        guard duration > 0 else { return "Sin tiempo" }
        return TimeFormatter.humanizedString(from: duration)
    }
}
