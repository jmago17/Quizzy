import SwiftUI

/// Pantalla de venta de «Kuizzy completo» (iPhone/iPad). Sale al tocar algo con candado y desde Ajustes.
/// `reason` dice qué se intentaba hacer, para que la oferta llegue en el momento de más ganas.
struct KuizzyPaywall: View {
    var reason: String?
    @ObservedObject private var pass = KuizzyPass.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: PZSpace.xl) {
                    VStack(alignment: .leading, spacing: PZSpace.sm) {
                        Image(systemName: pass.unlocked ? "checkmark.seal.fill" : "lock.open.fill")
                            .font(.system(size: 30, weight: .semibold))
                            .foregroundStyle(PZColor.accent)
                            .frame(width: 60, height: 60)
                            .background(PZColor.wash(PZColor.accent), in: PZRadius.rect(PZRadius.tile))
                            .accessibilityHidden(true)
                        Text(AppLanguage.text("Kuizzy completo", "Kuizzy Complete"))
                            .font(PZFont.hero)
                            .foregroundStyle(PZColor.ink)
                        Text(pass.unlocked
                             ? AppLanguage.text("Ya lo tienes todo desbloqueado. ¡Gracias!", "Everything is unlocked. Thank you!")
                             : (reason ?? AppLanguage.text("Los diarios son gratis. Con un único pago, juega todo lo que quieras.",
                                                           "Daily puzzles are free. One payment unlocks everything else.")))
                            .font(PZFont.lede)
                            .foregroundStyle(PZColor.inkSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    VStack(alignment: .leading, spacing: PZSpace.md) {
                        ForEach(KuizzyPass.perks, id: \.text) { perk in
                            Label {
                                Text(perk.text).font(PZFont.body).foregroundStyle(PZColor.ink)
                                    .fixedSize(horizontal: false, vertical: true)
                            } icon: {
                                Image(systemName: perk.symbol).foregroundStyle(PZColor.accent)
                            }
                        }
                    }
                    .padding(PZSpace.lg)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .pzCard(PZRadius.card)

                    if !pass.unlocked {
                        VStack(spacing: PZSpace.sm) {
                            Button {
                                Task { await pass.purchase() }
                            } label: {
                                HStack {
                                    if pass.busy { ProgressView().tint(PZColor.ink) }
                                    Text(pass.buyTitle)
                                }
                                .pzPrimaryPill()
                            }
                            .buttonStyle(.plain)
                            .disabled(pass.busy)
                            .accessibilityIdentifier("pass.buy")

                            Button(AppLanguage.text("Restaurar compras", "Restore purchases")) {
                                Task { await pass.restore() }
                            }
                            .font(PZFont.caption)
                            .foregroundStyle(PZColor.inkSecondary)
                            .disabled(pass.busy)
                            .padding(.top, PZSpace.xs)

                            Text(AppLanguage.text("Pago único, sin suscripción. Vale también en el Apple Watch.",
                                                  "One-time payment, no subscription. Also works on Apple Watch."))
                                .font(PZFont.caption)
                                .foregroundStyle(PZColor.inkTertiary)
                                .multilineTextAlignment(.center)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .padding(.horizontal, PZSpace.screenH)
                .padding(.vertical, PZSpace.lg)
            }
            .background(PZColor.canvas)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(AppLanguage.text("Cerrar", "Close"), systemImage: "xmark") { dismiss() }
                }
            }
            .alert(AppLanguage.text("Kuizzy completo", "Kuizzy Complete"),
                   isPresented: Binding(get: { pass.message != nil }, set: { if !$0 { pass.message = nil } })) {
                Button(AppLanguage.text("Aceptar", "OK")) { pass.message = nil }
            } message: { Text(pass.message ?? "") }
            .task { await pass.loadProduct() }
            .onChange(of: pass.unlocked) { _, now in
                if now { Task { try? await Task.sleep(for: .seconds(1.2)); dismiss() } }
            }
        }
        .preferredColorScheme(.dark)
    }
}

/// Motivo que muestra la pantalla de venta. `Identifiable` para `.sheet(item:)`.
struct PaywallRequest: Identifiable {
    let id = UUID()
    let reason: String?
}
