# V13 — source traceability and release gates
Date 2026-12-04. Sanitized public test matrix, not a vulnerability disclosure. All 75 sequential frames downloaded and text regions reviewed; video 1 item 19 remains blank. Source checklist does not establish that a vulnerability exists.

PARTIAL means only some assertions or read-only evidence available; it is not a full PASS. BLOCKED means no isolated environment or required capability verified. NOT RUN means full control was not executed. Test IDs preserve duplicate source mappings.

## Video 1 — 25 frames
| Source item | Test ID | Control | Component | Expected behavior | Coverage |
|---|---|---|---|---|---|
| 01 | SEC-01 | Environment and secrets | Tracked text, artifacts, history | No privileged credential or private env file; history scanned | PARTIAL |
| 02 | SEC-02 | Frontend validation | Public and admin forms | Invalid inputs rejected with clear feedback | PARTIAL |
| 03 | SEC-03 | Backend validation | SQL/RPC and edge functions | Direct invalid requests rejected by backend | NOT RUN |
| 04 | SEC-04 | SQL injection | SQL/RPC | Parameterized inputs and safe function definitions | NOT RUN |
| 05 | SEC-05 | Authentication | Supabase Auth | Verified identities, recovery and authorization | PARTIAL |
| 06 | SEC-06 | IDOR | RLS and RPC | Synthetic customers cannot access each other's resources | BLOCKED |
| 07 | SEC-07 | Password storage | Supabase Auth | Managed password hashes only; no plaintext copies | NOT RUN |
| 08 | SEC-08 | Brute force | Auth/rate controls | Bounded staging abuse rejected safely | BLOCKED |
| 09 | SEC-09 | Submission lock | Booking and finance | Pending-state and backend idempotency; no duplicate writes | PARTIAL |
| 10 | SEC-10 | CSRF | Actual session architecture | State changes resist cross-site unauthorized requests | NOT RUN |
| 11 | SEC-11 | Upload validation | Image edge function/Storage | Invalid formats and oversized payloads rejected | PARTIAL |
| 12 | SEC-12 | Information disclosure | Errors, logs, public responses | Sensitive fields not returned | NOT RUN |
| 13 | SEC-13 | Dependencies | CDN, Actions, dependencies | Pinned reviewed versions and dependency scan | NOT RUN |
| 14 | SEC-14 | Token handling | Supabase client and Auth | Session lifecycle and revocation verified | NOT RUN |
| 15 | SEC-08 | Rate limiting | Auth, booking, upload | Backend limits and safe retries | BLOCKED |
| 16 | SEC-16 | Sensitive files | Git and Storage | Private files inaccessible to unauthorized roles | NOT RUN |
| 17 | SEC-17 | SSRF | Server-side fetches | Restricted destinations and redirects where applicable | NOT RUN |
| 18 | SEC-18 | Insecure cookies | Session/storage inventory | Appropriate controls for actual session architecture | NOT RUN |
| 19 | — | Source item blank | Video 1 frame 25 | Do not infer missing text | NOT APPLICABLE |

## Video 2 — 50 frames
| Source item | Test ID | Control | Component | Expected behavior | Coverage |
|---|---|---|---|---|---|
| 01 | SEC-19 | HTTPS | Published hosting | Valid TLS, no mixed content | PARTIAL |
| 02 | SEC-20 | CORS | Owned API/edge functions | Allowed origins reviewed, auth independent of CORS | PARTIAL |
| 03 | SEC-07 | Password hashes | Supabase Auth | Managed password hashes only | NOT RUN |
| 04 | SEC-18 | Secure cookies | Session architecture | Cookie attributes where applicable; no fabricated HttpOnly | NOT RUN |
| 05 | SEC-01 | Secrets | Git and deployed artifacts | No privileged credential patterns or private env files | PARTIAL |
| 06 | SEC-06 | Access control | RLS/RPC/Storage | Role and ownership enforced directly | BLOCKED |
| 07 | SEC-14 | Sessions | Auth lifecycle | Expiry, logout, refresh and revocation validated | NOT RUN |
| 08 | SEC-21 | RLS | Database metadata and role matrix | RLS and grants verified with negative role tests | PARTIAL |
| 09 | SEC-08 | Rate limiting | Auth, booking, upload | Bounded staging negative tests | BLOCKED |
| 10 | SEC-03 | Input validation | Backend + frontend | Typed bounds, rejection and usable errors | PARTIAL |
| 11 | SEC-04 | SQL injection | SQL/RPC | Parameterized inputs | NOT RUN |
| 12 | SEC-22 | XSS | DOM/CMS | Untrusted text cannot execute as markup | NOT RUN |
| 13 | SEC-10 | CSRF | Session architecture | Unauthorized cross-site writes rejected | NOT RUN |
| 14 | SEC-23 | Security headers | Published hosting | Actual response headers reviewed | NOT RUN |
| 15 | SEC-11 | Secure uploads | Edge function/Storage | Auth, decode, size and ownership verified | PARTIAL |
| 16 | SEC-12 | Error handling | UI/API/logs | Redacted errors and no false success | NOT RUN |
| 17 | SEC-24 | Data encryption | Supabase and hosting | Encryption in transit/at rest verified | NOT RUN |
| 18 | SEC-13 | Dependencies | CDN, Actions, dependencies | Reviewed versions and scan | NOT RUN |
| 19 | SEC-25 | Automatic backups | Supabase plan and recovery | Backup retention and isolated restore verified | BLOCKED |
| 20 | SEC-26 | Monitoring | Logs/alerts | Sanitized alerts and incident response reviewed | NOT RUN |

## Additional acceptance gates
| ID | Control | Expected result | Coverage |
|---|---|---|---|
| QA-01 | Manual scheduling date events | Existing browser regression + duplicate change assertion | PASS on batch 01 / run 47272536800; fixture only |
| QA-02 | Retired colors | No active route links or script on retired route | PASS on batch 01 / static assertions only |
| QA-03 | Responsive calendar/admin | Existing Chromium fixture suite | PASS batch 01, no production validation |
| QA-04 | Financial and credit atomicity | Isolated real RPC concurrency, exact-cent and retry tests | BLOCKED |
| QA-05 | V11/V12 migrations | Isolated combined migration, rollback and real booking lifecycle | BLOCKED |
| QA-06 | Privacy preferences | Local opt-out, reload, cache reset without session removal, 320px | PASS on run 47273177911; local browser only |
| QA-07 | LGPD and data inventory | Confirm purposes, controller contact, retention, legal basis, network inventory | NOT RUN |
| QA-08 | Cross-browser/accessibility/performance | Chromium, Firefox, WebKit, keyboard, contrast, baseline metrics | PARTIAL |
| QA-09 | Deployment | Verified release commit, passive smoke, no unresolved critical/high blockers | BLOCKED |
| QA-10 | Portfolio after catalog retirement | Dedicated authorization grants, isolated role tests and real upload | Candidate code/SQL committed; isolated integration NOT RUN |

Batch 01 evidence: https://github.com/Vyzo-Studio/luence_space/actions/runs/47272536800 (checks, browser, provider-readonly passed; mocks are not real E2E). No private account data, exploit detail, or credentials recorded here. Sensitive evidence belongs in restricted channels.
