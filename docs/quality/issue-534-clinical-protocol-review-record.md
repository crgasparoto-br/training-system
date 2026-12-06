# Roteiro de registro da homologação do protocolo combinado (#534)

**Modelo em branco. Não é parecer clínico, não aprova critérios e não ativa regras.** O [protocolo combined-conflict-v1](../product/combined-training-clinical-protocol-v1.md) e a [issue #534](https://github.com/crgasparoto-br/training-system/issues/534) continuam sendo as fontes de referência. O modelo ajuda a coletar as decisões; não propõe limiares.

## Sete decisões e suas dependências

| ID | Registrar com o profissional responsável | Resultado inicial |
| --- | --- | --- |
| CLIN-403-01 | Critério de intensidade por capacidade, unidade, contexto e contraindicações. | Pendente |
| CLIN-403-02 | Indicador explícito de longão e se a comparação histórica individual é necessária. | Pendente |
| CLIN-403-03 | Padrões/grupos musculares, evidência e unidade da carga relativa, séries e dados ausentes. | Pendente |
| CLIN-403-04 | Relação temporal, janela, inclusão dos limites, base civil/fuso e distinção entre aviso e impeditivo. | Pendente |
| CLIN-403-05 | Evidências estruturadas e combinações de recuperação, sem score composto não homologado. | Pendente |
| CLIN-403-06 | Unidade e comparabilidade do volume, referência histórica e casos sem histórico suficiente. | Pendente |
| CLIN-403-07 | Severidade por combinação, conduta autorizada e eventual condição pré-liberação. | Pendente |

## Registro privado, um por decisão

Preencher uma cópia deste bloco por decisão no registro autorizado da homologação. Não colocar dados de alunos, chaves ou documentos profissionais em issues, PRs ou fixtures. No GitHub, manter apenas a referência que a audiência autorizada possa abrir.

- ID da decisão; código e versão da regra; versão do protocolo e SHA da especificação revisada.
- Capacidades, população e contexto de aplicação; exclusões e contraindicações.
- Campo de origem, unidade, critérios e operandos, limiar ou janela e tratamento de limites. Registrar a distinção entre prescrito e executado quando aplicável.
- Evidência necessária, proveniência, tratamento de dados ausentes e divergências. Não substituir dado faltante por inferência.
- Severidade, justificativa, orientação e o que exige decisão explícita do professor. Indicar se a regra jamais deve bloquear a liberação ou se a decisão sobre bloqueio segue pendente.
- Referência técnico-científica verificável e justificativa da decisão. Registrar se a proposta foi aprovada, rejeitada ou devolvida para complementação.
- Nome e credencial profissional verificáveis, data, referência da assinatura no registro autorizado, vigência, versão que substitui ou regra de aposentadoria.
- Permissões e restrições por `contractId`, sem expor evidência a outra conta.
- Exemplos sintéticos com entradas, origem e resultado esperado: positivo, negativo discriminante e `insufficient_data`. Incluir caso de fronteira e caso que diferencia falso positivo de falso negativo.
- Vínculos para espécimes sintéticos, checagem da evidência e futura PR de implementação. A lista vazia de exemplos não equivale a execução.

## Separação de etapas

1. **Homologação:** recolher as sete decisões e suas assinaturas em referências verificáveis. Uma decisão pendente continua pendente, ainda que o formulário exista.
2. **Implementação:** usar apenas critérios homologados. Manter o catálogo clínico inativo até a etapa de promoção correspondente, com a #403 aberta enquanto faltar evidência.
3. **Validação técnica:** vincular testes discriminantes, autorização, histórico, isolamento e CI ao SHA exato. CI e parecer técnico não substituem a assinatura profissional.
4. **Ativação:** decisão separada e controlada. A prévia temporal da #539 não comprova autorização transacional para liberar treino; nenhuma regra pode alterar agenda, prescrição ou treino por efeito automático. A decisão explícita do professor continua obrigatória quando aplicável.
