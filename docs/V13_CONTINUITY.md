# V13 — Security & QA checkpoint

Date: 2026-12-04. Candidate only. No production changes or release approval.

## Batch 01 — baseline and regression
- V13 derives from V12 d934226e517529c67ce469ac60dd44f07057f39e; main baseline 446a46c2a6960351f0ced69000f2cd9329d766a2. Preserve the V11 retirement, calendar, in-person payments and visual identity.
- Master V13 read; Drive inventory 75 PNGs verified. Source checklists mapped in the master; all 75 sequential text regions reviewed; 38 readable controls and item 19 of video 1 blank.
- Official OWASP ASVS/WSTG, Supabase production guidance and ANPD cookie guidance consulted. Shared database scope requires isolation; no DDL, production data access, credential changes or active production tests.
- Historical V12 run 47268004949: checks/provider-readonly passed; browser failed. Candidate correction and regression committed in fbab7a94, 217c4679 and 47226d71. New redacted static gate and CI enabled in f2ed985f and 23ac6243. Run 47272536800 passed checks, browser and provider-readonly; browser fixtures are not real E2E.
- No confidential findings, credential values or private evidence belong in this public checkpoint.
- Next: inspect newest Actions run, resolve failed assertions without weakening tests, complete scoped authorization inventory; validate V11/V12 migration candidates and V13 controls in isolated staging before any release. Do not merge, deploy or run active production tests while gates remain unresolved.

## Batch 02 — privacy and source traceability
- Added local privacy/preferences page, theme opt-out, cache reset and links from home/customer portal, without clearing session or installing trackers. Browser test passed in run 47273177911 (commit fae15b57c6481a62026347fbbe2e7536bc64d851); checks and provider-readonly also passed. Synthetic session sentinel only, not auth E2E or legal certification.
- Source traceability: docs/V13_SECURITY_TRACEABILITY.md. Actual production page could not be opened through available browser/web path. No deployment performed.

## Batch 03 — portfolio authorization candidate
- Dedicated boolean authorization candidate and role regression test committed (8640007a, 31a6498e); paired edge update 07411ad4. Do not apply/deploy independently. New SQL candidate is not applied, tests are not run against real PostgreSQL. No production DDL or secrets changes.
- No isolated Supabase branch available and local PostgreSQL/Docker unavailable. Keep all active tests in an authorized isolated environment; do not create billable infrastructure without approval. Do not merge or deploy with these unresolved gates.
- Next exact action: verify latest CI; provision existing authorized isolated staging or local Supabase; apply V11 candidate then V12 and paired V13 SQL in staging; deploy paired edge function there; run role/portfolio, concurrency, booking, credits, finance, auth and full release regressions. Review actual privacy inventory and backup/restore. Validate published deployment only after authorized release.
