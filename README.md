# C.A.I. Superapp

**C**RUNNING, **A**nilha e **i**macros num app só para iPhone. Um seletor em cima troca de app;
cada um fica com a identidade visual que já tem.

| App | Repositório | Como entra |
|---|---|---|
| CRUNNING | [Caiosmiderle/crunning](https://github.com/Caiosmiderle/crunning) | módulo `CrunningKit` (o app sem o `@main`) |
| Anilha | [Caiosmiderle/anilha](https://github.com/Caiosmiderle/anilha) (`ios/`) | módulo `AnilhaKit` (o app sem o `@main`) |
| imacros | [Caiosmiderle/macros-app](https://github.com/Caiosmiderle/macros-app) | o site do GitHub Pages numa WKWebView |

Os três vêm por **submódulo** em `apps/`, presos a um commit. Melhorou um app no repo dele?
Ele entra aqui sozinho: toda segunda o workflow **Atualizar os apps** puxa a `main` dos três e,
se mudou algo, compila um `.ipa` novo (aba Releases).

## O que é do casco

- `Casco/`: o `@main`, o seletor, atalhos do ícone, links (`cai://crunning|anilha|imacros`) e o imacros (WKWebView, ponte, Live Activity, backups).
- `Adaptadores/`: um arquivo por app, compilado dentro do módulo dele; é a única porta para o código de cada um.
- `Widgets/` + `Compartilhado/`: uma extensão só com as três Live Activities.
- `tools/montar-recursos.sh`: leva imagens e textos dos apps para o bundle principal.
- `tools/icone.py`: o ícone, com os três logos (um terço cada).

## Atualizar sem IPA novo

- **imacros**: sim. A página é o site no ar; cada push no `macros-app` chega na hora (o aviso
  "Nova versão disponível" do site continua valendo).
- **CRUNNING e Anilha**: não. São código Swift compilado, e toda mudança precisa de um `.ipa`
  novo. Na conta gratuita o Sideloadly já pede reinstalação a cada 7 dias: instale sempre o
  `.ipa` mais novo das Releases e tudo vem atualizado.

## Regras para não quebrar

- O `@main` de cada app fica num arquivo só dele (`CrunningMain.swift`, `CrunningWidgetsMain.swift`,
  `ios/App/AnilhaMain.swift`, `ios/Widgets/AnilhaWidgetsMain.swift`); o super app compila o resto.
- `SUPERAPP` é definida só aqui. Hoje ela só muda o banco do Anilha para `anilha.store`
  (o banco padrão do SwiftData é do CRUNNING).
- Recurso novo num app (imagem, JSON, catálogo de textos) precisa entrar em `project.yml` ou em
  `tools/montar-recursos.sh`, porque os módulos procuram tudo no `Bundle.main`.

Instalação e migração dos dados: [docs/INSTALAR.md](docs/INSTALAR.md).
