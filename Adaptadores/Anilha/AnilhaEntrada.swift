import ActivityKit
import AppIntents
import SwiftUI

// Compilado dentro do módulo AnilhaKit (o app Anilha sem o @main): por isso enxerga os tipos
// internos. É a única porta do casco para o Anilha; o resto do app entra como está.

/// O Anilha inteiro (conta, abas, treino), como o app sozinho mostra.
public struct AnilhaTela: View {
    public init() {}

    public var body: some View {
        ContaRaiz()
    }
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

    /// --brand-500 do Harbor UI, o azul do Anilha.
    public static let cor = Color(red: 0x00 / 255, green: 0x99 / 255, blue: 0xFF / 255)
}

/// Leva o `SerieFeitaIntent` (botão da Live Activity) deste módulo para o app.
public struct AnilhaIntents: AppIntentsPackage {}
