# Auditoria inicial Luence Space 2.0 — 03/12/2026

Baseline: `50df5f0e6e53ee5f7ce4280002dfe2db5dc541f5`, main. Projeto Supabase confirmado por URL de config.js e referência pmhpgrdeknzbvegkrnxi (Haus_Barber). Não alterar recursos de outras marcas.
- 19 arquivos na raiz; 7 arquivos fonte, 12 imagens. HTML/CSS/JS estático, sem workflow na raiz observada.
- 4 tabelas Luence: admin_users, blocked_slots, bookings, services (prefixo luence_), todas RLS ativo; nenhuma policy explícita encontrada na consulta. 18 funções Luence. RPCs admin não executáveis por anon; acesso autenticado depende de luence_is_admin (verificado em funções inspecionadas).
- Banco: Molde F1 R$80/150min; Esmaltação em Gel R$50/90min promocional; Cuticulagem Russa R$40/90min. Sem alterações comerciais.
- Funções de criação e bloqueio usam advisory lock por data; conflitos por intervalos semiabertos; reserva retorna UUID, não timestamp de expiração. Teste concorrente e transições ainda pendentes.
- Dois pares de imagens têm SHA de blob idêntico (hero principal/portfolio 01, hero detalhe/portfolio 03). Não removidos.
- script.js: chave publicável enviada como Bearer; respostas fora de ordem; botão não exige disponibilidade validada; telefone internacional truncado; promoção inserida por HTML; popup sem fallback persistente. Correções nesta branch.
- admin.js: telefone truncado; polling sobreposto e atualização apenas para novos IDs. Correções nesta branch. admin.html: removido e-mail pré-preenchido.
- Não houve alteração de banco, acesso a dados pessoais, agendamento real ou deploy. Site público não acessível pela consulta web utilizada. Revisão funcional em navegador pendente.
- Referência de API: https://supabase.com/docs/guides/getting-started/api-keys
- Benchmark inicial: https://www.fresha.com/for-business/features/scheduling (agenda, lista de espera, pagamentos e estoque; adaptar sem copiar).

Segundo pacote: catálogo público sincronizado com RPC existente (inclui novos serviços ativos e remove inativos); mantém textos editoriais dos três serviços existentes e vincula por IDs estáveis. Fallback WhatsApp independente de mensagens de disponibilidade. Sem migração e sem publicação.
