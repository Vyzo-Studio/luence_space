# V12 — Smart Calendar & Availability

## Lote 01 — backend candidato
- Baseline main 446a46c2; V11 PR #4 aberto, HEAD be53076505da0929724b9dd51e8e7a28bbedff63, CI 47265139858 success. Branch V12 derivada da V11 para não ressuscitar Cores. V10 independente não localizada.
- Supabase confirmado por config; escala 03/10/2026, 08–18, 30 min, 30 dias, 5 min. Definições reais de RPC, constraints e triggers recuperadas. Um recurso exclusivo atual; sem inventar profissionais.
- Candidato SQL aditivo: exceções privadas com histórico, auditoria, grants, disponibilidade positiva por serviço, regras de janela contínua, precedência de bloqueios, locks por data; mantém RPCs legadas e snapshots financeiros. Teste executado em transação com rollback: janelas, bloqueio, paridade, remoção e grants. Não aplicado em produção.
- Próxima ação: integrar UI compartilhada e admin, revisar concorrência e conflito com reservas, executar regressões e validar V11 gate em conjunto. Sem deploy até gates críticos.