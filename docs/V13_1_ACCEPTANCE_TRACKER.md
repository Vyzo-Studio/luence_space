# V13.1 — 39-item persistent acceptance tracker

Checkpoint: 2026-12-04/05 BRT/UTC. Scope: Luence only; production unchanged. No user data or live credentials copied. Status: V=VERIFICADO; P=IMPLEMENTADO COM VERIFICAÇÃO PARCIAL; PEND=PENDENTE; B=BLOQUEADO; NA=NÃO APLICÁVEL (current scope/reason). `this checkpoint` means the commit containing this file. Prior CI is not proof of new changes. No critical/high closure or production release claim.

| ID | Status | Evidence / implementation | Environment | Commit | Blocker / exact next action |
|---|---|---|---|---|---|
| 01 | V | Free plan; two active projects; official quota 2; no extra service | Supabase RO / official docs | — | Check actual backup scope in 28. |
| 02 | P | PostgreSQL 17 isolated in standard public GitHub runner; runs 47466766340, 47467290863 passed | QA CI | 4843fb0d / b9233e00 | Complete real local Supabase Auth/Storage/Edge stack. |
| 03 | P | QA runner connected to disposable PG; no hosted QA ref created | QA CI | 4843fb0d | Connect full local Supabase stack; no production credentials. |
| 04 | P | 2 original Luence migrations recovered without seeds + 9 repository migrations replayed; V11 scheduling prefix/V12/V13 applied in QA | QA CI | ddb1794a / b9233e00 | Replay remaining CMS/portfolio/storage and full V11 retirement gate; compare schema. |
| 05 | P | Synthetic identities and PG anon/authenticated/admin exercised; no real messages | QA CI | b9233e00 | Test real local GoTrue, MFA and sessions. |
| 06 | V | Owner supplied legal controller identity for privacy notice; incorporated in candidate | Owner declaration / candidate | this checkpoint | No independent identity document verification requested. |
| 07 | NA | No evidence a CPF/CNPJ must be collected for this task; no identifier requested or published | Review | — | Assess after controller identity/regime; private channel if necessary. |
| 08 | P | Official privacy email supplied by owner and incorporated in candidate; delivery not tested | Owner declaration / candidate | this checkpoint | Confirm handling process without sending unsolicited test mail. |
| 09 | V | Existing commercial WhatsApp found in approved config; no message sent | Code review | e64578ec | Keep current configuration. |
| 10 | P | Data flow inventory of booking/Auth/plans/finance/browser/hosting drafted | Review / candidate | this checkpoint | Complete runtime network/processors and transfer review. |
| 11 | P | Draft purpose/legal-basis mapping; marketing separate and disabled | Review | this checkpoint | Controller reviews applicable bases. |
| 12 | P | Provisional retention/minimization draft, no real deletion | Review | this checkpoint | Controller/accountant resolve mandatory periods and operational choices. |
| 13 | P | No optional analytics introduced; existing theme/cache controls tested in previous CI | Candidate / mock browser | fae15b57 / 4843fb0d | Verify whole-site network with full stack. |
| 14 | V | Decision: no new marketing or analytics tags, no paid service | Candidate review | e64578ec | Keep off; complete runtime audit in 13. |
| 15 | P | Prior expanded privacy page passed CI 47467540737; controller/contact now added; new CI pending | Candidate | this checkpoint | Verify updated browser test and final retention/legal basis approval. |
| 16 | P | RO aggregate: 1 assigned, 1 linked, 1 confirmed admin; role SQL tests passed | Production RO / QA | b9233e00 | Owner readiness, MFA and full authorization matrix. |
| 17 | P | Owner declares GitHub account 2FA enabled; connector does not expose independent status | Owner declaration | this checkpoint | Retain declared evidence; no codes requested. |
| 18 | P | Owner declares Supabase account MFA enabled; connector does not expose independent status | Owner declaration | this checkpoint | Distinct from application MFA (19); no codes requested. |
| 19 | PEND | No real admin MFA enrollment/enforcement or recovery test | QA | — | Implement TOTP/AAL2 on local Auth stack; verify last owner before enforcement. |
| 20 | P | Existing email confirmed flow preserved; previous public settings email on, phone off; role regression passed | Code / prior production passive / QA | b9233e00 | Test real Auth signup/recovery/session; no fake OTP. |
| 21 | P | RO RLS/grant review; static secrets gate; dedicated portfolio candidate and role test; production POST QA replaced by passive GET | QA / production RO | 4843fb0d / b9233e00 | Full history, dependencies, storage, JWT, abuse and shared blast-radius review. |
| 22 | P | Owner designated incident recipient/channel; private details omitted from public technical tracker | Owner declaration | this checkpoint | Implement and test sanitized alert routing with synthetic destination only. |
| 23 | P | V12 full domain SQL, parity/windows, lifecycle, conflict and concurrent guest race passed | QA CI 47467290863 | b9233e00 | Full Supabase E2E and multi-path concurrency; preserve anchor. |
| 24 | P | Owner confirmed current administrative approval/no automatic refund; change-request SQL passed | Owner declaration / QA CI 47467290863 | b9233e00 / this checkpoint | Real portal E2E; no new commercial terms inferred. |
| 25 | P | Booking credits and membership lifecycle SQL passed | QA CI 47467290863 | b9233e00 | Full entitlement/idempotency/concurrency and real Auth E2E. |
| 26 | P | In-person-only rule and no automatic refund confirmed; finance SQL passed; manual refund coverage incomplete | Owner declaration / QA CI 47467290863 | b9233e00 / this checkpoint | Verify approved manual financial correction workflow; no online payment. |
| 27 | P | Synthetic financial suite passed; no real transaction; refund suite not available | QA CI 47467290863 | b9233e00 | Extend refunds and duplicate concurrent payment checks. |
| 28 | B | Free plan confirmed; no actual protected backup or age verified via connector | Production RO | — | Owner provides supported secure backup/restore access or verify dashboard; no live data in QA. |
| 29 | P | pg_dump/pg_restore synthetic subset and repeat tests passed 47466766340 | QA CI | 4843fb0d | Restore complete synthetic stack; confirm actual protected production recovery. |
| 30 | PEND | No measured production RPO/RTO | Review | — | Measure protected recovery; propose targets only after evidence. |
| 31 | P | GitHub Pages kept; 3 HTTPS GET pages passed; selected HTTP header coverage limited | Production passive CI 47466766224 | 4843fb0d | Review actual platform limitations; no migration without approval. |
| 32 | PEND | Incident destination now designated privately; CI reports only; no persistent monitoring verified | Candidate | this checkpoint | Implement redacted Luence-scoped event monitoring and synthetic alert routing. |
| 33 | P | 23 unit/static tests, browser regression, 9 domain SQL suites, V12 lifecycle and one guest race passed | QA CI 47466766224 / 47467290863 | 4843fb0d / b9233e00 | Full Supabase Auth/Storage/Edge, history, dependency, abuse, recovery and accessibility tests. |
| 34 | P | 3 public HTML pages fetched normally via HTTPS; no active prod tests in new workflow | Production passive CI | 4843fb0d | Passive browser responsive/accessibility/performance; deployed commit verification. |
| 35 | P | Redacted traceability, privacy inventory and 39-item checkpoint | Repository | this checkpoint | Complete final private findings and evidence when release gates satisfied. |
| 36 | PEND | Material risks not accepted; no critical/high closure claim | Review | — | Classify/resolve after full testing; owner accepts only material residual risk. |
| 37 | B | V13 inherits V12/V11; main unchanged; partial integration QA, no main merge | Repository / QA | b9233e00 | Full release gates incl catalog retirement and recovery before merge. |
| 38 | B | No production migration/deployment; recovery and essential gates incomplete | Production | — | Gate checklist and scoped rollback plan before conditional release. |
| 39 | B | Technical sign-off not complete; no owner acceptance impersonated | Production | — | Verify actual deployed SHA, smoke tests and owner acceptance after release. |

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
