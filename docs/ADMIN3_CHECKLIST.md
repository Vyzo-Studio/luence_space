# Admin 3.0 — checklist persistente
Base 767738e (membership), main afd2ee0. Branch feat/luence-admin-3. Pagamentos presenciais exclusivamente. Status não equivale a aprovação em produção.
| ID | Módulo | Referência | Estado | Evidência / pendência |
|---|---|---|---|---|
| A00 | Identidade GNG | repo ID 1386408674; README; commit 0b86b177 | VERIFICADO | alias e canonical coincidem |
| A01 | Auditoria | GNG admin.js 1450–1740, 1811–2667, 3277–3354, 5395–5836; business.js 1370–1477 | PARCIAL | arquivos principais recuperados, análise de fluxos selecionados; falta linha a linha integral, CSS, SQL, testes |
| A02 | HAUS | docs e implementação membership analisadas na entrega anterior | PARCIAL | referência read-only, sem alteração |
| B01 | Autorização | GNG UID | IMPLEMENTADO | RPC access + require_admin; sem RBAC granular |
| B02 | Shell | navegação existente Luence | EM TESTE | admin3.html/css/js, 5 vistas, tema, links para gestão existente |
| C01 | Agenda | GNG admin-calendar.js 455–567; Luence admin.js 1072 | IMPLEMENTADO PARCIAL | consulta dia/semana/mês/lista, filtros; operações existentes via link; reagendamento e profissionais pendentes |
| C02 | Disponibilidade | GNG RPCs e Luence interval_has_conflict | PENDENTE | centralização, completed, concorrência e regras configuráveis |
| D01 | CRM/contas/assinaturas | PR #2 | IMPLEMENTADO COM VERIFICAÇÃO PARCIAL | SQL + browser mock anteriores, Auth real pendente |
| E01 | Recebimentos | GNG admin.js 3094–3615, 4054 | EM TESTE | split, partial, change, snapshot price; SQL inicial passou |
| E02 | Caixa | GNG admin.js 5743–5836 | EM TESTE | fundo inicial, suprimento, sangria, fechamento contado, ajuste posterior; SQL rollback passou |
| E03 | Relatório | GNG admin-business.js 1370–1477 | EM TESTE | efetivo por data, despesas pagas, fontes unificadas, CSV resumo |
| E04 | Estornos/contas a pagar | GNG migrations | PENDENTE | operação compensatória, ajustes, ciclos |
| F01 | Estoque/fornecedores | protocolo | PENDENTE | ledger e integração |
| G01 | CMS/serviços | GNG admin-business.js 804–1239 | PENDENTE | PR #1 catálogo separado, não mesclado |
| H01 | Promoções/reviews/fidelidade/espera | protocolo | PENDENTE | sem interface fictícia |
| H02 | Notificações | GNG admin-notifications.js 1064–1297 | PENDENTE | preservar polling original |
| I01 | QA | GitHub Actions | EM TESTE | SQL rollback aprovado, 6/6 tabelas RLS sem acesso direto; CI nova pendente |
| J01 | Deploy | GitHub Pages | PENDENTE | main intocada; validar Auth, concorrência e QA real |

## V6
- Ver docs/IMPLEMENTATION_CHECKLIST.md para mapa de destinos e persistência CMS. Arquivos legados preservados; admin3 continua canônico. CMS parcial sem upload novo; teste real e visual ainda em execução.

- V6: CI 47196746204 aprovado; 13 suítes SQL sem erro após correção de fixture, duas migrações CMS aplicadas e 30 capturas no artefato 15769802943. Ver ADMIN6_CHECKLIST.md para matriz. A publicação V6 deve ser confirmada separadamente do CI.
