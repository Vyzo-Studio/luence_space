# V13 — Security & QA checkpoint

Date: 2026-12-04. Candidate only. No production changes or release approval.

## Batch 01 — baseline and regression
- V13 derives from V12 d934226e517529c67ce469ac60dd44f07057f39e; main baseline 446a46c2a6960351f0ced69000f2cd9329d766a2. Preserve the V11 retirement, calendar, in-person payments and visual identity.
- Master V13 read; Drive inventory 75 PNGs verified. Source checklists mapped in the master; individual frame intake remains in progress.
- Official OWASP ASVS/WSTG, Supabase production guidance and ANPD cookie guidance consulted. Shared database scope requires isolation; no DDL, production data access, credential changes or active production tests.
- Historical V12 run 47268004949: checks/provider-readonly passed; browser failed. Candidate correction and regression committed in fbab7a94, 217c4679 and 47226d71. New redacted static gate and CI enabled in f2ed985f and 23ac6243. These changes are not homologated until CI readback.
- No confidential findings, credential values or private evidence belong in this public checkpoint.
- Next: inspect newest Actions run, resolve failed assertions without weakening tests, complete source intake and scoped authorization inventory; validate V11/V12 migration candidates and V13 controls in isolated staging before any release. Do not merge, deploy or run active production tests while gates remain unresolved.
