import ActivityKit
import AnilhaCore
import AppIntents
import SwiftUI
import UIKit

// Compilado dentro do módulo AnilhaKit (o app Anilha sem o @main): por isso enxerga os tipos
// internos. É a única porta do casco para o Anilha; o resto do app entra como está.

/// O Anilha inteiro (conta, abas, treino), como o app sozinho mostra.
public struct AnilhaTela: View {
    public init() {}

    public var body: some View {
        ContaRaiz()
    }
}

/// O fundo do Anilha, para a faixa do seletor do casco combinar com a tela embaixo.
public struct AnilhaFundo: View {
    public init() {}
    public var body: some View { FundoAnilha() }
}

@MainActor
public enum AnilhaEntrada {
    /// Treino aberto na tela (a folha do treino em andamento).
    public static var treinando: Bool {
        ContaStore.compartilhada.sessaoAberta != nil
    }

    /// Há Live Activity de treino na tela bloqueada (o app pode ter aberto por um toque nela).
    public static var temTreinoAoVivo: Bool {
        !Activity<TreinoAoVivoAtributos>.activities.isEmpty
    }

    /// Em pé, ou também deitado com a tela do treino aberta (OrientacaoTreino).
    public static var orientacoes: UIInterfaceOrientationMask { OrientacaoTreino.mascara }

    /// Há treino em andamento na conta (aberto na tela ou minimizado).
    public static func temTreinoAberto() async -> Bool {
        let conta = ContaStore.compartilhada
        if conta.carregando { await conta.abrir() }
        return conta.ativa != nil
    }

    private static var ultimaSerie: Date?

    /// Botão de Ação e Siri: marca a próxima série do treino como feita, com os valores da tela, e o
    /// descanso começa a contar (o mesmo caminho do botão "Série feita" da Live Activity). Dois toques
    /// em menos de 4 segundos contam uma vez só, para não marcar duas séries sem querer.
    @discardableResult
    public static func serieFeita() async -> Bool {
        let conta = ContaStore.compartilhada
        if conta.carregando { await conta.abrir() }
        guard let id = LiveWorkout.snapshot(conta.dados, catalog: conta.catalogo)?.setID else { return false }
        if let ultimaSerie, Date.now.timeIntervalSince(ultimaSerie) < 4 { return true }
        ultimaSerie = .now
        await conta.registrarPelaTelaBloqueada(id)
        return true
    }

    // MARK: Pontes do C.A.I.

    /// Um treino de musculação concluído, para os "treinos" do imacros.
    public struct TreinoFeito: Sendable {
        public let id: String
        public let dia: String
        public let titulo: String
        public let minutos: Double
    }

    /// Treinos concluídos desde o dia (AAAA-MM-DD), com a duração do início ao fim.
    public static func treinosFeitos(desde dia: String) async -> [TreinoFeito] {
        let conta = ContaStore.compartilhada
        if conta.carregando { await conta.abrir() }
        return conta.dados.active("sessions").compactMap { s in
            guard s.string("status") == "done", let local = s.string("local_date"), local >= dia,
                  let inicio = s.number("started_at"), let fim = s.number("ended_at"), fim > inicio else { return nil }
            let minutos = (fim - inicio) / 60_000
            guard minutos >= 1 else { return nil }
            return TreinoFeito(id: s.id, dia: local, titulo: s.string("title") ?? "Musculação", minutos: min(600, minutos))
        }
    }

    /// Um dia para os widgets do C.A.I.: a ficha feita ou a planejada (calendário do Anilha, o mesmo
    /// da tela Calendário) e os cardios que não são corrida.
    public struct DiaForca: Sendable {
        public let feita: String?
        public let planejada: String?
        public let cardio: [String]
    }

    /// Os dias pedidos (AAAA-MM-DD); vazio sem conta logada.
    public static func dias(_ datas: [String], hoje: String) async -> [String: DiaForca] {
        let conta = ContaStore.compartilhada
        if conta.carregando { await conta.abrir() }
        guard conta.dono != nil else { return [:] }
        let meses = Set(datas.map { String($0.prefix(7)) })
        var eventos: [String: [CalendarEvent]] = [:]
        for mes in meses {
            for dia in TrainingCalendar.days(TrainingCalendarInput(data: conta.dados, month: mes, today: hoje)) where datas.contains(dia.date) {
                eventos[dia.date] = dia.events
            }
        }
        let cardios = conta.dados.active("runs").filter { ($0.string("activity") ?? "corrida") != "corrida" }
        var saida: [String: DiaForca] = [:]
        for data in datas {
            let forca = (eventos[data] ?? []).filter { $0.kind == "strength" }
            saida[data] = DiaForca(
                feita: forca.first { $0.status == "done" }?.title,
                planejada: forca.first { $0.status == "planned" }?.title,
                cardio: cardios.filter { $0.string("local_date") == data }.map { Cardio.name($0) })
        }
        return saida
    }

    /// Conta do Anilha logada neste iPhone.
    public static func logado() async -> Bool {
        let conta = ContaStore.compartilhada
        if conta.carregando { await conta.abrir() }
        return conta.dono != nil
    }

    /// Token da troca com o CRUNNING, gerado pela conta logada (revoga o anterior).
    public static func gerarTokenCrunning() async -> String? {
        await ContaStore.compartilhada.gerarTokenCrunning()
    }

    /// --brand-500 do Harbor UI, o azul do Anilha.
    public static let cor = Color(red: 0x00 / 255, green: 0x99 / 255, blue: 0xFF / 255)
}

/// Leva o `SerieFeitaIntent` (botão da Live Activity) deste módulo para o app.
public struct AnilhaIntents: AppIntentsPackage {}
