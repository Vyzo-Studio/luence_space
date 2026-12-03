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

## Customer Experience 2.0 — execução atual
- [x] Auditoria da main 2c3142b e deploy/CI anterior aprovados (47132392228/47132395190); projeto compartilhado ativo, 19/19 tabelas RLS, zero clientes e contratos na auditoria.
- [x] Migração 20261203153342 aplicada após teste rollback: normalização BR E.164, identidade verificada, perfil idempotente, duas contas com telefone de contato compartilhado sem fusão, me com histórico e dados minimizados.
- [x] Portal V2: navegação em seis áreas, próximo atendimento, créditos, vencimento, recibos, histórico, calendário .ics, contato, atualização ao foco, relógio ancorado no servidor e limpeza de dados ao sair. Código em branch; QA novo em execução.
- [ ] OTP real: provedor e templates não confirmados; gate SQL phone_login_enabled=false; acesso email explicitamente temporário. Não alterar configurações compartilhadas sem autorização. Testar recuperação, mudança de número, MFA/alternativa e limites antes de ativar.
- [ ] CRM detalhado, solicitações confirmadas, reagendamento atômico, notificações persistentes, renovação específica, estornos, concorrência e Auth real. Não considerar completos.

### Evidência adicional V2
- [x] Auth público consultado em CI 47140557587: phone=false, email=true, disable_signup=false, phone_autoconfirm=false, email_autoconfirm=false. Provedor desativado, não inferido. Nenhum OTP enviado; nenhuma configuração compartilhada alterada.
- [x] CI 47140557587: checks, navegador (mock, 11 larguras × 2 perfis e admin3) e diagnóstico público de Auth passaram antes das solicitações de alteração.
- [x] Seis suítes SQL executadas no banco real com rollback, sem erro; readback zero clientes/contratos/usuários QA, anon me=false, acesso direto ao helper de identidade=false.
- [x] Migração 20261203154005: solicitações auditáveis, aprovação/recusa, reagendamento transacional com locks por data, conflito preserva reserva e crédito; cancelamento aprovado libera crédito. Primeiro ensaio falhou por sintaxe, corrigido antes de aplicar; segundo ensaio passou. Teste concorrente real ainda pendente.
- [x] Migração 20261203154056: CRM busca por telefone formatado, vínculo/estado de verificação, plano ativo e próximo atendimento; isolamento admin testado. Interface integrada ao painel de assinaturas; testes novos em execução.
- [ ] Validação Auth real, recuperação e troca de número com verificação alternativa, notificações persistentes gerais, preferências e consentimentos, ciclos, estornos, concorrência simultânea e QA autenticado produção. Não habilitar phone-only antes de validar sessão/fatores contra reatribuição de número.

### Gate de entrega
- [x] CI 47141740664: checks, browser (mock, 11 larguras cliente/admin, 14 larguras admin3) e provider-readonly passaram. Novas verificações de solicitação de alteração, decisão admin, CRM e limpeza de dados incluídas.
- [x] Regressão final das oito suítes SQL executada após as três migrações, todas sem erro. Teste adicional com SET LOCAL ROLE anon/authenticated aprovado; 20/20 tabelas privadas com RLS, acesso direto a change_requests=false e anon execute=false para solicitação/decisão. Zero clientes, contratos, solicitações e usuários QA remanescentes antes do teste adicional (revertido).
- [x] Advisor de segurança consultado: INFO para RLS sem políticas (schemas privados com negação direta intencional); WARN para RPCs SECURITY DEFINER executáveis por papéis API (endpoints explicitamente controlados; revisão integral pendente). Não declarar ausência de alertas.
- [ ] Gate OTP: Phone Provider desativado. Acessar Authentication > Sign In / Providers > Phone; validar impacto no projeto compartilhado, selecionar Twilio/Twilio Verify com conta e canal WhatsApp aprovados, template, custo, limites, CAPTCHA, confirmação obrigatória e recuperação por fator alternativo. Não habilitar o gate SQL nem expor UI de OTP antes de teste de entrega real e revisão de autenticação/AMR e troca de titularidade. Referências: https://supabase.com/docs/guides/auth/phone-login , https://supabase.com/docs/guides/auth/passwords , https://supabase.com/docs/guides/auth/rate-limits , https://supabase.com/docs/guides/security/production-checklist .
- [ ] Logout, login, recuperação e redirecionamentos com Auth real; testes de concorrência simultânea, fechamento/reabertura e estorno, políticas LGPD, notificações persistentes gerais, MFA e atualização segura de contato. Autenticação por telefone não entregue em produção. Não confundir mock com QA autenticado.
