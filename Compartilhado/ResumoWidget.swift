import Foundation

/// O que os widgets do C.A.I. mostram, gravado pelo app (Casco/PainelWidgets) num espaço que o
/// app e a extensão dividem (App Group). Sem o App Group (instalação que não aceitou), o app grava
/// no próprio espaço, a extensão não enxerga e os widgets pedem para abrir o C.A.I.
struct ResumoWidget: Codable, Equatable, Sendable {
    /// Dia (AAAA-MM-DD) em que o resumo foi montado: outro dia, o "Hoje" não vale mais.
    var hoje: String
    /// Segunda a domingo da semana de `hoje`.
    var semana: [Dia]
    /// Do imacros: a próxima refeição do plano e o dia até agora. Nil sem plano ou sem abrir o imacros hoje.
    var comida: Comida?

    struct Dia: Codable, Equatable, Sendable {
        var data: String
        /// CRUNNING: corrido neste dia e o treino do plano.
        var km: Double
        var corrida: String?
        var corridaKm: Double?
        var corridaResolvida: Bool
        /// Anilha: ficha feita ou planejada, e outros cardios.
        var forcaFeita: String?
        var forcaPlanejada: String?
        var cardio: [String]
    }

    struct Comida: Codable, Equatable, Sendable {
        var dia: String
        var proxima: String?
        var horario: String?
        var kcal: Int
        var kcalMeta: Int?
        var proteina: Int
        var proteinaMeta: Int?
    }

    var diaDeHoje: Dia? { semana.first { $0.data == hoje } }

    static let grupo = "group.io.github.caiosmiderle.crunning"
    private static let chave = "cai.resumoWidget"
    static let tipoHoje = "cai.hoje"
    static let tipoSemana = "cai.semana"

    static func ler() -> ResumoWidget? {
        guard let dados = UserDefaults(suiteName: grupo)?.data(forKey: chave) else { return nil }
        return try? JSONDecoder().decode(ResumoWidget.self, from: dados)
    }

    /// Grava e diz se mudou (só então vale recarregar os widgets).
    @discardableResult
    func gravar() -> Bool {
        guard self != Self.ler(), let dados = try? JSONEncoder().encode(self) else { return false }
        UserDefaults(suiteName: Self.grupo)?.set(dados, forKey: Self.chave)
        return true
    }

    /// AAAA-MM-DD no fuso do iPhone.
    static func dia(_ data: Date) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        let d = c.dateComponents([.year, .month, .day], from: data)
        return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }
}
