# Admin Experience & CMS 6.0 — mapa e gate
Base: 570477152d5da49b860553c1ee406ec7ca78c3ac. Rota canônica admin3.html, links legados preservados sem retirada de código. PT-BR, BRL, America/Sao_Paulo. Somente pagamento presencial.

| Funcionalidade | Destino/hash | Situação |
|---|---|---|
| Indicadores e fila | #overview | Reutilizado, compacto |
| Dia/semana/mês | #calendar | Reutilizado |
| Lista de atendimentos | #calendar/list | Reutilizado |
| Agendar manual, sugestão | #management | Reutilizado |
| Bloquear/desbloquear | #management/availability | Reutilizado |
| Alterações confirmadas | #memberships/changes | Reutilizado |
| CRM e busca | #memberships | Reutilizado |
| Cadastro offline, convite, vínculo | #memberships/accounts | Reutilizado |
| Modelos de plano | #memberships/plans | Reutilizado |
| Atribuição e pedidos | #memberships/assign | Reutilizado |
| Contratos, receber, resgatar, renovar, históricos | #memberships/contracts | Reutilizado |
| Relatórios de planos | #memberships/reports | Reutilizado |
| Caixa | #cash | Reutilizado |
| Recebimentos | #finance/receipts | Reutilizado |
| Despesas | #finance/expenses | Reutilizado |
| Relatórios e CSV | #finance | Reutilizado |
| Portfólio | #site | Persistência real, acervo aprovado |
| Páginas e textos | #site/content | Persistência real de 13 campos |
| Serviços | #site/services | Consulta ao catálogo operacional |
| Identidade | #site/identity | Consulta, edição não habilitada |
| Publicações | #site/publications | Revisão, restauração em rascunho |
| Horários | #settings | Consulta; regras inalteradas |
| Auditoria | #audit | Reutilizado |
| Permissões | #settings/access | Consulta de estado; gestão de papéis pendente |

## Critérios
- [x] P0: main, Pages, PR, schemas, bucket, assets, serviços e documentação auditados.
- [x] P1: seis grupos, subviews, hash/back-forward, compatibilidade de rotas antigas, uma sessão.
- [x] P2 parcial: seed exato 8 trabalhos, editar título, legenda, descrição, alt, categoria, ordem, destaque e serviço, substituir por foto aprovada, duplicar, ocultar, arquivar, salvar/publicar/restaurar, catálogo público.
- [x] P3 parcial: editar textos de início/portfólio/sobre/rodapé, preview simplificado.
- [x] P4 parcial: responsividade, ações agrupadas, ajuste visual de 6 larguras; dados de teste simulados.
- [x] P5 parcial: 13 suítes SQL sem erro; 44 browser + no JS; API read-only real; capturas 30; migrações 20261203201738 e 20261203203325.
- [ ] Upload de novas imagens, batch e drag/drop, armazenamento privado Luence com decoder confiável, testes Auth reais e publicação de fotos inéditas.
- [ ] Campos/tags adicionais, CMS integral FAQ/contato/identidade/serviços, editor de prévia integral, arquivos e permissões.
- [ ] Detalhe de cliente com tabs, drawers/confirm dialogs completos, preservação integral de formulários não salvos, teclado/WCAG completos, waitlist/estoque/retention.
- [ ] Auth real, concorrência simultânea, performance e acesso em produção por conta autorizada. OTP continua desativado.
- [ ] Verificar deploy final Pages, sem confundir commit com publicação.

Evidência: https://github.com/Vyzo-Studio/luence_space/actions/runs/47196746204
Capturas: https://github.com/Vyzo-Studio/luence_space/actions/runs/47196746204/artifacts/15769802943
