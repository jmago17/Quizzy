import SwiftUI

/// Ajustes locales de los juegos, en el diseño «Noche» (docs/DISENO.md). Mismas claves de UserDefaults que usaba Kaffa
/// (`appLanguage`, `decoder.haptics.enabled`, `decoder.hdr.enabled`).
struct QuizzySettingsView: View {
    @AppStorage(AppLanguage.storageKey) private var languageSelection = "system"
    @AppStorage(DecoderHaptics.enabledKey) private var decoderHaptics = true
    @AppStorage("decoder.hdr.enabled") private var decoderHDR = true
    @AppStorage(PZCardStyle.candyKey) private var candyCards = false
    @Environment(\.dismiss) private var dismiss
    @State private var confirmingReset = false
    @State private var showingPass = false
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
                    Picker(AppLanguage.text("Idioma", "Language"), selection: $languageSelection) {
                        Text(AppLanguage.text("Sistema", "System")).tag("system")
                        Text("Español").tag("es")
                        Text("English").tag("en")
                    }
                } header: {
                    Text(AppLanguage.text("Idioma de la app", "App language"))
                } footer: {
                    Text(AppLanguage.text("Cambia los menús y los textos de la app. Los juegos son siempre en español.",
                                          "Changes the app's menus and text. The games are always in Spanish."))
                }
                .listRowBackground(PZColor.surface)
                Section {
                    Toggle(AppLanguage.text("Tarjetas de color", "Colour cards"), isOn: $candyCards)
                } header: {
                    Text(AppLanguage.text("Portada", "Home"))
                } footer: {
                    Text(AppLanguage.text("Las tarjetas de los juegos, enteras del color de cada juego, como las fichas del icono.",
                                          "Game cards filled with each game's colour, like the tiles in the app icon."))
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
                    Text(AppLanguage.text("Tu progreso se guarda en este dispositivo y, si usas iCloud, en tu cuenta: el iPhone y el iPad siguen la misma partida. Borrarlo lo borra en todos.", "Your progress is stored on this device and, if you use iCloud, in your account, so your iPhone and iPad continue the same games. Clearing it clears it everywhere."))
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
