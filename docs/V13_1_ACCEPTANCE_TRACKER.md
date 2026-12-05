# V13.1 — 39-item persistent acceptance tracker

Checkpoint: 2026-12-04/05 BRT/UTC. Scope: Luence only; production unchanged. No user data or live credentials copied. Status: V=VERIFICADO; P=IMPLEMENTADO COM VERIFICAÇÃO PARCIAL; PEND=PENDENTE; B=BLOQUEADO; NA=NÃO APLICÁVEL (current scope/reason). `this checkpoint` means the commit containing this file. Prior CI is not proof of new changes. No critical/high closure or production release claim.

| ID | Status | Evidence / implementation | Environment | Commit | Blocker / exact next action |
|---|---|---|---|---|---|
| 01 | V | Free plan; two active projects; official quota 2; no extra service | Supabase RO / official docs | — | Check actual backup scope in 28. |
| 02 | P | PostgreSQL 17 isolated in standard public GitHub runner; runs 47466766340, 47467290863 passed | QA CI | 4843fb0d / b9233e00 | Complete real local Supabase Auth/Storage/Edge stack. |
| 03 | P | QA runner connected to disposable PG; no hosted QA ref created | QA CI | 4843fb0d | Connect full local Supabase stack; no production credentials. |
| 04 | P | 2 original Luence migrations recovered without seeds + 9 repository migrations replayed; V11 scheduling prefix/V12/V13 applied in QA | QA CI | ddb1794a / b9233e00 | Replay remaining CMS/portfolio/storage and full V11 retirement gate; compare schema. |
| 05 | P | Synthetic identities and PG anon/authenticated/admin exercised; no real messages | QA CI | b9233e00 | Test real local GoTrue, MFA and sessions. |
| 06 | B | Code/docs/Drive/context searched; controller legal identity not confirmed | Review | — | Controller identifies responsible person/entity. |
| 07 | NA | No evidence a CPF/CNPJ must be collected for this task; no identifier requested or published | Review | — | Assess after controller identity/regime; private channel if necessary. |
| 08 | B | Existing admin email is not approved privacy channel | Review | — | Confirm official privacy contact. |
| 09 | V | Existing commercial WhatsApp found in approved config; no message sent | Code review | e64578ec | Keep current configuration. |
| 10 | P | Data flow inventory of booking/Auth/plans/finance/browser/hosting drafted | Review / candidate | this checkpoint | Complete runtime network/processors and transfer review. |
| 11 | P | Draft purpose/legal-basis mapping; marketing separate and disabled | Review | this checkpoint | Controller reviews applicable bases. |
| 12 | P | Provisional retention/minimization draft, no real deletion | Review | this checkpoint | Controller/accountant resolve mandatory periods and operational choices. |
| 13 | P | No optional analytics introduced; existing theme/cache controls tested in previous CI | Candidate / mock browser | fae15b57 / 4843fb0d | Verify whole-site network with full stack. |
| 14 | V | Decision: no new marketing or analytics tags, no paid service | Candidate review | e64578ec | Keep off; complete runtime audit in 13. |
| 15 | P | Privacy/preferences page plus factual data/rights notices; previous browser pass; new candidate awaits CI | Candidate | this checkpoint | Verify new browser test, controller approval and accurate final notice. |
| 16 | P | RO aggregate: 1 assigned, 1 linked, 1 confirmed admin; role SQL tests passed | Production RO / QA | b9233e00 | Owner readiness, MFA and full authorization matrix. |
| 17 | B | Personal GitHub 2FA status not exposed by connector | Account | — | Owner verifies/enrolls privately in account security. |
| 18 | B | Personal Supabase MFA status not exposed by connector | Account | — | Owner verifies/enrolls privately in account security. |
| 19 | PEND | No real admin MFA enrollment/enforcement or recovery test | QA | — | Implement TOTP/AAL2 on local Auth stack; verify last owner before enforcement. |
| 20 | P | Existing email confirmed flow preserved; previous public settings email on, phone off; role regression passed | Code / prior production passive / QA | b9233e00 | Test real Auth signup/recovery/session; no fake OTP. |
| 21 | P | RO RLS/grant review; static secrets gate; dedicated portfolio candidate and role test; production POST QA replaced by passive GET | QA / production RO | 4843fb0d / b9233e00 | Full history, dependencies, storage, JWT, abuse and shared blast-radius review. |
| 22 | B | No approved incident destination recovered | Review | — | Confirm designated incident channel; no live alerts. |
| 23 | P | V12 full domain SQL, parity/windows, lifecycle, conflict and concurrent guest race passed | QA CI 47467290863 | b9233e00 | Full Supabase E2E and multi-path concurrency; preserve anchor. |
| 24 | P | Existing admin approval workflow; change-request SQL passed; no automatic refund | QA CI 47467290863 | b9233e00 | Confirm commercial deadlines/refund policy if needed; real portal E2E. |
| 25 | P | Booking credits and membership lifecycle SQL passed | QA CI 47467290863 | b9233e00 | Full entitlement/idempotency/concurrency and real Auth E2E. |
| 26 | P | In-person-only rule; SQL finance exact change, mixed receipts, closing snapshot passed; refunds not implemented in current finance baseline | QA CI 47467290863 | b9233e00 | Approved refund/discount policy and transactional regression; no online payment. |
| 27 | P | Synthetic financial suite passed; no real transaction; refund suite not available | QA CI 47467290863 | b9233e00 | Extend refunds and duplicate concurrent payment checks. |
| 28 | B | Free plan confirmed; no actual protected backup or age verified via connector | Production RO | — | Owner provides supported secure backup/restore access or verify dashboard; no live data in QA. |
| 29 | P | pg_dump/pg_restore synthetic subset and repeat tests passed 47466766340 | QA CI | 4843fb0d | Restore complete synthetic stack; confirm actual protected production recovery. |
| 30 | PEND | No measured production RPO/RTO | Review | — | Measure protected recovery; propose targets only after evidence. |
| 31 | P | GitHub Pages kept; 3 HTTPS GET pages passed; selected HTTP header coverage limited | Production passive CI 47466766224 | 4843fb0d | Review actual platform limitations; no migration without approval. |
| 32 | PEND | CI reports only; no persistent sanitized security monitoring verified | Candidate | — | Implement scoped redacted event/alert channel after approved destination. |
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
