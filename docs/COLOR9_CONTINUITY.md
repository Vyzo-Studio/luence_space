# Color Atelier V9.1 — continuidade

## Lote 01 — 03/12/2026 (BRT)
- Repositório Vyzo-Studio/luence_space; branch feat/luence-color9; base verificada 3f553d68ac9e44e0379d6127f39644eef569fb2a; main e branch iguais antes deste lote.
- Documentos V9.0 (6 páginas, biblioteca) e V9.1 (3 páginas, anexo) lidos integralmente.
- Supabase existente conferido por config.js; backend compartilhado HAUS/Luence. Nenhuma migração ou alteração persistente de banco neste lote.
- Migrações 20261203224619 e 20261203224741 presentes no histórico do banco. Drive relistado: 31 nomes e tamanhos correspondem ao manifesto, sem extras/faltantes. Isso não constitui nova inspeção visual.
- Leitura real: 51 entradas e revisões, 46 provisórias e 5 bloqueadas; 0 ativos de imagem, 0 versões confirmadas, 0 publicadas. Os 51 registros não são 51 SKUs confirmados. Manifesto sincronizado sem IDs privados.
- SQL reexecutado com rollback: luence_color9_identity_import.sql, luence_color9_inventory_review.sql (retry/deduplicação, publicação bloqueada sem revisão, reconfirmação de versão, autorização), luence_color7_catalog.sql (ciclo e acesso), luence_color7_portfolio_images.sql. Todos retornaram marcador de sucesso. Fixtures SQL não equivalem a upload real autenticado.
- CI da base: Membership QA 47223017820 (checks/browser/provider-readonly), Pages build/deploy 47223017236 aprovados no SHA base. Tentativa de abrir Pages direto falhou por acesso da ferramenta; sem verificação visual de produção. Ambiente local sem DNS GitHub.
- Implementação deste lote: color7-public.js — recuperação de falha de imagem no detalhe/comparação, sem botão aninhado no cartão; pesquisa restrita a metadados visíveis (não UUID de ativos); aviso de variação de tonalidade; retorno de foco ao sair de comparação com botão desabilitado. tests/color7-browser.cjs — fixture de falha de imagem seguida de retry, busca por UUID interno não deve retornar item. Testes novos ainda aguardam CI. Não integrar à main sem gate.

## Próximo passo exato
1. Consultar Actions do HEAD desta branch; conferir checks e browser com regressões novas. Se falhar, corrigir e repetir; somente integrar após aprovação. Verificar Pages após integração.
2. Resolver pares reais de fotos com evidência do frasco individual, código/linha e autorização comercial. D&Z 001–012 são cartela, não estoque; DAFU, Real Love e ZEM ainda sem correspondência segura. Usar manifesto existente, não duplicar import. Publicar somente confirmados; nenhum par liberado neste lote.
3. Auditar favoritos persistentes por conta, persistência de referência de cor no registro de reserva (hoje URL/WhatsApp), CRM/admin e políticas de acesso. Testar em rollback/fixtures antes de qualquer alteração produtiva. Verificar CMS de serviços/identidade, portfólio e financeiro conforme V9, sem reescrever módulos já existentes.
4. Pendente: upload autenticado real, readback público de fotos, capturas e inspeção visual em produção, métricas, regressões reservas/créditos/financeiro. Sem ativar WhatsApp OTP, sem mudanças em HAUS/GNG, sem pagamentos online.

## Lote 02 — persistência de tonalidade no agendamento (backend)
- Migração 20261203231719_luence_color9_booking_references aplicada; tabela privada RLS, RPCs guest/member, snapshot imutável, leitura pelo histórico do membro/admin. Reuso do núcleo de reservas, preços, créditos e pagamento presencial. Pré-teste DDL em rollback e teste após aplicação: aprovados.
- Lote 01: CI 47224942010 aprovado; main integrada por fast-forward no SHA 83855d58baad5a667645c6b64f4d1c1b02631a52. Interface ainda não ligada às novas RPCs. Próximo passo: script.js, membership.js/html, color7-public.js/cores.html, admin3.js, mocks e CI. Nenhuma cor de produção criada.
