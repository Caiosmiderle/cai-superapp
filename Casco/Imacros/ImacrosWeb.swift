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

        let web = WKWebView(frame: .zero, configuration: config)
        web.navigationDelegate = self
        web.uiDelegate = self
        web.allowsBackForwardNavigationGestures = false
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

    func recarregar() {
        aoFalhar?(nil)
        webView?.load(URLRequest(url: Self.endereco))
    }

    /// Solta a página (memória). Na próxima vez ela abre de novo, com os dados no aparelho.
    func liberar() {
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

/// A página do imacros na tela, com aviso e "Tentar de novo" se a primeira abertura falhar.
struct ImacrosTela: View {
    @State private var erro: String?

    var body: some View {
        ImacrosPagina(erro: $erro)
            .ignoresSafeArea(.container, edges: .bottom)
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
