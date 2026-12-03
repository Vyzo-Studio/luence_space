# Matriz funcional — GNG / HAUS / Luence
GNG referência: Vyzo-Studio/Veltro_portifolio (mesmo ID retornado para GNG_Barbearia), commit 0b86b17702ea642599c8359f21534ce2b406e9ef. Não inferir rename além da evidência de commit. HAUS: main 1f5e67e12721e80edf0cc81c294cbb45d5677157. Somente leitura.
| Referência | Luence atual / novo | Critério |
|---|---|---|
| admin.js 1450–1740 validateAdminUser, restoreSession | admin.js validateAdmin, admin3.js session | UID via RPC, não confiar em email de config |
| admin.js 1811–2667 navegação e filtros; admin-calendar.js 455–567 | admin3.js range, renderCalendar | calendário e busca a partir de dados persistidos |
| admin.js 3277–3354 updateCashChangeDisplay; 3453–3615 split | admin3.js allocation e checkout RPC | centavos, troco apenas cash, idempotência |
| admin.js 5743–5836 abertura/fechamento | cash_sessions, cash_json, close_cash | separar físico e eletrônico, snapshot imutável |
| admin-business.js 1370–1477 relatório | report RPC, CSV resumo | datas efetivas, distinguir atendimentos e parcelas |
| admin-barbers.js 338–530 manual por profissional | legado single-professional | pendente multi-profissional e regras |
| admin-business.js 986–1043 upload | sem novo upload | pendente validação servidor |
| admin-notifications.js 1064–1297 polling | admin.js polling existente | pendente centro persistente |
| HAUS combos | membership V1 | contratos congelados, créditos e renovação, sem gateway |
| Fresha (https://www.fresha.com/pt/for-business/features) | pacotes, estoque e compras como benchmark | estoque e compras pendentes |
| Trinks (https://negocios.trinks.com/solucoes/) | agenda, financeiro, fidelização, estoque | financeiro em teste; restantes pendentes |
| Booksy (https://biz.booksy.com/pt-br/recursos) | CRM e assinaturas | área membership em verificação parcial |
Pesquisa inicial, não comparação integral. AgendaPro ainda não analisado. Sem alegação de superioridade. Segurança: https://supabase.com/docs/guides/database/functions (search_path vazio, grants explícitos).
