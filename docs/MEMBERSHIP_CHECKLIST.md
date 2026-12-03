# Checklist Membership V1
- [x] Identificar main, PR Luence 2.0, Supabase e referência HAUS somente leitura
- [x] Migração isolada, oito tabelas RLS, grants, snapshots e RPCs
- [x] Teste SQL em rollback com dados sintéticos
- [x] Aplicação da migração e readback de permissões
- [x] Código de cadastro, login, recuperação e perfil
- [x] Código do catálogo, solicitações e painel de cliente
- [x] Código do painel de gestão, plano, atribuição, pagamento parcial/integral, uso e devolução
- [ ] Validar redirecionamentos reais de Auth, SMTP, confirmação e recuperação
- [x] Verificar permissões efetivas com SET LOCAL ROLE anon e authenticated; sem acesso a dados privados da Luence/HAUS na amostra testada
- [ ] Validar suíte Chromium com backend simulado (10 larguras, cliente e admin)
- [ ] Validar navegação, segurança e fluxos em navegador real com Supabase Auth
- [x] Integrar reserva/expiração/cancelamento/conclusão à agenda existente (sem duplicação de receita), teste transacional em rollback e migração aplicada
- [x] Implementar tela de agendamento do cliente, escolha avulso/crédito e identificação no painel de agenda
- [ ] Testar essas telas no navegador com usuários autenticados
- [ ] Teste de concorrência real com duas sessões
- [x] Cadastro offline, convite de uso único, vínculo histórico administrativo, renovação, cancelamento/arquivo e restauração (SQL + interface)
- [ ] Notificações, ciclos recorrentes, estorno, reagendamento atômico e solicitação de cancelamento confirmado
- [ ] Validar vínculo histórico, cancelamento com reserva ativa e renovação em navegador autenticado
- [ ] Relatórios detalhados e aprovação de políticas comerciais
- [ ] Integrar com Luence 2.0 sem sobrescrever alterações
- [ ] QA dos 36 cenários completos e publicação verificada

## Restrição comercial
- [x] Pagamentos exclusivamente presenciais: avisos na área da cliente e no formulário administrativo.
- [x] Checkout, gateway, links de pagamento e cobrança automática excluídos do escopo (não são pendências).
- [ ] Validar o fluxo de registro manual presencial em navegador autenticado.
