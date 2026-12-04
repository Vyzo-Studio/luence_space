# V12 — Smart Calendar & Availability

## Lote 01 — backend candidato
- Baseline main 446a46c2; V11 PR #4 aberto, HEAD be53076505da0929724b9dd51e8e7a28bbedff63, CI 47265139858 success. Branch V12 derivada da V11 para não ressuscitar Cores. V10 independente não localizada.
- Supabase confirmado por config; escala 03/10/2026, 08–18, 30 min, 30 dias, 5 min. Definições reais de RPC, constraints e triggers recuperadas. Um recurso exclusivo atual; sem inventar profissionais.
- Candidato SQL aditivo: exceções privadas com histórico, auditoria, grants, disponibilidade positiva por serviço, regras de janela contínua, precedência de bloqueios, locks por data; mantém RPCs legadas e snapshots financeiros. Teste executado em transação com rollback: janelas, bloqueio, paridade, remoção e grants. Não aplicado em produção.
- Próxima ação: integrar UI compartilhada e admin, revisar concorrência e conflito com reservas, executar regressões e validar V11 gate em conjunto. Sem deploy até gates críticos.

## Lote 02 — calendário compartilhado e disponibilidade positiva
- calendar12.js/css: mês PT-BR, navegação, foco/teclas, data selecionada, estados acessíveis, fallback digitado. Aplicado à home, conta, novo agendamento manual e datas administrativas. Reagendamento ainda precisa consultar opções reais da data (componente de seleção já ligado). Home, conta e criação manual consomem RPC positiva; sem inferir escala no browser. Testes anteriores atualizados com fixtures explícitas de contrato RPC, não são integração de produção. V12 SQL não aplicado. Próxima ação: editor administrativo de exceções, testes específicos e execução CI; verificar regressões e concorrência antes de deploy.

## Lote 03 — editor de exceções e reagendamento
- Admin: edição/remoção de exceções por RPC, seleção de até 31 datas, períodos personalizados, bloqueio integral e prévia textual. Preservado bloqueio legado. Sem simular sucesso. Calendário compartilhado também no reagendamento, com opções de servidor (não reserva até aprovação). Teste de componente com data bissexta, teclado e dois temas em 7 larguras, fixtures explícitas. CI lote 02 47267526149: checks/provider-readonly aprovados; browser ainda não concluído. Produção consultada: tabela/RPC V12 ausentes (rollback confirmado); 51 registros de cor preservados. Pages não acessível por ferramenta web. Falta QA completo, teste administrativo real e concorrência; não promover antes disso.

## Lote 04 — integração SQL isolada
- Fixture de serviço e duas identidades sintéticas somente dentro de transação com rollback. Chamadas reais RPC: cliente sem papel admin negado, dia de folga fechado, abertura 13–17 + bloqueio 14–15 produz quatro horários de 60min, reserva cruzando bloqueio rejeitada, reserva duplicada rejeitada, remoção protegendo hold, confirmação, fechamento rejeitado com reserva confirmada, cancelamento e remoção restauram dia fechado. Não é teste de concorrência simultânea nem de e-mail/OTP. Sem alteração persistente.

## Lote 05 — correção de fixture e fallback digitado
- CI 47267526149: checks/provider-readonly aprovados; logs PASS signature e motion nas oito larguras. Browser falhou no admin manual: fixture positiva só oferecia 10h/14h, mas teste existente exigia 08h. Ajustada fixture (08h/10h/14h) e mantido teste de criação; tratamento input/change para fallback de data digitada. Acrescentados testes browser do editor novo (criar, editar, remover com mock RPC explícito). CI novo necessário.
- V11 gate SQL deve ser aplicado ANTES do candidato V12 (não reaplicar V11 depois, pois sobrescreve RPC de disponibilidade). Não revogar API de imagem compartilhada do portfólio. Candidato V12 continua sem aplicação permanente. Próxima ação: consultar QA e corrigir falhas, validar concorrência e backup/rollback, preparar migração versionada após gate; produção não verificada.
