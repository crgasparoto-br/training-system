# Fluxo web da Montagem Consolidada da Prescrição

Este documento define a experiência do professor para a Montagem Consolidada implementada pela issue #318. O domínio persistente, as transições e os contratos HTTP permanecem definidos em `docs/product/consolidated-prescription-model.md`.

## Objetivo

Permitir que o professor autorizado consolide as prescrições de Resistido, Flexibilidade, Cíclico e Equilíbrio sem perder o contexto do aluno e sem reproduzir no navegador regras que pertencem à API.

Rota protegida:

```text
/central-do-aluno/:alunoId/montagem-consolidada
```

A Central do Aluno oferece um ponto de entrada contextual quando o usuário possui `plans.consolidatedPrescriptions.view`. O `alunoId` permanece na URL durante todo o fluxo e o retorno aponta para a ficha do mesmo aluno.

## Read-model autoritativo do workspace

A tela não usa `GET /alunos/:id` para decidir se o professor pode trabalhar com o aluno. Esse endpoint possui regras próprias do domínio de alunos e não é a autoridade de escopo da montagem.

O frontend usa:

```text
GET /api/v1/consolidated-prescriptions/alunos/:alunoId/workspace
```

Esse read-model é protegido por `plans.consolidatedPrescriptions.view`, aplica o mesmo `dataScope` de `plans` usado pelas demais operações da montagem e devolve somente o contexto necessário ao fluxo:

- aluno;
- professor ator;
- professor atribuído ao aluno;
- professor responsável pela versão corrente, quando houver;
- candidatos das quatro capacidades com decisão de elegibilidade, motivo e origens técnicas.

Assim, um gestor com `plans=contract` pode consultar e aprovar uma montagem de aluno atribuído a outro professor quando sua função tiver os blocos correspondentes. Usuário `self`, `managed` ou de outro tenant continua limitado pelo mesmo escopo usado na API autoritativa.

A carga dos candidatos é parcial: uma falha ao montar a lista de elegibilidade não apaga a montagem já carregada. O workspace devolve `capacityCandidatesError` e a UI mantém consulta, histórico e estado corrente disponíveis, mas não oferece novas versões de capacidade até a recarga bem-sucedida.

## Autoridade e permissões

A interface usa os blocos do backend:

- `plans.consolidatedPrescriptions.view`: consultar montagem, workspace, conflitos e histórico;
- `plans.consolidatedPrescriptions.manage`: criar/editar rascunho, enviar para revisão, recalcular conflitos, desbloquear explicitamente uma montagem remediada e iniciar nova revisão;
- `plans.consolidatedPrescriptions.approve`: aprovar uma montagem pronta para revisão.

Ocultar controles no frontend melhora a experiência, mas não é barreira de segurança. A API continua revalidando autenticação, `contractId`, `dataScope`, aluno acessível, estado, versão e bloco da operação.

A tela também trata a autorização como condição mutável durante a sessão. Se uma chamada da própria Montagem Consolidada passar a responder `401`, `403` ou `404`, o frontend não mantém o conteúdo protegido anteriormente renderizado: invalida o contexto local da montagem, oculta os dados carregados e apresenta um estado de recurso indisponível com retorno para a Central do mesmo aluno. Erros de APIs não pertencentes ao fluxo consolidado não invalidam essa tela.

## Organização da tela

A tela usa oito seções colapsáveis:

1. Dados gerais;
2. Capacidades recebidas;
3. Dados-base e origem;
4. Alertas e conflitos;
5. Composição e ordem técnica;
6. Mensagem prática ao aluno;
7. Revisão e validação final;
8. Histórico de versões.

O contexto superior mantém visíveis aluno, professor responsável, versão corrente, estado, origem do acesso, situação das origens e datas de criação/atualização. Além disso, expõe explicitamente as capacidades selecionadas com seus números de versão, usando a versão persistida da montagem quando ela existe e, antes do primeiro rascunho, os candidatos que a API marcou como elegíveis.

A situação das origens apenas resume sinais já retornados pela API; o navegador não cria uma classificação técnica paralela. Os rótulos de apresentação discriminam os contratos autoritativos já existentes:

- `Dado ausente`: `missing_prescription` ou `missing_current_version` do workspace;
- `Dado desatualizado`: conflito `capacity-version-ineligible:*`, cuja mensagem backend informa que a versão selecionada deixou de ser vigente e ativa;
- `Origem incompatível`: `prescription_not_active` ou `version_not_active` do workspace;
- warning e `critical`: severidade retornada pelo motor de conflitos;
- conflito de versão/concorrência: HTTP `409`, tratado separadamente.

Essas categorias são de apresentação e recuperação. Elas não substituem `eligible`, `reasonCode`, `reason`, `severity` ou qualquer regra clínica do backend.

## Capacidades e composição

O navegador não interpreta `status` para decidir elegibilidade. Para cada capacidade, o workspace retorna:

- prescrição e status persistido;
- ID e número da versão corrente;
- status persistido da versão;
- `eligible`;
- `reasonCode`;
- `reason` já redigido pelo backend;
- resumo profissional e origens técnicas.

Somente candidato com `eligible=true` pode ser apresentado como opção de substituição. Quando `eligible=false`, a UI mostra o motivo recebido sem criar uma explicação técnica própria. Os rótulos `Dado ausente` e `Origem incompatível` apenas agrupam `reasonCode` documentado; a decisão de elegibilidade continua sendo `eligible` do backend.

Nesta fase a Montagem Consolidada recebe blocos de capacidade e não possui contrato de edição de exercícios individuais. Por isso:

- a tela permite trocar uma capacidade pela versão que o workspace autorizou;
- a ordem dos quatro blocos pode ser alterada com controles nomeados para teclado e leitor de tela;
- exercícios, séries, repetições e métodos permanecem dentro das prescrições de capacidade;
- a interface não cria um editor paralelo do Workout Builder;
- a montagem exige uma versão para cada capacidade canônica antes de salvar.

## Preservação de responsabilidade e rastreabilidade

Uma edição comum não pode trocar silenciosamente o professor responsável nem apagar dados-base já persistidos.

Ao salvar uma versão existente, o frontend envia novamente:

- `responsibleProfessorId` da versão corrente;
- referências adicionais persistidas cujo `role` não seja `capacity_source`;
- composição, observação, justificativa e orientação atuais.

Referências `capacity_source` não são reenviadas pelo cliente porque continuam derivadas pelo backend a partir das versões de capacidade. O ator autenticado permanece uma identidade separada do responsável técnico e é registrado pela API/auditoria.

## Alertas e conflitos

A interface representa a severidade retornada pelo backend sem reclassificação local:

- `info`: informativo;
- `warning`: atenção profissional, não bloqueante por si só;
- `critical`: impedimento para aprovação.

Checagens ainda indisponíveis aparecem em `unavailableChecks`. Texto livre de observação, justificativa ou mensagem ao aluno não cria nem remove conflitos.

Quando o motor retorna `capacity-version-ineligible:<capacidade>`, a UI pode apresentar o rótulo `Dado desatualizado` porque a própria mensagem canônica do conflito declara que a versão selecionada não é mais a versão vigente e ativa. O rótulo não altera severidade, não muda automaticamente a composição e não substitui a reavaliação no servidor.

### Revisão combinada por capacidade (#403, etapa 3)

O endpoint existente GET /consolidated-prescriptions/alunos/:alunoId/conflicts também devolve
`combinedReview` **apenas com dados não sensíveis** da versão persistida da Montagem:
`protocolVersion`, `assemblyVersionId`, `assemblyVersion`, `capacitySources`
com ID/versão da prescrição por capacidade, `state`, cobertura `partial` e
`mayConcludeNoConflict=false`. O estado `no_active_rules` não significa
"sem conflito"; significa que nenhuma regra combinada homologada está ativa.
Se regras forem ativadas no futuro sem evidência temporal, o estado será
`insufficient_data` até existir fonte de horário/observações comprováveis.
A projeção é reconstruída a cada consulta e não altera o fluxo transacional
`send-for-review` / `approve` / `release`.

O acordeão "Alertas e conflitos" mostra essa limitação, as quatro origens versionadas
e, **somente quando houver concessão efetiva de ambos os blocos sensíveis**,
um botão explícito de consulta de evidências históricas. O frontend chama a
rota já existente `GET /alunos/:alunoId/combined-conflicts` apenas após clique,
com intervalo UTC limitado aos últimos 30 dias e sem receber regra/severidade
do cliente. A API revalida `plans.consolidatedPrescriptions.view`, escopo
do aluno/contrato, `students.details.preWorkoutCheckIn` e
`students.details.postWorkoutFeedback` antes de consultar as fontes.
Perfis sem os dois grants não fazem essa requisição, nem veem o payload
de check-in/feedback; esse limite de UI não substitui a barreira do backend.

As evidências históricas são de **sessões já liberadas**; não representam
nem homologam sessões futuras da composição em revisão. O painel exibe contagens,
versões e estados fornecidos pela API, sem pontuar risco, interpretar texto
livre ou copiar feedback clínico para a mensagem do aluno. Consultas com erro
descartam resultado anterior, e troca de aluno/versão revoga a prévia em memória. O Workspace associa cada resposta ao `alunoId` e ao `assemblyVersionId` persistido; uma versão numérica igual não autoriza reaproveitar a revisão de outra montagem. Respostas assíncronas atrasadas de uma navegação ou revisão anterior são descartadas antes de atualizar o estado da tela.
Na atualização de perfil autenticado durante a mesma sessão (incluindo retorno de foco),
o workspace vincula todas as respostas ao ator, contrato, escopo efetivo de `plans`
e concessões. Ao mudar essa identidade de autorização, oculta de imediato
a montagem e o histórico clínico anteriormente carregados, descarta respostas
assíncronas antigas e exige nova consulta protegida de workspace/montagem
antes de renderizar o aluno. Redução `contract` -> `self` sem perda das
permissões clínicas também invalida o resultado. Se a API negar `401/403/404`,
o conteúdo anterior não reaparece. Uma reautorização não reutiliza o
histórico: exige novo clique e nova validação na API.

As mensagens de "nenhum bloqueador" do motor de composição permanecem restritas
aos conflitos estruturados desse motor, não aos conflitos clínicos combinados.

## Workflow

### Sem montagem

O professor revisa os quatro candidatos autorizados, informa a justificativa e cria o primeiro rascunho. Se alguma capacidade estiver inelegível, a tela mostra o motivo recebido do workspace e orienta correção na origem.

### Rascunho

Com `manage`, o professor pode atualizar a composição e salvar. Toda edição material usa o contrato versionado do backend. O envio para revisão fica indisponível enquanto existirem alterações locais não persistidas.

### Pronta para revisão

A composição fica somente leitura. O usuário com `approve` pode aprovar quando não há conflito crítico carregado. A UI nunca muda o estado para `approved` de forma otimista: o estado só muda após a resposta da API.

### Bloqueada

Com `manage`, a composição pode receber correções, mas o salvamento permanece em `blocked`. Depois da correção, o professor executa a reavaliação explícita de conflitos. O desbloqueio só aparece quando o relatório corresponde à versão corrente, informa `canUnblock=true`, não contém `critical` e não existe edição local pendente.

### Aprovada

A versão aprovada é somente leitura. Com `manage`, o professor pode iniciar uma nova revisão explícita, criada pelo backend como novo rascunho na mesma cadeia.

### Liberada

A versão liberada continua somente leitura e não é editada nem republicada por esta tela. Com `manage`, o professor pode iniciar uma nova revisão explícita; o backend cria outra versão `draft`, mantém a versão `released` no histórico e exige novamente revisão/aprovação antes de qualquer liberação operacional futura.

### Arquivada

A tela permanece somente leitura. Não existe ação de nova revisão a partir de `archived` nesta fase.

## Concorrência e recuperação

Todas as mutações posteriores à criação usam `expectedCurrentVersion`.

Quando a API responde `409`:

- a tela não sobrescreve automaticamente a versão do servidor;
- alterações locais permanecem no formulário;
- o professor recebe mensagem explícita de conflito;
- recarregar do servidor é uma ação deliberada;
- se houver edição local, a tela pede confirmação antes de substituí-la.

Quando uma chamada da própria Montagem Consolidada passa a responder `401`, `403` ou `404`, a situação é diferente de uma falha transitória: o contexto protegido é invalidado e ocultado. O usuário recebe uma mensagem de indisponibilidade e um retorno para `/central-do-aluno/:alunoId`. A tela não continua exibindo uma montagem que o backend acabou de negar. Uma resposta `404` de outro domínio não dispara essa invalidação.

## Histórico

As versões persistidas são apresentadas em modo somente leitura com número, estado, data, justificativa, observação e capacidades vinculadas. Nenhuma versão histórica pode ser editada pela tela. Ao criar revisão depois de `released`, a versão liberada anterior permanece visível e imutável no histórico.

## Acessibilidade e responsividade

A implementação reutiliza `Button`, `Card` e `Accordion`. Controles de ordenação possuem nome acessível, estados de erro/sucesso usam regiões de anúncio, warning e blocker possuem rótulos textuais além da cor e a composição reorganiza ações para mobile. Os estados `Dado ausente`, `Dado desatualizado` e `Origem incompatível` também possuem rótulos textuais próprios, portanto não dependem apenas de cor.

O gate automatizado da issue foi definido para cobrir duas camadas complementares. A camada isolada executa cenários determinísticos de UI para `1440x1000`, `1366x768` e `390x844`, teclado nos colapses e histórico, ausência de overflow horizontal, axe-core WCAG A/AA, snapshots ARIA do Chromium, texto ampliado a 200%, contraste de `text-primary` em dark mode, distinção visual de warning/critical, histórico somente leitura e recuperação de conflito HTTP `409` com preservação local.

A camada integrada sobe PostgreSQL efêmero, executa as migrations do repositório e monta os routers reais de autenticação e Montagem Consolidada. Antes dessa etapa, o workflow compila `@corrida/types` e `@corrida/utils`, dependências workspace expostas em runtime por `dist/`. Quando o gate conclui com sucesso, o Chromium acessa a aplicação por um proxy same-origin sem `route.fulfill()` para `/api/v1/**` e executa `workspace -> criar rascunho -> enviar para revisão -> aprovar -> reler estado persistido`, comprovando o fluxo navegador ↔ API real.

O mesmo gate inclui uma sessão nativa de leitor de tela com Orca em Chromium headed sobre AT-SPI. A sessão navega por foco/teclado até a seção de histórico, registra versão do Orca, aplicações conhecidas pelo AT-SPI e debug nativo do leitor de tela, e falha se o Chromium não for enumerado ou se o conteúdo acessível da issue não aparecer no log do Orca.

A cor de fundo de controles preenchidos usa o token `--primary` mais escuro. Texto/ícones `text-primary` em dark mode usam um foreground mais claro separado, e o `--ring` escuro recebe contraste próprio para foco.

**Limite de evidência:** o aceite de leitor de tela da #318 só é considerado comprovado quando o gate nativo Orca/Linux/AT-SPI conclui com sucesso no SHA candidato. A entrega não declara equivalência específica de NVDA/Windows nem VoiceOver/macOS; essas plataformas permanecem verificações adicionais, não substitutas do gate nativo.

## Fora de escopo

Esta interface não implementa cálculo de conflito no frontend, publicação direta do Treino de hoje, feedback pós-treino, decisão automática, editor completo de exercícios, WhatsApp ou aplicação em massa.


## Etapa 4 — horários futuros com vínculo explícito à agenda

A seção "Alertas e conflitos" inclui a prévia **Avaliação temporal das
sessões futuras**, separada da leitura clínica histórica. Apenas perfis com
`plans.consolidatedPrescriptions.view`, escopo do aluno/contrato
e acesso à tela `agenda` conseguem consultar a lista mínima
de agendamentos futuros. O professor escolhe as capacidades associadas a
cada agendamento e confirma um fuso IANA somente se a seleção incluir
reservas sem fuso salvo. Se todas apresentarem fuso salvo na consulta, a
solicitação usa `timeZone: null` (sem simulação). A API valida os vínculos contra
os blocos canônicos da versão persistida, a revisão de cada agendamento e
as fontes das prescrições. Os agendamentos da mesma data **não** são
atribuídos automaticamente a exercícios/capacidades. Nenhum sinal de saúde
é carregado por essas rotas de agenda.

O cálculo de intervalos usa instantes UTC somente quando a conversão de
tempo civil + fuso resulta em um único instante. Horário inexistente,
ambíguo ou origem não canônica aparece como "não comprovado", sem inventar
diferença em horas. Resultado sempre `coverage=partial`,
nunca libera automaticamente ou substitui revisão profissional.
Versões, perdas de permissão, troca de aluno e alterações locais ocultam
resultado anterior. O clique em avaliar renova a janela UTC, sem reutilizar o
cutoff do GET que pode ter sido feito muitos minutos antes. Falhas temporárias
preservam as seleções e permitem nova tentativa; negação comprovada 403/404 ou
conflito de versões 409 descartam os vínculos e exigem consulta renovada.
Agendamentos legados sem `bookingCivilDate` autoritativo exibem "Data civil não
comprovada" e nunca inferem dia do fuso do navegador ou do servidor. A seleção
não é persistida nem reaproveitada na liberação. Quando existe um fuso IANA
explicitamente salvo na reserva, a API calcula o horário com esse fuso e
identifica a fonte como `booking`. O fuso fornecido para a prévia só serve
para simular reservas com data civil válida e sem fuso salvo
(`preview_assumption`); suas simulações não são observações para regras
clínicas nem contam como capacidade com horário comprovado na cobertura.
Com `timeZone: null`, uma reserva sem fuso permanece sem instantes
comprovados, sem recorrer à configuração do navegador ou do servidor.
Um fuso salvo inválido não cai na hipótese da prévia. Um intervalo
que dependa de qualquer hipótese aparece como simulado. Nenhuma zona é
inferida da configuração do contrato ou usada para reescrever a reserva.
O POST rejeita a seleção inteira se um início convertido cair fora da janela
UTC solicitada; para avaliar os demais agendamentos, retire esse vínculo
ou ajuste a janela e confirme novamente.

**Consulta de agenda densa (A-539-003/004):** a lista permite avançar e
retroceder em páginas de até 80 agendamentos, sem carregar ou vincular todos
automaticamente; a seleção explícita de cada capacidade é preservada ao
navegar entre páginas da **mesma consulta**, incluindo o `updatedAt` original
de cada booking, mas nunca ultrapassa 80 agendamentos distintos por prévia.
O contador de selecionados e a ação **Limpar seleção** permitem controlar o
limite mesmo em páginas diferentes. A API continua revalidando, no POST,
todos os agendamentos selecionados e suas versões; se um agendamento reaparecer
com versão diferente ao navegar, somente seus vínculos são desmarcados, com aviso.
Falhas transitórias ao trocar de página preservam escolhas e a página atual;
403/404/409 descartam as escolhas. Uma nova consulta, recorte alterado, mudança
de aluno/contrato, versão da montagem, permissão ou edição local reinicia a seleção.
Um recorte opcional com início e fim explícitos em **UTC** permite restringir a
consulta até algumas horas, independentemente do fuso civil da Agenda, que
continua exigindo confirmação profissional separada. Alterar o recorte
descarta resultados anteriores e respostas assíncronas tardias. A navegação
entre páginas mantém a mesma janela exata; caso o corte inicial expire,
orienta recarregar a primeira página, sem mascarar falha de autorização.
O GET exclui horários comprovadamente passados mesmo quando ainda estão
marcados `scheduled`; sem fuso confirmado, mantém candidatos ambíguos e
legados como não verificados para impedir falsas certezas. A prévia POST
revalida novamente todos os vínculos, status, permissões e horários.
