# Auditoria do C.A.I. e dos três apps — 06/12/2026

Pedido do Caio depois do primeiro uso do C.A.I. (vídeo de 06/12, 19:59):
1. o treino do Anilha no iPhone tem menos opções que o do PWA;
2. o imacros precisa ter mais cara de app;
3. recursos do iOS que ajudem os três;
4. os apps conversarem dentro do C.A.I. sem chave colada de um no outro;
5. o Anilha continua online para os amigos e precisa seguir bom e seguro.

## 0. Visto no vídeo (C.A.I.)

| Achado | Correção |
|---|---|
| No Anilha, o conteúdo rola por cima da faixa do relógio, acima do seletor, sem desfoque ("Treinar outra ficha" aparece sob a hora). | Fundo de vidro contínuo atrás da barra de status e do seletor, ou desfoque de borda de rolagem. |
| imacros sem perfil ("Defina seu perfil", peso "—"). | Restaurar o backup do Safari (Configurações > Restaurar de arquivo). Se o perfil nunca existiu, preencher uma vez. |
| Seletor, troca entre os três, temas claro e escuro de cada um e dados do CRUNNING preservados. | OK. |

## 1. Anilha: treino no iPhone x PWA

Comparação das ações da tela de treino (`src/screens/Session.tsx` x `ios/App/Telas/ExecucaoTreino.swift` e `TreinoView.swift`):

| Ação | PWA | iPhone |
|---|---|---|
| Trocar exercício | sim, com motivo (aparelho ocupado, sem equipamento, dor, preferência) que entra nas próximas sugestões | sim, sem motivo |
| Pular / voltar exercício | sim, pular com motivo | sim, sem motivo |
| Deixar para o fim / fazer agora | sim | sim |
| Mais uma série / uma a menos | sim | sim |
| **Adicionar exercício no meio do treino** | sim | **não** |
| **Treino em branco (começar do zero)** | sim (Treino livre) | **não** |
| **Digitar séries** ("6kg 15 15 15 pesado") | sim | **não** |
| **Marcar dor** (onde dói, articulação; muda a sugestão) | sim | **não** |
| **Notas** (série, exercício, treino) | sim | **não** |
| **Ver histórico do exercício** durante o treino | sim | **não** |
| Editar série (tipo aquecimento/trabalho, esforço, nota) | completo | parcial (sem tipo e nota) |
| Modo foco | sim | sim |
| Bi-set | sim | conferir na execução |

**"Desfazer"**: os dois têm "Voltar exercício" (desfaz o pular). Falta confirmar com o Caio qual desfazer ele sentiu falta: série marcada como feita por engano, troca de exercício ou ajuste do dia.

Caminho: as regras já existem no TypeScript (`ops.ts` e o motor que o iPhone roda no JavaScriptCore). O trabalho é de tela e de paridade, no repo do Anilha (branch, handoff e revisão do Codex, como pede o AGENTS.md). Vale para o app do Anilha sozinho e para o C.A.I.

## 2. imacros com cara de app (dentro do C.A.I.)

O que dá cara de site hoje: a barra de abas do próprio site (branca, sem vidro), a troca seca de página, nenhuma vibração e voltar só pelo botão.

| Melhoria | Como |
|---|---|
| **Barra de abas nativa** (vidro do iOS 26, como a do CRUNNING e a do Anilha) | SwiftUI `TabView` no casco; cada aba manda a rota ao site pela ponte; dentro do app o site esconde a barra dele. O conteúdo não muda. |
| Voltar deslizando da borda | `allowsBackForwardNavigationGestures` (o histórico do site já usa pushState). |
| Vibração nos toques importantes (comi, série, salvar) | Mensagem `haptic` na ponte (o Safari não vibra no iPhone). |
| Transição entre páginas | View Transitions do WebKit no site, só dentro do app. |
| Abrir sem piscar | Fundo da WebView com a cor do tema do site (claro e escuro). |

## 3. Conversa entre os apps (sem chave)

No C.A.I. os três rodam no mesmo processo; o casco faz a ponte por adaptador, sem um app depender do outro.

| Integração | Ganho |
|---|---|
| **Corridas do CRUNNING e treinos do Anilha entram sozinhos nos "treinos" do imacros** (a tabela `workouts` dele já tem data, duração, kcal, FC e distância). | Gasto real e meta do dia certos sem digitar nada. |
| **Peso único**: a pesagem do imacros vira o peso do CRUNNING (energia, TCX) e o do corpo do Anilha. | Um lugar só para pesar. |
| **CRUNNING ↔ Anilha sem token**: o C.A.I. gera o token pela conta já logada no Anilha e entrega ao CRUNNING (mesmo contrato v1 que já funciona em produção). | Conexão automática. |
| **Uma chave da Anthropic só**: a do CRUNNING (Keychain) serve ao chat do imacros pela ponte. | Sem colar de novo; sai do armazenamento do site. |
| Coaches com contexto cruzado (opcional, ligado por você): o nutricionista sabe do longão de amanhã; o coach de corrida sabe do déficit. | Conselhos que enxergam os três. Os dados vão à Anthropic pela sua chave. |

## 4. Recursos do iOS (conta gratuita)

| Recurso | Para quê |
|---|---|
| **Atalhos e Siri** (App Intents) | "Começar corrida livre", "Começar o treino de hoje", "Registrar água", "Quanto falta de proteína?". |
| **Botão de Ação do iPhone 15 Pro** | Um toque físico para começar a corrida ou o treino. |
| **Controles do Centro de Controle e da tela bloqueada** (iOS 18+) | Iniciar corrida e treino sem abrir o app. |
| Live Activities com botões | CRUNNING: pausar e retomar. imacros: "Comi" na próxima refeição. O Anilha já tem "Série feita". |
| Widgets na tela inicial, na tela bloqueada e no StandBy | kcal e proteína do dia, treino de hoje, km da semana. Precisam de App Group: testar antes se o Sideloadly aceita na conta gratuita. |
| HealthKit | Fora: decisão do Caio de 11/11/2026. |

## 5. Anilha online (amigos)

- Segurança: RLS ligado em todas as tabelas. As 61 funções que o Supabase marca como "executáveis por conta logada" são as RPCs do app. As 16 de administração passam por `require_admin()` ou pela tabela `admins`, conferido no banco em 06/12.
- Avisos menores: `pg_net` no schema `public`; políticas de leitura duplicadas (dono e amigo) em `exercises`, `runs`, `sessions`, `session_items` e `sets`, que custam desempenho; 4 chaves estrangeiras sem índice. A "proteção de senha vazada" não se aplica, porque o login é só por código.
- Pendências que continuam: revisão jurídica (advogado) e as revisões do Codex marcadas como PENDENTE no handoff.

## Ordem sugerida

1. Correções do vídeo no C.A.I. (rápidas).
2. Treino do Anilha no iPhone igual ao do PWA (a maior dor no uso).
3. imacros com abas nativas, voltar deslizando e vibração.
4. Pontes: treinos e peso no imacros, CRUNNING ↔ Anilha sem token, chave única.
5. Atalhos, Siri, Botão de Ação e Controles.
6. Teste de App Group no Sideloadly; se passar, widgets.
