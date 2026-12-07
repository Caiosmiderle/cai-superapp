import AnilhaKit
import AppIntents
import CrunningKit

// Botão de Ação do iPhone, Siri e app Atalhos. Escolha em Ajustes > Botão de Ação > Atalho > C.A.I.

/// Um botão só, que faz o que faz sentido na hora:
/// corrida aberta → começa, pausa ou retoma; treino do Anilha aberto → "Série feita" e o descanso
/// começa a contar; nada aberto → abre o CRUNNING e começa uma corrida livre.
struct BotaoDeAcaoIntent: AppIntent {
    static let title: LocalizedStringResource = "Botão do C.A.I."
    static var description: IntentDescription { IntentDescription("Corrida aberta: começa, pausa ou retoma. Treino do Anilha aberto: marca a série e começa o descanso. Nada aberto: começa uma corrida livre.") }
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        if CrunningEntrada.correndo, let feito = CrunningEntrada.alternarCorrida() {
            return .result(dialog: IntentDialog(stringLiteral: feito))
        }
        if await AnilhaEntrada.temTreinoAberto() {
            let marcou = await AnilhaEntrada.serieFeita()
            return .result(dialog: marcou ? "Série feita. Descanso contando." : "Abra o treino para anotar esta série.")
        }
        try await continueInForeground(alwaysConfirm: false)
        Selecao.compartilhada.atual = .crunning
        CrunningEntrada.comecarCorridaLivre()
        return .result(dialog: "Corrida livre iniciada")
    }
}

/// Só a corrida: começa uma livre, ou pausa e retoma a aberta.
struct CorridaIntent: AppIntent {
    static let title: LocalizedStringResource = "Iniciar ou pausar corrida"
    static var supportedModes: IntentModes { [.background, .foreground(.dynamic)] }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        if CrunningEntrada.correndo, let feito = CrunningEntrada.alternarCorrida() {
            return .result(dialog: IntentDialog(stringLiteral: feito))
        }
        try await continueInForeground(alwaysConfirm: false)
        Selecao.compartilhada.atual = .crunning
        CrunningEntrada.comecarCorridaLivre()
        return .result(dialog: "Corrida livre iniciada")
    }
}

/// Só o Anilha: marca a próxima série e começa o descanso.
struct SerieFeitaAgoraIntent: AppIntent {
    static let title: LocalizedStringResource = "Série feita"
    static var supportedModes: IntentModes { [.background] }

    @MainActor
    func perform() async throws -> some IntentResult & ProvidesDialog {
        guard await AnilhaEntrada.temTreinoAberto() else { return .result(dialog: "Nenhum treino do Anilha aberto.") }
        let marcou = await AnilhaEntrada.serieFeita()
        return .result(dialog: marcou ? "Série feita. Descanso contando." : "Abra o treino para anotar esta série.")
    }
}

struct CAIAtalhos: AppShortcutsProvider {
    static var appShortcuts: [AppShortcut] {
        AppShortcut(intent: BotaoDeAcaoIntent(), phrases: ["Botão do \(.applicationName)", "Próximo passo no \(.applicationName)"],
                    shortTitle: "Botão do C.A.I.", systemImageName: "button.programmable")
        AppShortcut(intent: CorridaIntent(), phrases: ["Correr com o \(.applicationName)", "Pausar a corrida no \(.applicationName)",
                                                       "Retomar a corrida no \(.applicationName)"],
                    shortTitle: "Corrida", systemImageName: "figure.run")
        AppShortcut(intent: SerieFeitaAgoraIntent(), phrases: ["Série feita no \(.applicationName)"],
                    shortTitle: "Série feita", systemImageName: "checkmark.circle")
    }
}
