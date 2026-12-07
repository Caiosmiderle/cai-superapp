import ActivityKit
import AnilhaKit
import CrunningKit
import Observation
import SwiftUI
import UIKit

/// Os três apps do C.A.I.
enum AppCAI: String, CaseIterable, Identifiable {
    case crunning, anilha, imacros

    var id: String { rawValue }

    var nome: String {
        switch self {
        case .crunning: "CRUNNING"
        case .anilha: "Anilha"
        case .imacros: "imacros"
        }
    }

    var logo: String {
        switch self {
        case .crunning: "LogoCrunning"
        case .anilha: "LogoAnilha"
        case .imacros: "LogoImacros"
        }
    }

    @MainActor var cor: Color {
        switch self {
        case .crunning: CrunningEntrada.cor
        case .anilha: AnilhaEntrada.cor
        case .imacros: ImacrosWeb.cor
        }
    }
}

/// Qual app está na tela. Guardado entre aberturas; atalhos do ícone e links mudam por aqui.
@MainActor
@Observable
final class Selecao {
    static let compartilhada = Selecao()

    private static let chave = "cai.appAtual"

    var atual: AppCAI {
        didSet { UserDefaults.standard.set(atual.rawValue, forKey: Self.chave) }
    }

    private init() {
        atual = UserDefaults.standard.string(forKey: Self.chave).flatMap(AppCAI.init) ?? .crunning
        // Abriu no meio de uma corrida ou de um treino (ou por um toque na Live Activity): vai para ele.
        if CrunningEntrada.correndo { atual = .crunning }
        else if AnilhaEntrada.temTreinoAoVivo { atual = .anilha }
    }

    @discardableResult
    func abrir(atalho: String) -> Bool {
        guard atalho.hasPrefix("cai."), let app = AppCAI(rawValue: String(atalho.dropFirst(4))) else { return false }
        atual = app
        return true
    }
}

struct CascoView: View {
    @State private var selecao = Selecao.compartilhada
    @Environment(\.scenePhase) private var fase

    /// Corrida ou treino em andamento: o seletor some para não trocar de app sem querer.
    private var emAtividade: Bool {
        CrunningEntrada.correndo || AnilhaEntrada.treinando
    }

    var body: some View {
        // Só o app escolhido fica montado: cada um aplica o próprio tema (claro/escuro) à janela.
        // O estado que importa vive fora das telas (corrida, treino, dados) e a página do imacros
        // é guardada (ImacrosWeb), então trocar não perde nada além da posição de navegação.
        // O seletor fica numa faixa própria, acima do app (não por cima): as telas do CRUNNING e do
        // Anilha moram em TabView/NavigationStack, que não respeitam um safeAreaInset de fora, e o
        // topo delas ficava escondido atrás do seletor. Embaixo da faixa vai o fundo do próprio app.
        VStack(spacing: 0) {
            if !emAtividade {
                Seletor(atual: $selecao.atual)
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            Group {
                switch selecao.atual {
                case .crunning: CrunningTela()
                case .anilha: AnilhaTela()
                case .imacros: ImacrosTela()
                }
            }
            .frame(maxHeight: .infinity)
        }
        .background { FundoDoApp(app: selecao.atual) }
        .tint(selecao.atual.cor)
        .animation(.snappy(duration: 0.25), value: emAtividade)
        .onOpenURL { abrir($0) }
        .task {
            await Pontes.conectarCrunningAoAnilha()
            await PainelWidgets.atualizar()
        }
        .onChange(of: fase) { _, fase in
            if fase == .active, CrunningEntrada.correndo { selecao.atual = .crunning }
            // Saindo do app (ou voltando a ele): os widgets mostram o que acabou de mudar.
            if fase == .background || fase == .active { Task { await PainelWidgets.atualizar() } }
            // Correndo em segundo plano, a página do imacros sai da memória: o iOS fecha primeiro
            // o app que mais gasta, e ele levaria a corrida junto. Os dados ficam no aparelho.
            if fase == .background, CrunningEntrada.correndo, selecao.atual != .imacros { ImacrosWeb.compartilhada.liberar() }
        }
    }

    private func abrir(_ url: URL) {
        switch url.scheme {
        case "cai":
            if let app = url.host().flatMap(AppCAI.init) { selecao.atual = app }
        case "anilha" where selecao.atual != .anilha:
            // O link é do Anilha, que não está montado: troca e entrega de novo para ele tratar.
            selecao.atual = .anilha
            Task {
                try? await Task.sleep(for: .milliseconds(400))
                await UIApplication.shared.open(url)
            }
        default:
            break
        }
    }
}

/// O fundo do app escolhido, de ponta a ponta (passa atrás da barra de status e do seletor).
private struct FundoDoApp: View {
    let app: AppCAI
    var body: some View {
        switch app {
        case .crunning: CrunningFundo()
        case .anilha: AnilhaFundo()
        case .imacros: Color(uiColor: .systemBackground).ignoresSafeArea()
        }
    }
}

/// O seletor de cima: só os três logos numa cápsula de vidro pequena, o escolhido em destaque.
struct Seletor: View {
    @Binding var atual: AppCAI
    @Namespace private var marca

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppCAI.allCases) { app in
                let escolhido = app == atual
                Button {
                    guard !escolhido else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.snappy(duration: 0.25)) { atual = app }
                } label: {
                    Image(app.logo)
                        .resizable()
                        .frame(width: 24, height: 24)
                        .clipShape(.rect(cornerRadius: 6))
                        .opacity(escolhido ? 1 : 0.55)
                        .saturation(escolhido ? 1 : 0.4)
                        .frame(width: 46, height: 32)
                        .background {
                            if escolhido {
                                Capsule()
                                    .fill(app.cor.opacity(0.22))
                                    .overlay(Capsule().strokeBorder(app.cor.opacity(0.6), lineWidth: 1))
                                    .matchedGeometryEffect(id: "escolhido", in: marca)
                            }
                        }
                        .contentShape(.capsule)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(app.nome)
                .accessibilityAddTraits(escolhido ? .isSelected : [])
            }
        }
        .padding(3)
        .glassEffect(.regular, in: .capsule)
        .padding(.top, 2)
        .padding(.bottom, 4)
        .frame(maxWidth: .infinity)
    }
}
