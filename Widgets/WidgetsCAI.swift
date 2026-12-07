import SwiftUI
import UIKit
import WidgetKit

// Widgets do C.A.I.: "Hoje" (o planejado do dia nos três apps) e "Semana" (corridas e treinos de
// segunda a domingo), na tela inicial e na bloqueada. Leem o ResumoWidget que o app grava.

private enum CorCAI {
    static let crunning = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0x8B / 255, green: 0xE1 / 255, blue: 0x05 / 255, alpha: 1)
        : UIColor(red: 0x3D / 255, green: 0x73 / 255, blue: 0x00 / 255, alpha: 1) })
    static let anilha = Color(red: 0x00 / 255, green: 0x99 / 255, blue: 0xFF / 255)
    static let imacros = Color(UIColor { $0.userInterfaceStyle == .dark
        ? UIColor(red: 0x3F / 255, green: 0xC4 / 255, blue: 0x9A / 255, alpha: 1)
        : UIColor(red: 0x0E / 255, green: 0x7C / 255, blue: 0x5F / 255, alpha: 1) })
}

struct EntradaCAI: TimelineEntry {
    let date: Date
    let resumo: ResumoWidget?
}

/// Uma entrada agora e outra logo depois da meia-noite (o "Hoje" vira o dia seguinte e pede para
/// abrir o app). O resto muda quando o app grava e recarrega os widgets.
struct ProvedorCAI: TimelineProvider {
    func placeholder(in context: Context) -> EntradaCAI { EntradaCAI(date: .now, resumo: .exemplo) }

    func getSnapshot(in context: Context, completion: @escaping (EntradaCAI) -> Void) {
        completion(EntradaCAI(date: .now, resumo: ResumoWidget.ler() ?? (context.isPreview ? .exemplo : nil)))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<EntradaCAI>) -> Void) {
        let agora = Date.now
        let resumo = ResumoWidget.ler()
        let amanha = Calendar.current.date(byAdding: .day, value: 1, to: Calendar.current.startOfDay(for: agora))
            .map { $0.addingTimeInterval(30) } ?? agora.addingTimeInterval(3600)
        completion(Timeline(entries: [EntradaCAI(date: agora, resumo: resumo), EntradaCAI(date: amanha, resumo: resumo)],
                            policy: .after(amanha)))
    }
}

// MARK: - Hoje

struct HojeWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ResumoWidget.tipoHoje, provider: ProvedorCAI()) { entrada in
            HojeWidgetView(entrada: entrada)
        }
        .configurationDisplayName("Hoje")
        .description("O planejado do dia: corrida, ficha do Anilha e próxima refeição.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular, .accessoryInline])
    }
}

/// Uma linha do dia: de qual app, o texto e se já foi feito.
private struct ItemHoje: Identifiable {
    let id: String
    let icone: String
    let cor: Color
    let texto: String
    let feito: Bool
    let url: URL?
}

private func itensDeHoje(_ entrada: EntradaCAI) -> [ItemHoje]? {
    let hoje = ResumoWidget.dia(entrada.date)
    guard let resumo = entrada.resumo, let dia = resumo.semana.first(where: { $0.data == hoje }) else { return nil }
    var itens: [ItemHoje] = []
    if dia.km >= 0.05 {
        itens.append(ItemHoje(id: "corrida", icone: "figure.run", cor: CorCAI.crunning,
                              texto: "Corrida feita · \(km(dia.km))", feito: true, url: URL(string: "cai://crunning")))
    } else if let nome = dia.corrida, !dia.corridaResolvida {
        let distancia = dia.corridaKm.map { " · \(km($0))" } ?? ""
        itens.append(ItemHoje(id: "corrida", icone: "figure.run", cor: CorCAI.crunning,
                              texto: nome + distancia, feito: false, url: URL(string: "cai://crunning")))
    }
    if let feita = dia.forcaFeita {
        itens.append(ItemHoje(id: "forca", icone: "dumbbell.fill", cor: CorCAI.anilha, texto: feita, feito: true, url: URL(string: "cai://anilha")))
    } else if let planejada = dia.forcaPlanejada {
        itens.append(ItemHoje(id: "forca", icone: "dumbbell.fill", cor: CorCAI.anilha, texto: planejada, feito: false, url: URL(string: "cai://anilha")))
    }
    for (i, cardio) in dia.cardio.enumerated() {
        itens.append(ItemHoje(id: "cardio\(i)", icone: "heart.fill", cor: CorCAI.anilha, texto: cardio, feito: true, url: URL(string: "cai://anilha")))
    }
    if let comida = resumo.comida, comida.dia == hoje {
        let texto: String
        if let proxima = comida.proxima { texto = comida.horario.map { "\(proxima) às \($0)" } ?? proxima }
        else { texto = "Refeições do dia feitas" }
        itens.append(ItemHoje(id: "comida", icone: "fork.knife", cor: CorCAI.imacros, texto: texto,
                              feito: comida.proxima == nil, url: URL(string: "cai://imacros")))
    }
    return itens
}

/// Sem resumo: diz por onde os dados deveriam chegar, para saber o que a instalação permitiu.
private var semDados: String {
    switch CofreWidget.via {
    case "grupo": "Abra o C.A.I. para atualizar."
    case "chaveiro": "Abra o C.A.I. para atualizar (sem App Group)."
    default: "Esta instalação não deixa o widget ler o C.A.I."
    }
}
private var semDadosCurto: String { CofreWidget.via == "nenhuma" ? "Widget sem acesso" : "Abra o C.A.I." }

private func km(_ valor: Double) -> String {
    "\(valor.formatted(.number.precision(.fractionLength(valor < 10 ? 1 : 0)).locale(Locale(identifier: "pt_BR")))) km"
}

struct HojeWidgetView: View {
    let entrada: EntradaCAI
    @Environment(\.widgetFamily) private var familia

    var body: some View {
        let itens = itensDeHoje(entrada)
        Group {
            switch familia {
            case .accessoryInline:
                if let itens, let primeiro = itens.first(where: { !$0.feito }) ?? itens.first {
                    Label(primeiro.texto, systemImage: primeiro.icone)
                } else {
                    Text(itens == nil ? semDadosCurto : "Dia livre")
                }
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    if let itens {
                        if itens.isEmpty { Text("Dia livre").font(.headline) }
                        ForEach(itens.prefix(3)) { item in
                            Label(item.texto, systemImage: item.feito ? "checkmark" : item.icone)
                                .font(.caption).lineLimit(1)
                        }
                    } else { Text(semDados).font(.caption) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            default:
                VStack(alignment: .leading, spacing: familia == .systemSmall ? 6 : 8) {
                    HStack {
                        Text("Hoje").font(.headline)
                        Spacer()
                        Text(entrada.date, format: .dateTime.weekday(.abbreviated).day().locale(Locale(identifier: "pt_BR")))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                    if let itens {
                        if itens.isEmpty {
                            Text("Nada planejado. Dia livre.").font(.subheadline).foregroundStyle(.secondary)
                        }
                        ForEach(itens.prefix(familia == .systemSmall ? 3 : 4)) { item in
                            linha(item)
                        }
                    } else {
                        Text(semDados).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .containerBackground(for: .widget) { Color(UIColor.systemBackground) }
        .widgetURL(URL(string: "cai://\(itensDeHoje(entrada)?.first { !$0.feito }?.url?.host() ?? "crunning")"))
    }

    @ViewBuilder private func linha(_ item: ItemHoje) -> some View {
        let conteudo = HStack(alignment: .firstTextBaseline, spacing: 6) {
            Image(systemName: item.icone).foregroundStyle(item.cor).frame(width: 18)
            Text(item.texto)
                .font(familia == .systemSmall ? .caption : .subheadline)
                .lineLimit(familia == .systemSmall ? 2 : 1)
                .strikethrough(false)
                .foregroundStyle(item.feito ? .secondary : .primary)
            if item.feito { Image(systemName: "checkmark").font(.caption2.bold()).foregroundStyle(item.cor) }
        }
        if familia == .systemMedium, let url = item.url { Link(destination: url) { conteudo } } else { conteudo }
    }
}

// MARK: - Semana

struct SemanaWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: ResumoWidget.tipoSemana, provider: ProvedorCAI()) { entrada in
            SemanaWidgetView(entrada: entrada)
        }
        .configurationDisplayName("Semana")
        .description("Corridas do CRUNNING e treinos do Anilha de segunda a domingo.")
        .supportedFamilies([.systemSmall, .systemMedium, .accessoryRectangular])
    }
}

struct SemanaWidgetView: View {
    let entrada: EntradaCAI
    @Environment(\.widgetFamily) private var familia
    private static let letras = ["S", "T", "Q", "Q", "S", "S", "D"]

    var body: some View {
        let hoje = ResumoWidget.dia(entrada.date)
        let semana = entrada.resumo.flatMap { r in r.semana.contains { $0.data == hoje } ? r.semana : nil }
        let kmFeitos = semana?.reduce(0) { $0 + $1.km } ?? 0
        let treinos = semana?.filter { $0.forcaFeita != nil }.count ?? 0
        let porFazer = semana?.filter { $0.forcaFeita == nil && $0.forcaPlanejada != nil && $0.data >= hoje }.count ?? 0
        Group {
            switch familia {
            case .accessoryRectangular:
                VStack(alignment: .leading, spacing: 1) {
                    Text("Semana").font(.headline)
                    if semana != nil {
                        Label(km(kmFeitos), systemImage: "figure.run").font(.caption)
                        Label("\(treinos) \(treinos == 1 ? "treino" : "treinos")\(porFazer > 0 ? ", \(porFazer) por fazer" : "")",
                              systemImage: "dumbbell.fill").font(.caption)
                    } else { Text(semDados).font(.caption) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            case .systemSmall:
                VStack(alignment: .leading, spacing: 6) {
                    Text("Semana").font(.headline)
                    if semana != nil {
                        Text(km(kmFeitos)).font(.title.bold()).foregroundStyle(CorCAI.crunning).minimumScaleFactor(0.6)
                        Label("\(treinos) \(treinos == 1 ? "treino" : "treinos")", systemImage: "dumbbell.fill")
                            .font(.subheadline).foregroundStyle(CorCAI.anilha)
                        if porFazer > 0 { Text("\(porFazer) por fazer").font(.caption).foregroundStyle(.secondary) }
                    } else { Text(semDados).font(.caption).foregroundStyle(.secondary) }
                    Spacer(minLength: 0)
                }
            default:
                VStack(alignment: .leading, spacing: 8) {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Semana").font(.headline)
                        Spacer()
                        if semana != nil {
                            Text("\(km(kmFeitos)) · \(treinos) \(treinos == 1 ? "treino" : "treinos")")
                                .font(.caption).foregroundStyle(.secondary)
                        }
                    }
                    if let semana {
                        let maximo = max(1, semana.map { max($0.km, $0.corridaKm ?? 0) }.max() ?? 1)
                        HStack(alignment: .bottom, spacing: 4) {
                            ForEach(Array(semana.enumerated()), id: \.offset) { i, dia in
                                coluna(dia, letra: Self.letras[i], hoje: dia.data == hoje, maximo: maximo)
                            }
                        }
                    } else {
                        Text(semDados).font(.subheadline).foregroundStyle(.secondary)
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .containerBackground(for: .widget) { Color(UIColor.systemBackground) }
        .widgetURL(URL(string: "cai://crunning"))
    }

    /// Uma coluna: barra dos km (feitos por cima dos planejados), o treino de força e a letra do dia.
    private func coluna(_ dia: ResumoWidget.Dia, letra: String, hoje: Bool, maximo: Double) -> some View {
        let altura: CGFloat = 40
        return VStack(spacing: 4) {
            ZStack(alignment: .bottom) {
                Capsule().fill(Color.primary.opacity(0.06)).frame(width: 12, height: altura)
                if let plano = dia.corridaKm, plano > 0 {
                    Capsule().fill(CorCAI.crunning.opacity(0.25)).frame(width: 12, height: max(5, altura * plano / maximo))
                }
                if dia.km > 0 {
                    Capsule().fill(CorCAI.crunning).frame(width: 12, height: max(5, altura * min(1, dia.km / maximo)))
                }
            }
            Group {
                if dia.forcaFeita != nil {
                    Image(systemName: "dumbbell.fill").foregroundStyle(CorCAI.anilha)
                } else if dia.forcaPlanejada != nil {
                    Image(systemName: "dumbbell").foregroundStyle(.secondary)
                } else if !dia.cardio.isEmpty {
                    Image(systemName: "heart.fill").foregroundStyle(CorCAI.anilha)
                } else {
                    Text("–").foregroundStyle(.tertiary)
                }
            }
            .font(.caption2).frame(height: 12)
            Text(letra).font(.caption2.weight(hoje ? .bold : .regular))
                .foregroundStyle(hoje ? CorCAI.crunning : .secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 3)
        .background(hoje ? CorCAI.crunning.opacity(0.1) : .clear, in: RoundedRectangle(cornerRadius: 8))
    }
}

// MARK: - Exemplo (galeria de widgets; dados fictícios)

extension ResumoWidget {
    static var exemplo: ResumoWidget {
        let hoje = dia(.now)
        var c = Calendar(identifier: .gregorian)
        c.firstWeekday = 2
        let inicio = c.dateInterval(of: .weekOfYear, for: .now)?.start ?? .now
        let dias = (0..<7).map { i -> Dia in
            let data = dia(c.date(byAdding: .day, value: i, to: inicio) ?? inicio)
            let passado = data < hoje
            return Dia(data: data, km: passado && i % 2 == 0 ? 6 : 0, corrida: i % 2 == 0 ? "Rodagem leve" : nil,
                       corridaKm: i % 2 == 0 ? 6 : nil, corridaResolvida: passado,
                       forcaFeita: passado && i % 2 == 1 ? "Ficha A" : nil, forcaPlanejada: !passado && i % 2 == 1 ? "Ficha B" : nil,
                       cardio: [])
        }
        return ResumoWidget(hoje: hoje, semana: dias,
                            comida: Comida(dia: hoje, proxima: "Almoço", horario: "12:30", kcal: 600, kcalMeta: 2200,
                                           proteina: 40, proteinaMeta: 150))
    }
}
