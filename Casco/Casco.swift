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
        Group {
            switch selecao.atual {
            case .crunning: CrunningTela()
            case .anilha: AnilhaTela()
            case .imacros: ImacrosTela()
            }
        }
        .tint(selecao.atual.cor)
        .safeAreaInset(edge: .top, spacing: 0) {
            if !emAtividade {
                Seletor(atual: $selecao.atual)
            }
        }
        .animation(.snappy(duration: 0.25), value: emAtividade)
        .onOpenURL { abrir($0) }
        .task { await Pontes.conectarCrunningAoAnilha() }
        .onChange(of: fase) { _, fase in
            if fase == .active, CrunningEntrada.correndo { selecao.atual = .crunning }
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

/// O seletor de cima: três cápsulas num vidro, a escolhida com a cor do app.
struct Seletor: View {
    @Binding var atual: AppCAI
    @Namespace private var marca

    var body: some View {
        HStack(spacing: 4) {
            ForEach(AppCAI.allCases) { app in
                let escolhido = app == atual
                Button {
                    guard !escolhido else { return }
                    UIImpactFeedbackGenerator(style: .light).impactOccurred()
                    withAnimation(.snappy(duration: 0.25)) { atual = app }
                } label: {
                    HStack(spacing: 6) {
                        Image(app.logo)
                            .resizable()
                            .frame(width: 20, height: 20)
                            .clipShape(.rect(cornerRadius: 5))
                        Text(app.nome)
                            .font(.subheadline.weight(escolhido ? .semibold : .regular))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(escolhido ? Color.primary : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .background {
                        if escolhido {
                            Capsule()
                                .fill(app.cor.opacity(0.22))
                                .overlay(Capsule().strokeBorder(app.cor.opacity(0.55), lineWidth: 1))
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
        .padding(4)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 16)
        .padding(.top, 2)
        .padding(.bottom, 6)
        // Faixa de vidro do topo da tela até o seletor, sumindo embaixo: o conteúdo que rola por
        // trás (lista do Anilha, página do imacros) não aparece cru sob o relógio.
        .background(alignment: .top) {
            Rectangle()
                .fill(.ultraThinMaterial)
                .mask {
                    LinearGradient(stops: [.init(color: .black, location: 0), .init(color: .black, location: 0.65),
                                           .init(color: .clear, location: 1)],
                                   startPoint: .top, endPoint: .bottom)
                }
                .ignoresSafeArea(edges: .top)
                .allowsHitTesting(false)
        }
    }
}
