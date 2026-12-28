# Plano: #559 C1 — linhagem experimental isolada

## Objetivo
Provar, em banco descartável inicialmente vazio, uma instalação sob owner comum, no-op, upgrade e reversão transacional de um upgrade intencionalmente falho. C1 é experimental; não constitui a seleção operacional nem a recuperação do H406.

## Contexto
- Escopo autorizado prospectivamente em 28/12/2026: [registro #559](https://github.com/crgasparoto-br/training-system/issues/559#issuecomment-8144338588).
- Autorização exclusiva de workflow C1 e uma única coleta condicionada: [registro 8146093162, 28/12/2026](https://github.com/crgasparoto-br/training-system/issues/559#issuecomment-8146093162).
- Preparação: [matriz C1](https://github.com/crgasparoto-br/training-system/issues/559#issuecomment-8015696743) e [limites do seletor](https://github.com/crgasparoto-br/training-system/issues/559#issuecomment-8015970668).
- Preservar C0, #605/#606 e a prova diagnóstica #604. A instalação candidata V4 é fonte experimental vinculada por bytes, não adoção normativa nem reaplicação das 191 migrations históricas.

## Fora de escopo
Produção, bases existentes, Render/H406, credenciais reais, deploy, alteração de workflows existentes/proteção, troca de startup, reescrita de migrations ou marcação falsa de ledger. Nenhum acesso de produto foi alterado; contractId e permissões continuam obrigatórios.

## Arquivos e módulos
- `apps/api/prisma/lineages/issue-559-empty-v1/`: duas migrations de prova sintética, distintas da árvore canônica.
- `scripts/issue_559_c1_material.py`: seleção e materialização temporária verificável por fase; somente arquivos, sem acesso ao banco ou execução Prisma.
- `scripts/test_issue_559_c1_material.py`: controles positivos/negativos de material.
- `scripts/fixtures/issue-559/migrations/20261223010000_issue_559_empty_install_v4/migration.sql`: fonte original sem alteração.

## Passos de implementação
- [x] Vincular schema, lock, árvore canônica (191 migrations) e versões de material; estágio privado por fase, rejeição de arquivo extra, caminho/symlink, bytes divergentes, dotenv e fase desconhecida.
- [x] Material de upgrade positivo (sentinela fictícia) e tentativa falha no mesmo DB (DDL + DML dentro da transação com erro identificado).
- [x] Comparador puro pré-spawn: duas observações frescas, mesma identidade/catálogo/ledger, controle inicialmente vazio, owner comum, ausência de outras sessões, negativas sem chamar processo. Entradas sintéticas não são prova de isolamento nem autorização.
- [x] Projeções SQL somente leitura para identidade admin/owner, snapshot e ledger sem conteúdo de logs; adaptador estrito das 60 facetas do C0 por fonte pinada (não autorização/coleta C0). Testes sintéticos e conferência de fonte, execução SQL ainda pendente.
- [x] Controlador de sequência com adaptador sintético: instalação → no-op → upgrade → falha transacional esperada, mesmas identidade e catálogo/ledger por fase, validação de stage antes/depois, limpeza obrigatória e interrupção em divergência. Ainda sem adaptador real.
- [x] Inspeção Docker real (somente leitura, sem invocar em ambiente sem Docker): pin PG e Node, backend/CLI/API revisados, duas instâncias rotuladas exclusivas, namespace de rede sem bridge/portas, sem mounts externos ou privilégios. Testes com respostas sintéticas; daemon real pendente.
- [x] Implementado produtor concreto: isolamento Docker por pins OCI e mountinfo real, instância recém-provisionada, classificador somente leitura antes de cada spawn, idêntico alvo/lease, owner comum sem CREATEDB, verificação de stage/runtime, entrega Prisma por ambiente fechado e limpeza. Ainda sem execução do daemon real.
- [ ] Executar com Prisma 5.22.0 e engine 605197351a3c8bdd595af2d2a9bc3025bca48ea2, schema temporário byte-idêntico e ambiente fechado. Package graph mínimo sem instalação npm scripts, SRI da lock congelada, downloads engine íntegros, OCI Node/PG exatos. Bytes oficiais dos dois engines verificados por GET binário e checksums separados; ELF declara libssl.so.3/libcrypto.so.3. Execução e ABI no sidecar real ainda pendentes.
- [x] Comparador puro de transições: ledger por nomes/checksums, no-op idêntico, upgrade preserva registro anterior e tentativa falha preserva linha não finalizada, dados e catálogo de testemunho.
- [ ] Provar instalação e no-op com schema/ledger/ACL equivalentes à referência original autenticada, sem relaxar funções legadas nem privilégios. Upgrade no mesmo DB, verificar DDL e DML do controle positivo; tentativa falha deve preservar a sentinela, remover o efeito de DDL e preservar as linhas bem-sucedidas anteriores, mantendo a nova linha de tentativa falha como evidência (sem `resolve` ou reset).
- [ ] Provar negativos de acesso e isolamento pertinentes. O upgrade e o rollback em dados sintéticos não comprovam recuperação ou homologação H406.
- [x] Implementado workflow novo, exclusivo, sem dispatch, somente primeiro run/attempt, condicionado a push main protegido proveniente de merge normal do produtor com pai/base/árvore exatamente vinculados e Validate PR verde confirmado por API. Verificação repetida antes de mutar fixture. Nenhuma alteração em C0/Validate PR ou proteções.
- [ ] Obter pnpm validate local no candidato aplicável, CI e parecer independente normal antes de qualquer integração, então aguardar exclusivamente coleta única autorizada. Nenhum rerun/reset/segunda coleta.

## Validação e estado
A validação restrita de material é local, não demonstra instalação PostgreSQL, equivalência final, rollback, prevenção de TOCTOU ou admissibilidade formal. A prova operacional permanece pendente de ambiente Docker/IPC apropriado e dos controles de produtor; C1 não está concluída.


## Separação do produtor protegido e do material

A base protegida main `2dfe833da88e5171308374c0f1c032faf1e2bb8d`
não contém a mesma árvore/schema do cut develop `9f19a957da2f4be0f6e72251837c27624c669614`.
Por isso não se altera nenhum arquivo canônico de main nem se usa o checkout da PR #604 como código executável.
O workflow novo reside no produtor revisado de main; a linhagem experimental usa um worktree **somente material**
do cut fixo (191 migrations), verificado arquivo por arquivo, com cópias byte-idênticas apenas das fixtures.
O comparador de instalação, SQL somente leitura e fingerprints da referência são importados neste PR exclusivo
como bytes idênticos da revisão #604 `084290c28805756a88b021ec6de008d52e229e60`, explicitamente revisáveis e
validados por SHA-256. Não são uma promoção de #604, não alteram develop, não transferem nenhum veredito.
A fixture original contém whitespace em literais PostgreSQL e duas linhas em branco; preservam-se os bytes e SHA,
não se normalizam os relatórios nem os SQL históricos para satisfazer uma inspeção de whitespace.

## Coleta única

- A nova automação `.github/workflows/issue-559-c1-isolated.yml` é independente de C0, recusa evento manual, PR, fork,
  workflow não protegido, ambiente self-hosted, qualquer ordinal/tentativa diferente de 1 e qualquer mudança do main.
- O produtor valida via GitHub API o evento Validate PR de push, sua execução única verde no SHA integrado,
  PR de integração exclusiva, os dois pais, árvore idêntica ao head revisado, nosso workflow e histórico singular.
  Autentica também o comentário delegado #8146093162 por ID, issue, autor, timestamps e SHA-256 do corpo original; não é parecer de auditoria.
  Revalida antes de criar contêiner, provisionar fixture e cada preparação de stage. Token somente leitura fica em memória
  no controlador e não chega ao ambiente subprocesso, ao Docker, banco, runtime Prisma ou artefatos.
- Evidência de runtime: digests OCI PG16.16 e Node 20.20.2/amd64 validados por bytes, SRI da lock Prisma 5.22.0,
  engine oficial exato com checksums gzip e ELF, versão/ABI efetivas, runtime/migrations privados e inventários antes/depois.
- A criação de banco só ocorre dentro de um PG novo, rede none, peer local do admin, owner sem elevação, sem portas ou
  montagens externas. O sidecar Node compartilha somente a rede isolada, sem credenciais de serviço. A URL Prisma é
  construída de dados sintéticos gerados pelo produtor; não se recebe endpoint externo. Nenhum deploy de produto.
- O controle inicialmente vazio, o alvo inicialmente vazio e o mesmo alvo após cada transição são observados por sessões
  read-only, catálogo completo e ledger exato; o erro final deve ser P3018/P0001 com um único log servidor etiquetado,
  sentinela/DDL revertidas, ledger de tentativa preservado, sem alteração de catálogo. A limpeza verifica o runner.
- O artefato JSON contém metadados autenticados do run, fontes, digest do transcript e somente fatos sanitizados,
  nunca URLs/senhas/logs brutos. O arquivo de evidência deve ser obtido do run real e conferido em custódia;
  nenhum código local ou sucesso sintético vale como certificado.

Caso qualquer pré-requisito falhe, termina sem mutação adicional (quando possível antes da primeira mutação), faz limpeza
isolada e registra falha. O ordinal 1 é consumido mesmo quando a coleta não chega ao banco: jamais repetir ou resetar.
Se engine, ABI, Docker ou workflow não estiverem disponíveis, confirmar o impedimento concreto e avaliar nova decisão
específica. Esta entrega permanece experimental, sem produção, H406, homologação profissional ou encerramento da #559.


### Prova de disponibilidade antes da integração (28/12/2026)

Referências oficiais Prisma 5.22.0: `packages/fetch-engine/src/downloadZip.ts` documenta checksums com filename;
`packages/fetch-engine/src/utils.ts` e `packages/get-platform/src/getNodeAPIName.ts` fixam URL/nome Linux.
O publisher retornou o caminho exato `./debian-openssl-3.0.x/<basename>`; o parser rejeita outros paths, nomes e
linhas duplicadas. Tanto checksums publicados quanto bytes gzip/ELF ficam fixados para esta coleta:

| Motor | SHA-256 gzip | Bytes gzip | SHA-256 ELF | Bytes ELF |
|---|---|---:|---|---:|
| schema-engine | af3cf33c73a950cdc626f921534f2543bacdb2976add12b1311456f5866dbe15 | 7896069 | cedeae04739cfa085493da2bafb5d1e4da0247fc74f2995a51ee24f20c9890be | 18802864 |
| libquery_engine.so.node | 113c0c2093233206668c7e90183ec6570618972c7d9a8db27447ae9c55620a34 | 7399215 | 35860a5c0fb2f79e7b38c40747c4d212318d97e1910ca528b133c802716de0b8 | 16161048 |

Verificação por bytes oficiais e `readelf -d` (sem executar engines) mostrou ABI OpenSSL 3 para ambos.
A origem real do runtime ainda será revalidada antes da mutação, sem fallback.
Moby docker-v29.4.2 `daemon/container/container_unix.go` (TmpfsMounts/GetMountPoints) e
`daemon/inspect.go` confirmam que HostConfig.Tmpfs e MountPoints inspecionados não são a mesma projeção;
a presença de tmpfs em kernel mountinfo é positivamente exigida, além da proibição de mounts externos.

A imagem slim foi rejeitada antes da integração: oito requisitos de runtime foram examinados pela árvore OCI e a ABI
OpenSSL 3 não existia no slim (prova SHA-256 54c657ce1ab04dbb1694839f9e53d4a774f94271b6a6a2737d8558121cc17c40).
A alternativa oficial `node:20.20.2-bookworm`, amd64, é fixada por index, manifesto e config imutáveis, não tag solta:
- index sha256:8f693eaa7e0a8e71560c9a82b55fd54c2ae920a2ba5d2cde28bac7d1c01c9ba5 (6410 bytes);
- manifest sha256:cacf10e99285cbbc891452e31249c1b5ec3ba225f40028fae946b75aeaf1b66a (2493 bytes);
- config sha256:33ed5ef90e835c40007b658b2d7cb1354b282bffcb53feceb305e9feff1d98e1 (6749 bytes).
A prova offline das oito camadas (398351173 bytes) verificou SHA/size de cada blob e efeitos de whiteout,
sem executar ou extrair a imagem. Prova JSON SHA-256 0606d46906ef4436ef480707e0b5f9d4e7e173cc25649cf666fa57df668d677b.
O filesystem efetivo contém Node 20.20.2, GNU tar, ldd, libssl3/openssl 3.0.19-1~deb12u2 e as bibliotecas
libssl.so.3 SHA-256 59d05945be216348714894906b60b8411e9d8dfdd414c38cb1024e3011bb9630,
libcrypto.so.3 SHA-256 7c3c55df3d0972beaf53a784401711764aa764ad33c360e45bdc27e1c55a275b.
Config.Volumes está ausente; a cadeia do produtor rejeita volume automático e o runtime ainda exige mounts/kernel
namespace autorizados, versão exata e ABI ldd real antes de qualquer banco. Nenhuma instalação de pacote em contêiner.
