import AnilhaKit
import AppIntents
import CrunningKit
import SwiftUI
import UIKit

@main
struct CAIApp: App {
    @UIApplicationDelegateAdaptor(CAIDelegate.self) var delegado

    var body: some Scene {
        WindowGroup {
            CascoView()
        }
    }
}

/// Roda em toda abertura do processo, inclusive em segundo plano, sem tela (o iOS reabre o app
/// para entregar localização no meio de uma corrida do CRUNNING).
@MainActor
final class CAIDelegate: NSObject, UIApplicationDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        CrunningEntrada.aoAbrir(application, opcoes: launchOptions)
        AtividadeRefeicao.encerrarTodas()
        return true
    }

    /// Em pé sempre; deitado só com a tela do treino do Anilha aberta (regra do próprio Anilha).
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        AnilhaEntrada.orientacoes
    }

    func application(
        _ application: UIApplication,
        configurationForConnecting connectingSceneSession: UISceneSession,
        options: UIScene.ConnectionOptions
    ) -> UISceneConfiguration {
        if let atalho = options.shortcutItem { Selecao.compartilhada.abrir(atalho: atalho.type) }
        let config = UISceneConfiguration(name: nil, sessionRole: connectingSceneSession.role)
        config.delegateClass = CAICenaDelegate.self
        return config
    }
}

/// Atalhos do ícone (segurar na tela inicial) com o app já aberto.
@MainActor
final class CAICenaDelegate: NSObject, UIWindowSceneDelegate {
    func windowScene(
        _ windowScene: UIWindowScene,
        performActionFor shortcutItem: UIApplicationShortcutItem,
        completionHandler: @escaping (Bool) -> Void
    ) {
        completionHandler(Selecao.compartilhada.abrir(atalho: shortcutItem.type))
    }
}

/// Botão "Série feita" da Live Activity do Anilha: o intent mora no módulo AnilhaKit.
struct CAIIntents: AppIntentsPackage {
    static var includedPackages: [any AppIntentsPackage.Type] { [AnilhaIntents.self] }
}
