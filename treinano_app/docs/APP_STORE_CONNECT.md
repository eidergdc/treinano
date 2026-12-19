# Ficha da App Store Connect — Treinano 1.0.0 (12)

Tudo o que a Apple pede, pronto para copiar e colar. O que depende de você
está marcado com **[VOCÊ]**.

---

## 0. Antes de enviar

Resolvido: política de privacidade no ar, app só para iPhone,
conformidade de exportação declarada, exclusão de conta implementada,
conta de demonstração criada (credenciais em `docs/CONTA_DEMO.md`, que o
git ignora), cinco capturas de tela prontas em `screenshots/loja/`, e o
IPA 1.0.0 (12) assinado em `build/ios/ipa/Treinano.ipa`, já copiado para
o Organizer do Xcode. Tela de abertura escura com o logo, no lugar do
espaço reservado do Flutter.

O build 12 foi enviado pelo Organizer do Xcode em 18/12/2026. Falta só
preencher os campos abaixo e mandar para revisão.

---

## 1. Informações do app

| Campo | Valor |
|---|---|
| Nome | `Treinano` |
| Subtítulo (30 caracteres) | `Seu treino, medido e evoluído` |
| Categoria principal | Saúde e bem-estar |
| Categoria secundária | Esportes |
| Bundle ID | `com.treinano.app` |
| SKU | `treinano-ios-001` |
| Direitos autorais | `2026 Tropical Tech Solutions` |
| Idioma principal | Português (Brasil) |

## 2. Palavras-chave

100 caracteres, separadas por vírgula e **sem espaço** depois da vírgula
(espaço conta como caractere e desperdiça o limite):

```
treino,academia,musculacao,corrida,cardio,exercicio,ficha,carga,serie,intervalado,progressao
```

## 3. Texto promocional (170 caracteres)

Pode ser trocado sem enviar uma nova versão — use para novidades.

```
Agora com corrida em intervalos: defina quanto correr e quanto caminhar, com aquecimento e avisos sonoros, e evolua até correr a sessão inteira sem parar.
```

## 4. Descrição

```
O Treinano registra o seu treino e cuida da parte chata: lembrar quanto você levantou da última vez, quando aumentar a carga e quanto tempo falta de descanso.

TREINO DE FORÇA
• Monte a ficha com os exercícios que você realmente faz
• Marque cada série conforme termina, sem tirar o olho do aparelho
• O cronômetro de descanso dispara sozinho entre as séries e entre os exercícios
• A cada 10 treinos o app sugere o próximo degrau: mais repetições ou mais carga

CORRIDA EM INTERVALOS
• Defina quanto tempo correndo, quanto caminhando e a duração total
• Escolha por onde começar e configure um aquecimento, se quiser
• Avisos aos 10 segundos e na troca, com som, vibração e notificação — funciona com o celular no bolso e a tela apagada
• A cada 10 sessões, 30 segundos migram da caminhada para a corrida, até você correr tudo sem parar

ACOMPANHAMENTO
• Histórico completo, com volume, duração e sequência de dias
• Gráficos de evolução por exercício e por semana
• Conquistas e desafios semanais

FEITO PARA USAR NA ACADEMIA
• Os alertas tocam mesmo com o celular no silencioso
• O cronômetro continua certo se você sair do app ou a tela apagar
• A música que você está ouvindo não é interrompida nem abaixada
• Tema claro e escuro, cor de destaque e tamanho de fonte ajustáveis

SEUS DADOS
• Sincronizados na sua conta, disponíveis em qualquer aparelho
• Sem anúncios, sem rastreamento, sem venda de dados
• Você apaga a conta e tudo o que ela guarda de dentro do próprio app
```

## 5. URLs

| Campo | Valor |
|---|---|
| URL da política de privacidade | https://treinano.netlify.app/privacidade |
| URL de suporte | https://treinano.netlify.app |
| URL de marketing | deixar em branco |

A página vive no próprio projeto do site: `public/privacidade.html`, que o
Vite copia para `dist/` no build. O `netlify.toml` ganhou uma regra para
`/privacidade` **antes** do catch-all do SPA — sem ela, o `/*` mandaria a
rota para o `index.html` do aplicativo.

Contato da política: `contato@tropicaltech.solutions`. Use o mesmo endereço
no campo de contato da App Store Connect, para a Apple não achar que são
responsáveis diferentes.

## 6. Privacidade do app (o questionário)

Responda exatamente assim — isso é o que o código realmente faz:

**"Você ou seus parceiros coletam dados deste app?"** → **Sim**

Tipos de dados a marcar:

| Categoria | Tipo | Finalidade | Vinculado à identidade? | Usado para rastrear? |
|---|---|---|---|---|
| Informações de contato | E-mail | Funcionalidade do app | Sim | **Não** |
| Informações de contato | Nome | Funcionalidade do app | Sim | **Não** |
| Saúde e preparo físico | Preparo físico | Funcionalidade do app | Sim | **Não** |
| Conteúdo do usuário | Fotos | Funcionalidade do app | Sim | **Não** |
| Conteúdo do usuário | Outro conteúdo | Funcionalidade do app | Sim | **Não** |
| Identificadores | ID do usuário | Funcionalidade do app | Sim | **Não** |

Não marque: localização, contatos, histórico de navegação, dados de uso,
diagnósticos, informações financeiras, identificadores de publicidade.

Responda **Não** em "Rastreamento" para todos os itens. O app não tem
ferramenta de análise nem de publicidade, então **não** precisa pedir
permissão de rastreamento (ATT).

Onde o questionário perguntar sobre exclusão de dados: o app **permite**
excluir a conta de dentro dele.

## 7. Dispositivos — só iPhone

`TARGETED_DEVICE_FAMILY = "1"` nas três configurações (Debug, Release e
Profile), e a chave `UISupportedInterfaceOrientations~ipad` saiu do
`Info.plist` por não ter mais efeito. O binário compilado confirma:
`UIDeviceFamily = [1]`.

Com isso a App Store Connect **não pede capturas de iPad** e a revisão
acontece num iPhone. Na página do app, em Disponibilidade, o iPad aparece
como não suportado.

Para incluir o iPad numa versão futura, é voltar as três linhas para `"1,2"`
depois de ajustar o layout para telas largas — hoje ele é de celular, travado
em retrato, o que num iPad renderia rejeição por "experiência insuficiente".

## 8. Capturas de tela

Obrigatórias apenas no tamanho maior de iPhone; a Apple redimensiona para
os menores. Como o app é só para iPhone, não há capturas de iPad a fazer.

| Tamanho | Resolução | Quantidade |
|---|---|---|
| iPhone 6,9" | 1320 × 2868 ou 1290 × 2796 | 3 a 10 |

Prontas em `screenshots/loja/`, em 1320 × 2868. Suba **nesta ordem**:

| Ordem | Arquivo | Tela |
|---|---|---|
| 1 | `quadro-1.png` | Início — sequência e totais |
| 2 | `quadro-2.png` | Treino em andamento com descanso |
| 3 | `quadro-3.png` | Corrida em intervalos, no aquecimento |
| 4 | `quadro-4.png` | Lista de exercícios com a barra de evolução |
| 5 | `quadro-5.png` | Gráfico de volume por treino |

São cinco recortes de uma composição única de 6600 px: o fundo e as faixas
diagonais atravessam de um quadro ao outro, e os celulares alternam entre o
topo e a base. Fora de ordem, a continuidade se perde — é o único motivo
pelo qual a ordem importa.

As capturas de origem, sem tratamento, estão em `screenshots/cru/`. Para
refazer a composição: `screenshots/mosaico.html`, renderizado com o Chrome
em `--window-size=1320,2868`, um quadro por vez via `?q=0..4`.

## 9. Classificação etária

Responda **Nenhum/Não** em tudo. O resultado esperado é **4+**.

Atenção a duas perguntas que costumam confundir:
- "Conteúdo médico/de tratamento": **Não**. Registrar treino não é orientação médica.
- "Acesso irrestrito à web": **Não**. O app abre vídeos de exercício que você
  mesmo cadastra, não um navegador aberto.

## 10. Conformidade de exportação

Já resolvido no código: `ITSAppUsesNonExemptEncryption = false` está no
`Info.plist`. O app só usa HTTPS padrão, que é isento.

Com isso a App Store Connect para de perguntar isso a cada envio de build.

## 11. Notas para a revisão

Cole no campo "Notas" e **preencha a conta de teste**:

```
O app exige conta para funcionar, porque todo o histórico de treino é
sincronizado. Conta de demonstração já populada com exercícios e histórico:

E-mail: demo@tropicaltech.solutions
Senha:  (está em docs/CONTA_DEMO.md)

Observações:
- Idade, altura e peso são digitados pelo usuário no perfil. O app não usa
  HealthKit nem lê sensores.
- As notificações são locais, geradas pelo próprio aparelho, para avisar o
  fim do descanso entre séries e a troca entre correr e caminhar. Não há
  servidor de push.
- Exclusão de conta (diretriz 5.1.1(v)): aba Perfil, role até o fim,
  "Excluir minha conta", confirmando com a senha. Apaga histórico,
  exercícios, perfil e fotos.
- Câmera e fotos são usadas apenas quando o usuário escolhe uma imagem para
  um exercício ou para o perfil.
```

A conta já existe e está populada: perfil "Rafael Lima", 7 exercícios e
16 treinos espalhados por seis semanas. A senha está em `docs/CONTA_DEMO.md`,
que o git ignora — copie de lá na hora de colar.

## 12. Versão e build

| Campo | Valor |
|---|---|
| Versão | `1.0.0` |
| Build | `12` |

Builds de 1 a 11 já foram usados. O nome da versão fica em 1.0.0 até o app
sair; a cada envio sobe só o número de build.

## 13. Como enviar

1. ~~No Xcode: **Product → Archive**~~ — feito
2. ~~No Organizer: **Distribute App → App Store Connect → Upload**~~ — feito
3. Espere o e-mail de processamento (10 a 30 minutos)
4. Na App Store Connect, em **Versão 1.0.0**, escolha o build 12
5. Preencha tudo deste documento
6. **Adicionar para Revisão** → **Enviar**

A primeira revisão costuma levar de 24 a 48 horas.
