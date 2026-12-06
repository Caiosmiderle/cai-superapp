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

    /// Verde do logo (o AccentColor do CRUNNING no escuro; no claro, o verde mais fechado).
    public static let cor = Color(UIColor { traco in
        traco.userInterfaceStyle == .dark
            ? UIColor(red: 0x8B / 255, green: 0xE1 / 255, blue: 0x05 / 255, alpha: 1)
            : UIColor(red: 0x3D / 255, green: 0x73 / 255, blue: 0x00 / 255, alpha: 1)
    })
}
