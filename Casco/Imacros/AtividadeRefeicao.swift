import ActivityKit
import Foundation

/// Live Activity "Próxima refeição" do imacros, sem push (conta gratuita): começa quando há uma
/// refeição pela frente, atualiza quando o site manda um resumo diferente e termina quando o dia
/// acaba, a chave é desligada no imacros ou o dia muda. A contagem roda sozinha na tela.
@MainActor
final class AtividadeRefeicao {
    private var ultimo: ProximaRefeicaoAtributos.ContentState?

    func atualizar(_ resumo: Resumo?) {
        guard let resumo, let refeicao = resumo.refeicao, let horario = resumo.data else {
            encerrar(dia: nil)
            return
        }
        let estado = ProximaRefeicaoAtributos.ContentState(
            refeicao: refeicao, horario: horario,
            kcalComido: resumo.kcalComido, kcalMeta: resumo.kcalMeta,
            proteinaComida: resumo.proteinaComida, proteinaMeta: resumo.proteinaMeta)
        // Dia que passou: some a atividade antiga. Só ids atravessam para as tarefas (Activity não é Sendable).
        encerrar(dia: resumo.dia)
        let conteudo = ActivityContent(state: estado, staleDate: horario)
        if let atual = Activity<ProximaRefeicaoAtributos>.activities.first(where: { $0.attributes.dia == resumo.dia }) {
            guard estado != ultimo else { return }
            ultimo = estado
            let id = atual.id
            Task.detached {
                for a in Activity<ProximaRefeicaoAtributos>.activities where a.id == id { await a.update(conteudo) }
            }
            return
        }
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        do {
            _ = try Activity.request(attributes: ProximaRefeicaoAtributos(dia: resumo.dia), content: conteudo)
            ultimo = estado
        } catch {
            // Live Activities desligadas ou limite do sistema: o imacros segue normal.
        }
    }

    /// Encerra as atividades de outro dia (ou todas, com `dia` nil).
    private func encerrar(dia: String?) {
        let ids = Activity<ProximaRefeicaoAtributos>.activities.filter { $0.attributes.dia != dia }.map(\.id)
        guard !ids.isEmpty else { return }
        if dia == nil { ultimo = nil }
        Task.detached {
            for a in Activity<ProximaRefeicaoAtributos>.activities where ids.contains(a.id) {
                await a.end(nil, dismissalPolicy: .immediate)
            }
        }
    }
}
