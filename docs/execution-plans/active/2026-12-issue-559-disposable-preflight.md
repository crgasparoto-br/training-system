# Plano: #559 — preflight C0 em CI descartável (diagnóstico somente)

## Objetivo

Obter prova autêntica e estritamente diagnóstica de provisionamento isolado e inspeção somente leitura antes de qualquer inicialização do ledger do Prisma. Não instalar o bootstrap de produto. O contexto é a issue [#559](https://github.com/crgasparoto-br/training-system/issues/559).

## Contexto

- Corte prospectivo congelado: `9f19a957da2f4be0f6e72251837c27624c669614`. O diagnóstico separado [#604](https://github.com/crgasparoto-br/training-system/pull/604) e todas as rejeições, resultados, fontes e evidências históricas permanecem imutáveis.
- Autorização do proprietário restrita a bancos novos vazios e somente ao workflow diagnóstico #559 e uma coleta, registrada em [registro delegado da decisão](https://github.com/crgasparoto-br/training-system/issues/559#issuecomment-8007368918). **Histórico revogado às 18h11 BRT:** uma execução manual na main protegida, tentativa 1; falha terminal não autoriza repetir. Sem declaração de assinatura do proprietário.
- Na base congelada, `.github/workflows/validate-pr.yml` L246–269 usa serviço postgres compartilhado com porta 5432 publicada e checkout HEAD; L292–339 executa scripts de candidato. A #604 tem diagnóstico nonblocking e referência privilegiada pós-deploy histórico. Não é produtor C0 independente. Os workflows de deploy/diagnóstico de produção usam segredos/serviços reais e nunca são alternativas.
- **Histórico revogado:** o mecanismo manual anterior exigia workflow_dispatch no branch default. O mecanismo vigente usa [workflow_run](https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows#workflow_run); instalar por PR regular, com `Validate repository` e revisão independente, sem promoção geral develop→main. Os rulesets [main](https://github.com/crgasparoto-br/training-system/rules/18498584) e [develop](https://github.com/crgasparoto-br/training-system/rules/24822011) permanecem intactos.
- Identidade Docker oficial, consultada pelo Registry v2 `library/postgres`: index Linux multi-arch `sha256:e7642ac3e515e24afb33f63eb6a21f3326e4c0ae6110129f5ef206ee48502c93` (digest pull do CI diagnóstico #604, job 158860813896 L88), filho Linux/amd64 `sha256:a21b89cba8b1d2fde2c32d6bf5b50d540ab370ac05e93dfc63ad36a8893341ae`, config ID `sha256:f67ed0fd71923a18e1e67a6a1a3592056b3b85616fdff9c8dc17ef2ea0ebc729`. Os bytes do manifest index e filho tiveram SHA256 recalculado. Pull do filho e compare .Id ao config; não use tag flutuante. A guarda histórica de #604 esperava e7642… em Docker inspect .Image, mas logs não registram o valor retornado e o registro não permite determinar a discrepância; não reclassificar nem transferir a evidência histórica. C0 é uma prova nova distinta.
- Actions oficiais fixadas por commit da tag: checkout v4.3.1 `34e114876b0b11c390a56381ad16ebd13914f8d5`, upload-artifact v4.6.2 `ea165f8d65b6e75b540449e92b4886f43607fa02`. Nenhum outro workflow é alterado.

## Fora de escopo

Prisma, SQL candidato de produto, instalação/upgrade/rollback de produto, bases existentes, produção, H406/Render, permissões clínicas, dados pessoais, segredos existentes/novos, mudança de required check, branch protection, workflow existente, schema/migration/entrypoint histórico, ativação da baseline de revisão. C0 nunca autoriza migração nem certificação/merge/homologação.

## Arquivos e módulos principais

- `.github/workflows/issue-559-disposable-preflight.yml` exclusivamente workflow_run de CI verde, main protegida, primeira integração regular.
- `scripts/ci/issue-559-disposable-preflight.mjs` controlador confiável e artefato C0.
- `scripts/ci/issue-559-disposable-catalog.mjs` consultas estáticas pg_catalog e validação.
- `scripts/ci/issue-559-disposable-preflight.test.mjs` controles locais sintéticos.
- Este plano. Apenas esses cinco caminhos.

## Regras e restrições

- Nenhuma alteração de acesso de negócio. contractId, screenKey, blockKey e dataScope preservados.
- Job separado github-hosted Linux/X64, sem serviços compartilhados, sem checkout de PR/candidato, sem pnpm ou instalação de dependências, sem secrets/provedor. Checkout exato de commit do produtor no main protegido; token de leitura não persistido e nunca repassado à container. O controlador recusa ref, tentativa, contexto, imagens ou ambiente divergentes. Nenhum caminho aceita DATABASE_URL/MIGRATION_DATABASE_URL.
- Contêiner PostgreSQL descartável exclusivamente network none, sem porta publicada; observador psql em namespace exato do PG, sem Docker socket/host mount/mode privileged e com uid 70, capabilities drop, read-only root e data tmpfs. Docker daemon/host de job GH confiável é fronteira explícita, não prometer isolamento contra root/daemon comprometido. A guarda mede netns e containers, não depende só de booleans de entrada.
- Role e dois DBs tagged descartáveis criados de template0 na execução, senha randômica privada, nenhum grant legado ou dados clínicos. Admin só no container PG e broker confiável; sidecar usa ordinary owner via stdin protegido. SELECT read-only de metadados e hashes dos catálogos com comparação ao controle pristine (normaliza apenas propriedades físicas/identidade explícita), pg_dump schema-only normaliza randômico marcador restrict/unrestrict; não exporta schema/dump/raw logs. Estatísticas e valores de dados e colunas de credenciais são excluídos. Não alegar completude além dos catálogos comparados. Censo desconhecido ou parcialmente inacessível falha. Duas transações read-only distintas e mesmo session PID por psql TCP loopback; sem migration ledger. Lease único 120 s no controlador, sem ativar.
- Negativos reais em ambiente sintético: ausência de credencial admin rejeita login TCP; sessão concorrente é observada e bloqueia; terceiro container na mesma netns rejeita; catálogo não vazio por tabela testemunha exclusiva do DB descartável rejeita. Nenhuma porta/URL externa e nenhum objeto real. Mock rejeita ref externa, image pin mismatch, drift ACL/census, symlinks/julgamento de isolamento, origem não autorizada, sessão/cleanup, etc. Controles simulados não equivalem a efetivos.
- Cleanup por IDs e labels exatos próprios, sem docker prune/drop amplo. Falha/cleanup incompleto/inconclusivo => exit não-zero, sem continue-on-error, não repetir automaticamente. Não adicionar required check.
- Artefato sanitizado de seis arquivos: manifest.json com signedBody/código SHA e hashes/bytes das partes; inspection.json; negative-controls.json; cleanup.json; transcript.sig; signing-public.pem. A assinatura Ed25519 efêmera cobre bytes canônicos JSON.stringify(signedBody)+LF, vincula hashes dos três JSON. Chave pública e assinatura têm hashes próprios no manifesto. Origem confiável é workflow e artifact observado no GitHub, não assinatura humana nem autorização. Repositório público: somente metadados de fixture sintética e hashes/contagens, nunca raw SQL, logs, dumps, ZIP privado, payloads, senha, URI de conexão ou dados de negócio; sem compartilhamento externo além de custódia de CI aprovada.

## Passos de implementação

- [x] Preparar controlador, consultas fixas, workflow e testes locais.
- [ ] Revisar segurança/escopo dos cinco caminhos, conferir pin oficial, validação aplicável e revisão independente do produtor.
- [ ] Instalação por PR normal no branch main protegido; não mudar Validate repository.
- [ ] Uma coleta automática única após integração regular e CI verde do SHA integrado.
- [ ] Conferir fonte GitHub, hashes de artefato, marcadores de isolamento/read-only, negativos distintos, cleanup e parecer independente. C0 não substitui candidatura operacional.

## Critérios de aceite

- [ ] Testes locais e `pnpm validate` do produtor; houver impedimento local, registrar exatamente, manter CI remoto obrigatório e contrato nativo.
- [ ] H do workflow integrado e confiável, tentativa 1, três digests de imagem e plataforma registrados, escopo único C0.
- [ ] Provas reais de isolamento, snapshot owner-only, igualdade de censo/DDL normalizado, zero ledger, negativos e noção de cleanup, resultado não-zero nas falhas.
- [ ] Custódia dos bytes exatos e revisão independente de C0. Não transferir para H406 ou #604.

## Validação histórica — procedimento manual revogado às 18h11 BRT

**Revogado, não executar:** no plano inicial previa-se iniciar uma vez workflow_dispatch na main protegida. O procedimento vigente é automático, seção A-605-01. Verificar produtores, imagens, evidência e logs sanitizados; se falhar, investigar a causa sem reexecução automática. Não usar workflow produção. No candidato local somente testes Node puros/mock; nenhum Docker/PG real foi executado.

## Decisões e pendências

C0 é apenas infra/provisionamento/coleta com psql. Runner Prisma dedicado, autoridade operacional, incorporação da baseline, equivalência de esquema completa do produto, evolução real, reversão de upgrade, privilégios e homologação exigem candidatura separada com autorizações/revisões aplicáveis. Não considerar C0 prova de execução Prisma ou aceite da #559.

## Correções prospectivas A-605-02..06 — revisão independente #605

- A-02: host(inet_server_addr()) remove máscara CIDR; continua exigindo IPv4 loopback e porta exata.
- A-03: readiness por TCP loopback (não socket temporário), duas verificações separadas e admin local peer autenticado, read-only, PG 16.16, cluster/role/database OID, postmaster start e listen_addresses; revalidação imediatamente antes de provisionar. Não presume que pg_isready sozinho autentique. Nenhum teste real ainda.
- A-04: **histórico revogado às 18h11 BRT (não executar as instruções manuais desta linha)**. Autorização de 23/12 17h16 BRT era para **uma** coleta. Antes de qualquer despacho: verificar integração regular e decisão A-01, consultar lista de runs do workflow (incluídos queued/in_progress/cancelled/failure) e registrar, em custódia do operador, intenção única com autorização original, commit produtor, workflow, ref main, UTC e último run ID observado. Somente depois de registrar a intenção, efetuar uma única chamada manual e reconciliar com a API autenticada (run ID, attempt=1, evento, ref, SHA produtor, ator, timestamp e eventual artefato). Se a chamada retornar ambígua/timeout ou aparecer mais de um run plausível, não reenviar; reconciliar por leitura e marcar inconclusivo/consumido. Se não for possível vincular um run inequívoco, não executar outro sem nova autorização expressa. O guard de tentativa não limita IDs distintos; este procedimento é custódia operacional, não enforcement distribuído. A-01 permanece pendente (workflow_dispatch proibido pela Skill), sem alteração ou despacho até resolução formal.
- A-05: teardown verifica os IDs exatos e todas as etiquetas únicas, inclusive resultados ambíguos do daemon; role e DB com contagens zero por fixture, saída da etapa privada; falhas de consulta/remoção nunca provam limpeza. Sinais INT/TERM cooperativos invalidam a lease para próximos checkpoints; SIGKILL, timeout de job, crash do daemon ou processo bloqueado podem impedir finally: ausência de comprovante final completo significa inconclusivo, nunca presumir limpeza. O runner efêmero é barreira adicional, não evidência substituta. Nenhum prune global.
- A-06: diretório staging privado, seis arquivos allowlisted, rename atômico para destino final somente após escrita completa. Cada alvo/controle retém identidade, contagens e digest separado por catálogo, hash do dump normalizado e isolamento antes/depois; zero resultados clínicos, corpo SQL ou segredos. Artifact autenticado prova origem, não certificação ou ativação.

O step de upload exige o marcador `artifact_complete=true` emitido apenas depois do rename; não publica staging parcial nem diretório preexistente. Qualquer comando Docker mutante `run`/`rm` com resultado ambíguo conserva cleanup inconclusivo mesmo que reconciliação por label subsequente encontre zero.

## A-605-01 — autorização prospectiva 23/12 18h11 BRT
Substitui o procedimento manual A-04 acima; não autoriza despacho manual, rerun nem outro evento. O gatilho workflow_run completed aceita exclusivamente Validate PR ID 277560379, path .github/workflows/validate-pr.yml, push main, sucesso tentativa 1. Main atual protegido, SHA produtor igual ao upstream e checkout, primeiro pai fixo ee90765029dbc7d7b92fe405aebd9c0e507ce901, diff exatamente cinco adições. Blob Validate PR 241e59f62a4e9e8029e78bda7f8231c7e42037da inalterado. API autenticada somente leitura, duas leituras consistentes, uma única execução upstream filtrada por SHA e uma única execução downstream total, número 1 e tentativa 1. Link de paginação, API incompleta, duplicata visível ou alteração de main bloqueia; número de execução 1 impede segundo run mesmo se primeira execução removida, desde que identidade do workflow preservada. Nenhum retry após falha, cancelamento ou ausência de evidência. O modelo não garante entrega do evento e não protege contra administrador que recrie identidade do workflow/repositório ou comprometa API/runner. Sem mudança de proteção, candidato PR, artifact import ou credencial de DB. A prova usa https://docs.github.com/en/actions/reference/workflows-and-actions/events-that-trigger-workflows e https://docs.github.com/en/rest/actions/workflow-runs; workflow ID obtido do run base 50901004635. A mudança de base exige nova decisão/revisão, não rebase automático.


## Remediação R-605-01..03 e identidade de integração

- A preparação é bloqueada quando um sinal já foi observado; início de diagnóstico após preparação válida, lease de 120 segundos para o diagnóstico/controles e checagem após último drop antes de declarar sucesso. Cleanup continua obrigatório mesmo depois do vencimento, não é regido pelo lease. Limites de subprocesso e sinais são cooperativos; execução ainda pode exceder o prazo durante uma operação bloqueada, mas não será declarada diagnóstica válida após o vencimento. Nenhuma autorização de operação.
- Confirmar saída do cliente concorrente; timeout/erro mantém recurso rastreado e cleanup inconclusivo mesmo se o container for removido posteriormente. Não presumir término. Se interrupção anterior à preparação, registrar `notStarted` sem tocar Docker; guardas de novas mutações não bloqueiam teardown.
- Integrar exclusivamente por merge regular de dois pais, primeiro pai B e segundo pai head efetivamente revisado da #605. A árvore `HEAD^{tree}` deve ser idêntica a `HEAD^2^{tree}`. REST autenticada da PR #605 deve confirmar closed/merged, PR head igual ao segundo pai, merge_commit_sha igual ao produtor, refs/repositório. Permissão adicional `pull-requests: read` somente para esta prova, sem write. Antes de merge, operador verifica H/B/P/árvore do candidato aprovado e CI terminal; não squash/rebase. Se base alterar ou uma guarda falhar, não reagendar coleta.
