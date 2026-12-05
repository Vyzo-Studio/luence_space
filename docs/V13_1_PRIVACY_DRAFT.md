# V13.1 — Privacy data flow and draft retention
Status: technical draft, not controller-approved legal notice. No new tracking, messages, collection or production deletion authorized.
## Observed data flows
- Guest booking: name, contact phone, service, date/time, pending confirmation; Supabase database; administrative access via backend roles. WhatsApp confirmation is initiated by the visitor; no automated message during QA.
- Account: email/password via Supabase Auth, confirmed identity, name and phone profile; persistent auth session in browser; email recovery exists. Phone/WhatsApp OTP unavailable in previous observed provider settings; do not enable without provider approval.
- Plans and appointments: private customer, contract, credit, request and booking records; read and mutation through scoped RPCs; account access and admin role restrictions. Finance: service/payment records, cash movements, receipts and audit, integer cents, exclusively in-person; no online card collection.
- Browser: theme preference and opt-out, public CMS cache, necessary Auth storage. Reviewed public pages request third-party fonts and CDN JS; WhatsApp/Instagram are outbound user-initiated links. No optional analytics or marketing tags introduced. Full network and processor/transfer inventory remains open.
- Hosting GitHub Pages; Supabase shared infrastructure with strict Luence scope. No HAUS data used for QA. Do not treat public site owner display name or admin login address as legal controller or approved privacy channel.
## Proposed lawful-basis mapping (requires controller review)
Booking and account/plan delivery: LGPD art. 7 V (contract/precontract at data subject request). Finance/accounting: art. 7 II where legally required; art. 7 VI for exercise of rights where applicable. Security/audit: consider art. 7 IX with documented necessity, balancing and safeguards, or specific legal duty. Marketing: separate purpose; disabled pending explicit lawful basis and authorization. No blanket consent.
## Retention proposal — provisional, no deletion executed
- Pending/expired unconfirmed booking: propose 30 days after expiration unless needed for security/claims; validate operational and legal needs.
- Completed/cancelled appointments and inactive profiles: propose annual review after 12 months of inactivity; retain only required fields and linked accounting/contract/claims records. Do not automatically delete valid credits or financial history.
- Financial/contract records: preserve applicable statutory/accounting/claims periods; confirm business regime and legal/accounting schedule before fixing a duration. Restrict access, minimize fields, legal hold where needed.
- Technical security logs: propose 90 days subject to legal requirement and incident hold; never store passwords/tokens/full requests. Browser theme/cache: until user clears or withdraws; session until sign-out/expiry subject to provider.
- Review annually, delete/anonymize when purpose and legal retention cease; distinguish live DB, backup and Auth retention; keep audit of authorized deletion.
## Decisions needed
Confirmed controller identity and approved privacy/incident contact; retention/legal basis sign-off; commercial cancellation deadline and refund rule if changing existing administrative approval/no automatic refund. CPF/CNPJ not requested in chat; determine necessity through appropriate private channel only. No optional marketing or tracking.
References: https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709compilado.htm ; https://www.gov.br/anpd/pt-br/centrais-de-conteudo/materiais-educativos-e-publicacoes/guia_orientativo_cookies_e_protecao_de_dados_pessoais ; https://supabase.com/docs/guides/platform/backups ; OWASP ASVS 5.0.0 / WSTG 4.2.
