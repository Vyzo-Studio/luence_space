# V13.1 — 39-item persistent acceptance tracker

Checkpoint: 2026-12-04/05 BRT/UTC. Scope: Luence only; production unchanged. No user data or live credentials copied. Status: V=VERIFICADO; P=IMPLEMENTADO COM VERIFICAÇÃO PARCIAL; PEND=PENDENTE; B=BLOQUEADO; NA=NÃO APLICÁVEL (current scope/reason). `this checkpoint` means the commit containing this file. Prior CI is not proof of new changes. No critical/high closure or production release claim.

| ID | Status | Evidence / implementation | Environment | Commit | Blocker / exact next action |
|---|---|---|---|---|---|
| 01 | V | Dedicated Luence Free project São Paulo active; no new paid service | Supabase RO | 424b45bb | No cost changes. |
| 02 | V | Disposable PostgreSQL full schema and complete local Supabase stack passed | QA CI 47474017467 / 47475347021 | 9cb85d9b / b9ae42d5 | Keep QA isolated; no production rows. |
| 03 | V | Real local API/Auth/Edge and Mailpit; no hosted QA credentials | QA CI 47475347021 | b9ae42d5 | Hosted destination remains unpromoted. |
| 04 | V | All 18 baseline and V11/V12/V13 replayed in dedicated destination and isolated QA; 30 source tables match, 2 V12 additions | QA / dedicated DB | 424b45bb / 9cb85d9b | Recheck immediately before cutover. |
| 05 | V | Real synthetic Auth identities, JWT sessions, anon/customer/admin, TOTP and isolated mail flow passed | QA CI 47475347021 | b9ae42d5 | No actual user email or passwords used. |
| 06 | V | Owner supplied legal controller identity for privacy notice; incorporated in candidate | Owner declaration / candidate | this checkpoint | No independent identity document verification requested. |
| 07 | NA | No evidence a CPF/CNPJ must be collected for this task; no identifier requested or published | Review | — | Assess after controller identity/regime; private channel if necessary. |
| 08 | P | Official privacy email supplied by owner and incorporated in candidate; delivery not tested | Owner declaration / candidate | this checkpoint | Confirm handling process without sending unsolicited test mail. |
| 09 | V | Existing commercial WhatsApp found in approved config; no message sent | Code review | e64578ec | Keep current configuration. |
| 10 | P | Data flow inventory of booking/Auth/plans/finance/browser/hosting drafted | Review / candidate | this checkpoint | Complete runtime network/processors and transfer review. |
| 11 | P | Draft purpose/legal-basis mapping; marketing separate and disabled | Review | this checkpoint | Controller reviews applicable bases. |
| 12 | P | Provisional retention/minimization draft, no real deletion | Review | this checkpoint | Controller/accountant resolve mandatory periods and operational choices. |
| 13 | P | No optional analytics introduced; existing theme/cache controls tested in previous CI | Candidate / mock browser | fae15b57 / 4843fb0d | Verify whole-site network with full stack. |
| 14 | V | Decision: no new marketing or analytics tags, no paid service | Candidate review | e64578ec | Keep off; complete runtime audit in 13. |
| 15 | P | Privacy page, preferences and controller/contact browser checks passed 47473110448, 47474870593 | Candidate | 70492f5f / 424b45bb | Legal basis/retention approval still open. |
| 16 | P | Dedicated administrator confirmed; hosted sign-in verified 2026-12-05 04:31:44 UTC, 2 AAL1 sessions, no verified TOTP | Dedicated RO / local QA | this checkpoint | Complete owner TOTP and application enforcement. |
| 17 | P | Owner declares GitHub account 2FA enabled; connector does not expose independent status | Owner declaration | this checkpoint | Retain declared evidence; no codes requested. |
| 18 | P | Owner declares Supabase account MFA enabled; connector does not expose independent status | Owner declaration | this checkpoint | Distinct from application MFA (19); no codes requested. |
| 19 | P | Actual local TOTP enrollment, challenge and AAL2 passed; hosted admin zero verified factors | QA CI 47475347021 / hosted RO | b9ae42d5 | Implement and test application-wide MFA challenge/enforcement; do not lock out sole owner. |
| 20 | P | Local full email confirmation/recovery passed; owner received real recovery email and hosted sign-in verified; localhost redirect identified and local recovery bypass used | QA / owner / dedicated RO | this checkpoint | Configure hosted Site URL, redirect allowlist and verify SMTP for external customers. |
| 21 | P | 32 RLS tables, no direct client grants, retired RPC revoked, actual local Auth/Edge denial/allow checks passed; provider public GET passed | QA / dedicated RO | b9ae42d5 | Full dependency/history/abuse review and residual WARN classification; no blanket grants. |
| 22 | P | Owner designated incident recipient/channel; private details omitted from public technical tracker | Owner declaration | this checkpoint | Implement and test sanitized alert routing with synthetic destination only. |
| 23 | P | Full V12 SQL, parity/windows/lifecycle, conflict and simultaneous guest race passed; dedicated availability API read passed | QA CI 47474017467 / 47474870593 | 9cb85d9b | Additional multi-path concurrency and full real browser workflow. |
| 24 | P | Owner confirmed current administrative approval/no automatic refund; change-request SQL passed | Owner declaration / QA CI 47467290863 | b9233e00 / this checkpoint | Real portal E2E; no new commercial terms inferred. |
| 25 | P | Booking credits and membership lifecycle SQL passed | QA CI 47467290863 | b9233e00 | Full entitlement/idempotency/concurrency and real Auth E2E. |
| 26 | P | In-person-only rule and no automatic refund confirmed; finance SQL passed; manual refund coverage incomplete | Owner declaration / QA CI 47467290863 | b9233e00 / this checkpoint | Verify approved manual financial correction workflow; no online payment. |
| 27 | P | Synthetic financial suite passed; no real transaction; refund suite not available | QA CI 47467290863 | b9233e00 | Extend refunds and duplicate concurrent payment checks. |
| 28 | P | Luence-only encrypted logical source export: 30 tables/110 rows/18 migrations; exact ciphertext readback, owner-only storage, synthetic decryption verified | Private backup / source RO | this checkpoint | Owner retains separate recovery key; actual live-data restore and full Auth config not verified. No backup data/key in public repo. |
| 29 | P | Complete scoped synthetic pg_dump/pg_restore passed with restored CMS/portfolio, RLS and retirement assertions; source backup captured separately | QA CI 47474017467 | 9cb85d9b | Actual protected-data recovery not exercised. |
| 30 | PEND | No measured production RPO/RTO | Review | — | Measure protected recovery; propose targets only after evidence. |
| 31 | P | GitHub Pages kept; 3 HTTPS GET pages passed; selected HTTP header coverage limited | Production passive CI 47466766224 | 4843fb0d | Review actual platform limitations; no migration without approval. |
| 32 | PEND | Incident destination now designated privately; CI reports only; no persistent monitoring verified | Candidate | this checkpoint | Implement redacted Luence-scoped event monitoring and synthetic alert routing. |
| 33 | P | Full 21 schema replay, 13 domain suites, concurrency, restore, real Auth/TOTP/Edge/email recovery, browser/mock regressions and dedicated public GET passed | QA CI 47474017467 / 47475347021 / 47474870593 | b9ae42d5 | Remaining application-wide MFA, dependency/history/abuse, full accessibility/performance, owner acceptance. |
| 34 | P | Passive published 3 pages HTTPS and dedicated services/CMS/plans/availability/Auth settings GET passed; published main remains old | QA CI 47474870593 | 8e6b3b2f | Verify published candidate only after release gates. |
| 35 | P | Updated redacted tracker, dedicated connection, backup evidence and exact RESTRICT-only cleanup candidate; synthetic cleanup passed | Repo / QA CI 47475302221 | d2e9f54c | Final signed acceptance and actual deployment evidence still pending. |
| 36 | PEND | Material risks not accepted; no critical/high closure claim | Review | — | Classify/resolve after full testing; owner accepts only material residual risk. |
| 37 | B | Candidate UI/config committed; full local and SQL QA passed; source main unchanged | Repo / QA | b9ae42d5 | Hosted owner sign-in/MFA, SMTP/redirect configuration, recovery custody and residual release gates before merge. |
| 38 | B | Dedicated project has 21 migrations/110 rows/Edge; source and published site unchanged; no actual cutover | Hosted / repository | 424b45bb | Final gate, data reconciliation, published connection and actual owner validation before cleanup. |
| 39 | B | Last 30-table / 110-row comparison matched; hosted admin sign-in now verified, zero verified TOTP | Dedicated RO / previous reconciliation | this checkpoint | Reconcile again at cutover; verify MFA, deployment and acceptance before old cleanup. |

## Evidence
- 47466766340: isolated PG 17 subset, roles and windows passed, synthetic restore passed.
- 47466766224: 23/23 unit/static checks, browser and passive HTTPS jobs passed.
- 47467186316: domain schema, V12/V13 and first three domain tests passed; legacy interval test failed on fixed date inconsistent with V12 working-day parity. No release claim.
- 47467290863: corrected fixture retains assertions, domain schema and candidate tests, nine domain regression suites and simultaneous guest booking passed. No actual GoTrue/Storage/Edge or production backup test. No HAUS changes.
- Full V11 gate, actual account MFA, complete storage/upload, full scan and actual backup remain open. Next: verify latest privacy CI, extend full local Supabase stack and complete production recovery evidence before integration.

- 47467540737: all three jobs completed successfully; browser privacy assertion passed. Subsequent owner declarations recorded without conflating account-level MFA with tested application MFA. No live communication or production change. Public legal contact added only to candidate privacy page. Retention approval, full-stack QA and production backup remain gates.

## Dedicated-project migration checkpoint (2026-12-05 BRT)
- Destination Luence account: `ftczbzgpezammxnjtyri`, São Paulo, Free. Source shared with HAUS retained unchanged. 18 baseline + V11/V12/V13 = 21 migrations applied. 30 original tables matched in column names and RLS; 2 added V12 tables. All 110 source records across 8 nonempty Luence tables copied, compared exactly after mapping the existing confirmed administrator UUID; 22 other original tables empty at source inventory. No Luence Storage bucket found; image assets table empty. No private row data committed or used as QA fixtures.
- Destination image Edge Function deployed, JWT verification enabled. RLS enabled on all 32 Luence tables; retired catalog anon/admin execute revoked; portfolio auth RPC authenticated-only. Advisors: 32 no-policy INFO (default deny), 7 anon and 63 authenticated SECURITY DEFINER WARN, leaked-password protection WARN. Review callable authorization and Auth settings; no blanket grants.
- Candidate config points to dedicated project using publishable key only; admin email corrected and cache version bumped on five active pages. Published main remains unchanged. No actual sign-in or end-to-end upload tested. No new production merge/deploy or source deletion authorized before release gates. Confirm independent recoverable backup, reconcile concurrent source writes immediately before cutover, confirm actual published connection and HAUS dependencies before scoped source cleanup. No data deletion or source changes.

## Homologation and recovery checkpoint 2026-12-05
- 47473110448 and 47474309586: Membership QA passed (code/static, mock browser, normal public HTTPS).
- 47474017467: full 18-migration original schema + V11, V12, V13 replay, 13 synthetic domain regression suites, simultaneous booking, full scoped pg_dump/pg_restore and restored CMS/portfolio/retired RPC checks passed. QA has no production rows. First full-schema run failed because the PG fixture lacked service_role; corrected and reran successfully.
- Real local Supabase stack workflow added. First run 47474095706 failed on a runner port conflict; corrected. Second 47474309608 started services, replayed all schema, passed actual signed sessions and roles, then stopped at disabled local TOTP. Local-only TOTP config corrected; new run pending verification. No provider auth changes made.
- Source Luence-only encrypted logical snapshot captured: 30 tables, 110 rows, 18 migrations, verified ciphertext readback in owner-only private Page. Recovery key provided separately; synthetic pgcrypto/GnuPG round-trip passed. No passwords/password hashes or HAUS records exported; no public backup content. Actual data restoration and owner offline key custody remain unverified. Full account Auth config not included. Source remains intact for rollback.
- Source metadata: zero outside foreign keys referencing Luence tables, zero non-Luence stored function bodies matching Luence names, 154 normal external-to-inventory dependency entries all Luence-named; no HAUS-named dependent in this scan. This is not permission to use CASCADE or remove Auth users. Recheck and test dependencies before deletion.
- New destination: 32 RLS-protected tables, zero direct anon/authenticated table grants. No source deletions, no main merge, no hosted active tests. Next: read-only destination API, real local Auth/TOTP/Edge verification; owner must verify real login, recovery and application MFA, final data drift check and full release authorization gates before cutover/cleanup.

- 47474658935: full local Supabase stack passed actual Auth signed sessions, role checks, TOTP/AAL2, real Edge admin upload, forbidden client/anon, unpublished image isolation, session refresh/logout. Application AAL2 enforcement remains distinct. Hosted admin aggregate: 1 assigned/confirmed, 0 previous sign-ins, 0 verified TOTP factors. Do not enforce AAL2 until owner enrollment and UI challenge verified. 47474870593 provider-readonly job passed actual dedicated Auth public settings (email on, signup allowed, auto-confirm off), public services/CMS/plans/schedule API. Hosted SMTP and redirect allowlist are not exposed by connector. Supabase default SMTP restricts delivery to organization members; verify custom SMTP before public customer signup. No real emails sent.

## Final evidence at this checkpoint
- 47475347021: actual local Supabase Auth/Edge/TOTP plus signup confirmation and password reset through isolated Mailpit all passed. No external emails or production credentials. Earlier attempted email QA workflow was malformed by string substitution; fixed in b9ae42d5 and rerun successfully.
- 47475302221: exact source cleanup (30 tables, 92 functions, 1 view, 3 triggers, 2 schemas, 1 sequence; RESTRICT only) passed in separate synthetic database, HAUS sentinel and auth.users intact. Source cleanup NOT applied. No actual HAUS tests or source deletion. Source Edge deletion not supported by available connector.
- 47474870593: all 3 Membership QA jobs success. Dedicated Auth settings, services, CMS, plans, availability GET verified. Selected published HTTP security headers 1/5; GitHub Pages limits remain.
- Last read-only comparison: all 30 original tables and 110 records on both sides, SHA-256 row-set equality after admin UUID normalization, zero divergence. Source main SHA 446a46c2a6960351f0ced69000f2cd9329d766a2 unchanged; sole dedicated admin has zero previous sign-ins and zero verified TOTP factors. No actual cleanup, merge or production cutover. Do not claim 100% or remove source until these mandatory gates close.

- 2026-12-05: owner recovery email received and hosted application sign-in recorded at 04:31:44 UTC. Auth session metadata: 2 AAL1, 0 AAL2, 0 verified TOTP. Login gate progressed; no password, token or MFA secret collected. No production cutover or source deletion.


## Revisão V14 — 05/12/2026
Os estados históricos são conservados (verificações parciais não promovidas automaticamente). A revisão de evidência abaixo atualiza todos os 39 itens; consulte a [matriz V14](V14_TEST_MATRIX.md). Contagem: {"V":8,"NA":1,"P":24,"PEND":3,"B":3}.

| ID | Estado conservador | Evidência / restante atual |
|---|---|---|
| 01 | V | Destino confirmado por leitura; 21 migrações/32 tabelas. |
| 02 | V | Replay integral e restore QA [47481782630](https://github.com/Vyzo-Studio/luence_space/actions/runs/47481782630). |
| 03 | V | Auth/Edge/Mailpit reais [47482452708](https://github.com/Vyzo-Studio/luence_space/actions/runs/47482452708). |
| 04 | V | Replay integral; última comparação de dados é anterior, revalidar no cutover. |
| 05 | V | Identidades sintéticas, papéis e TOTP local; [47482452708](https://github.com/Vyzo-Studio/luence_space/actions/runs/47482452708). |
| 06 | V | Identidade declarada; aviso candidato, não confirmação documental. |
| 07 | NA | Sem necessidade identificada para publicar CPF/CNPJ. |
| 08 | P | Contato declarado; fluxo de atendimento não validado. |
| 09 | V | Configuração WhatsApp preservada, sem mensagens. |
| 10 | P | Inventário inicial e tráfego de 28 navegações; completar fluxos. |
| 11 | P | Bases legais dependem validação controlador. |
| 12 | P | Retenção depende definição controlador/contabilidade. |
| 13 | P | Sem trackers opcionais observados em QA passivo; categorias não integrais. |
| 14 | V | Nenhuma compra ou tracker novo introduzido. |
| 15 | P | Privacidade candidata 200; produção 404. |
| 16 | P | Login hospedado previamente confirmado; zero fator aplicativo verificado. |
| 17 | P | 2FA GitHub declarado, não revalidável pelo conector. |
| 18 | P | MFA conta Supabase declarado; distinto do aplicativo. |
| 19 | P | TOTP local PASS; zero fator aplicativo hospedado. |
| 20 | P | OTP real Mailpit e reset PASS [47483251565](https://github.com/Vyzo-Studio/luence_space/actions/runs/47483251565); SMTP externo/config hospedada não comprovados. |
| 21 | P | 32 RLS/zero grants diretos/76 RPCs; scan 173 commits/553 blobs/0; limites/avisos pendentes. |
| 22 | P | Destino de incidente declarado; alertas automáticos não comprovados. |
| 23 | P | Reserva real persistida, concorrência e escala PASS; remoção de exceções em reteste. |
| 24 | P | Cancelamento A/B e liberação real; regra sem estorno automático mantida. |
| 25 | P | Último crédito concorrente PASS [47482576217](https://github.com/Vyzo-Studio/luence_space/actions/runs/47482576217); casos restantes na matriz. |
| 26 | P | Caixa/recebimento presencial e troco PASS; estorno novo não aprovado. |
| 27 | P | Pagamento concorrente único e relatório CSV real PASS. |
| 28 | P | Snapshot cifrado anterior; custódia e recuperação real pendentes. |
| 29 | P | Restore sintético PASS [47482576217](https://github.com/Vyzo-Studio/luence_space/actions/runs/47482576217); sem dados reais em QA. |
| 30 | PEND | RPO/RTO produção não medidos. |
| 31 | P | HTTPS e 1/5 headers; limitação de hosting continua. |
| 32 | PEND | Monitoramento persistente não comprovado. |
| 33 | P | SQL, navegador, Auth e regressões V14 executados; cobertura incompleta. |
| 34 | P | Navegação publicada passiva mostra hotfix ambiente, Cores antigo e 404 privacidade. |
| 35 | P | Matriz V14, inventário, runs e checkpoint versionados. |
| 36 | PEND | Riscos de aceite seguem abertos. |
| 37 | B | Merge integral bloqueado por gates. |
| 38 | B | Cutover não realizado; destino exclusivo existente, produção ainda origem. |
| 39 | B | Não executar cleanup; MFA, SMTP, reconciliação e recuperação pendentes. |
