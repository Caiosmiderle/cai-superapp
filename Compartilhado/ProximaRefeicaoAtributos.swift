import ActivityKit
import Foundation

/// Live Activity do imacros: a próxima refeição do dia e o que ainda falta de kcal e proteína.
/// O site manda o resumo pela ponte (Casco/Imacros); sem push na conta gratuita, a contagem até
/// a refeição roda sozinha na tela e o resto muda quando o imacros é aberto.
struct ProximaRefeicaoAtributos: ActivityAttributes, Sendable {
    struct ContentState: Codable, Hashable, Sendable {
        var refeicao: String
        var horario: Date
        var kcalComido: Int
        var kcalMeta: Int?
        var proteinaComida: Int
        var proteinaMeta: Int?
    }

    /// Dia (AAAA-MM-DD) do resumo: muda o dia, a atividade antiga sai.
    var dia: String
}
