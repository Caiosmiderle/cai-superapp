import Foundation
import Security

/// O que os widgets do C.A.I. mostram, gravado pelo app (Casco/PainelWidgets) num espaço que o
/// app e a extensão dividem (App Group). Sem o App Group (instalação que não aceitou), o app grava
/// no próprio espaço, a extensão não enxerga e os widgets pedem para abrir o C.A.I.
struct ResumoWidget: Codable, Equatable, Sendable {
    /// Dia (AAAA-MM-DD) em que o resumo foi montado: outro dia, o "Hoje" não vale mais.
    var hoje: String
    /// Segunda a domingo da semana de `hoje`.
    var semana: [Dia]
    /// Do imacros: a próxima refeição do plano e o dia até agora. Nil sem plano ou sem abrir o imacros hoje.
    var comida: Comida?

    struct Dia: Codable, Equatable, Sendable {
        var data: String
        /// CRUNNING: corrido neste dia e o treino do plano.
        var km: Double
        var corrida: String?
        var corridaKm: Double?
        var corridaResolvida: Bool
        /// Anilha: ficha feita ou planejada, e outros cardios.
        var forcaFeita: String?
        var forcaPlanejada: String?
        var cardio: [String]
    }

    struct Comida: Codable, Equatable, Sendable {
        var dia: String
        var proxima: String?
        var horario: String?
        var kcal: Int
        var kcalMeta: Int?
        var proteina: Int
        var proteinaMeta: Int?
    }

    var diaDeHoje: Dia? { semana.first { $0.data == hoje } }

    static let tipoHoje = "cai.hoje"
    static let tipoSemana = "cai.semana"

    static func ler() -> ResumoWidget? {
        guard let dados = CofreWidget.ler() else { return nil }
        return try? JSONDecoder().decode(ResumoWidget.self, from: dados)
    }

    /// Grava e diz se mudou (só então vale recarregar os widgets).
    @discardableResult
    func gravar() -> Bool {
        guard self != Self.ler(), let dados = try? JSONEncoder().encode(self) else { return false }
        return CofreWidget.gravar(dados)
    }

    /// AAAA-MM-DD no fuso do iPhone.
    static func dia(_ data: Date) -> String {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        let d = c.dateComponents([.year, .month, .day], from: data)
        return String(format: "%04d-%02d-%02d", d.year ?? 0, d.month ?? 0, d.day ?? 0)
    }
}

/// Onde o app deixa o resumo para a extensão ler. O Sideloadly assina com o perfil da conta
/// gratuita e pode registrar o App Group com outro nome (ou tirar): por isso o grupo vem do perfil
/// embutido (embedded.mobileprovision). Sem grupo, a segunda via é o Chaveiro compartilhado da
/// mesma conta ("TIME.*" no perfil), que o app e a extensão enxergam.
enum CofreWidget {
    static let grupoPadrao = "group.io.github.caiosmiderle.crunning"
    private static let arquivo = "resumo-widget.json"

    /// Do perfil embutido neste pacote (o app ou a extensão): os App Groups e o prefixo do time.
    private static let perfil: (grupos: [String], prefixo: String?) = {
        guard let url = Bundle.main.url(forResource: "embedded", withExtension: "mobileprovision"),
              let dados = try? Data(contentsOf: url),
              let inicio = dados.range(of: Data("<?xml".utf8)),
              let fim = dados.range(of: Data("</plist>".utf8), in: inicio.lowerBound..<dados.endIndex),
              let plist = try? PropertyListSerialization.propertyList(from: dados.subdata(in: inicio.lowerBound..<fim.upperBound), format: nil),
              let dic = plist as? [String: Any] else { return ([], nil) }
        let ent = dic["Entitlements"] as? [String: Any] ?? [:]
        let prefixo = (dic["ApplicationIdentifierPrefix"] as? [String])?.first
            ?? (ent["application-identifier"] as? String)?.split(separator: ".").first.map(String.init)
        return (ent["com.apple.security.application-groups"] as? [String] ?? [], prefixo)
    }()

    /// A pasta do App Group que esta instalação recebeu, se recebeu.
    static let pasta: URL? = {
        let fm = FileManager.default
        let doPerfil = perfil.grupos
        for grupo in [grupoPadrao] + doPerfil.filter({ $0 != grupoPadrao }) {
            if let url = fm.containerURL(forSecurityApplicationGroupIdentifier: grupo) { return url }
        }
        return nil
    }()

    /// Grupo do Chaveiro dividido entre app e extensão: TIME.io.github.caiosmiderle.cai.widget.
    private static let grupoChaveiro: String? = perfil.prefixo.map { "\($0).io.github.caiosmiderle.cai.widget" }

    /// Para a mensagem do widget: por onde os dados chegariam.
    static var via: String {
        if pasta != nil { return "grupo" }
        return grupoChaveiro == nil ? "nenhuma" : "chaveiro"
    }

    static func ler() -> Data? {
        if let pasta, let dados = try? Data(contentsOf: pasta.appendingPathComponent(arquivo)) { return dados }
        return lerChaveiro()
    }

    static func gravar(_ dados: Data) -> Bool {
        var ok = false
        if let pasta {
            ok = (try? dados.write(to: pasta.appendingPathComponent(arquivo), options: .atomic)) != nil
        }
        // Grava no Chaveiro também: se a extensão não tiver o grupo, lê por lá.
        return gravarChaveiro(dados) || ok
    }

    private static func consulta() -> [String: Any]? {
        guard let grupoChaveiro else { return nil }
        return [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "cai.widget",
                kSecAttrAccount as String: "resumo", kSecAttrAccessGroup as String: grupoChaveiro]
    }

    private static func lerChaveiro() -> Data? {
        guard var q = consulta() else { return nil }
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var saida: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &saida) == errSecSuccess else { return nil }
        return saida as? Data
    }

    private static func gravarChaveiro(_ dados: Data) -> Bool {
        guard let q = consulta() else { return false }
        let novos: [String: Any] = [kSecValueData as String: dados,
                                    kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock]
        let st = SecItemUpdate(q as CFDictionary, novos as CFDictionary)
        if st == errSecSuccess { return true }
        guard st == errSecItemNotFound else { return false }
        return SecItemAdd(q.merging(novos) { $1 } as CFDictionary, nil) == errSecSuccess
    }
}
