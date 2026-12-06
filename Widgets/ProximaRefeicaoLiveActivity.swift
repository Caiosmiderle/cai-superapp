import ActivityKit
import SwiftUI
import WidgetKit

/// Cores do imacros (src/styles/theme.css do macros-app).
private enum CorImacros {
    static let acento = Color(red: 0x0E / 255, green: 0x7C / 255, blue: 0x5F / 255)
    static let acentoClaro = Color(red: 0x3F / 255, green: 0xC4 / 255, blue: 0x9A / 255)
    static let fundo = Color(red: 0xF6 / 255, green: 0xF8 / 255, blue: 0xF7 / 255)
    static let texto = Color(red: 0x0F / 255, green: 0x14 / 255, blue: 0x12 / 255)
}

/// Live Activity do imacros: a próxima refeição (contagem até o horário) e o que falta de kcal e
/// proteína. Passado o horário, o conteúdo fica "velho" e a tela troca a contagem por "Hora de comer".
struct ProximaRefeicaoLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: ProximaRefeicaoAtributos.self) { contexto in
            TelaBloqueadaRefeicao(estado: contexto.state, passou: contexto.isStale)
                .activityBackgroundTint(CorImacros.fundo)
                .activitySystemActionForegroundColor(CorImacros.acento)
                .widgetURL(URL(string: "cai://imacros"))
        } dynamicIsland: { contexto in
            let estado = contexto.state
            let passou = contexto.isStale || estado.horario <= .now
            return DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(estado.refeicao, systemImage: "fork.knife")
                        .font(.headline)
                        .foregroundStyle(CorImacros.acentoClaro)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Contagem(horario: estado.horario, passou: passou)
                        .font(.headline.monospacedDigit())
                        .foregroundStyle(.white)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Restantes(estado: estado, cor: CorImacros.acentoClaro, texto: .white)
                }
            } compactLeading: {
                Image(systemName: "fork.knife").foregroundStyle(CorImacros.acentoClaro)
            } compactTrailing: {
                Contagem(horario: estado.horario, passou: passou)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(CorImacros.acentoClaro)
                    .frame(maxWidth: 52)
            } minimal: {
                Image(systemName: "fork.knife").foregroundStyle(CorImacros.acentoClaro)
            }
            .widgetURL(URL(string: "cai://imacros"))
            .keylineTint(CorImacros.acentoClaro)
        }
    }
}

private struct TelaBloqueadaRefeicao: View {
    let estado: ProximaRefeicaoAtributos.ContentState
    let passou: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Próxima refeição")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(CorImacros.acento)
                    Text("\(estado.refeicao) · \(estado.horario, format: .dateTime.hour().minute())")
                        .font(.headline)
                        .foregroundStyle(CorImacros.texto)
                        .lineLimit(1)
                }
                Spacer()
                Contagem(horario: estado.horario, passou: passou || estado.horario <= .now)
                    .font(.title2.weight(.bold).monospacedDigit())
                    .foregroundStyle(CorImacros.acento)
                    .multilineTextAlignment(.trailing)
            }
            Restantes(estado: estado, cor: CorImacros.acento, texto: CorImacros.texto)
        }
        .padding(16)
    }
}

/// Contagem até o horário, ou "Hora de comer" quando passou.
private struct Contagem: View {
    let horario: Date
    let passou: Bool

    var body: some View {
        if passou {
            Text("Hora de comer")
        } else {
            Text(timerInterval: Date.now...horario, countsDown: true)
        }
    }
}

/// kcal e proteína que faltam (ou passaram) da meta do dia.
private struct Restantes: View {
    let estado: ProximaRefeicaoAtributos.ContentState
    let cor: Color
    let texto: Color

    var body: some View {
        HStack(spacing: 16) {
            item(nome: "kcal", comido: estado.kcalComido, meta: estado.kcalMeta, unidade: "")
            item(nome: "proteína", comido: estado.proteinaComida, meta: estado.proteinaMeta, unidade: " g")
        }
    }

    @ViewBuilder
    private func item(nome: String, comido: Int, meta: Int?, unidade: String) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let meta, meta > 0 {
                let falta = meta - comido
                Text(falta >= 0 ? "\(falta)\(unidade) \(nome) restantes" : "\(-falta)\(unidade) \(nome) acima")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(texto)
                ProgressView(value: Double(min(comido, meta)), total: Double(meta))
                    .tint(cor)
            } else {
                Text("\(comido)\(unidade) \(nome) hoje")
                    .font(.subheadline.weight(.semibold).monospacedDigit())
                    .foregroundStyle(texto)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
