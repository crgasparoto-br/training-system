# Plano de implementação — issue #403 / protocolo combinado v1

Data: 2026-11-05. Branch: feat/403-combined-clinical-protocol-v1, base develop. É um registro das etapas e dos bloqueios clínicos externos, não um termo de homologação.

- [x] Formalizar as sete decisões com propostas explícitas e estados de governança em docs/product/combined-training-clinical-protocol-v1.md.
- [x] Criar #534 para validação por profissional habilitado, separada do aceite do Product Owner.
- [x] Disponibilizar avaliador de domínio sem efeitos colaterais, fontes versionadas, capacidade e contrato, com regras ativas vazias.
- [x] Especificar cenários de teste discriminantes para regras de exemplo, jamais tratando a fixture como regra clínica real.
- [ ] Obter homologação real das sete definições em #534, incluindo matrizes de severidade e fontes verificáveis.
- [ ] Carregar regras autorizadas em backend com trilha de configuração/ativação e versionamento de ocorrência.
- [ ] Integrar leitura protegida por permissões e contrato na Montagem Consolidada, reavaliar em mudança de planejamento, execução e revisão de feedback.
- [ ] Expor visão do professor e mensagem do aluno quando segura, preservando capacidades e fontes.
- [ ] Validar testes de API, autorização, cross-tenant, caso real, CI do SHA final e auditoria independente.

**Proibição:** não inferir limiares a partir das propostas, não ativar regra sem assinatura profissional, não automatizar mudanças de treino nem registrar esta issue como fechada.


## Etapa 2 — sinais canônicos para avaliação técnica

- [x] Leitura de sessões com vínculo à liberação operacional consolidada e ao aluno/contrato.
- [x] Leitura estruturada das capacidades, check-in e revisão vigente de feedback.
- [x] Endpoint técnico somente leitura com verificação das duas permissões clínicas.
- [x] Dados sem regras clínicas novas ativas, cobertura parcial e fontes versionadas.
- [ ] Homologação das sete regras (#534), integração à pré-liberação e revisão de segurança em cenário real.
- [x] Teste HTTP cross-tenant e validação completa na PR #537 ([run #42219868297](https://github.com/crgasparoto-br/training-system/actions/runs/42219868297), SHA `b3c31beb168987d9be1c1ef19eee9c663a01a820`).
- [ ] Auditoria independente da etapa 2 em contexto separado, sem presumir aprovação apenas pelo merge.


## Remediação da auditoria da PR #537

- [x] A-001 — separar a leitura cíclica/resistida do grafo operacional e flexibilidade/equilíbrio de `WorkoutDayCapacityOperationalBlock` (contrato físico real do banco).
- [x] A-002 — preservar sinais de feedback por sessão sem atribuir a capacidades e reavaliar revisão vigente por escopo.
- [x] A-003 — vincular cada observação à liberação, versão consolidada, versão de prescrição e registro operacional.
- [x] Ampliar controles unitários negativos, de revisão, cross-source e de integridade; acrescentar teste HTTP/PostgreSQL de liberação real com as quatro capacidades.
- [x] A-004 — preservar dor pós-treino, PSR, tontura, fadiga e sono da revisão atual de feedback específica de cada capacidade, sem atribuir sinais de sessão a outras capacidades.
- [x] A-005 — persistir a capacidade cíclica por dia, mesmo com distância somente no template; manter o CHECK de flexibilidade/equilíbrio e bloquear origem/versão incompatível.
- [x] Casos discriminantes: cíclico só por distância em dia distinto de resistido, proveniência de versão, ausência de vazamento entre dias e rejeição de versão divergente.
- [x] Ampliar os testes unitários positivos/negativos e o teste HTTP/PostgreSQL para criação, correção e releitura das quatro capacidades, incluindo isolamento de revisão e texto livre.
- [x] CI terminal da PR #537 no SHA corretivo `b3c31beb168987d9be1c1ef19eee9c663a01a820` ([run #42219868297](https://github.com/crgasparoto-br/training-system/actions/runs/42219868297)).
- [ ] Auditoria independente em contexto separado, sem aceitar comentários de aprovação como parecer formal.

A homologação clínica #534, as regras combinadas e a integração pré-liberação continuam fora desta etapa. Nenhum limiar foi ativado.

## Etapa 3 — revisão segura na Montagem Consolidada (06/11/2026)

Branch: `feat/403-combined-review-integration` a partir da `develop` após merge da PR #537.

- [x] Vincular ao relatório estruturado da Montagem um snapshot combinado
  exclusivamente de fontes de versão persistidas, sem dados sensíveis,
  `coverage=partial`, `mayConcludeNoConflict=false`.
- [x] Projetar a pré-revisão no acordeão de conflitos e conservar o estado
  de revisão após envio, reavaliação, aprovação e troca de versão.
- [x] Consulta clínica histórica por clique, somente com as duas permissões
  de dados sensíveis, sem enviar regras no request ou aplicar mudanças no treino.
- [x] Testes da projeção segura, caso hipotético com dados insuficientes,
  autorização HTTP cross-tenant e transição draft → revisão; testes web de
  ausência de concessão, clique autorizado e descarte após falha.
- [x] CI terminal da etapa 3 no HEAD `bf24859f13a57f0f9cb8ae2dda3e6cd030d84209`: [run #42272594528](https://github.com/crgasparoto-br/training-system/actions/runs/42272594528).
- [ ] Parecer independente da etapa 3; a homologação profissional #534 continua bloqueando a ativação.
- [ ] Avaliação de agenda/temporalidade de sessões **futuras** antes da liberação,
  integração da decisão profissional da #406 e conclusão integral de #403.

A composição em revisão nunca é tratada como "sem risco" só porque as regras
combinadas permanecem inativas. Sem merge automático.

## Correção de segurança da auditoria da PR #538 (A-002)

- [x] Vincular cache clínico à identidade do ator, contrato, `dataScope` e grants.
- [x] Invalidar respostas antigas, ocultar montagem na troca de autorização e revalidar pelo backend.
- [x] Cobrir downgrade `contract` -> `self` com permissões clínicas preservadas,
  troca de ator, resposta tardia e restauração sem reuso do histórico.
- [x] Correção integrada pela [PR #538](https://github.com/crgasparoto-br/training-system/pull/538) em `83fb8695eed0a7e74f506da01b9dfe2560cc11dc`; a CI do HEAD está registrada na etapa 3.
- [ ] Parecer independente formal da correção em contexto separado.

A integração não incluiu ativação de regras clínicas.


## Etapa 4 — agenda futura, prova temporal e revisão (#403)

- [x] Consumir agendamentos `scheduled` de `AgendaBooking`
  por aluno/contrato, com janela futura limitada e autorização da Agenda.
- [x] Exigir associação explícita por capacidade e por versão canônica da
  montagem; revalidar `updatedAt` da reserva, status e
  versão atual da prescrição.
- [x] Converter data/hora local usando fuso IANA explicitamente confirmado;
  identificar horários ambíguos/inexistentes (DST) sem inventar instantes.
- [x] Projetar sequência e intervalo entre fim/início de agendamentos
  comprovados, sempre com `coverage=partial`,
  sem severidade ou limite clínico.
- [x] Expor endpoints de prévia e interface de seleção no fluxo do professor,
  incluindo testes de horário e concorrência, isolamento e autorização.
- [x] CI terminal do HEAD final da etapa 4, conforme o registro da PR #539 abaixo.
- [ ] Parecer independente formal da etapa 4.
- [ ] Formalizar fuso autoritativo do contrato, persistência/versão da
  associação e revalidação no mesmo transaction boundary da liberação
  operacional quando houver regra temporal clínica homologada.
- [ ] Homologação externa #534 e ativação controlada das regras.

## Remediação da auditoria da PR #539 — 06/11/2026

- [x] A-539-001: renovar a janela temporal ao avaliar, sem reiniciar a seleção
  após espera superior à tolerância de relógio do servidor; preservar mapeamento
  em falhas temporárias e manter descarte em versão revogada/stale.
- [x] A-539-002: gravar dia civil canônico da Agenda em `DATE` separado do
  timestamp legado, sem backfill presumido. Respeitar `unverified` nos registros
  antigos sem fonte civil, incluindo casos com fuso negativo e positivo.
- [x] Adicionar testes focados de domínio, UI e integração HTTP/PostgreSQL com
  fontes discrepantes, origem canônica, legado e mudança de relógio.
- [x] CI oficial no HEAD final, conforme o registro da PR #539 abaixo.
- [ ] Parecer independente final; as pendências clínicas e operacionais de #403/#534 seguem separadas.

## Remediação da auditoria subsequente da PR #539 — A-003/A-004

- [x] A-003: consultar agendamentos por páginas de até 80 candidatos elegíveis,
  inclusive quando há mais de 80 no mesmo dia. Expor navegação e recorte UTC
  mais curto na interface, mantendo o POST limitado a 80 vínculos únicos.
- [x] A-004: descartar agendamentos com início comprovadamente passado antes
  da paginação e varrer páginas internas do banco quando registros antigos
  precederem os elegíveis, sem atribuir timezone a datas legadas.
- [x] Adicionar controles de 80/81, 81 passados + 81 futuros, limites de janela,
  navegação UI, isolamento do contrato e integração HTTP/PostgreSQL.
- [x] CI final do HEAD `00c8776a0c0a4a56f15b9700c0e47f983fe49453`: [Validate PR #42474375909](https://github.com/crgasparoto-br/training-system/actions/runs/42474375909); validação CRITICAL, compatibilidade do merge preview e `Validate repository` concluídos com sucesso.
- [x] Merge da [PR #539](https://github.com/crgasparoto-br/training-system/pull/539) em `develop`: `2e040323c576d9d066d00c83b75cf3368c8ebee5`. O mesmo run registra o bundle Git de auditoria e o artefato de validação crítica do HEAD.
- [ ] Obter parecer independente final para o HEAD exato. CI e merge não atestam auditoria nem homologação.
- [ ] Confirmar homologação profissional na [#534](https://github.com/crgasparoto-br/training-system/issues/534) antes de ativar qualquer critério. Não usar a prévia como prova transacional de liberação.

Nenhuma mudança nas regras clínicas combinadas (`ACTIVE_COMBINED_CONFLICT_RULES_V1=[]`),
na aprovação ou na liberação da Montagem Consolidada.

## Fuso civil informado por reserva (08/12/2026)

Base de trabalho: `develop` em `1e9a209b536f9ef73a9b2e3aa6745d3a2a974371`.
Decisão de produto: uma empresa pode ter reservas em fusos diferentes; um
fuso sugerido pela empresa nunca é confirmação de uma reserva. Não há
configuração canônica de sugestão nesta etapa.

- Formulário existente da Agenda, sem nova tela ou permissão: campo opcional
  com rótulo e ajuda, depois do horário, em uma linha de largura inteira para
  não comprimir os horários em telas estreitas. A ação de criar continua única.
- O POST autenticado valida um identificador IANA informado e o grava na
  mesma inserção e no mesmo contrato do dia civil. Ausência permanece
  desconhecida; não preencher a partir do navegador, servidor, espaço ou endereço.
- Validar livre/reposição, fusos diferentes, cliente legado, entrada inválida,
  isolamento e mudança só de status. A migração não altera registros anteriores.
- Etapas separadas: eventual configuração de sugestão, comparação de conflitos
  em UTC, consumo como fonte pela prévia e aprovação independente. Esta fase
  não muda a política atual de disponibilidade, prévia, liberação ou #534.

## Consumo do fuso por reserva na prévia (08/12/2026)

Base: [PR #597](https://github.com/crgasparoto-br/training-system/pull/597)
integrada em `develop` no commit `af78ea335151f97a12279443edf860c03b14cd93`.
A descoberta usa o dia civil quando existe e limita o timestamp legado à
busca de linhas sem data civil. O POST continua validando contrato, aluno,
vínculo e versões antes de resolver cada horário.

- [x] Cobrir a travessia da data UTC, paginação e isolamento com HTTP e PostgreSQL.
- [x] Usar o fuso salvo da reserva e distinguir simulação e origem indisponível.
- [ ] Concluir a validação do candidato publicado e a auditoria independente.

Não inferir fuso/UTC para registros antigos sem fonte, não retroalimentar
disponibilidade, treino ou release, e não alterar regras clínicas nem a #534.

### Prévia sem simulação obrigatória

- Quando todos os vínculos selecionados têm fuso salvo, o painel pede apenas
  os fusos das reservas, sem enviar o fuso do navegador como hipótese.
- Uma seleção mista mantém a confirmação para simular horários sem fuso
  salvo. Um pedido sem simulação deixa essas reservas sem horário comprovado.
- O vínculo continua preso à versão da reserva durante a paginação. O servidor
  rejeita revisões desatualizadas antes do cálculo. Cobertura permanece parcial.
- [x] Casos novos diferenciam o comportamento anterior da correção na interface
  e na rota HTTP com PostgreSQL descartável; regressões HTTP preservadas.
- [ ] Obter CI e auditoria independente no candidato final. A evidência
  histórica da #539 permanece separada e esta mudança não a substitui.

Sem mudança de permissões, homologação, regras clínicas ou liberação de treino.
