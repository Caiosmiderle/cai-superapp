import CrunningCore
import SwiftData
import SwiftUI
import UIKit

// Compilado dentro do módulo CrunningKit (o app CRUNNING sem o @main): por isso enxerga os tipos
// internos. É a única porta do casco para o CRUNNING; o resto do app entra como está.

/// O CRUNNING inteiro, com tema e banco, como o app sozinho mostra.
public struct CrunningTela: View {
    public init() {}

    public var body: some View {
        CrunningRaiz()
    }
}

/// O fundo do CRUNNING, para a faixa do seletor do casco combinar com a tela embaixo.
public struct CrunningFundo: View {
    public init() {}
    public var body: some View { FundoView() }
}

@MainActor
public enum CrunningEntrada {
    /// O que o AppDelegate do CRUNNING faz em toda abertura do processo, inclusive quando o iOS
    /// reabre o app em segundo plano no meio de uma corrida: idioma e corrida pendente.
    public static func aoAbrir(_ app: UIApplication, opcoes: [UIApplication.LaunchOptionsKey: Any]?) {
        _ = AppDelegate().application(app, didFinishLaunchingWithOptions: opcoes)
    }

    /// Corrida aberta (gravando, pausada ou minimizada).
    public static var correndo: Bool {
        EstadoApp.compartilhado.gravadorAtivo != nil
    }

    /// Botão de Ação e Siri: começa a corrida que está na tela pronta, pausa a que está correndo
    /// e retoma a pausada. Devolve o que fez, para a resposta da Siri.
    @discardableResult
    public static func alternarCorrida() -> String? {
        guard let gravador = EstadoApp.compartilhado.gravadorAtivo else { return nil }
        switch gravador.sessao.estado {
        case .pronta:
            gravador.prepararGPS()
            gravador.iniciar()
            return "Corrida iniciada"
        case .correndo, .pausadaAuto:
            gravador.pausar()
            return "Corrida pausada"
        case .pausadaManual:
            gravador.retomar()
            return "Corrida retomada"
        case .finalizada:
            return nil
        }
    }

    /// Sem corrida aberta: abre uma corrida livre e já começa (o GPS vai firmando nos primeiros metros).
    public static func comecarCorridaLivre() {
        EstadoApp.compartilhado.abrirCorridaLivre()
        guard let gravador = EstadoApp.compartilhado.gravadorAtivo, gravador.sessao.estado == .pronta else { return }
        gravador.prepararGPS()
        gravador.iniciar()
    }

    // MARK: Pontes do C.A.I. (só dentro do mesmo app; nada sai do iPhone por aqui)

    /// Uma corrida para os "treinos" do imacros.
    public struct CorridaFeita: Sendable {
        public let codigo: String
        public let inicio: Date
        public let titulo: String
        public let minutos: Double
        public let km: Double?
        public let fcMedia: Int?
    }

    /// O mesmo banco do CRUNNING (o padrão do SwiftData), aberto à parte: a tela do CRUNNING pode
    /// nem ter sido montada nesta abertura.
    private static let banco: ModelContainer? = try? ModelContainer(
        for: Corrida.self, TreinoSalvo.self, PlanoAtivo.self, Tenis.self, ConversaCoach.self)

    /// Corridas reais (sem exemplo nem GPS simulado) desde a data.
    public static func corridas(desde: Date) -> [CorridaFeita] {
        guard let banco else { return [] }
        let descritor = FetchDescriptor<Corrida>(predicate: #Predicate { $0.inicio >= desde && !$0.exemplo && !$0.simulada },
                                                 sortBy: [SortDescriptor(\.inicio)])
        let contexto = ModelContext(banco)
        guard let lista = try? contexto.fetch(descritor) else { return [] }
        var mudou = false
        let feitas = lista.compactMap { c -> CorridaFeita? in
            let minutos = (c.duracaoEmMovimento > 0 ? c.duracaoEmMovimento : c.duracaoTotal) / 60
            guard minutos >= 1 else { return nil }
            if c.codigo.isEmpty { c.codigo = UUID().uuidString; mudou = true }
            return CorridaFeita(codigo: c.codigo, inicio: c.inicio, titulo: c.esteira ? "Esteira" : "Corrida",
                                minutos: min(600, minutos), km: c.distanciaMetros > 0 ? c.distanciaMetros / 1000 : nil,
                                fcMedia: c.fcMedia)
        }
        if mudou { try? contexto.save() }
        return feitas
    }

    /// Um dia da semana para os widgets do C.A.I.: o que foi corrido e o que o plano pede.
    public struct DiaCorrida: Sendable {
        public let km: Double
        public let planejado: String?
        public let planejadoKm: Double?
        /// O dia do plano já está marcado como feito ou perdido.
        public let resolvido: Bool
    }

    /// Segunda a domingo da semana de `data` (calendário do CRUNNING: começa na segunda).
    public static func semana(de data: Date) -> [DiaCorrida] {
        let calendario = CalendarioTreino.padrao()
        let inicio = CalendarioTreino.inicioDaSemana(data, calendario: calendario)
        guard let banco, let fim = calendario.date(byAdding: .day, value: 7, to: inicio) else { return [] }
        let contexto = ModelContext(banco)
        let corridas = (try? contexto.fetch(FetchDescriptor<Corrida>(
            predicate: #Predicate { $0.inicio >= inicio && $0.inicio < fim && !$0.exemplo && !$0.simulada }))) ?? []
        let agenda = (try? contexto.fetch(FetchDescriptor<PlanoAtivo>()))?.first?.agenda
        return (0..<7).map { d in
            let dia = calendario.date(byAdding: .day, value: d, to: inicio) ?? inicio
            let metros = corridas.filter { calendario.isDate($0.inicio, inSameDayAs: dia) }.reduce(0) { $0 + $1.distanciaMetros }
            let posicao = agenda?.posicao(de: dia, calendario: calendario)
            let sessao = posicao.flatMap { agenda?.sessao(semana: $0.semana, dia: $0.dia) }
            let status = posicao.map { agenda?.status(semana: $0.semana, dia: $0.dia) ?? .planejada } ?? .planejada
            return DiaCorrida(km: metros / 1000, planejado: sessao?.treino.nome,
                              planejadoKm: sessao.map { $0.distancia / 1000 }, resolvido: status != .planejada)
        }
    }

    /// Chave da Anthropic que você colou no CRUNNING (Keychain deste iPhone), para o chat do imacros.
    public static var chaveAnthropic: String? { Chaveiro.ler() }

    /// Peso que o CRUNNING usa nas calorias e no arquivo para o Strava; vem da última pesagem do imacros.
    public static func usarPeso(_ kg: Double) {
        guard kg >= 30, kg <= 300 else { return }
        UserDefaults.standard.set((kg * 10).rounded() / 10, forKey: Preferencias.pesoKg)
    }

    /// Ligado ao Anilha (troca de corridas e treinos de força).
    public static var conectadoAoAnilha: Bool { Anilha.conectado }

    /// Token gerado pelo Anilha na conta já logada no C.A.I.
    @discardableResult
    public static func conectarAoAnilha(token: String) -> Bool {
        guard Anilha.salvarToken(token) else { return false }
        Task { await EnvioAnilha.enfileirarRecentes() }
        return true
    }

    /// Verde do logo (o AccentColor do CRUNNING no escuro; no claro, o verde mais fechado).
    public static let cor = Color(UIColor { traco in
        traco.userInterfaceStyle == .dark
            ? UIColor(red: 0x8B / 255, green: 0xE1 / 255, blue: 0x05 / 255, alpha: 1)
            : UIColor(red: 0x3D / 255, green: 0x73 / 255, blue: 0x00 / 255, alpha: 1)
    })
}
