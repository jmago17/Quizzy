import SwiftUI

/// Ajustes locales de los juegos, en el diseño «Noche» (docs/DISENO.md). Mismas claves de UserDefaults que usaba Kaffa
/// (`appLanguage`, `decoder.haptics.enabled`, `decoder.hdr.enabled`).
struct QuizzySettingsView: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    @AppStorage(DecoderHaptics.enabledKey) private var decoderHaptics = true
    @AppStorage("decoder.hdr.enabled") private var decoderHDR = true
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingReset = false
    @State private var showingPass = false
    @State private var gameCenterOff = false
    @ObservedObject private var pass = KuizzyPass.shared

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Button { showingPass = true } label: {
                        LabeledContent(AppLanguage.text("Kuizzy completo", "Kuizzy Complete"),
                                       value: pass.unlocked ? AppLanguage.text("Desbloqueado", "Unlocked") : pass.priceText)
                    }
                    if !pass.unlocked {
                        Button(AppLanguage.text("Restaurar compras", "Restore purchases")) { Task { await pass.restore() } }
                            .disabled(pass.busy)
                    }
                }
                .listRowBackground(PZColor.surface)
                Section {
                    Button(AppLanguage.text("Clasificaciones", "Leaderboards"), systemImage: "trophy") {
                        if !GameCenter.showLeaderboards() { gameCenterOff = true }
                    }
                } header: {
                    Text("Game Center")
                } footer: {
                    Text(AppLanguage.text("El tiempo del diario de cada juego y el récord de cada arcade. Las clasificaciones diarias cambian a las 7:00 (hora de Madrid).",
                                          "Each game's daily time and each arcade's best. Daily leaderboards reset at 1:00 a.m. Eastern."))
                }
                .listRowBackground(PZColor.surface)
                Section(AppLanguage.text("Idioma de los juegos", "Games language")) {
                    Picker(AppLanguage.text("Idioma", "Language"), selection: $languageSelection) {
                        Text(AppLanguage.text("Sistema", "System")).tag("system")
                        Text("Español").tag("es")
                        Text("English").tag("en")
                    }
                }
                .listRowBackground(PZColor.surface)
                Section("Decoder") {
                    Toggle(AppLanguage.text("Hápticos", "Haptics"), isOn: $decoderHaptics)
                    Toggle(AppLanguage.text("Luces HDR", "HDR lights"), isOn: $decoderHDR)
                }
                .listRowBackground(PZColor.surface)
                Section {
                    Button(AppLanguage.text("Borrar progreso y estadísticas", "Clear progress and statistics"),
                           systemImage: "trash", role: .destructive) { confirmingReset = true }
                } footer: {
                    Text(AppLanguage.text("Todo se guarda solo en este dispositivo.", "Everything is stored on this device only."))
                }
                .listRowBackground(PZColor.surface)
            }
            .scrollContentBackground(.hidden)
            .background(PZColor.canvas)
            .tint(PZColor.accent)
            .navigationTitle(AppLanguage.text("Ajustes", "Settings"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button(AppLanguage.text("Hecho", "Done")) { dismiss() }
                }
            }
            .sheet(isPresented: $showingPass) { KuizzyPaywall() }
            .alert("Game Center", isPresented: $gameCenterOff) {
                Button(AppLanguage.text("Aceptar", "OK"), role: .cancel) {}
            } message: {
                Text(AppLanguage.text("Inicia sesión en Game Center en la app Ajustes del iPhone.", "Sign in to Game Center in the iPhone Settings app."))
            }
            .task { await pass.loadProduct() }
            .confirmationDialog(AppLanguage.text("¿Borrar todo el progreso?", "Clear all progress?"),
                                isPresented: $confirmingReset, titleVisibility: .visible) {
                Button(AppLanguage.text("Borrar", "Clear"), role: .destructive) {
                    PuzzleProgress.shared.resetAllProgress()
                }
            }
        }
        .preferredColorScheme(.dark)
    }
}
