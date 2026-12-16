import AnilhaKit
import CrunningKit
import Foundation
import WidgetKit

/// Monta o resumo dos widgets (ResumoWidget) com os três apps e avisa o iOS quando muda. Roda ao
/// abrir o C.A.I., ao sair dele e quando o imacros manda o resumo do dia. Tudo fica no iPhone.
@MainActor
enum PainelWidgets {
    private static var comida: ResumoWidget.Comida?
    private static var rodando = false

    /// O resumo de hoje que o site do imacros manda pela ponte.
    static func usar(_ resumo: Resumo) {
        let nova = ResumoWidget.Comida(dia: resumo.dia, proxima: resumo.refeicao, horario: resumo.horario,
                                       kcal: resumo.kcalComido, kcalMeta: resumo.kcalMeta,
                                       proteina: resumo.proteinaComida, proteinaMeta: resumo.proteinaMeta)
        guard nova != comida else { return }
        comida = nova
        Task { await atualizar() }
    }

    static func atualizar() async {
        // Sem App Group nesta instalação (Apple ID gratuito no Sideloadly), o widget não lê nada:
        // não vale montar a semana (e fazer isso ao sair do app só atrasa o iOS).
        guard CofreWidget.pasta != nil, !rodando else { return }
        rodando = true
        defer { rodando = false }
        let agora = Date.now
        let hoje = ResumoWidget.dia(agora)
        let corridas = CrunningEntrada.semana(de: agora)
        var calendario = Calendar(identifier: .gregorian)
        calendario.firstWeekday = 2
        calendario.timeZone = .current
        let inicio = calendario.dateInterval(of: .weekOfYear, for: agora)?.start ?? calendario.startOfDay(for: agora)
        let datas = (0..<7).map { ResumoWidget.dia(calendario.date(byAdding: .day, value: $0, to: inicio) ?? inicio) }
        let forca = await AnilhaEntrada.dias(datas, hoje: hoje)
        let semana = datas.enumerated().map { i, data in
            let c = i < corridas.count ? corridas[i] : nil
            let f = forca[data]
            return ResumoWidget.Dia(
                data: data, km: c?.km ?? 0, corrida: c?.planejado, corridaKm: c?.planejadoKm,
                corridaResolvida: c?.resolvido ?? false,
                forcaFeita: f?.feita.map { $0.isEmpty ? "Musculação" : $0 }, forcaPlanejada: f?.planejada,
                cardio: f?.cardio ?? [])
        }
        // A comida de hoje: a que o imacros mandou agora ou a do resumo anterior, se for do mesmo dia.
        let refeicao = (comida ?? ResumoWidget.ler()?.comida).flatMap { $0.dia == hoje ? $0 : nil }
        if ResumoWidget(hoje: hoje, semana: semana, comida: refeicao).gravar() {
            WidgetCenter.shared.reloadAllTimelines()
        }
    }
}
