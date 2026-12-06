import Combine
import Observation
import SwiftUI
import UIKit
import WebKit

/// O imacros dentro do C.A.I.: o próprio site do GitHub Pages numa WKWebView. Cada push no
/// macros-app chega ao iPhone sem IPA novo (o aviso "Nova versão" do site continua valendo) e o
/// service worker deixa tudo funcionando offline. Os dados ficam no armazenamento da WebView,
/// com um backup por dia em Arquivos (ImacrosPonte).
@MainActor
final class ImacrosWeb: NSObject {
    static let compartilhada = ImacrosWeb()

    static let endereco = URL(string: "https://caiosmiderle.github.io/macros-app/")!
    static let dominio = "caiosmiderle.github.io"

    /// --c-accent do imacros.
    static let cor = Color(red: 0x0E / 255, green: 0x7C / 255, blue: 0x5F / 255)

    private(set) var webView: WKWebView?
    private let ponte = ImacrosPonte()
    var aoFalhar: ((String?) -> Void)?

    /// A mesma página volta ao trocar de app: só é criada na primeira vez.
    func pagina() -> WKWebView {
        if let webView { return webView }
        let config = WKWebViewConfiguration()
        // Domínio do app (WKAppBoundDomains): liga o service worker e limita a navegação ao site.
        config.limitsNavigationsToAppBoundDomains = true
        config.websiteDataStore = .default()
        config.allowsInlineMediaPlayback = true   // vídeo da câmera no leitor de código de barras
        config.userContentController.add(ponte, name: "imacros")
        // Avisa o site, antes de ele carregar, que a barra de abas é nativa (ele esconde a dele).
        config.userContentController.addUserScript(WKUserScript(source: "window.__caiTabBar = true;",
                                                                injectionTime: .atDocumentStart, forMainFrameOnly: true))

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        // Voltar deslizando da borda: o site navega por #rota, que entra no histórico da página.
        web.allowsBackForwardNavigationGestures = true
        web.scrollView.contentInsetAdjustmentBehavior = .never   // o site usa env(safe-area-inset-*)
        web.isOpaque = false
        web.backgroundColor = .systemBackground
        #if DEBUG
        web.isInspectable = true
        #endif
        web.load(URLRequest(url: Self.endereco))
        webView = web
        return web
    }

    /// Troca de tela pela barra nativa (NativeBridge.tsx expõe `imacrosNavigate`).
    func ir(_ rota: String) {
        guard let webView, rota.hasPrefix("/"), !rota.contains("'"), !rota.contains("\\") else { return }
        webView.evaluateJavaScript("window.imacrosNavigate && window.imacrosNavigate('\(rota)')")
    }

    func recarregar() {
        aoFalhar?(nil)
        webView?.load(URLRequest(url: Self.endereco))
    }

    /// Solta a página (memória). Na próxima vez ela abre de novo, com os dados no aparelho.
    func liberar() {
        AbasImacros.compartilhada.rota = nil
        AbasImacros.compartilhada.barra = true
        webView?.configuration.userContentController.removeScriptMessageHandler(forName: "imacros")
        webView?.removeFromSuperview()
        webView = nil
    }
}

extension ImacrosWeb: WKNavigationDelegate {
    func webView(_ webView: WKWebView, decidePolicyFor action: WKNavigationAction) async -> WKNavigationActionPolicy {
        guard let url = action.request.url else { return .cancel }
        if url.host() == Self.dominio || url.scheme == "about" || url.scheme == "blob" || url.scheme == "data" {
            return .allow
        }
        // Links de fora (Console da Anthropic, Open Food Facts...) abrem no Safari.
        if url.scheme == "https" || url.scheme == "http" || url.scheme == "mailto" {
            await UIApplication.shared.open(url)
        }
        return .cancel
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        aoFalhar?(error.localizedDescription)
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        aoFalhar?(error.localizedDescription)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        aoFalhar?(nil)
    }

    /// O iOS matou o processo da página (memória): abre de novo.
    func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
        webView.reload()
    }
}

extension ImacrosWeb: WKUIDelegate {
    /// Câmera só para o próprio site (leitor de código de barras).
    func webView(_ webView: WKWebView, decideMediaCapturePermissionsFor origin: WKSecurityOrigin,
                 initiatedBy frame: WKFrameInfo, type: WKMediaCaptureType) async -> WKPermissionDecision {
        origin.host == Self.dominio ? .grant : .deny
    }

    func webView(_ webView: WKWebView, runJavaScriptAlertPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async {
        await withCheckedContinuation { (fim: CheckedContinuation<Void, Never>) in
            let alerta = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alerta.addAction(UIAlertAction(title: "OK", style: .default) { _ in fim.resume() })
            guard Topo.apresentar(alerta) else { fim.resume(); return }
        }
    }

    func webView(_ webView: WKWebView, runJavaScriptConfirmPanelWithMessage message: String,
                 initiatedByFrame frame: WKFrameInfo) async -> Bool {
        await withCheckedContinuation { (fim: CheckedContinuation<Bool, Never>) in
            let alerta = UIAlertController(title: nil, message: message, preferredStyle: .alert)
            alerta.addAction(UIAlertAction(title: "Cancelar", style: .cancel) { _ in fim.resume(returning: false) })
            alerta.addAction(UIAlertAction(title: "OK", style: .default) { _ in fim.resume(returning: true) })
            guard Topo.apresentar(alerta) else { fim.resume(returning: false); return }
        }
    }
}

/// O controlador do topo, para alertas e a folha de compartilhar.
@MainActor
enum Topo {
    @discardableResult
    static func apresentar(_ controlador: UIViewController) -> Bool {
        let cena = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive } ?? UIApplication.shared.connectedScenes.first as? UIWindowScene
        guard var topo = cena?.keyWindow?.rootViewController else { return false }
        while let proximo = topo.presentedViewController { topo = proximo }
        if let pop = controlador.popoverPresentationController {
            pop.sourceView = topo.view
            pop.sourceRect = CGRect(x: topo.view.bounds.midX, y: topo.view.bounds.midY, width: 0, height: 0)
        }
        topo.present(controlador, animated: true)
        return true
    }
}

/// O que a barra de abas nativa precisa saber do site: a tela atual e se alguma sheet está aberta.
@MainActor
@Observable
final class AbasImacros {
    static let compartilhada = AbasImacros()
    /// nil até o site dizer a rota: um site antigo, sem a ponte da barra, continua com a barra dele.
    var rota: String?
    var barra = true
}

/// A página do imacros na tela, com aviso e "Tentar de novo" se a primeira abertura falhar.
struct ImacrosTela: View {
    @State private var erro: String?
    @State private var abas = AbasImacros.compartilhada
    @State private var teclado = false

    var body: some View {
        ZStack(alignment: .bottom) {
            ImacrosPagina(erro: $erro)
                .ignoresSafeArea(.container, edges: .bottom)
            if let rota = abas.rota, abas.barra, !teclado, erro == nil {
                BarraImacros(rota: rota)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.snappy(duration: 0.22), value: abas.barra && !teclado)
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in teclado = true }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in teclado = false }
        .overlay {
            if let erro {
                ContentUnavailableView {
                    Label("Não deu para abrir o imacros", systemImage: "wifi.exclamationmark")
                } description: {
                    Text("Na primeira vez ele precisa de internet; depois funciona offline.\n\(erro)")
                } actions: {
                    Button("Tentar de novo") { ImacrosWeb.compartilhada.recarregar() }
                        .buttonStyle(.borderedProminent)
                }
                .background(.background)
            }
        }
    }
}

private struct ImacrosPagina: UIViewRepresentable {
    @Binding var erro: String?

    func makeUIView(context: Context) -> UIView {
        let caixa = UIView()
        caixa.backgroundColor = .systemBackground
        let web = ImacrosWeb.compartilhada.pagina()
        web.removeFromSuperview()
        web.frame = caixa.bounds
        web.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        caixa.addSubview(web)
        // Falha na abertura da página (sem internet na primeira vez); com o service worker, offline abre do cache.
        ImacrosWeb.compartilhada.aoFalhar = { texto in erro = texto }
        return caixa
    }

    func updateUIView(_ uiView: UIView, context: Context) {}
}

/// A barra de abas do imacros em vidro, como as do CRUNNING e do Anilha. As seis abas do site.
struct BarraImacros: View {
    let rota: String

    private struct Aba: Sendable {
        let rota: String, nome: String, icone: String
        var tambem: [String] = []
    }
    private static let abas = [
        Aba(rota: "/", nome: "Hoje", icone: "house"),
        Aba(rota: "/plano", nome: "Plano", icone: "list.clipboard"),
        Aba(rota: "/marmitas", nome: "Marmitas", icone: "takeoutbag.and.cup.and.straw"),
        Aba(rota: "/chat", nome: "Chat", icone: "bubble.left.and.bubble.right"),
        Aba(rota: "/progresso", nome: "Progresso", icone: "chart.line.uptrend.xyaxis"),
        Aba(rota: "/perfil", nome: "Perfil", icone: "person.crop.circle", tambem: ["/config"]),
    ]

    private func ativa(_ aba: Aba) -> Bool {
        aba.rota == "/" ? rota == "/" || rota.isEmpty
            : rota.hasPrefix(aba.rota) || aba.tambem.contains { rota.hasPrefix($0) }
    }

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Self.abas, id: \.rota) { aba in
                let marcada = ativa(aba)
                Button {
                    UISelectionFeedbackGenerator().selectionChanged()
                    ImacrosWeb.compartilhada.ir(aba.rota)
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: aba.icone)
                            .symbolVariant(marcada ? .fill : .none)
                            .font(.system(size: 18, weight: marcada ? .semibold : .regular))
                            .frame(height: 24)
                        Text(aba.nome)
                            .font(.system(size: 10, weight: marcada ? .semibold : .medium))
                            .lineLimit(1).minimumScaleFactor(0.75)
                    }
                    .foregroundStyle(marcada ? ImacrosWeb.cor : Color.secondary)
                    .frame(maxWidth: .infinity, minHeight: 50)
                    .contentShape(.rect)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(aba.nome)
                .accessibilityAddTraits(marcada ? .isSelected : [])
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .glassEffect(.regular, in: .capsule)
        .padding(.horizontal, 12)
        .padding(.bottom, 2)
    }
}
