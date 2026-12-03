# Admin 4.0 — checkpoint

Main de origem ce626bd0e887630162858e4ebc65037901955882; integração de a8b6166a19ad256cdb19ccc332b294665929fb55, preservando o login main via luence_admin_dashboard_summary e os ativos corrigidos. GNG ref 0b86b177, read-only. 95 frames inspecionados; matriz individual em GNG_REFERENCE_95_FRAMES.md.

- Implementado: integração do shell/financeiro e assinaturas em branch; confirmação explícita de recebimento na interface, preencher saldo, atalhos de dinheiro, busca normalizada por nome/serviço/plano/referência, limpar, contagem, períodos hoje/mês/ano, navegação por hash.
- Testes: suites anteriores passaram com mocks; novas verificações incluídas; não representam Auth real. SQL das quatro migrações já aplicado em execução anterior; nenhuma migração nova neste checkpoint.
- Pendências críticas: testar login real, agenda concorrente, bloqueios, reagendamento, estorno e legado financeiro; confirmação de pagamento no backend não ampliada neste checkpoint. CMS/galeria/profissionais/estoque/fornecedores e 120 cenários completos pendentes. Não publicar como completo.
- Não aplicável: dados, identidade e horários automáticos da GNG; checkout online. Nenhum dado comercial importado.

## QA checkpoint
- Execução 47131030212: checks e browser aprovados (backend simulado). Consulta real ao banco: 19/19 tabelas RLS; seis RPCs sem execute para anon; UID administrativo existente acessa dashboard e relatório, não é admin HAUS. Não comprova login real no navegador.
- Correção adicional: voltar/avançar sem inserir histórico no popstate, confirmação de recebimento invalidada se valor/data mudar, mensagens de permissão separadas de conexão. Novo teste em CI.

- CI 47131735739: checks e browser passaram, incluindo confirmação invalidada e histórico voltar/avançar. Backend simulado nos testes de navegador.
- Migração 20261203145446 luence_admin4_interval_integrity aplicada após teste transacional: intervalos concluídos ocupam agenda, horários fora 08–18 e não alinhados aos 30 minutos rejeitados, encerramento às 18 exato permitido, reservas expiradas liberam. Readback: overnight_blocked=true, exact_close_conflict=false, QA rows=0. Não equivale a teste de concorrência simultânea.
- GNG: as 12 migrações nominadas no protocolo foram recuperadas para inspeção estrutural; destaque: unicidade de meio, advisory lock por request, row locks, revogação de legado, data efetiva, fechamento original e completed na disponibilidade. Nenhuma executada em Luence.

## Customer Experience 2.0
- Base 2c3142b, migração 20261203153342, portal responsivo e proteção de identidade. Ver docs/MEMBERSHIP_CHECKLIST.md para critérios e bloqueios. Sem alterações de configuração Auth compartilhada e sem pagamentos online.

- CX V2: migrações 20261203154005 e 20261203154056 aplicadas após rollback aprovado; CRM, solicitações de cancelamento/reagendamento, decisão administrativa e histórico no portal. CI 47140557587 aprovado para portal antes da integração final. Phone Auth desativado por diagnóstico público. Sem recursos pagos ou alteração HAUS/GNG.

- Gate CX V2: CI 47141740664 aprovado; oito suítes SQL e teste adicional com papéis anon/authenticated aprovados, RLS 20/20. Advisor com INFO/WARN esperados e revisão integral pendente. Registrar nova publicação apenas após readback do GitHub Pages; Auth real e concorrência seguem pendentes. Ver docs/MEMBERSHIP_CHECKLIST.md.

## Painel ADM unificado
- Integração nativa em admin3.html: agenda e ações originais, criação manual, bloqueio e desbloqueio, alertas periódicos, caixa, relatórios, auditoria, CRM, planos, contratos e solicitações. Um shell e uma sessão, sem iframe. Título solicitado: Painel ADM | Luence Space.
- Migração 20261203163915 adiciona telefone e método ao RPC administrativo de agenda existente, com teste transacional de autorização e readback aprovado.
- Pagamentos presenciais exclusivamente; nenhum gateway. Rotas anteriores preservadas para compatibilidade até validação da integração; novo painel não navega para elas.
- QA integrado e publicação pendentes nesta etapa.

- Testes de integração ampliados: confirmar, recusar, cancelar, concluir crédito, pagamento misto, cadastro manual, bloqueio/desbloqueio, CRM e aprovação de alteração no mesmo documento, navegação e limpeza de sessão. Testes browser usam fixtures; não registram pagamentos reais.
