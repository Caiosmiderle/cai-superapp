import Foundation
import UIKit
import WebKit

/// Recebe as mensagens do site (src/native/bridge.ts no macros-app):
/// - `today`: resumo do dia para a Live Activity "Próxima refeição";
/// - `file`: arquivo exportado (o WKWebView não baixa blob), aberto na folha de compartilhar;
/// - `backup`: um por dia, guardado em Documentos/imacros-backups (app Arquivos > C.A.I.);
/// - `route` e `chrome`: a tela atual e se há sheet aberta, para a barra de abas nativa;
/// - `haptic`: vibração nos toques importantes;
/// - `requestWorkouts`, `weight`, `requestKey`: as pontes com o CRUNNING e o Anilha (Pontes).
@MainActor
final class ImacrosPonte: NSObject, WKScriptMessageHandler {
    private let atividade = AtividadeRefeicao()

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        // Só o próprio site fala com o app.
        guard message.frameInfo.securityOrigin.host == ImacrosWeb.dominio,
              let corpo = message.body as? [String: Any], let tipo = corpo["type"] as? String else { return }
        switch tipo {
        case "today":
            let ligada = corpo["liveActivity"] as? Bool ?? true
            atividade.atualizar(ligada ? Resumo(corpo["summary"]) : nil)
        case "file":
            guard let nome = corpo["filename"] as? String, let texto = corpo["text"] as? String else { return }
            compartilhar(nome: nome, texto: texto)
        case "backup":
            guard let nome = corpo["filename"] as? String, let texto = corpo["text"] as? String else { return }
            guardarBackup(nome: nome, texto: texto)
        case "route":
            guard let rota = corpo["path"] as? String, rota.count <= 200 else { return }
            AbasImacros.compartilhada.rota = rota
        case "chrome":
            AbasImacros.compartilhada.barra = corpo["tabBar"] as? Bool ?? true
        case "haptic":
            vibrar(corpo["style"] as? String)
        case "requestWorkouts":
            guard let web = message.webView, let desde = corpo["since"] as? String, desde.count == 10 else { return }
            Task { await Pontes.enviarTreinos(desde: desde, para: web) }
        case "weight":
            if let kg = corpo["weightKg"] as? Double { Pontes.usarPeso(kg) }
        case "requestKey":
            guard let web = message.webView else { return }
            Task { await Pontes.enviarChave(para: web) }
        default:
            break
        }
    }

    /// O Safari não vibra no iPhone; dentro do app o site pede por aqui.
    private func vibrar(_ estilo: String?) {
        switch estilo {
        case "success": UINotificationFeedbackGenerator().notificationOccurred(.success)
        case "warning": UINotificationFeedbackGenerator().notificationOccurred(.warning)
        case "selection": UISelectionFeedbackGenerator().selectionChanged()
        case "medium": UIImpactFeedbackGenerator(style: .medium).impactOccurred()
        default: UIImpactFeedbackGenerator(style: .light).impactOccurred()
        }
    }

    private func compartilhar(nome: String, texto: String) {
        let url = FileManager.default.temporaryDirectory.appending(path: Self.nomeSeguro(nome))
        do { try Data(texto.utf8).write(to: url, options: .atomic) } catch { return }
        Topo.apresentar(UIActivityViewController(activityItems: [url], applicationActivities: nil))
    }

    /// Guarda os últimos 14 backups: protege os dados se o iOS limpar o armazenamento da WebView.
    private func guardarBackup(nome: String, texto: String) {
        let pasta = URL.documentsDirectory.appending(path: "imacros-backups", directoryHint: .isDirectory)
        let fm = FileManager.default
        do {
            try fm.createDirectory(at: pasta, withIntermediateDirectories: true)
            try Data(texto.utf8).write(to: pasta.appending(path: Self.nomeSeguro(nome)), options: .atomic)
            let antigos = try fm.contentsOfDirectory(atPath: pasta.path()).filter { $0.hasSuffix(".json") }.sorted().dropLast(14)
            for velho in antigos { try? fm.removeItem(at: pasta.appending(path: velho)) }
        } catch {
            // Sem espaço ou pasta bloqueada: o site continua lembrando de exportar a cada 7 dias.
        }
    }

    private static func nomeSeguro(_ nome: String) -> String {
        let limpo = nome.filter { $0.isLetter || $0.isNumber || "-_.".contains($0) }
        return limpo.isEmpty ? "imacros.json" : String(limpo.prefix(80))
    }
}

/// O resumo de hoje como o site manda (TodaySummary em src/native/nextMeal.ts).
struct Resumo: Equatable {
    var dia: String
    var kcalComido: Int
    var kcalMeta: Int?
    var proteinaComida: Int
    var proteinaMeta: Int?
    var refeicao: String?
    var horario: String?

    init?(_ valor: Any?) {
        guard let d = valor as? [String: Any], let dia = d["date"] as? String else { return nil }
        self.dia = dia
        kcalComido = (d["kcalEaten"] as? NSNumber)?.intValue ?? 0
        kcalMeta = (d["kcalTarget"] as? NSNumber)?.intValue
        proteinaComida = (d["proteinEaten"] as? NSNumber)?.intValue ?? 0
        proteinaMeta = (d["proteinTarget"] as? NSNumber)?.intValue
        let proxima = d["next"] as? [String: Any]
        refeicao = proxima?["name"] as? String
        horario = proxima?["time"] as? String
    }

    /// Hoje no horário HH:MM da refeição.
    var data: Date? {
        guard let horario else { return nil }
        let partes = horario.split(separator: ":").compactMap { Int($0) }
        guard partes.count == 2 else { return nil }
        return Calendar.current.date(bySettingHour: partes[0], minute: partes[1], second: 0, of: .now)
    }
}
