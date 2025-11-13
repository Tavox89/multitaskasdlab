import SwiftUI
import AppKit
import SwiftData

@main
struct MultiTaskASDLabApp: App {
    @NSApplicationDelegateAdaptor(MultiTaskASDLabAppDelegate.self) private var appDelegate
    @StateObject private var timerService = TimerService.shared

    var body: some Scene {
        MenuBarExtra("MultiTaskASDLab") {
            MainView()
                .environmentObject(timerService)
                .overlay(alignment: .topTrailing) {
                    Button {
                        NSApplication.shared.terminate(nil)
                    } label: {
                        Label("Salir", systemImage: "power")
                            .labelStyle(.iconOnly)
                    }
                    .buttonStyle(.borderless)
                    .padding()
                }
        } label: {
            MenuBarStatusView()
                .environmentObject(timerService)
        }
        .menuBarExtraStyle(.window)
        .modelContainer(for: [
            Project.self,
            Task.self,
            CheckListItem.self,
            TimeEntry.self,
            CommitLog.self
        ])
    }
}

/// Etiqueta que muestra el estado del temporizador directamente en la barra de menús.
private struct MenuBarStatusView: View {
    @EnvironmentObject var timerService: TimerService

    var body: some View {
        if timerService.isRunning || timerService.isPaused {
            HStack(spacing: 6) {
                Image(systemName: "timer")
                VStack(alignment: .leading, spacing: 0) {
                    Text(timerService.currentProject?.name ?? "Proyecto")
                        .font(.caption)
                    if let task = timerService.currentTask {
                        Text(task.title)
                            .font(.caption2)
                    }
                    if let timeLabel = timerService.activeTimeLabel {
                        Text(timeLabel)
                            .font(.caption2)
                            .monospacedDigit()
                    }
                }
            }
            .padding(.horizontal, 4)
        } else {
            Image(systemName: "timer")
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(timerService.accessibilityStatusText))
    }
}
