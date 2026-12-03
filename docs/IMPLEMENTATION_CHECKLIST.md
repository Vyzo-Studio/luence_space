# Admin 4.0 — checkpoint

Main de origem ce626bd0e887630162858e4ebc65037901955882; integração de a8b6166a19ad256cdb19ccc332b294665929fb55, preservando o login main via luence_admin_dashboard_summary e os ativos corrigidos. GNG ref 0b86b177, read-only. 95 frames inspecionados; matriz individual em GNG_REFERENCE_95_FRAMES.md.

- Implementado: integração do shell/financeiro e assinaturas em branch; confirmação explícita de recebimento na interface, preencher saldo, atalhos de dinheiro, busca normalizada por nome/serviço/plano/referência, limpar, contagem, períodos hoje/mês/ano, navegação por hash.
- Testes: suites anteriores passaram com mocks; novas verificações incluídas; não representam Auth real. SQL das quatro migrações já aplicado em execução anterior; nenhuma migração nova neste checkpoint.
- Pendências críticas: testar login real, agenda concorrente, bloqueios, reagendamento, estorno e legado financeiro; confirmação de pagamento no backend não ampliada neste checkpoint. CMS/galeria/profissionais/estoque/fornecedores e 120 cenários completos pendentes. Não publicar como completo.
- Não aplicável: dados, identidade e horários automáticos da GNG; checkout online. Nenhum dado comercial importado.

## QA checkpoint
- Execução 47131030212: checks e browser aprovados (backend simulado). Consulta real ao banco: 19/19 tabelas RLS; seis RPCs sem execute para anon; UID administrativo existente acessa dashboard e relatório, não é admin HAUS. Não comprova login real no navegador.
- Correção adicional: voltar/avançar sem inserir histórico no popstate, confirmação de recebimento invalidada se valor/data mudar, mensagens de permissão separadas de conexão. Novo teste em CI.
