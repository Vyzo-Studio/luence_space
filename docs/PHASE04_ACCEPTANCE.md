# LUENCE SPACE — Phase 04 · matriz rastreável (checkpoint 21/12/2026)

**Produção não alterada nesta fase.** A coluna P03 é a linha de base auditada; candidato é uma classificação de trabalho, não homologação. Não promovemos linhas a VERIFIED sem evidência de produção. PASS isolado não equivale a PASS hospedado. A terceira revisão acrescentou termos e eventos (SQL fixture aprovado); a quarta acrescentou a linha do tempo proporcional (SQL fixture PASS; instalação de navegador falhou por HTTP 403 do apt). A quinta acrescenta filtros e notas internas de CRM. Regressão integral da revisão mais recente ainda precisa concluir.

## 196 critérios P03 — preservação individual

| ID | Requisito | P03 (produção) | Candidato | Evidência e próxima verificação | Correção/pendência anterior |
|---|---|---|---|---|---|
| P03-CAD-01 | Tela de cadastro separada e navegação | VERIFIED | VERIFIED | Sem nova prova específica; UI: Tela pública confirmada nos testes 42 combinações. Manter reteste/pendência P03. | - |
| P03-CAD-02 | Nome e sobrenome; edição dos campos | VERIFIED | VERIFIED | Sem nova prova específica; UI: Validação de entrada e digitação A02. Manter reteste/pendência P03. | - |
| P03-CAD-03 | Celular brasileiro com DDD | VERIFIED | VERIFIED | Sem nova prova específica; UI+DOM: Máscara e normalização; restrição SQL no perfil. Manter reteste/pendência P03. | - |
| P03-CAD-04 | E-mail, senha, confirmação e checklist | VERIFIED | VERIFIED | Sem nova prova específica; UI+DOM: Validação cliente comprovada; política hospedada desconhecida. Manter reteste/pendência P03. | - |
| P03-CAD-05 | Mostrar/ocultar senha e erros | VERIFIED | VERIFIED | Sem nova prova específica; UI: Controle e mensagens de formulário testados. Manter reteste/pendência P03. | - |
| P03-CAD-06 | Aceite obrigatório de termos da conta | PARTIAL | PARTIAL | phase04-account-events.sql, src/public.mjs, src/admin-core.mjs: aceite versionado/eventos transacionais internos; revisão atual ainda não homologada, autorização e entrega externa pendentes. | P0-2 |
| P03-CAD-07 | Enviar cadastro público | FAILED | FAILED | Sem nova prova específica; LIVE: signupEnabled=false; POST não ocorre pelo site. Manter reteste/pendência P03. | P0-1 |
| P03-CAD-08 | Criar identidade no Auth, escopo backend 02.2 | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; HIST: Teste autorizado direto retornou 200, sem confirmação; não repetido hoje. Manter reteste/pendência P03. | P0-1 |
| P03-CAD-09 | Impedir envio duplicado real e ativar conta | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Contrato do formulário e sessão isolada; identidade externa não confirmada. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-01 | Tela padrão Acesse sua conta | VERIFIED | VERIFIED | Sem nova prova específica; UI: Tela login publicada e rotas distintas. Manter reteste/pendência P03. | - |
| P03-AUT-02 | Login válido e credencial incorreta | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Auth real local; conta externa confirmada ausente. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-03 | Verificação numérica de e-mail | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Mailpit numérico; falta entrega e verificação externa. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-04 | OTP inválido, vencido e reutilizado | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Expiração real 300s e replay negado local. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-05 | Reenvio e cooldown | BLOCKED | BLOCKED | Sem nova prova específica; ISO: 60s local; provedor e entrega externos pendentes. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-06 | Persistência e expiração da sessão | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Refresh local e teste abas; produção não exercitada. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-07 | Logout e revogação | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Logout local; sessão hospedada não exercitada. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-08 | Solicitar recuperação no site | FAILED | FAILED | Sem nova prova específica; LIVE: recoveryEnabled=false; endpoint isolado funciona. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-09 | Recuperar senha por OTP numérico | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Local passa, externo pendente. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-10 | Alterar senha e rejeitar anterior | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Provedor local passa; login hospedado novo não verificado. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-11 | Política servidor de senha, rate limits e antienumeração | BLOCKED | BLOCKED | Sem nova prova específica; ISO+LIVE+ADVISOR: Regras locais passam; advisor alerta proteção de senhas vazadas; política completa/rate limits/SMTP privados pendentes. Manter reteste/pendência P03. | P0-1 |
| P03-AUT-12 | Refresh entre abas com fallback seguro | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC+UI: Web Locks quando disponível; browsers sem locks exigem ensaio concorrente. Manter reteste/pendência P03. | P0-6 |
| P03-PER-01 | Criar perfil vinculado à identidade | BLOCKED | BLOCKED | Sem nova prova específica; ISO: ls_account cria perfil apenas após e-mail confirmado. Manter reteste/pendência P03. | P0-1 |
| P03-PER-02 | Editar nome e contato | BLOCKED | BLOCKED | Sem nova prova específica; SRC: ls_account_action profile; falta homologação hospedada. Manter reteste/pendência P03. | P0-5 |
| P03-PER-03 | Exibir atendimentos futuros e status | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Conta contém bookings próprios; teste local. Manter reteste/pendência P03. | P0-3 |
| P03-PER-04 | Histórico e detalhes | BLOCKED | PARTIAL | src/public.mjs: histórico e catálogo/preferências ajustados; reteste de ponta a ponta pendente. | P1-2 |
| P03-PER-05 | Cancelar atendimento próprio | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Cancelamento local e restauração de slot. Manter reteste/pendência P03. | P0-3 |
| P03-PER-06 | Remarcar atendimento próprio | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Remarcação atômica local; política de prazo a aprovar. Manter reteste/pendência P03. | P0-3 |
| P03-PER-07 | Gerenciar senha pelo fluxo de recuperação | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Função existe, recovery desligado. Manter reteste/pendência P03. | P0-1 |
| P03-PER-08 | Preferências, correção de dados e privacidade | PARTIAL | PARTIAL | src/public.mjs: histórico e catálogo/preferências ajustados; reteste de ponta a ponta pendente. | P1-4 |
| P03-AGE-01 | Catálogo ativo e preços 85/75/75 | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: ls_catalog 200 e contrato catálogo PASS. Manter reteste/pendência P03. | - |
| P03-AGE-02 | Catálogo identifica durações pendentes | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: F1 150; Blindagem/Banho null; regra local recusa. Manter reteste/pendência P03. | - |
| P03-AGE-03 | Descrições e promoção visível | IMPLEMENTED | PARTIAL | src/public.mjs: histórico e catálogo/preferências ajustados; reteste de ponta a ponta pendente. | P1-3 |
| P03-AGE-04 | Seleção de referência no portfólio e intenção guest | VERIFIED | VERIFIED | Sem nova prova específica; UI: Intenção via sessionStorage; navegação login testada. Manter reteste/pendência P03. | - |
| P03-AGE-05 | Restaurar serviço e referência após login | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Persistência local; falta sessão cliente real. Manter reteste/pendência P03. | P0-1 |
| P03-AGE-06 | Adicionais com duração/preço cumulativos | MISSING | MISSING | Sem nova prova específica; SRC: Sem catálogo/relacionamento de adicionais no booking. Manter reteste/pendência P03. | P1-3 |
| P03-AGE-07 | Resumo serviço, data, início/fim, preço e duração | BLOCKED | BLOCKED | Sem nova prova específica; SRC: bookingView e confirmação; falta produção ponta a ponta. Manter reteste/pendência P03. | P0-3 |
| P03-AGE-08 | Resumo profissional, pagamento, referência e política | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Pagamento/identidade na UI; conferir política versionada e referência no resumo. Manter reteste/pendência P03. | P1-2 |
| P03-AGE-09 | Reserva temporária e expiração | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Hold 5m configuração histórica; expiry local fixture vencida. Manter reteste/pendência P03. | P0-3 |
| P03-AGE-10 | Confirmar e persistir agendamento único | BLOCKED | BLOCKED | Sem nova prova específica; ISO: ls_confirm_hold, ID/status e idempotência local. Manter reteste/pendência P03. | P0-3 |
| P03-AGE-11 | Agendamento visível na conta e no admin | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Teste local de ambos RPCs. Manter reteste/pendência P03. | P0-3 |
| P03-AGE-12 | Questionário alergias/sensibilidades/contraindicações | BLOCKED | BLOCKED | Sem nova prova específica; ISO: intake privado com sim/não/não sei e campos mínimos. Manter reteste/pendência P03. | P0-2 |
| P03-AGE-13 | Condições de unhas e restrições relevantes | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Campos abrangentes de restrição; falta regra explícita revisada pela profissional. Manter reteste/pendência P03. | P0-2 |
| P03-AGE-14 | Consentimento específico e revisão profissional | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Versão e avaliação local; política atual não confirmada. Manter reteste/pendência P03. | P0-2 |
| P03-AGE-15 | Questionário não bloqueia login/conta | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; ISO: ls_account disponível com agenda fechada no teste local; separação no código. Manter reteste/pendência P03. | - |
| P03-AGE-16 | Preferir tratar detalhes de segurança em privado | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Intake prevê declaração privada e avaliação; aprovação legal e teste específico pendentes. Manter reteste/pendência P03. | P0-2 |
| P03-AGE-17 | Indicador etapas, voltar/avançar, retomar após conflito | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Fluxo parte a parte e retry; revisar passo explícito após login. Manter reteste/pendência P03. | P2-1 |
| P03-AGE-18 | Contador de hold e abandono explícito | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: hold/release e timer UI; teste elapsed real e interrupção necessário. Manter reteste/pendência P03. | P0-3 |
| P03-AGE-19 | Créditos históricos e planos sem cobrança duplicada | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC+DOM: Preservação de Alongamento histórico e crédito; provider QA anterior, revalidar sem vendas novas. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-01 | Calendário operacional real público | FAILED | FAILED | Sem nova prova específica; LIVE: booking_ready=false; ls_slots F1 200 []. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-02 | Mês corrente e navegação | BLOCKED | BLOCKED | Sem nova prova específica; SRC: ui.calendar e ls_calendar_month; pós-login não testado hoje. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-03 | Estados disponível, passado, fechado e esgotado | BLOCKED | BLOCKED | Sem nova prova específica; ISO: RPC mensal e regras local; falta cenário cheio e produção. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-04 | Horários disponíveis e ocupados | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Slots livres só; ocupados implícitos; necessário teste real. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-05 | Carregamento e erro de conexão | BLOCKED | BLOCKED | Sem nova prova específica; SRC: Estado loading/erro + retry; falta sessão real. Manter reteste/pendência P03. | P2-1 |
| P03-CAL-06 | Interação móvel com calendário logado | BLOCKED | BLOCKED | Sem nova prova específica; SRC: Componente responsivo; sem browser autenticado desta revisão. Manter reteste/pendência P03. | P2-1 |
| P03-CAL-07 | Fuso America/Sao_Paulo e corte passado | BLOCKED | BLOCKED | Sem nova prova específica; DOM: Funções local_day e timezone; testes unitários. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-08 | 08h–18h30, grade 30min, horizonte 30d e hold 5min | VERIFIED | VERIFIED | Sem nova prova específica; SQL+ISO: SQL 21/12 confirmou jornada, grade, horizonte e hold configurados; duração real do hold e jornada publicada seguem separadamente bloqueadas. Manter reteste/pendência P03. | - |
| P03-CAL-09 | Paridade mensal dez par/jan ímpar e virada | BLOCKED | BLOCKED | Sem nova prova específica; DOM+ISO: Testes mensais e provedor local passaram. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-10 | Bloqueios e exceções respeitados | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Abertura/bloqueio/remoção local; produção não homologada. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-11 | Duração completa e último início F1 16h | BLOCKED | BLOCKED | Sem nova prova específica; ISO: 08h e 16h testados em local. Manter reteste/pendência P03. | P0-3 |
| P03-CAL-12 | Antecedência mínima superior a horário passado | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-INT-01 | Criação cliente sincroniza admin | BLOCKED | BLOCKED | Sem nova prova específica; ISO: RPCs local, sem prova de atualização automática da tela. Manter reteste/pendência P03. | P0-3 |
| P03-INT-02 | Criação manual bloqueia intervalo correspondente | BLOCKED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-4 |
| P03-INT-03 | Bloqueio e remoção recalculam cliente | BLOCKED | BLOCKED | Sem nova prova específica; ISO: API local passou; publicação não validada. Manter reteste/pendência P03. | P0-3 |
| P03-INT-04 | Cancelamento restaura disponibilidade | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Operação cliente local. Manter reteste/pendência P03. | P0-3 |
| P03-INT-05 | Remarcação restaura anterior e ocupa novo | BLOCKED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-4 |
| P03-INT-06 | Hold expira e libera vaga | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Fixture expirado; cinco minutos real do hold não medido. Manter reteste/pendência P03. | P0-3 |
| P03-INT-07 | Alterar duração sem modificar reservas já gravadas | IMPLEMENTED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-3 |
| P03-INT-08 | Duas reservas concorrentes sobrepostas | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Advisory lock, rechecagem e um vencedor local. Manter reteste/pendência P03. | P0-3 |
| P03-INT-09 | Duplo envio e repetição de ID | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Request ID único e idempotência local. Manter reteste/pendência P03. | P0-3 |
| P03-INT-10 | Fechar agenda durante seleção ou hold | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Gate/schedule_control; corrida de fechamento/confirmar precisa ensaio. Manter reteste/pendência P03. | P0-3 |
| P03-INT-11 | Cliente A não lê/modifica cliente B | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Dois usuários e RPC negados local. Manter reteste/pendência P03. | P0-3 |
| P03-INT-12 | Atualização instantânea nas duas telas | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Refresh manual/reconsulta servidor; sem subscription realtime. Manter reteste/pendência P03. | P1-1 |
| P03-AAD-01 | Tela login e nav privada escondida | VERIFIED | VERIFIED | Sem nova prova específica; UI: Smoke publicado 50089883522. Manter reteste/pendência P03. | - |
| P03-AAD-02 | Credenciais válidas de administradora | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Auth local; admin real não autenticado. Manter reteste/pendência P03. | P0-4 |
| P03-AAD-03 | Recuperação dedicada admin | MISSING | MISSING | Sem nova prova específica; SRC: Sem link recuperação no admin; fluxo público desligado. Manter reteste/pendência P03. | P0-1 |
| P03-AAD-04 | Enrolamento e desafio MFA TOTP | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Fatores local; fator verificado hospedado em 17/12 era zero. Manter reteste/pendência P03. | P0-4 |
| P03-AAD-05 | Autorização allowlist e aal2 para conta comum | BLOCKED | BLOCKED | Sem nova prova específica; ISO+HIST: Admin e cliente local rejeitados sem privilégios; fonte exige aal2. Manter reteste/pendência P03. | P0-4 |
| P03-AAD-06 | Acesso anônimo negado a painel e RPCs | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: ls_admin_access/read/booking_clients/reports retornam 401 42501. Manter reteste/pendência P03. | - |
| P03-AAD-07 | Sessão admin, expiração, logout | BLOCKED | BLOCKED | Sem nova prova específica; ISO: API compartilhada, teste sessão real admin pendente. Manter reteste/pendência P03. | P0-4 |
| P03-DASH-01 | Hoje, próximos e pendentes | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: ls_admin_read hoje conta e lista próximos. Manter reteste/pendência P03. | P1-1 |
| P03-DASH-02 | Total de clientes | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: customer_count real. Manter reteste/pendência P03. | P1-1 |
| P03-DASH-03 | Recebido hoje separado de previsões | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Soma receipts na data local; bruto, não líquido. Manter reteste/pendência P03. | P1-5 |
| P03-DASH-04 | Contadores confirmados e concluídos | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-DASH-05 | Cancelados e indicadores cancelamento | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-DASH-06 | Horários livres/ocupação no dashboard | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-DASH-07 | Clientes novos e recorrentes no dashboard | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-DASH-08 | Receita esperada diária | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-5 |
| P03-DASH-09 | Receita mensal registrada e alertas | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-5 |
| P03-ACA-01 | Visão diária | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-1 |
| P03-ACA-02 | Visão semanal | MISSING | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-1 |
| P03-ACA-03 | Visão mensal e navegação | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-ACA-04 | Identificar hoje e estado | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P2-1 |
| P03-ACA-05 | Duração e início/fim visíveis | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-ACA-06 | Identificação cliente, serviço, status | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: appointment renderiza estes campos. Manter reteste/pendência P03. | P1-1 |
| P03-ACA-07 | Intervalos livres/ocupados, fechados/exceções | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-1 |
| P03-ACA-08 | Calendário admin responsivo | BLOCKED | BLOCKED | Sem nova prova específica; SRC: Fixture histórica não comprova sessão real. Manter reteste/pendência P03. | P2-1 |
| P03-AMG-01 | Criar manualmente para cliente elegível | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P0-4 |
| P03-AMG-02 | Cadastrar contato offline e selecionar existentes | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: CRM cria offline, seletor booking_clients exige intake. Manter reteste/pendência P03. | P1-4 |
| P03-AMG-03 | Escolher data e horário realmente livre | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-1 |
| P03-AMG-04 | Confirmar pendente e cancelar | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Status transitions local. Manter reteste/pendência P03. | P0-4 |
| P03-AMG-05 | Concluir atendimento | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Status completed; ensaio financeiro atual necessário. Manter reteste/pendência P03. | P0-4 |
| P03-AMG-06 | Remarcar pelo admin | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P0-4 |
| P03-AMG-07 | Editar atendimento e notas após criação | MISSING | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-2 |
| P03-AMG-08 | Marcar ausência/no-show | MISSING | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-2 |
| P03-AMG-09 | Detalhes e histórico completo | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-2 |
| P03-AMG-10 | Registrar pagamento vinculado | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Financeiro booking_receipt, prova atual pendente. Manter reteste/pendência P03. | P1-5 |
| P03-AVL-01 | Editar abertura/fechamento da jornada | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Form schedule, confirmação; alteração rejeita reservas futuras. Manter reteste/pendência P03. | P0-4 |
| P03-AVL-02 | Dias úteis e alternância | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-AVL-03 | Almoço e pausas pessoais | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-AVL-04 | Feriados, férias e folgas | PARTIAL | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-AVL-05 | Bloquear intervalo e abrir extra | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Exceções locais aprovadas. Manter reteste/pendência P03. | P0-4 |
| P03-AVL-06 | Remover exceções | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Alias corrigido e reteste local. Manter reteste/pendência P03. | P0-4 |
| P03-AVL-07 | Editar exceção existente | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-AVL-08 | Configurar grade, horizonte e tempo de hold | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC+SQL: Valores de produção confirmados 21/12: 30min, 30 dias, 5min; alteração autenticada não exercitada. Manter reteste/pendência P03. | P0-4 |
| P03-AVL-09 | Configurar antecedência mínima | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-AVL-10 | Abrir e fechar agenda | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Controle exige condições compartilhadas; falta MFA real. Manter reteste/pendência P03. | P0-3 |
| P03-AVL-11 | Disponibilidade específica por serviço | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-SVC-01 | Criar serviço | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-SVC-02 | Editar nome e descrição | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-SVC-03 | Editar preço base/promocional | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-SVC-04 | Editar duração serviço | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Ação duration, UI mostra pendências. Manter reteste/pendência P03. | P1-3 |
| P03-SVC-05 | Ativar/desativar temporariamente | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-SVC-06 | Gerir adicionais de serviço | MISSING | MISSING | Sem nova prova específica; SRC: Sem entidade extra/duração cumulativa. Manter reteste/pendência P03. | P1-3 |
| P03-SVC-07 | Gerir imagens por serviço | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Portfólio relaciona serviço, sem imagem principal específica. Manter reteste/pendência P03. | P1-3 |
| P03-SVC-08 | Propagar alteração para site e agenda | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-3 |
| P03-CRM-01 | Listar e buscar nome/telefone | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: CRM filtro client-side. Manter reteste/pendência P03. | P1-4 |
| P03-CRM-02 | Filtros adicionais e paginação | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-4 |
| P03-CRM-03 | Ficha, contatos e preferências | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Nome, telefone, preferência, vínculo e histórico. Manter reteste/pendência P03. | P1-4 |
| P03-CRM-04 | Histórico separado por situação | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-4 |
| P03-CRM-05 | Editar contato e notas internas admin | MISSING | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-4 |
| P03-CRM-06 | Dados segurança e consentimento restritos | BLOCKED | BLOCKED | Sem nova prova específica; ISO: intake_admin e versões privadas; acesso real pendente. Manter reteste/pendência P03. | P0-2 |
| P03-CRM-07 | Correção de dados e solicitações de titulares | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Privacy module; conclusão/retention requer processo. Manter reteste/pendência P03. | P1-4 |
| P03-FIN-01 | Registrar recebimento real, valor acordado/recebido | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: booking_receipt com verified_payment e centavos. Manter reteste/pendência P03. | P1-5 |
| P03-FIN-02 | Pagamento pendente/status por atendimento | PARTIAL | IMPLEMENTED | phase04-finance.sql, src/admin-core.mjs: recebido/pendente, crédito/débito e receita avulsa por serviço; contrato SQL isolado PASS; homologação/vínculo de planos pendentes. | P1-5 |
| P03-FIN-03 | Data/método/histórico de recebimento | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: created_at e methods; CSV. Manter reteste/pendência P03. | P1-5 |
| P03-FIN-04 | Pix e dinheiro | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Métodos separados, caixa para dinheiro. Manter reteste/pendência P03. | P1-5 |
| P03-FIN-05 | Cartão crédito e débito independentes | PARTIAL | IMPLEMENTED | phase04-finance.sql, src/admin-core.mjs: recebido/pendente, crédito/débito e receita avulsa por serviço; contrato SQL isolado PASS; homologação/vínculo de planos pendentes. | P1-5 |
| P03-FIN-06 | Resumo diário semanal mensal por período | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: ls_reports datas e totais; presets/UX faltam. Manter reteste/pendência P03. | P1-5 |
| P03-FIN-07 | Receita monetária por serviço | MISSING | IMPLEMENTED | phase04-finance.sql, src/admin-core.mjs: recebido/pendente, crédito/débito e receita avulsa por serviço; contrato SQL isolado PASS; homologação/vínculo de planos pendentes. | P1-5 |
| P03-FIN-08 | Despesas, caixa, troco, exportação | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Financeiro e CSV; teste actual precisa admin. Manter reteste/pendência P03. | P1-5 |
| P03-FIN-09 | Reembolso/compensação de avulso cancelado | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Lista revisão; refund_plan só plano. Manter reteste/pendência P03. | P1-5 |
| P03-CMS-01 | Portfólio real e mídia publicada leitura | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: 12 imagens lidas pelo probe hosted; catálogo acessível. Manter reteste/pendência P03. | - |
| P03-CMS-02 | Upload e metadados/versão/arquivo/revisão | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: CMS + media RPC; QA local anterior, não escrita real. Manter reteste/pendência P03. | P1-6 |
| P03-CMS-03 | Referências de nail design e categoria | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Portfolio e lookbook; associação de serviço. Manter reteste/pendência P03. | P1-6 |
| P03-CMS-04 | Editar serviços e preços/promos sem código | MISSING | IMPLEMENTED | phase04-admin-core.sql, src/admin-core.mjs: contrato SQL isolado passou (run 50852480561); interface e provedor ainda precisam de evidência final. | P1-3 |
| P03-CMS-05 | Conteúdo promocional institucional | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Texto institucional, não gestão promo específica. Manter reteste/pendência P03. | P1-6 |
| P03-CMS-06 | Informações profissional e contato/social | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Sobre, FAQ, contato/WhatsApp/Instagram; fotos/nome detalhados não completos. Manter reteste/pendência P03. | P1-6 |
| P03-CMS-07 | FAQ e texto institucional | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC: Content versionado; teste publicação/reversão pendente. Manter reteste/pendência P03. | P1-6 |
| P03-NOT-01 | E-mail confirmação de cadastro | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Modelo/SMTP local, não externa. Manter reteste/pendência P03. | P0-1 |
| P03-NOT-02 | E-mail recuperação | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Modelo e Mailpit, não externa. Manter reteste/pendência P03. | P0-1 |
| P03-NOT-03 | Notificação automática de confirmação | MISSING | PARTIAL | phase04-account-events.sql, src/public.mjs, src/admin-core.mjs: aceite versionado/eventos transacionais internos; revisão atual ainda não homologada, autorização e entrega externa pendentes. | P1-7 |
| P03-NOT-04 | Notificação cancelamento | MISSING | PARTIAL | phase04-account-events.sql, src/public.mjs, src/admin-core.mjs: aceite versionado/eventos transacionais internos; revisão atual ainda não homologada, autorização e entrega externa pendentes. | P1-7 |
| P03-NOT-05 | Notificação remarcação | MISSING | PARTIAL | phase04-account-events.sql, src/public.mjs, src/admin-core.mjs: aceite versionado/eventos transacionais internos; revisão atual ainda não homologada, autorização e entrega externa pendentes. | P1-7 |
| P03-NOT-06 | Lembretes de atendimentos | PARTIAL | PARTIAL | phase04-account-events.sql, src/public.mjs, src/admin-core.mjs: aceite versionado/eventos transacionais internos; revisão atual ainda não homologada, autorização e entrega externa pendentes. | P1-7 |
| P03-NOT-07 | Alerta administrativo novo atendimento | PARTIAL | PARTIAL | phase04-account-events.sql, src/public.mjs, src/admin-core.mjs: aceite versionado/eventos transacionais internos; revisão atual ainda não homologada, autorização e entrega externa pendentes. | P1-7 |
| P03-NOT-08 | WhatsApp contato funcional | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Contato configurável, confirmar número/ligação atual. Manter reteste/pendência P03. | P1-6 |
| P03-SEC-01 | Schema perfis, bookings, serviços, exceções e pagamentos | VERIFIED | VERIFIED | Sem nova prova específica; SRC+SQL: Inventário SQL 21/12 confirmou tabelas/colunas do core, inclusive perfis, bookings, serviços, exceções e pagamentos. Manter reteste/pendência P03. | - |
| P03-SEC-02 | Migrations aplicadas e paridade com fonte | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SQL+SRC: 33 migrations listadas; última 20261215164723; equivalência integral das funções com fonte não conferida. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-03 | RLS e grants de tabelas de negócio | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-6 |
| P03-SEC-04 | Bloqueio anônimo RPCs protegidas amostradas | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: 401 em admin_read/access, account, clients, reports, calendar_month. Manter reteste/pendência P03. | - |
| P03-SEC-05 | Definers/search_path e allowlist MFA | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SQL+SRC: 11 RPCs amostradas definer; 9 protegidas sem EXECUTE anon; advisors 6 anon e 71 auth exigem revisão de ACL/search_path/guard. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-06 | Isolamento cliente e saúde por RPC | BLOCKED | BLOCKED | Sem nova prova específica; ISO: Dois usuários e intake admin restrito local. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-07 | Integridade FK/unique/check e índices | IMPLEMENTED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-6 |
| P03-SEC-08 | Transação e proteção concorrente | IMPLEMENTED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-6 |
| P03-SEC-09 | Órfãos e inconsistências em dados atuais | PARTIAL | PARTIAL | Sem nova prova específica; SQL: Core sem clientes/bookings, órfãos nesses dois vínculos 0; não valida consistência da base legada. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-10 | Advisors, plano consulta, backup/restore, logs | PARTIAL | PARTIAL | Sem nova prova específica; SQL+ADVISOR: Advisors retornaram 70+6+71+1 alertas de segurança e 53+15 de desempenho; EXPLAIN, backup/restore, logs e saúde pendentes. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-11 | Sessão segura e rate limiting | PARTIAL | PARTIAL | Sem nova prova específica; SRC+ISO: Web Locks e localStorage; XSS/token exposição e limites hosted não verificados. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-12 | Storage público/privado e uploads | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; SRC+SQL+LIVE: Bucket privado, 4 policies storage, media edge e 404 comprovados; upload/revogação autenticados não exercitados. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-13 | Auditoria de operação | PARTIAL | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P1-4 |
| P03-SEC-14 | Inventário cookies, local/session storage e rede | PARTIAL | PARTIAL | Sem nova prova específica; HIST+SRC: Theme, favorites, access/refresh localStorage, intent sessionStorage; novas cookies/headers/network não recertificados. Manter reteste/pendência P03. | P0-6 |
| P03-SEC-15 | CSP/headers, XSS, CORS, dependências e upload atualizados | NOT TESTED | NOT TESTED | Sem nova prova específica; SRC: Meta referrer e esc helper no fonte; sem teste dinâmico ou auditoria atual de cabeçalhos/dependências e proteção completa. Manter reteste/pendência P03. | P0-6 |
| P03-UX-01 | Público/auth em 7 larguras, 3 engines, 2 temas | VERIFIED | VERIFIED | Sem nova prova específica; UI: 42 combinações 50089495562 aprovadas. Manter reteste/pendência P03. | - |
| P03-UX-02 | Blur Reveal Chrome/WebKit 390/768/1440 claro/escuro | VERIFIED | VERIFIED | Sem nova prova específica; UI: 50088530346 6/6 jobs e screenshots. Manter reteste/pendência P03. | - |
| P03-UX-03 | Navegação pública e entrada admin não autenticada | VERIFIED | VERIFIED | Sem nova prova específica; UI: Smoke publicado 50089883522 sucesso. Manter reteste/pendência P03. | - |
| P03-UX-04 | Painel admin autenticado em 7 larguras/temas | NOT TESTED | NOT TESTED | Sem nova prova específica; SRC: Teste fixture histórico, não produção; sem sessão real. Manter reteste/pendência P03. | P2-1 |
| P03-UX-05 | Calendário cliente e admin com dados reais mobile | NOT TESTED | NOT TESTED | Sem nova prova específica; SRC: Sem sessão/agenda aberta; não há captura autenticada atual. Manter reteste/pendência P03. | P2-1 |
| P03-UX-06 | Teclado, leitor de tela, contraste e targets do admin | NOT TESTED | NOT TESTED | Sem nova prova específica; SRC: Não medido na sessão protegida. Manter reteste/pendência P03. | P2-1 |
| P03-UX-07 | Performance tabelas e consultas admin | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Retorno integral de bookings/clientes e filtragem no browser. Manter reteste/pendência P03. | P2-2 |
| P03-UX-08 | Fluxo profissional dia a dia | PARTIAL | PARTIAL | Sem nova prova específica; SRC: Hoje/agenda/financeiro separados, faltam atalhos e agenda semanal/remarcação. Manter reteste/pendência P03. | P1-1 |
| P03-UX-09 | Cinco destinos de navegação móvel e temas persistidos | VERIFIED | VERIFIED | Sem nova prova específica; UI: Smoke atual e fase01: Início, Serviços, Portfólio, Agendar, Conta. Manter reteste/pendência P03. | - |
| P03-UX-10 | Endurance 10/20/30 min e recuperação de contexto | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; HIST: 8 combinações comprovadas em CI 49432447246, runtime ambiente preservado; não repetido nesta auditoria. Manter reteste/pendência P03. | P2-1 |
| P03-UX-11 | Desktop e seção Larissa, fotos e 3D preservados | IMPLEMENTED | IMPLEMENTED | Sem nova prova específica; HIST+UI: Provas anteriores e smoke atual; comparação pixel a pixel completa não repetida. Manter reteste/pendência P03. | P2-1 |
| P03-UX-12 | Sleep/wake físico, long tasks, memória, frame pacing | NOT TESTED | NOT TESTED | Sem nova prova específica; HIST: Testes endurance CI prévios; sem dispositivo físico ou profiling atual. Manter reteste/pendência P03. | P2-1 |
| P03-DEP-01 | Main e revisão dos nove arquivos publicados | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: 8ea7dcd, todos HTTP 200 MATCH. Manter reteste/pendência P03. | - |
| P03-DEP-02 | Smoke de publicação e backend read-only no CI | VERIFIED | VERIFIED | Sem nova prova específica; CI: 50089883522: ambos jobs success. Manter reteste/pendência P03. | - |
| P03-DEP-03 | Catálogo e Auth settings públicos | VERIFIED | VERIFIED | Sem nova prova específica; LIVE: Settings e ls_catalog 200, email true, confirmation required. Manter reteste/pendência P03. | - |
| P03-DEP-04 | Testes estáticos e domínio na revisão atual | VERIFIED | VERIFIED | Sem nova prova específica; LOCAL: 31+4 testes passaram. Manter reteste/pendência P03. | - |
| P03-DEP-05 | Gate produto completo | FAILED | FAILED | Sem nova prova específica; CI: complete-product failure; 8 evidências bloqueadas. Manter reteste/pendência P03. | P0-3 |
| P03-REA-01 | Fluxo A cadastro completo externo | FAILED | FAILED | Sem nova prova específica; LIVE: Cadastro desligado e OTP externo sem prova. Manter reteste/pendência P03. | P0-1 |
| P03-REA-02 | Fluxo B cliente reserva confirma | FAILED | FAILED | Sem nova prova específica; LIVE: booking_ready false. Manter reteste/pendência P03. | P0-3 |
| P03-REA-03 | Fluxo C admin cria manual e sincroniza | BLOCKED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-4 |
| P03-REA-04 | Fluxo D confirma remarca cancela restaura | BLOCKED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-4 |
| P03-REA-05 | Fluxo E admin completa e registra pagamento | BLOCKED | BLOCKED | Sem nova prova específica; SRC: Sem admin real; ações existentes. Manter reteste/pendência P03. | P0-4 |
| P03-REA-06 | Fluxo F disponibilidade e exceções | BLOCKED | PARTIAL | phase04-admin-core.sql, src/admin-core.mjs: implementação e contrato SQL isolado; cobertura integral e/ou homologação real pendente. | P0-3 |
| P03-REA-07 | Fluxo G segurança e concorrência | BLOCKED | BLOCKED | Sem nova prova específica; ISO+LIVE: Anon negado; dois clientes local; real bloqueado. Manter reteste/pendência P03. | P0-6 |
| P03-REA-08 | Fluxo H recuperação com e-mail externo | FAILED | FAILED | Sem nova prova específica; LIVE: Recovery desligado. Manter reteste/pendência P03. | P0-1 |

Distribuição candidata (não é homologação): BLOCKED: 54, FAILED: 7, IMPLEMENTED: 57, MISSING: 3, NOT TESTED: 5, PARTIAL: 47, VERIFIED: 23.

## 48 critérios históricos independentes (02.1/02.2)

Mantidos os status históricos e suas evidências; não somar aos 196 nem imputar novo PASS/FAIL. Na Phase 04 os 48 permanecem sem nova recertificação integral hospedada. Os contratos isolados não substituem o teste externo.

| ID | Critério | 02.1 | 02.2 | Categoria | Evidência / causa histórica | Correção e verificação |
|---|---|---|---|---|---|---|
| A01 | Abrir cadastro | PASS | PASS | — | Tela independente publicada. | Preservar e retestar nas regressões afetadas. |
| A02 | Digitar nos campos | PASS | PASS | — | Digitação com dados fictícios na prévia, sem envio. | Preservar e retestar nas regressões afetadas. |
| A03 | Celular brasileiro | PASS | PASS | — | Digitação nacional e +55, exclusão e normalização. Colagem pelo sistema operacional sem teste manual. | Preservar e retestar nas regressões afetadas. |
| A04 | Regras da senha | PASS | PASS | — | Lista atualizada durante digitação. | Preservar e retestar nas regressões afetadas. |
| A05 | Confirmação | PASS | PASS | — | O teste detectou divergência e aceitou a correção. | Preservar e retestar nas regressões afetadas. |
| A06 | Erros de validação | PASS | PASS | — | Sete campos inválidos e mensagens locais verificados no teste de interface. | Preservar e retestar nas regressões afetadas. |
| A07 | Habilitar envio | FAIL | FAIL | PRODUCTION_CONFIGURATION | Envio público continua fechado; contrato habilitado passou isoladamente. | R1+R2; após entrega/aceite real, ativar signup; enviar formulário válido e obter 200, sem sessão antes de confirmar. |
| A08 | Requisição de cadastro | BLOCKED | BLOCKED | PRODUCTION_CONFIGURATION | POST direto ao Auth hospedado HTTP 200, sem sessão; não foi iniciado pelo formulário público. | R1+R2; habilitar e capturar POST real do formulário com dados válidos. |
| A09 | Criar identidade | BLOCKED | PASS | AUTHENTICATION | Nova identidade sintética autorizada comprovada com consulta agregada; email ainda não confirmado. Não implica conta operacional. | Fechar B03/C01 separadamente; repetir cadastro público após liberação. |
| A10 | Persistir perfil | BLOCKED | BLOCKED | AUTHENTICATION | Perfil local consistente; nova identidade hospedada não confirmada. | R1+R2; confirmar, entrar, obter ls_account e verificar vínculo auth.uid/persistência. |
| A11 | Evitar duplicação | PASS | PASS | — | Dois envios simultâneos produziram uma requisição no teste do formulário habilitado. | Preservar e retestar nas regressões afetadas. |
| B01 | Despachar confirmação | BLOCKED | BLOCKED | SMTP | Auth aceitou pedido e gravou confirmation_sent_at; não prova entrega SMTP. | R1; checar log do provedor e recebimento do e-mail correto. |
| B02 | Receber fora da equipe | BLOCKED | BLOCKED | SMTP | Endereço de teste externo autorizado; recebimento ainda não comprovado. | R1; validar recebimento em caixa autorizada e remetente, formato numérico e expiração. |
| B03 | Ativar por código | BLOCKED | BLOCKED | AUTHENTICATION | Sem OTP hospedado confirmado; autenticação isolada aprovada anteriormente. | R1; usar OTP real em ambiente seguro, verificar email_confirmed_at e sessão. |
| B04 | Recusar código incorreto | BLOCKED | BLOCKED | AUTHENTICATION | Rejeição local prévia; não testada no ambiente hospedado. | R1; uma tentativa controlada de código incorreto deve falhar sem sessão. |
| B05 | Recusar código vencido | NOT TESTED | BLOCKED | TEST_ENVIRONMENT | Etapa CI de provedor isolado passou: OTP expirou após 300s efetivos, código antigo/reutilizado rejeitado e novo aceito; falta produção. | R1; após confirmação de configuração, aguardar expiração real hospedada e rejeitar código; repetir com novo. |
| B06 | Recusar reutilização | BLOCKED | BLOCKED | AUTHENTICATION | Reutilização rejeitada no Auth local, sem consumo externo. | R1; tentar reutilizar OTP consumido no teste controlado; sem autorização. |
| B07 | Reenviar código | BLOCKED | BLOCKED | SMTP | Novo envio externo não comprovado. | R1; reenviar depois do cooldown, receber novo código, invalidar o anterior. |
| B08 | Intervalo do reenvio | BLOCKED | BLOCKED | AUTHENTICATION | Contagem regressiva local prévia; limite real novo em CI pendente. | R1; testar botão e resposta de rate limit antes de 60s, enviar após janela. |
| C01 | Entrar com senha válida | BLOCKED | BLOCKED | AUTHENTICATION | Nenhuma sessão cliente hospedada confirmada; login independe da agenda. | R1; confirmar e entrar com credenciais sintéticas legítimas, sem abrir agenda. |
| C02 | Recusar senha incorreta | BLOCKED | BLOCKED | AUTHENTICATION | Senha errada/antiga recusada isoladamente; sem cliente confirmado hospedado. | R1; após confirmar, login com senha errada deve falhar. |
| C03 | Conta sem confirmação | BLOCKED | BLOCKED | AUTHENTICATION | Auth hospedado devolveu HTTP 400 email_not_confirmed com senha correta; mensagem de UI hospedada ainda não exercitada (Chromium local incompleto). | R1; testar no formulário público e verificar ausência de token/sessão. |
| C04 | Restaurar sessão | BLOCKED | BLOCKED | AUTHENTICATION | Recarga isolada passa; sessão hospedada não obtida. | R1; entrar, recarregar, conferir recuperação de sessão. |
| C05 | Expiração | BLOCKED | BLOCKED | AUTHENTICATION | Refresh concorrente simulado/local; expiração hospedada não exercitada. | R1; aguardar prazo real ou refresh legítimo, conferir falha segura após revogação. |
| C06 | Encerrar sessão | BLOCKED | BLOCKED | AUTHENTICATION | Logout isolado/simulado; falta sessão hospedada. | R1; sair, verificar sessão local apagada e refresh revogado. |
| C07 | Isolar clientes | BLOCKED | BLOCKED | DATABASE | RLS hospedada ativa e UPDATE direto negado por grants; dois clientes isolados passaram. | R1; segunda identidade sintética autorizada, provar RPC/leituras cruzadas negadas. |
| D01 | Solicitar recuperação | FAIL | FAIL | PRODUCTION_CONFIGURATION | Solicitar código público fechado; recover local comprovado. | R1; ativar flag própria após entrega/controle do fluxo e solicitar recuperação externa. |
| D02 | Receber recuperação | BLOCKED | BLOCKED | SMTP | Apenas entrega isolada previamente comprovada. | R1; caixa externa confirma recuperação, destinatário/remetente corretos. |
| D03 | Aceitar código válido | BLOCKED | BLOCKED | AUTHENTICATION | Código válido aceito isoladamente. | R1; OTP real retorna sessão de recuperação, sem sessão persistente comum. |
| D04 | Recusar código inválido | BLOCKED | BLOCKED | AUTHENTICATION | Código inválido rejeitado no provedor isolado. | R1; invalidar uma tentativa controlada sem alterar senha. |
| D05 | Trocar senha | BLOCKED | BLOCKED | AUTHENTICATION | Troca isolada funciona; nenhuma sessão de recuperação hospedada. | R1; substituir senha sintética pelo fluxo real e verificar logout global. |
| D06 | Revogar senha anterior | BLOCKED | BLOCKED | AUTHENTICATION | Senha anterior rejeitada isoladamente. | R1; após alteração, login usando senha antiga deve falhar. |
| D07 | Autenticar com nova senha | BLOCKED | BLOCKED | AUTHENTICATION | Nova senha aceita isoladamente. | R1; entrar no site com nova senha, sair com segurança. |
| E01 | Restaurar serviço | BLOCKED | BLOCKED | AUTHENTICATION | Molde F1 persiste até cadastro/recarga públicos; login não validado. | R1; iniciar por serviço, entrar e aferir intenção restaurada. |
| E02 | Restaurar referência | BLOCKED | BLOCKED | AUTHENTICATION | Referência restaurada no login local, não hospedado. | R1; iniciar a partir de look e validar restauração após conta confirmada. |
| E03 | Concluir questionário | BLOCKED | BLOCKED | LEGAL_INFORMATION | Zero políticas publicadas e zero dados empresariais confirmados; questionário sintético local funciona. | R3; aprovação dos textos e consentimento específico; autenticar cliente e testar não/sim/não sei. |
| E04 | Acessar calendário | FAIL | FAIL | PRODUCTION_CONFIGURATION | booking_ready=false, configuração e política pendentes. | R3+R4; publicar políticas e abrir agenda com admin MFA; calendário real com F1 elegível. |
| E05 | Conferir horários | BLOCKED | BLOCKED | BUSINESS_INFORMATION | F1 150 min, demais durações não informadas. Grade e paridade verificadas localmente. | R3+R4; consultar calendário/RPC em data elegível, indisponível e esgotada; validar 08–18h30, último início 16h para F1. |
| E06 | Criar agendamento | BLOCKED | BLOCKED | OWNER_AUTHORIZATION | Hold e confirmação isolados aprovados; sem agendamento real autorizado. | R4+R5; somente após autorização expressa, reservar horário de teste, confirmar, provar ID, limpar. |
| E07 | Impedir sobreposição | BLOCKED | BLOCKED | DATABASE | Disputa concorrente e expiração isoladas aprovadas. | R4+R5; disputa controlada por dois clientes, uma única reserva, verificar liberação. |
| E08 | Sincronizar administração | BLOCKED | BLOCKED | AUTHENTICATION | Admin local com aal2 visualiza booking; nenhum fator admin hospedado. | R4+R5; admin legítimo com MFA deve visualizar o próprio agendamento controlado. |
| E09 | Cancelar e remarcar | BLOCKED | BLOCKED | OWNER_AUTHORIZATION | Cancelamento/remarcação atômicos comprovados isoladamente. | R4+R5; reagendar sem perda no conflito, cancelar reserva controlada, confirmar liberação. |
| F01 | Login administrativo | BLOCKED | BLOCKED | AUTHENTICATION | Tela admin protegida, uma identidade admin confirmada, nenhum fator verificado. | R4; login e MFA no painel real, validar RPCs protegidos, expiração e logout. |
| F02 | Exigir MFA | PASS | PASS | — | Função hospedada exige aal2. Acesso sem MFA rejeitado no teste isolado. Zero fatores verificados na produção. | Preservar e retestar nas regressões afetadas. |
| F03 | Conferir revisão | PASS | PASS | — | 13 URLs comparadas byte a byte, inclusive consultas de versão. | Preservar e retestar nas regressões afetadas. |
| F04 | Interface publicada | PASS | PASS | — | Login, aviso prévio de cadastro e recuperação verificados. Não implica envio funcional. | Preservar e retestar nas regressões afetadas. |
| F05 | Erros críticos nas páginas visitadas | PASS | PASS | — | Sem exceção na validação publicada indicada abaixo. O WebKit local registrou falhas de acesso ao catálogo. O teste publicado de autenticação passou nos três navegadores. | Preservar e retestar nas regressões afetadas. |
| F06 | Regressão integral | BLOCKED | BLOCKED | EXTERNAL_SERVICE | Regressão integral depende de jornadas hospedadas e reteste visual. | R1–R5; repetir matriz integral e concluir somente com evidência real. |

## Evidências e dependências

- CI SQL isolado: https://github.com/Vyzo-Studio/luence_space/actions/runs/50852480561 (sql-contract e actual-provider aprovados na revisão f26ea52, incluindo 42 combinações autenticadas e 300 segundos reais de hold).
- Terceira revisão f5d5484: https://github.com/Vyzo-Studio/luence_space/actions/runs/50854276921 — sql-contract PASS, actual-provider pendente no checkpoint; regressão Phase 02: https://github.com/Vyzo-Studio/luence_space/actions/runs/50854276774.
- Quarta revisão e4367e4: https://github.com/Vyzo-Studio/luence_space/actions/runs/50855026328 — SQL PASS, actual-provider falhou na dependência de instalação de navegador (HTTP 403); reteste necessário.
- Candidato: feat/luence-phase04; sem alterações em main ou banco hospedado.
- SMTP externo/OTP, MFA administradora, confirmação do negócio, política de conta/intake e durações não fornecidas, backup/restore, autorização e configuração de entrega e homologação hospedada continuam pendentes.
- Adicionais com preço/duração, mídia por serviço, fluxo offline completo de intake, política de reembolso/no-show para plano, atualização realtime, CMS integral, segurança e UX final ainda exigem trabalho. Linha do tempo proporcional diária/semanal implementada, ainda sem prova CI na quarta revisão.
