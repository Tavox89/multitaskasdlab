import Foundation
import SwiftData

/// Modelos para transferir información dentro del módulo de tareas.
enum TaskListModels {
    struct TaskResponse {
        let tasks: [Task]
    }

    struct TaskViewModel: Identifiable {
        let id: PersistentIdentifier
        let task: Task
        let title: String
        let isCompleted: Bool
        let notesPreview: String?
        let totalTimeText: String
        let checklistSummary: String
        let checklistProgress: Double?
    }
}
