import ActivityKit
import Foundation

/// A Live Activity "Próxima refeição" do imacros saiu a pedido do Caio (07/12/2026): o C.A.I. não
/// abre mais nenhuma e, a cada abertura, encerra a que ficou de um build antigo.
@MainActor
enum AtividadeRefeicao {
    static func encerrarTodas() {
        let ids = Activity<ProximaRefeicaoAtributos>.activities.map(\.id)
        guard !ids.isEmpty else { return }
        // Só ids atravessam para a tarefa (Activity não é Sendable).
        Task.detached {
            for a in Activity<ProximaRefeicaoAtributos>.activities where ids.contains(a.id) {
                await a.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
