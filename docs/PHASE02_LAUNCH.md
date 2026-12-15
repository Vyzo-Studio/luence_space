# Phase 02 — launch prerequisites (2026-12-15)

Production project `ftczbzgpezammxnjtyri` only. Do not send SMTP credentials, TOTP seeds, OTP codes, passwords or customer health data via chat, GitHub or logs.

## Current hosted read-only evidence
- `account_ready=true, admin_ready=true, media_ready=true, booking_ready=false`.
- 1 Auth identity (aggregate only); 0 verified MFA factors; 0 confirmed business settings; 0 published intake policies.
- Server schedule 08:00–18:30, grid 30 minutes, horizon 30 days, hold 5 minutes; monthly parity effective 2026-12-01; guest disabled; release closed.
- F1 150 minutes; Blindagem and Banho de gel unconfigured; Alongamento inactive.
- 0 future pending/confirmed legacy bookings and 0 future legacy blocks at inspection.
- Existing `ls_schedule_control` checks policy, confirmed schedule, at least one active configured duration and legacy reconciliation. No requirement to invent other service durations.
- Existing server functions enforce verified email, intake, studio lock, expiry and overlap; no claim of fresh end-to-end verification.
- Connector supports database SQL but does not expose hosted Auth settings/SMTP/template write API or backup verification. Do not change auth tables to bypass provider.
- No SMTP settings/delivery proven; not evidence SMTP is absent. Default Supabase SMTP cannot deliver to arbitrary customers; configure a real sender if needed.

## Owner actions in protected interfaces
1. [Admin](https://vyzo-studio.github.io/luence_space/admin3.html): sign in with existing authorized account; configure authenticator and validate TOTP. Never share seed/code.
2. [SMTP](https://supabase.com/dashboard/project/ftczbzgpezammxnjtyri/auth/smtp): configure authorized provider and verified sender. [Templates](https://supabase.com/dashboard/project/ftczbzgpezammxnjtyri/auth/templates): use the repository confirmation/recovery templates (`{{ .Token }}`). Verify email confirmation, 8+ characters, required character classes, OTP expiry/rate limits in Auth settings. Check leaked-password protection where supported.
3. Admin > Mais > Configurações: enter real controller, privacy email and retention; confirm; publish professionally reviewed terms and privacy notice. No collection of health data before this.
4. Set Blindagem and Banho de gel durations only when confirmed. F1 may operate independently after shared release conditions pass.
5. Authorize controlled external mailbox(es) for hosted signup/recovery and customer/admin test sessions. Verify delivery, old password rejection, conflicts and cancellation/rescheduling with cleanup.
6. Only after positive hosted evidence, activate signup/recovery flags and open agenda via protected controls. Do not use SQL to impersonate MFA or mark legal review complete.

## Rollback
Client-only changes: revert Phase 02 commit; no hosted database or data writes in this release. Preserve existing records and keep release closed until acceptance. Existing `complete-product.mjs` intentionally remains red; no positive hosted evidence gate has yet been obtained.

## Controlled hosted Auth validation before public release
Run `python tests/hosted-auth-manual.py` from the repository on a trusted local computer after provider settings and the account-specific privacy/terms are approved. The script uses only the public key and the real project endpoints. It asks locally for an authorized fresh external test mailbox and received numeric codes (hidden input); it never prints passwords, codes, sessions or email. It does not use or toggle public frontend flags and does not create an appointment. Verify the provider's SMTP settings, sender, redirects, email confirmation, password classes/length, expiry (recommended 300s), resend/rate limits and leaked-password protection if available in dashboard first. Only register a dedicated test mailbox controlled by the owner, never a real customer or administrator. Clean up the synthetic Auth test identity using the dashboard after review, not an existing account. Record only redacted outcomes and date/commit; local Mailpit proof is not hosted proof. Account terms/privacy approval and server acceptance recording remain required for general signup release; do not conflate with health intake or service durations.
