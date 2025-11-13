import SwiftUI

/// Preferencias globales del temporizador y notificaciones.
struct SettingsView: View {
    @ObservedObject private var settings = TimerSettingsStore.shared

    var body: some View {
        Form {
            Section("Temporizador por defecto") {
                Toggle("Preferir modo progresivo", isOn: $settings.defaultModeIsProgressive)
                HStack {
                    Text("Cuenta regresiva (min)")
                    Spacer()
                    Stepper(value: $settings.defaultCountdownMinutes, in: 1...240, step: 1) {
                        Text("\(Int(settings.defaultCountdownMinutes))")
                            .monospacedDigit()
                    }
                    .labelsHidden()
                }
            }

            Section("Sonido") {
                Toggle("Reproducir sonido al finalizar", isOn: $settings.soundEnabled)
                Picker("Tono", selection: $settings.soundOption) {
                    ForEach(TimerSoundOption.allCases) { option in
                        Text(option.displayName).tag(option)
                    }
                }
                .disabled(!settings.soundEnabled)
            }

            Section("Notificaciones") {
                Button("Solicitar permisos de notificación") {
                    NotificationHelper.requestAuthorization()
                }
            }
        }
        .padding()
        .navigationTitle("Configuración")
    }
}
