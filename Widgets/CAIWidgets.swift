import SwiftUI
import WidgetKit

/// Extensão única do C.A.I.: as Live Activities do CRUNNING e do Anilha (código dos submódulos,
/// sem mudança) e os widgets "Hoje" e "Semana" (WidgetsCAI.swift). A "Próxima refeição" do imacros
/// saiu em 07/12/2026.
@main
struct CAIWidgets: WidgetBundle {
    /// O init do bundle do CRUNNING acerta o idioma dos textos da corrida.
    private let crunning = CrunningWidgets()
    private let anilha = AnilhaWidgets()

    var body: some Widget {
        crunning.body
        anilha.body
        HojeWidget()
        SemanaWidget()
    }
}
