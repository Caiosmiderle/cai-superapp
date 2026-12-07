import AnilhaKit
import CrunningKit
import Foundation
import WebKit

/// As conversas entre os três apps dentro do C.A.I. Tudo fica no iPhone: o casco lê de um e
/// entrega ao outro, sem chave colada nem servidor no meio (a única exceção é o token do Anilha,
/// que a conta logada gera no Supabase do próprio Anilha, como o botão do site).
@MainActor
enum Pontes {
    // MARK: imacros

    /// Corridas do CRUNNING e treinos concluídos do Anilha desde `desde` (AAAA-MM-DD), para os treinos do imacros.
    static func enviarTreinos(desde: String, para web: WKWebView) async {
        let formato = DateFormatter()
        formato.calendar = Calendar(identifier: .gregorian)
        formato.locale = Locale(identifier: "en_US_POSIX")
        formato.timeZone = .current
        formato.dateFormat = "yyyy-MM-dd"
        let inicio = formato.date(from: desde) ?? Date.now.addingTimeInterval(-30 * 86_400)

        var lista: [[String: Any]] = CrunningEntrada.corridas(desde: inicio).map { c in
            var item: [String: Any] = ["externalId": "crunning:\(c.codigo)", "date": formato.string(from: c.inicio),
                                       "type": c.titulo, "durationMin": c.minutos]
            if let km = c.km { item["distanceKm"] = (km * 100).rounded() / 100 }
            if let fc = c.fcMedia { item["avgHr"] = fc }
            return item
        }
        if await AnilhaEntrada.logado() {
            lista += await AnilhaEntrada.treinosFeitos(desde: desde).map { t in
                ["externalId": "anilha:\(t.id)", "date": t.dia, "type": "Musculação", "durationMin": t.minutos, "note": t.titulo]
            }
        }
        guard let dados = try? JSONSerialization.data(withJSONObject: lista),
              let json = String(data: dados, encoding: .utf8) else { return }
        _ = try? await web.evaluateJavaScript("window.imacrosReceiveWorkouts && window.imacrosReceiveWorkouts(\(json))")
    }

    /// A chave da Anthropic do CRUNNING para o chat do imacros (só a página do próprio site recebe).
    static func enviarChave(para web: WKWebView) async {
        let chave = CrunningEntrada.chaveAnthropic
        let json: String
        if let chave, let dados = try? JSONSerialization.data(withJSONObject: [chave]),
           let lista = String(data: dados, encoding: .utf8) {
            json = String(lista.dropFirst().dropLast())   // ["…"] → "…", com o escape certo
        } else { json = "null" }
        _ = try? await web.evaluateJavaScript("window.imacrosReceiveKey && window.imacrosReceiveKey(\(json))")
    }

    static func usarPeso(_ kg: Double) {
        CrunningEntrada.usarPeso(kg)
    }

    // MARK: CRUNNING ↔ Anilha

    private static let chaveConexao = "cai.crunningAnilhaAutomatico"
    private static var tentando = false

    /// Uma vez só: com a conta do Anilha logada e o CRUNNING ainda sem token, gera o token pela conta
    /// e entrega ao CRUNNING. Se depois você desconectar no CRUNNING, o C.A.I. não liga de novo.
    static func conectarCrunningAoAnilha() async {
        guard !tentando, !UserDefaults.standard.bool(forKey: chaveConexao), !CrunningEntrada.conectadoAoAnilha else { return }
        tentando = true
        defer { tentando = false }
        guard await AnilhaEntrada.logado(), let token = await AnilhaEntrada.gerarTokenCrunning() else { return }
        if CrunningEntrada.conectarAoAnilha(token: token) {
            UserDefaults.standard.set(true, forKey: chaveConexao)
        }
    }
}
