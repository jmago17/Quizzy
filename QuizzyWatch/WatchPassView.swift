//
//  WatchPassView.swift — «Kuizzy completo» en el reloj (2026-11-30). La compra es la misma que en el iPhone;
//  aquí se puede comprar o restaurar también, pero lo normal es que llegue sola desde el iPhone.
//

import SwiftUI

struct WatchPassView: View {
    var reason: String?
    @ObservedObject private var pass = KuizzyPass.shared
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text(AppLanguage.text("Kuizzy completo", "Kuizzy Complete"))
                    .font(.system(.headline, design: .rounded))
                if pass.unlocked {
                    Label(AppLanguage.text("Desbloqueado", "Unlocked"), systemImage: "checkmark.seal.fill")
                        .foregroundStyle(WTheme.success)
                } else {
                    if let reason {
                        Text(reason).font(.footnote).foregroundStyle(WTheme.inkSecondary)
                    }
                    ForEach(KuizzyPass.perks, id: \.text) { perk in
                        Label(perk.text, systemImage: perk.symbol).font(.caption2)
                    }
                    Button {
                        Task { await pass.purchase() }
                    } label: {
                        Text(pass.buyTitle)
                            .frame(maxWidth: .infinity)
                    }
                    .tint(WTheme.success)
                    .disabled(pass.busy)
                    Button(AppLanguage.text("Restaurar", "Restore")) { Task { await pass.restore() } }
                        .font(.footnote)
                        .disabled(pass.busy)
                    Text(AppLanguage.text("Pago único. Si lo compras en el iPhone, vale aquí.",
                                          "One-time payment. Buy it on iPhone and it works here."))
                        .font(.caption2).foregroundStyle(WTheme.inkSecondary)
                }
            }
        }
        .task { await pass.loadProduct() }
        .onChange(of: pass.unlocked) { _, now in if now { dismiss() } }
        .alert(pass.message ?? "", isPresented: Binding(get: { pass.message != nil }, set: { if !$0 { pass.message = nil } })) {
            Button("OK") { pass.message = nil }
        }
    }
}

/// Motivo para `.sheet(item:)` en el reloj.
struct WatchPassRequest: Identifiable {
    let id = UUID()
    let reason: String
}
