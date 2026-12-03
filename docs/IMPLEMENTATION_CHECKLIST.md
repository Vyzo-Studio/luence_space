# Checklist Luence Space 2.0

Status: IMPLEMENTADO = código na branch, não equivale a teste em produção.

| ID | Prioridade | Módulo | Status | Critério / dependências |
|---|---|---|---|---|
| A01 | P0 | Identidade GitHub/Supabase | VERIFICADO | HEAD e URL correspondem; ver auditoria |
| A02 | P0 | Auditoria RPC/RLS | EM TESTE | Inspecionar todas as definições, grants, isolamento entre marcas, testes negativos |
| A03 | P0 | Agenda e concorrência | PENDENTE | Validar corrida, expiração, fim do expediente, bloqueios, sem dados reais |
| C01 | P0 | API pública | IMPLEMENTADO | script.js: header apikey para chave nova; teste real pendente |
| C02 | P0 | Disponibilidade | IMPLEMENTADO | script.js: rejeitar resposta obsoleta, falha fecha envio; teste de corrida pendente |
| C03 | P1 | Telefone | IMPLEMENTADO | script.js/admin.js: não truncar DDD/número; teste unitário incluído |
| C04 | P1 | WhatsApp | IMPLEMENTADO | script.js: link explícito pós-RPC, sem popup prévio; teste E2E pendente |
| C05 | P1 | Admin | IMPLEMENTADO | admin.js/admin.html: polling não sobreposto, remoção de prefill; teste sessão pendente |
| C06 | P0 | Reserva com expiração real | PENDENTE | RPC compatível retorna expiração, snapshots e token; não reiniciar na atualização |
| D01 | P1 | Design system, assets, responsividade | PENDENTE | Preservar marca e rotas |
| P01a | P1 | Catálogo público | IMPLEMENTADO | index.html/script.js: IDs estáveis, nomes, valores, duração e promoção obtidos do RPC; teste navegador pendente |
| P01b | P1 | Detalhes, portfólio, sobre, FAQ, contato | PENDENTE | Dados aprovados e CMS |
| B01 | P0 | Agenda central, reserva em etapas, gestão cliente, espera | PENDENTE | C06/A03, testes concorrentes |
| M01 | P0 | Auth, permissões, calendário e gestão admin | PENDENTE | A02/A03 |
| M02 | P1 | CRM, serviços, financeiro, checkout e estoque | PENDENTE | Migrações aditivas, histórico, idempotência |
| M03 | P2 | CMS, portfólio, avaliações, notificações, retenção, relatórios | PENDENTE | Permissões, dados reais |
| Q01 | P1 | SEO, WCAG, performance, PWA opcional | PENDENTE | Medições e revisão manual |
| Q02 | P0 | CI e regressão | EM TESTE | Sintaxe e testes unitários iniciais; 60 cenários do briefing pendentes |
| R01 | P0 | Deploy | PENDENTE | Aprovação após QA, rollback via main intacta |

Próxima ação: verificar CI, rodar QA do fluxo público e aprofundar permissões e concorrência em ambiente isolado. Não mesclar enquanto validações críticas estiverem pendentes.
