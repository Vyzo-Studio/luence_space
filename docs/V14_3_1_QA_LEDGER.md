# V14.3.1 independent QA continuity — 2026-12-05
Baseline main: 9bafbae2e8fa6c664d0a42dae2d59482794a7610. QA branch created from concurrent navigation candidate db6edb48d243c1b8f302f187b54b8806873f78a3; no concurrent branches overwritten.
## Evidence
- Main V14.3 live run 47552418991 job 145774894355: inspected raw logs, 44 PASS V143 profiles, 14 PASS D01 asset SHA256 comparisons. Artifact 15946317592. Synthetic REST responses and aborted auth/function requests: visual coverage only, not real backend.
- Prior real-font navigation failure run 47552680898 job 145775715712: Chromium 6/6; WebKit active tab mismatch reported in checkpoint at 430 dark. Artifact 15946885586.
- Candidate db6edb4 run 47553142465: settled job 145777154873 success, 12 PASS lines inspected, including WebKit 430 dark; visual job 145777155185 success; production job skipped. Membership QA 47553142462 success.
- M01/M02/M04/A01/R01/R02: previous automated baseline checks PASS within coverage; independent visual aesthetic screenshot inspection NOT RUN. M03 prior real-font FAIL; candidate retest PASS 12/12. Physical device and exact separate visual reference unavailable.
## Changes in this QA branch
- 1184631 mobile-nav.css: 13px labels and gold icon contrast; 26df82e index.html and cd7553b membership.html cache version.
- f2d897a tests/v143-nav-settled.cjs: 24 real-font profiles including 360,414,768; root URL, keyboard, back history, contrast, network errors and screenshot evidence. 5d5ab7c workflow branch trigger. Run 47553756514 is new gate; no success claimed before logs.
## Database and regressions
Luence project only: ACTIVE_HEALTHY; 21 migration entries including v12_schedule_candidate and v13_portfolio_auth. Read-only pg_class query: RLS enabled 4/4 public and 10/10 storage tables. Advisor: 32 RLS/no policy INFO; 7 anonymous and 63 authenticated SECURITY DEFINER warnings (not automatically exploitable, require review of grants and guards); leaked password protection disabled WARN. No database writes, no customer records read. Supabase list_branches returned empty. Real registration/login, OTP, password change, availability, bookings, credits, finance, CMS and active authorization regression BLOCKED pending isolated backend and controlled inbox. UI fixtures not real integrations.
## Release
Do not merge until new visual/settled checks pass and security/real regression gate disposition is established. No production changes by this QA branch yet. Exact next action: inspect logs and artifacts of run 47553756514, fix failures on QA branch, compare latest main and concurrent branch; test synthetic backend separately; only then integrate with rollback and verify published bytes and motion.
