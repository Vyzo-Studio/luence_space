# Luence Space — ledger único
Estado: PARTIAL / release bloqueado. Inspeção 2026-12-09.

## Checkpoint 01 — descoberta e núcleo de domínio
- Repositório oficial: Vyzo-Studio/luence_space. Base main: e649074b2e31893025806306ba1aa4f02ef810c2. Branch de integração existente: feat/luence-rebuild. Main continha somente README.md.
- Supabase dedicado confirmado por nome e conexão: luence spacenail (Postgres 17). Inspeção somente leitura. 4 tabelas públicas reais: luence_admin_users (1), luence_services (3), luence_bookings (1), luence_blocked_slots (1). Auth: 1 usuário; Storage: 0 objetos. Histórico de migrações lista 21 entradas, mas não comprova que objetos correspondentes existem. Não divulgar dados privados.
- Catálogo real: Molde F1 8500 centavos/150 min; Esmaltação em Gel 5000/90; Cuticulagem Russa 4000/90. Divergente do catálogo aprovado. Duração dos três novos serviços e âncora/horários operacionais não confirmadas. Não deduzir duração de outro serviço.
- Drive: pesquisa por Luence sem resultados. Imagens e logo originais não recuperados. Página retornada por indexação web tem conteúdo antigo; publicação atual não comprovada. Acesso HTTP direto no ambiente local falhou por DNS. Não declarar backup, restauração, deploy ou identidade visual verificados.
- Implementado núcleo de domínio sem dependências externas: valores em centavos, orçamento, recibos, troco, paridade de calendário, intervalos, validações de telefone/senha e projeção de créditos. Não é implementação de Auth, banco, transações ou autorização.
- Testes unitários: 31/31 casos passaram em runtime JavaScript nesta execução, sobre as mesmas funções serializadas neste commit. Reexecução: npm test (Node 22+). Sem teste de navegador, SQL, concorrência, provider ou produção.
- Nenhuma alteração em banco hospedado. Nenhuma publicação. Sem backup/restore validado e ambiente QA isolado, mudanças em produção permanecem bloqueadas.

## Matriz de aceite (produto completo)
| ID | Estado | Evidência / lacuna |
|---|---|---|
| VIS/THEME/NAV/MOTION | NOT RUN | Interfaces ainda não implementadas |
| CAT | FAIL | Catálogo real divergente; durações pendentes |
| AUTH | NOT RUN | Validação local não é Auth; SMTP, OTP e MFA não testados |
| ACCOUNT | NOT RUN | Conta integrada pendente |
| CAL/BOOK | PARTIAL | Regras puras testadas; configuração, RPC, corrida e hold pendentes |
| PLAN/PRICE/FIN | PARTIAL | Caso R$260, R$70, recibos e projeção testados; transações, relatórios, reembolsos e idempotência no servidor pendentes |
| CMS | NOT RUN | Assets e CMS pendentes |
| SEC | BLOCKED | Backup/restore e QA isolado não comprovados; RLS/RPC/Storage não testados |
| DEPLOY | BLOCKED | Sem candidato completo, configuração Pages não confirmada |

## Próximo checkpoint
1. Recuperar assets originais e dados/configuração verificados; estabelecer backup privado e ambiente QA sem custo novo autorizado.
2. Comparar esquema e migrações, criar plano aditivo preservando IDs e histórico; confirmar serviços, âncora, SMTP e contato legal. Não tocar HAUS ou outros projetos.
3. Construir entradas pública (Conta integrada) e admin3.html protegida, compartilhando tema e backend; integrar transações e RLS e executar a matriz do documento mestre.
4. Só fazer merge seguro para main e publicar quando todos os gates essenciais estiverem aprovados; verificar SHA e assets servidos, registrar rollback.

## Complemento de recuperação (mesma execução)
- Tentativas de localizar dois commits históricos de Luence (10b1ba89d93c e ef6e84e0753031437215b8a5977688562bedf16d) retornaram HTTP 422: No commit found for SHA no repositório atual. Busca pelo diretório histórico de referências do Drive não retornou arquivos. Não há cópia autenticada dos ativos no checkpoint.
- Histórico anterior menciona âncora 03/10/2026, 08:00–18:00 e grade de 30 min; trata-se de evidência histórica, ainda não confirmada como configuração operacional autorizada atual. Não ativar reservas usando esses valores sem validação.
- Commit do núcleo de domínio 14459acee796c5954f5e0540ff5e2f56654a2b54 confirmado na branch por leitura de refs e do arquivo src/domain/rules.mjs. Main permanece e649074b2e31893025806306ba1aa4f02ef810c2. Sem alteração em produção.

## Checkpoint 02 — aplicações e backend candidato (2026-12-09)
- Public: index.html, Conta integrada, booking, calendário, auth/recovery, layout compartilhado e motion SVG. Admin: admin3.html e módulos de operação; MFA exigido no servidor. API REST real implementada, config deliberadamente vazia e writes desativados. Não há backend simulado no produto.
- Backend candidato: supabase/candidates/rebuild.sql. Esquema aditivo e RPCs; nenhuma aplicação no Supabase hospedado. Migração anterior/legado, segurança de mídia, restauração, SMTP, durações e parâmetros operacionais ainda bloqueiam produção. Sem branch isolada existente (list_branches vazio).
- Testes SQL em Postgres isolado com fixture Auth; não equivalem a testes Supabase Auth, Storage, RLS real ou produção. Workflow somente QA, sem deploy. Status da execução a registrar após consulta.
- Lacunas conhecidas: CMS upload/derivadas/publicação consentida, migração de histórico, fluxo de hold pré-confirmação, guest booking com prevenção de abuso, reembolso compensatório, waitlist, inspiração privada, relatórios completos, preferências e cobertura visual integral. Não classificar como produto completo.

- CI run 48235857718, commit 6c30508091ae6cdb54c4c418ee1f6ba03856cfe5: SUCCESS. Inspected job 148070659365 logs: Node 31/31, all JS syntax and static contracts pass, candidate DDL applied successfully to PostgreSQL 17.12 container and SQL acceptance subset passed/rolled back. Provider Auth was a synthetic SQL fixture; no real Supabase Auth or production test.
- Added browser QA for Chromium/WebKit with synthetic HTTP fixtures, screenshots, navigation/geometry/theme/motion checks. Browser workflow result pending until read back. Fixed ISO date formatting and invalid route decoding.

- Browser run 48236128741: PostgreSQL/source passed; browser setup FAILED because ubuntu-latest changed to 26.04 unsupported by pinned Playwright. Runner fixed to ubuntu-24.04 (commit 7f47831...). Assertions unchanged.
- Added separate server hold, confirmation and release, real expiration returned by backend, client countdown, waitlist and full unused-plan refund ledger. These changes require rerun. No production writes.

- Retest 48236264175 at 7f47831cb5ddf72d3d755dda98515b06a0399061 succeeded in both browser jobs and PostgreSQL. Browser logs 148072014093 contain screenshots; inspected Chromium public light, account, admin desktop and WebKit public dark/admin mobile. Found account details concatenated, underlined metrics and overly tall one-column ADM mobile; corrected these in CSS/markup, compacted mobile hero, added icons and Portuguese status labels. Synthetic screenshots are not production sign-off; rerun on latest candidate required.

- Legacy reconciliation read-only aggregate: 1 booking expired/unpaid dated 2026-10-19; zero future active records at inspection. Prepared archival SQL preserving JSON snapshots and hashes, no phone-based linking. Original tables remain unchanged; blocked slot duration still not assumed. Candidate reconciliation and restore rehearsal remain pending.
- Added media candidate: private Storage bucket, restrictive client policies, server-side authenticated Edge upload, signatures/dimensions/size validation, optimized derivatives, explicit consent, private/public proxy, portfolio edit/archive/restore and private inspiration. Requires isolated Supabase/Edge test; no deployment. Draft replacement currently archives prior published visibility until new publication; verify release requirement for atomic revision publication.

- Retest 48237020215 at c94fd0cedd1e1581f96651eefa9a03ff38318e02: source/PostgreSQL/browser jobs SUCCESS after correcting six SQL dollar-quote delimiters. Latest CMS additions need retest. Provider 48237020465 reached actual Auth signup/verification and failed at MFA enrollment (HTTP 422), corrected local TOTP configuration without weakening MFA. Added real Storage and Edge acceptance scenarios.

## Checkpoint 03 — aplicações, mídia e reteste (2026-12-09)
- Candidato funcional: 8c6bde9331ff7ba77822df85de866774966cf288. Public index.html e Conta; admin3.html; módulos ES estáticos, adaptador REST real, RPCs e esquema candidato. Não contém backend de produção simulado. Configuração hospedada permanece desabilitada deliberadamente.
- Última suíte concluída antes da correção de configuração: run 48237597666, commit a2b88d5, jobs source-and-sql e browser-ui SUCCESS. Artefato browser-ui-evidence 16253745075. Cobertura de browser utiliza fixtures sintéticas, não prova autenticação/booking real. PostgreSQL em container e 31 testes unitários aprovados.
- Run 48237463788: Auth real local chegou ao MFA e falhou HTTP 422. Run 48237597718: falha de sintaxe no script de configuração Python. TOTP habilitado e newline corrigido no commit 8c6bde9; nenhuma redução da segurança para passar testes. Snapshot de retestes no fechamento: [{"run_id":48237956064,"jobs":[{"name":"actual-provider","status":"in_progress","conclusion":null}]},{"run_id":48237956290,"jobs":[{"name":"source-and-sql","status":"completed","conclusion":"success"},{"name":"browser-ui","status":"completed","conclusion":"success"}]}].
- CMS candidato inclui upload, derivados, bucket privado, proxy de publicação, rascunhos, revisões e inspiração privada. Storage/Edge ainda não certificado enquanto o teste real não terminar com sucesso. Reposição de imagem publicada ainda precisa atomicidade de revisão. Não houve deploy de Edge.
- Consulta do endereço oficial retornou indexação antiga (2 meses); admin3.html e URLs históricas do logo/portfólio não acessíveis pela ferramenta. Não há evidência de release nova.

### Matriz atual (substitui os estados do checkpoint 01)
| ID | Estado | Evidência / lacuna |
|---|---|---|
| VIS/THEME/NAV/MOTION | PARTIAL | Interface implementada, Chromium/WebKit com fixtures aprovados; ativos reais e revisão visual final pendentes |
| CAT | PARTIAL | Quatro serviços no candidato; duração de três serviços não verificada |
| AUTH | PARTIAL | Signup/OTP local atingidos; MFA/recuperação completa e SMTP hospedado não certificados |
| ACCOUNT | PARTIAL | Conta integrada e telas implementadas; fluxos reais completos pendentes |
| CAL/BOOK | PARTIAL | Hold/confirm/release, fila, regras e SQL; concorrência real e configuração verificada pendentes |
| PLAN/PRICE/FIN | PARTIAL | Transações, código, créditos, recibos e estorno elegível implementados; aceite real e relatórios completos pendentes |
| CMS | PARTIAL | Mídia privada, consentimento, publicação e revisões implementados; aceite real e revisão atômica pendentes |
| SEC | BLOCKED | RLS/RPC e autorização implementados; Storage/Auth reais, backup privado e restore hospedado não certificados |
| DEPLOY | BLOCKED | Sem merge/deploy: requisitos mandatórios e gates pendentes |

Lacunas de escopo independentes ainda abertas: calendário completo multi-view, booking guest seguro, templates/renovação de planos, relatórios avançados, preferências e solicitações de privacidade, fornecedores/compras/consumo de estoque, política de retenção, notificações e publicação atômica de revisão CMS. Não confundir presença de UI com aceite completo. Preservar schema e dados reais até backup/restauração e reconciliação verificáveis. Sem alteração de main, banco hospedado ou endereço oficial nesta continuação.

## Production recovery — explicit partial-release authorization
- Master 11 pages read. ZIP referenced but not attached/mounted, no exact-title result in conversation/Library. No substitute/generated photos. Approved catalog snapshot generated from candidate SQL seed solely for read-only browsing, never used for booking, plans or money. Static HTML also contains approved content for no-JS fallback. Sensitive sections explicitly unavailable until hosted gates. Added nojekyll for root Pages output and actual-config public browser test.
- Provider run 48237956064 log: PASS real signup/OTP/MFA; concurrent hold, cancellation/isolation; R$260, claim and consume once/no duplicate revenue; recovery OTP/password. Failure at portfolio_publish 42703; qualified revision SELECT identifiers and rerun required. No hosted DB mutation.

- SQL fixture regression 48453394682 occurred at 02:03 UTC, where UTC current_date differed from São Paulo civil day. Corrected fixture date source to business timezone without changing assertions or engine. Added official Pages exact-byte verification and unmocked live browser workflow on main. Local DNS does not resolve Pages; CI provides independent actual URL checks. 

- 48453394682 browser-ui PASS (including real unconfigured public release in Chromium/WebKit); screenshots inspected: mobile light/dark and desktop light. Latest 48453574513 SQL PASS after timezone fixture fix. Main fast-forward to 6da2c97d8c18a4eb7c3d9692e995ff82b3d0c318, Pages run 48453729834, live smoke 48453732279. Partial public release, not completed product. Provider 48453394684 re-proved Auth/MFA, concurrent hold, R$260, isolation and recovery; failed portfolio_publish 42703. Fixed PL/pgSQL alias collision with declared ls_plans record p (portfolio alias pf); added diagnostic error message from synthetic RPC tests only.

- Production Pages run 48453729834 completed success; independent actual URL run 48453732279 PASS. Exact bytes for root, ADM, membership redirect, JS, CSS and catalog/config matched commit 6da2c97d8c18a4eb7c3d9692e995ff82b3d0c318. Actual Chromium and WebKit production screenshots inspected, including mobile light/dark and desktop dark. Motion transform changed after 1.6 s and reduced-motion check passed; full-loop recording not done. Provider run 48453846865 at d2f80b27ea7987dbc4f7ad0804ac3d9f2da767bc PASS with real local Auth, OTP, MFA, concurrent hold, isolation, R$260/credits, recovery, actual Storage and private media. Added atomic draft/published revision separation and explicit provider test; retest required. Real public URL/key retrieved from authorized dedicated Supabase; new RPC and write gates remain false until safe migration, hosted validation and backup/restore proof. Read-only hosted smoke added. No privileged key or actual user data committed.

- Hosted read-only inventory: 1 verified existing admin, 0 verified MFA factors, 1 booking, 1 block, 3 legacy services; no new ls_ schema. Auth provisioning now has a real TOTP enrollment UI for the trusted admin (requires the owner's authenticator, no credential collection). Added default-deny server release flags for account, admin, calendar, commercial, media, stock; isolated tests must prove denial before synthetic activation. These are not applied to hosted production. No migration without actual backup/restore evidence.

- Atomic portfolio edit/replace/publish/restore test passed in isolated real Supabase run 48454468102 at 2c399e4f9ea03a790d91b20706fcde9f179a5bd6; browser/SQL also PASS (48454468145). Main fast-forwarded to that commit; Pages 48454841838 SUCCESS. First production verify 48454843238 failed because unchanged root matched before admin file propagation; exact file checks passed on retry, Auth settings endpoint PASS, legacy catalog public read failed. Do not expose retired tables just to pass test. Separated production site exact-byte/browser checks and backend authoritative catalog gate; backend gate must actually fail until new RPC is available. Added whole-file propagation retry, no weakening of byte comparisons.
- Server release flags and admin TOTP enrollment at 34c95b3591e05545e51e46877ab62d3fa376411c: actual provider run 48454778630 PASS default-deny, Auth, concurrency, plan, recovery and Storage. SQL fixture delimiter failure corrected at 34ffdd6; SQL retest 48454913894 PASS; browser retest to inspect. Hosted backup/restore verification not available through connector; no legacy DDL or hosted candidate migration performed. No original records modified. Missing archive LUENCE_ASSETS_RECUPERADOS.zip not mounted or found by exact title in Library; prior generated copy was in another session without accessible bytes. No fabricated assets.

## Signature experience continuation
- Received both actual attachments. Inner archive CRC valid, all 12 manifest SHA256 and dimensions matched; eight distinct looks, hero duplicates 01 and 03. All images inspected on contact sheet. Originals preserved privately in Drive folder 1pMEg8ycUHSIdLenj-fs_HtDydyIz1UNL, source archive 1AhSv9j-wQ492xNXse290zFEIHBoMd1Ql. No public Drive sharing. 18 optimized WebP assets transported through Drive to Git blobs, originals not altered. Source archive is external private versioned source, not yet committed (large blob transfer failed). Recomposition uses real logos, photo hero, varied editorial sections, 8-look filters/lightbox/deep links/local favorites, procedural WebGL triangles and nail-form viewer. Booking references persisted locally; backend authority still pending. Browser/production evidence required before acceptance; no claim of complete product.

- QA 48463789501 passed SQL, browser fixture and public unmodified-config tests in Chromium/WebKit. Inspected mobile light/dark and desktop light captures. Main fast-forwarded 74017cf. Official exact bytes including all 18 media files verified in 48464175700. Browser step failed on runner dependency apt packages (not application assertion); backend 404 occurred before migration. Corrected apt update and added WebGL geometry/rotation checks, stronger logo contrast derived from original alpha.
- Hosted additive migration luence_additive_authoritative_backend applied successfully after verified encrypted export and isolated SQLite logical restore of six legacy rows. Exact SHA256 657cafe77c0a483c6960ce82f36172608621953f21f97622a66edbaf99963269; protected ls_private.legacy_recovery_snapshot with matching digest, original tables preserved, legacy archive 5 historical rows plus admin snapshot. External encrypted export and recovery key separately stored in private personal Library; NOT a full project/Postgres restore. Older private CMS and Cores schemas preserved. All new tables RLS enabled, zero anon/auth direct grants, anon no booking execute or private snapshot read. Storage candidate applied (private bucket, four restrictive policies), Edge luence-media deployed v1; published 8 recovered rows with stable UUIDs via luence_recovered_published_lookbook. Hosted SQL confirms 4 services, 8 looks, private Storage. Frontend publicApiReady=true; hosted HTTP check and final browser verification required. Writes remain independently disabled until operational prerequisites and auth configuration. No production credentials in GitHub.

- Run 48465186896 all three jobs PASS: actual HTTP 200 authoritative catalog, 8/8 hosted lookbook and real media endpoint; email signup enabled and mailer_autoconfirm false (does not prove numeric delivery). Real WebGL silk/nail geometry and rotation passed Chromium/WebKit in branch QA; screenshots of mobile and desktop inspected. Main fast-forward to 395e84d. Added additive operational controls, templates/manual renewal draft, suppliers/purchase expenses, date-range reports and CSV, account preferences/privacy/in-app notices. New migration and real provider tests required before production activation. Existing login + protected ADM gate planned separately from unverified signup/recovery mail delivery; no fabricated operational settings.

- Final corrective execution: 8-page spec read; new ZIP absent, Drive 18 JPEGs and video accessible. 18 originals decoded/inspected; 16 appropriate photo derivatives and 2 faithful logo/symbol WebPs added. Excluded feet and low-res symbol; video deferred. New 12-look manifest prepared, old IDs remain until media paths verified. Reference portfolio CSS/JS read only. Persistent ambient layer independent of nail viewer, bounded photos, structured benefits, restored branding, setup checklist, distinct failing final gate. No credentials or business schedule invented. Pending visual/live QA and gallery activation.

- First corrective QA 48917099272: SQL and hosted read PASS, Chromium fixture PASS, WebKit at 768px overflow FAIL. Mobile screenshot reviewed. Tablet breakpoint and min-content grid corrected; per-line BRL/percentage controls and explicit structured catalog RPC candidate added. Actual isolated standalone R$70 receipt acceptance added without weakening assertions. Retest required; no hosted schema change yet.
