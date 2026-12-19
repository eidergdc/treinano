# Treinano — Flutter

App de acompanhamento de treino de academia, reescrito em Flutter a partir
do PWA React/Capacitor que fica na pasta acima.

Usa **o mesmo projeto Firebase** (`treinano`), as mesmas coleções e o mesmo
histórico. Você entra com a conta que já tinha e todos os seus exercícios,
cargas e treinos estão lá.

---

## Rodando

```bash
cd treinano_app
flutter pub get
flutter run
```

iOS roda direto (a configuração do Firebase para iOS já está no projeto).
Android precisa de um passo rápido — veja abaixo.

### Android

Configurado em 19/12/2026. O app está registrado no projeto Firebase
`treinano` com o pacote `com.treinano.app`
(`1:805170449396:android:9798fbcbbe43420be2c7a1`), o `google-services.json`
está em `android/app/` e o plugin do Gradle está ativo.

> O projeto tem um segundo app Android registrado, com o pacote
> `com.eidergdc.treinano`. É um registro antigo, de nenhum app que exista
> hoje — o iOS, o Capacitor e o Flutter usam `com.treinano.app`. Ele aparece
> no `google-services.json` porque o Firebase exporta todos os clientes; o
> plugin do Gradle escolhe pelo `applicationId`, então não atrapalha.

**Assinatura.** A keystore de upload fica **fora do repositório**, em
`~/.keystores/treinano-upload.jks`, e as credenciais em
`android/key.properties`, que o git ignora. Os dois precisam de backup: sem
a keystore não dá para publicar atualização nenhuma.

Num clone sem o `key.properties`, o build de release cai na chave de debug
para que `flutter run --release` continue funcionando. Um pacote assim não
serve para a Play Store.

```bash
flutter build appbundle --release   # .aab para a Play Store
flutter build apk --release         # .apk para instalar direto
```

**Serviço em primeiro plano.** Durante o treino o app roda um serviço em
primeiro plano (`WorkoutService`), com uma notificação permanente e
silenciosa. Ele não conta o tempo: existe para o Android não congelar o
processo quando a tela apaga. Com o processo vivo, os avisos de troca de
fase saem no segundo certo, disparados pelo timer; sem ele, sobrariam os
alarmes agendados no sistema, que são inexatos e podem atrasar minutos no
Doze.

O tipo declarado é `specialUse`. O tipo `health`, que seria o óbvio para um
app de treino, exige `BODY_SENSORS`, `ACTIVITY_RECOGNITION` ou outra
permissão de sensor, e este app não lê sensor nenhum.

> ⚠️ **Na Play Console**, em *Política → Conteúdo do app*, é obrigatório
> declarar o tipo de serviço em primeiro plano e justificar o uso. O texto
> da justificativa está no `AndroidManifest.xml`, na propriedade
> `PROPERTY_SPECIAL_USE_FGS_SUBTYPE`. O Google revisa essa justificativa;
> sem ela o envio é recusado.

Como o serviço é `exported="false"`, só o próprio app consegue iniciá-lo —
nem o adb. Por isso o teste dele roda no aparelho:

```bash
flutter test integration_test/workout_service_test.dart -d <emulador>
```

### Gerar os projetos nativos

Você disse que gera os builds. Os comandos são:

```bash
flutter build ipa          # iOS, para o App Store Connect
flutter build appbundle    # Android, para o Google Play
open ios/Runner.xcworkspace
```

O bundle identifier já está como `com.treinano.app` nos dois lados, igual ao
app Capacitor — então certificados e perfis existentes continuam servindo.

---

## Como o app funciona

A regra central é a **progressão por repetição**:

| Nível | Esquema | O que acontece ao completar 10 treinos |
|-------|---------|----------------------------------------|
| 0     | 3x8     | sobe para 3x10                          |
| 1     | 3x10    | sobe para 3x12                          |
| 2     | 3x12    | aumenta a carga e volta para 3x8        |

O contador só avança para exercícios com **todas** as séries marcadas no
treino. Ao fechar os 10, aparece um modal perguntando se você quer manter a
evolução automática, trocar por mais carga, ou definir um valor seu.

Durante o treino o app controla dois descansos independentes — entre séries
(padrão 45s) e entre exercícios (padrão 90s, disparado quando você marca a
última série de um exercício) — configuráveis no Perfil.

### Telas

- **Início** — mensagem do dia, botão de iniciar treino, estatísticas,
  último treino, sugestões inteligentes, desafios, exercícios recentes e os
  de maior progresso.
- **Exercícios** — lista com busca e filtro por grupo muscular; criar,
  editar e remover; foto e vídeo do YouTube.
- **Treinar** — cronômetro, grade de séries, descanso, reordenar exercícios,
  resumo antes de salvar.
- **Progresso** — visão geral, evolução de carga por exercício, calendário
  mensal e relatório semanal.
- **Perfil** — dados pessoais, tempos de descanso, estatísticas e histórico.
- **Conquistas** — 22 conquistas e 5 desafios, calculados a partir do seu
  histórico real.
- **Configurações** — tema, cor de destaque, tamanho da fonte, som,
  vibração, notificações e manter a tela ligada.

---

## Banco de dados

Nada mudou na estrutura. São as mesmas quatro coleções:

| Coleção           | Conteúdo                                                   |
|-------------------|------------------------------------------------------------|
| `profiles`        | nome, foto, dados físicos, metas, tempos de descanso        |
| `exercises`       | definição do exercício: nome, grupo, descrição, foto, vídeo |
| `user_exercises`  | progresso: carga, séries, reps, nível, contador de treinos  |
| `workout_history` | treinos salvos, com as séries de cada exercício             |

### Sobre os nomes de campo

Os documentos antigos estão inconsistentes: `createCustomExercise` gravava
`current_weight` / `progress_level` / `completed_workouts`, mas
`updateExerciseProgress` lia `currentWeight` / `progressLevel` /
`completedWorkouts`. Era o que fazia um exercício recém-criado **perder o
peso inicial** no primeiro treino concluído.

O Flutter lê as duas grafias e sempre grava em `camelCase`, removendo a
chave antiga na mesma operação. Então os documentos vão se normalizando
sozinhos conforme você usa o app — sem migração e sem risco de perder nada.
Isso vale para cargas, níveis, contadores, unidade de peso e também para
`imageUrl` / `videoUrl` (que o React gravava numa grafia e lia na outra, por
isso imagem e vídeo nunca apareciam).

### Regras de segurança

O repositório antigo não tinha nenhum arquivo de regras, então não dá para
saber o que está publicado hoje. Há um `firestore.rules` pronto aqui, com o
mínimo correto: cada pessoa só lê e escreve os próprios dados.

```bash
firebase deploy --only firestore:rules
```

**Confira as regras atuais no console antes de publicar** — se o banco
estiver em modo de teste, isso fecha o acesso na hora (que é o objetivo, mas
vale saber).

O `firestore.indexes.json` é opcional: só vale a pena quando o histórico
ficar grande e você quiser ordenação e paginação no servidor
(`WorkoutRepository.watchHistoryPaged`).

---

## O que mudou em relação ao app React

Além da reescrita, estes defeitos do original foram corrigidos:

| # | Problema no React | Como está agora |
|---|-------------------|-----------------|
| 1 | Campos `snake_case` vs `camelCase` zeravam a carga do exercício no primeiro treino | Leitura tolerante, escrita canônica |
| 2 | Imagem e vídeo nunca apareciam (`imageUrl` gravado, `image_url` lido) | Lê as duas grafias |
| 3 | `ReferenceError` em `updateExerciseProgress` (variável `userId` fora de escopo) | Código reescrito |
| 4 | Conquistas apontavam para o Supabase e usavam `user.id` em vez de `user.uid` — a tela nunca carregava | Calculadas a partir do histórico no Firestore |
| 5 | `initialize()` marcava `initialized` antes do primeiro callback do Auth; `ProtectedRoute` registrava um segundo listener | O router espera o primeiro evento do stream |
| 6 | `reorderExercises` não existia na store — arrastar não fazia nada | Implementado |
| 7 | Editar nome/categoria/imagem do exercício dizia "sucesso" e não salvava (stub com `TODO`) | Grava de verdade |
| 8 | Timer de descanso congelava com o app em segundo plano | Cronômetro por relógio de parede + notificação local agendada no sistema |
| 9 | `fetchUserExercises` fazia 1+N leituras em série | Busca em lotes de 30 (`whereIn`) |
| 10 | Treino e progresso salvos em N+1 escritas soltas — falha no meio deixava estado parcial | Uma escrita atômica (`WriteBatch`) |
| 11 | Histórico inteiro carregado sempre | Consulta preparada para paginação; lista com "ver mais" |
| 12 | `signOut` fazia `localStorage.clear()` e apagava tema e preferências | Logout não mexe nas preferências |
| 13 | Sequência zerava à meia-noite se você não tivesse treinado ainda naquele dia | Continua valendo até o fim do dia seguinte |
| 14 | `+2.5` de carga fixo, com a UI dizendo "kg" mesmo em lbs | 2,5 em kg / 5 em lbs, coerente em todo lugar |
| 15 | Só o primeiro exercício que fechava 10 treinos mostrava o modal | Um modal por exercício |
| 16 | Treino em andamento se perdia ao fechar o app | Retomado automaticamente (descartado após 12h) |
| 17 | Os `.mp3` de alerta não eram áudio — eram texto com uma data URI base64 dentro | Bipes reais em `.wav`, nas frequências que o React sintetizava |
| 18 | O `icon-512.png` não era PNG — era SVG com extensão errada | Ícones gerados para iOS (15 tamanhos, sem alpha) e Android (5 densidades) |

Código morto que não foi portado, por não fazer nada no app original:
`CreateExercise.jsx` (não estava roteado e apontava para o Supabase),
`Navbar.jsx`, `Sidebar.jsx`, `authStore.js`, `supabase.js`,
`SupersetManager` (só dava `console.log`), `WorkoutNotes` e os templates
customizados (que nunca eram persistidos). Os cinco templates padrão de
treino continuam, dentro do seletor de grupos.

---

## Correções feitas já em uso (TestFlight)

Problemas que só apareceram ao rodar o app no aparelho:

| Sintoma | Causa | Correção |
|---|---|---|
| Nenhum som nos alertas | Os arquivos de áudio eram texto, não som | Bipes `.wav` gerados; sessão de áudio em `playback`, que toca no silencioso |
| Nenhuma notificação | `requestPermission()` só era chamado pelo botão das Configurações, então o iOS nunca pedia permissão e `scheduleRestAlerts` saía no primeiro `if` | Permissão pedida ao iniciar o treino; botão "Testar notificação" nas Configurações |
| "Pequeno" igual a "Médio" | `textScaler.clamp(min: 0.875, …)` não aplica escala, só limita — com o sistema em 1.0, nada mudava | Escala do app multiplica a do sistema; degraus de ±15% |
| A 3ª série caía para a linha de baixo | A largura calculada batia exatamente no espaço disponível (folga zero) e o arredondamento a empurrava | `LayoutBuilder` com a largura real, arredondada para baixo |
| O aumento de peso "não registrava" | O modal vinha com "Aumentar repetições" pré-selecionado, e aquela opção gravava a carga **anterior** — desfazendo o aumento que acabara de ser salvo | Padrão agora é "Manter a evolução aplicada"; nenhuma opção reduz a carga |
| Modal de progressão às vezes não abria | O rodapé que o exibia é desmontado quando o treino acaba, invalidando `context`/`mounted` | Router, messenger e contexto do Navigator capturados antes de finalizar |
| A música do usuário ficava baixa o treino inteiro | A sessão de áudio pedia `duckOthers` (iOS) e `gainTransientMayDuck` (Android). Os dois abaixam o áudio dos outros apps enquanto a sessão está ativa — e ela fica ativa com o app em primeiro plano, não só durante o bipe. Sair do app devolvia o volume | Só `mixWithOthers`, sem duck: o bipe divide o áudio em vez de tomar conta dele. Volume dos alertas subiu para compensar |
| "Começar caminhando" voltava para "correndo" ao salvar | Três furos no mesmo caminho: o botão Salvar do editor montava o resultado só com os tempos, `UserExercise.fromMap` não lia `startsWithRun`, e `updateCardioPlan` não o gravava | Os três fechados, com teste de widget no Salvar e de leitura/escrita no Firestore |
| Editar uma corrida pela tela de detalhe não salvava os tempos | A tela abria o formulário com os valores padrão e, ao salvar, chamava só `updateTrainingData` (carga/séries), que a corrida não usa | A tela passa o plano atual e grava por `updateCardioPlan` |
| Depois de uma hora o cronômetro seguia somando minutos: `61:01`, `70:00` | `Fmt.timer` só dividia por 60, sem casa de hora — era o `formatTimer` do React portado como estava | Acima de 60 minutos vira `1:01:01`. Rótulos de duração ganharam `Fmt.minutes` (`1h10` no lugar de `70 min`) |

---

## Publicação na App Store

Preparação em `docs/APP_STORE_CONNECT.md`: textos da ficha, respostas do
questionário de privacidade, classificação etária e notas para a revisão.

Dois itens do código existem por exigência da Apple:

- **Exclusão de conta** (diretriz 5.1.1(v)) — todo app que deixa criar conta
  tem de deixar apagá-la de dentro do app. Fica no Perfil, pede a senha para
  reautenticar (o Firebase recusa `delete()` sem login recente) e remove
  histórico, exercícios personalizados, perfil e imagens antes de apagar a
  conta do Auth. Essa ordem importa: com a conta já apagada, o que sobrasse
  no Firestore ficaria órfão e sem ninguém com permissão de apagar.
- **`ITSAppUsesNonExemptEncryption = false`** no `Info.plist` — o app só usa
  HTTPS, que é isento. Sem a chave, a App Store Connect pergunta a cada
  envio de build e trava a submissão até ser respondida.
- **`TARGETED_DEVICE_FAMILY = "1"`** — só iPhone. O layout é de celular e
  travado em retrato; sair também para iPad faria a Apple revisar o app num
  iPad, onde ele fica esticado. Para incluir o iPad depois, voltar as três
  configurações para `"1,2"` junto com um layout para telas largas.

O **SDK do Flutter** precisa ser o do canal `stable` (3.47.x, Dart 3.13+).
Em versões anteriores o projeto não compila: `SliverReorderableList` ainda
usava `onReorder` no lugar de `onReorderItem`.

## Corrida e caminhada

Além da musculação, o app registra **corrida em intervalos**. Ao criar um
exercício, escolha o tipo **Corrida**.

Você define três coisas: quanto tempo correndo, quanto caminhando, e a
**duração total** da sessão. O app alterna as fases até fechar esse tempo,
avisando a cada troca — com som, vibração e notificação, então funciona com
o celular no bolso e a tela apagada.

Você escolhe **por qual fase o ciclo começa** — correndo (padrão) ou
caminhando.

### Aquecimento

Antes dos intervalos cabe um **aquecimento**, configurável em duração e em
tipo (caminhando, que é o padrão, ou correndo). Ele sai **de dentro** da
duração total, não por cima dela: 5 minutos de aquecimento numa sessão de 30
minutos deixam 25 de intervalos, e o treino termina na mesma hora.

```
5min caminhando  │  3min correndo · 2min caminhando · 3min · 2min …
   aquecimento   │            25min de intervalos
└──────────────────── 30 minutos ────────────────────┘
```

O aquecimento não conta como volta, não é tocado pela evolução e tem cor
própria no cronômetro, para não ser confundido de relance com a caminhada de
recuperação. O editor não deixa o aquecimento engolir a sessão: ele sempre
preserva pelo menos um ciclo de treino depois dele, e encurtar a duração
total reduz o aquecimento junto, se preciso.

Os avisos vêm em dois tempos: um **aos 10 segundos** do fim da fase, para
dar tempo de se preparar, e outro **na troca**. Ambos tocam, vibram e
disparam notificação. O fim do aquecimento avisa também — inclusive quando a
fase seguinte é do mesmo tipo (aquecer andando e começar os intervalos
andando), caso em que o aplicativo ainda marca a transição.

A evolução segue a mesma regra dos pesos: **a cada 10 sessões completas, 30
segundos migram da caminhada para a corrida**. A duração total não muda; o
que cresce é a fração dela que você passa correndo.

| Evolução | Correndo | Caminhando | Total |
|---|---|---|---|
| início | 3min | 2min | 30 min |
| 10 sessões | 3min30 | 1min30 | 30 min |
| 20 sessões | 4min | 1min | 30 min |
| 30 sessões | 4min30 | 30s | 30 min |
| 40 sessões | 5min | — | **30 min contínuos** |

Só conta para a evolução a sessão cumprida até o fim (com 30s de tolerância).
Parar na metade fica registrado no histórico como parcial, mas não avança o
contador.

O cronômetro é derivado do relógio, não de um contador: pausar, bloquear a
tela ou sair do app não causa atraso — ao voltar, a fase é recalculada.

## Estrutura

```
lib/
├── main.dart                  # inicialização (Firebase, prefs, notificações)
├── app.dart                   # MaterialApp, tema, locale pt-BR
├── firebase_options.dart      # configuração do projeto "treinano"
├── core/
│   ├── theme/                 # paleta e tema (claro/escuro, cor de destaque)
│   ├── router/                # rotas e guarda de autenticação
│   ├── utils/                 # formatação de tempo, data e peso
│   └── widgets/               # cartões, barras de progresso, avisos
├── data/
│   ├── models/                # Exercise, UserExercise, Workout, UserProfile
│   └── repositories/          # acesso ao Firestore, Auth e Storage
├── providers/                 # providers do Riverpod
├── services/                  # notificações, som/vibração, preferências
└── features/
    ├── auth/  dashboard/  exercises/  workout/
    ├── analytics/  achievements/  profile/  settings/
    ├── stats/                 # cálculos de sequência, volume, semana
    └── shell/                 # navegação inferior
```

Estado com **Riverpod**, navegação com **go_router**. As regras de negócio
(progressão, sequência, sugestões, conquistas) são funções puras, separadas
da UI — é o que os testes cobrem.

## Testes

```bash
flutter test
```

40 testes sobre a parte que mais importa: leitura tolerante dos documentos
antigos, a regra de progressão dos 10 treinos, cálculo de sequência e
agregações, e a formatação de datas e tempos.
