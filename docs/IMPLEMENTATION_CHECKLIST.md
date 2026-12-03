# Admin 4.0 — checkpoint

Main de origem ce626bd0e887630162858e4ebc65037901955882; integração de a8b6166a19ad256cdb19ccc332b294665929fb55, preservando o login main via luence_admin_dashboard_summary e os ativos corrigidos. GNG ref 0b86b177, read-only. 95 frames inspecionados; matriz individual em GNG_REFERENCE_95_FRAMES.md.

- Implementado: integração do shell/financeiro e assinaturas em branch; confirmação explícita de recebimento na interface, preencher saldo, atalhos de dinheiro, busca normalizada por nome/serviço/plano/referência, limpar, contagem, períodos hoje/mês/ano, navegação por hash.
- Testes: suites anteriores passaram com mocks; novas verificações incluídas; não representam Auth real. SQL das quatro migrações já aplicado em execução anterior; nenhuma migração nova neste checkpoint.
- Pendências críticas: testar login real, agenda concorrente, bloqueios, reagendamento, estorno e legado financeiro; confirmação de pagamento no backend não ampliada neste checkpoint. CMS/galeria/profissionais/estoque/fornecedores e 120 cenários completos pendentes. Não publicar como completo.
- Não aplicável: dados, identidade e horários automáticos da GNG; checkout online. Nenhum dado comercial importado.

## QA checkpoint
- Execução 47131030212: checks e browser aprovados (backend simulado). Consulta real ao banco: 19/19 tabelas RLS; seis RPCs sem execute para anon; UID administrativo existente acessa dashboard e relatório, não é admin HAUS. Não comprova login real no navegador.
- Correção adicional: voltar/avançar sem inserir histórico no popstate, confirmação de recebimento invalidada se valor/data mudar, mensagens de permissão separadas de conexão. Novo teste em CI.

- CI 47131735739: checks e browser passaram, incluindo confirmação invalidada e histórico voltar/avançar. Backend simulado nos testes de navegador.
- Migração 20261203145446 luence_admin4_interval_integrity aplicada após teste transacional: intervalos concluídos ocupam agenda, horários fora 08–18 e não alinhados aos 30 minutos rejeitados, encerramento às 18 exato permitido, reservas expiradas liberam. Readback: overnight_blocked=true, exact_close_conflict=false, QA rows=0. Não equivale a teste de concorrência simultânea.
- GNG: as 12 migrações nominadas no protocolo foram recuperadas para inspeção estrutural; destaque: unicidade de meio, advisory lock por request, row locks, revogação de legado, data efetiva, fechamento original e completed na disponibilidade. Nenhuma executada em Luence.

## Customer Experience 2.0
- Base 2c3142b, migração 20261203153342, portal responsivo e proteção de identidade. Ver docs/MEMBERSHIP_CHECKLIST.md para critérios e bloqueios. Sem alterações de configuração Auth compartilhada e sem pagamentos online.

- CX V2: migrações 20261203154005 e 20261203154056 aplicadas após rollback aprovado; CRM, solicitações de cancelamento/reagendamento, decisão administrativa e histórico no portal. CI 47140557587 aprovado para portal antes da integração final. Phone Auth desativado por diagnóstico público. Sem recursos pagos ou alteração HAUS/GNG.

- Gate CX V2: CI 47141740664 aprovado; oito suítes SQL e teste adicional com papéis anon/authenticated aprovados, RLS 20/20. Advisor com INFO/WARN esperados e revisão integral pendente. Registrar nova publicação apenas após readback do GitHub Pages; Auth real e concorrência seguem pendentes. Ver docs/MEMBERSHIP_CHECKLIST.md.

## Painel ADM unificado
- Integração nativa em admin3.html: agenda e ações originais, criação manual, bloqueio e desbloqueio, alertas periódicos, caixa, relatórios, auditoria, CRM, planos, contratos e solicitações. Um shell e uma sessão, sem iframe. Título solicitado: Painel ADM | Luence Space.
- Migração 20261203163915 adiciona telefone e método ao RPC administrativo de agenda existente, com teste transacional de autorização e readback aprovado.
- Pagamentos presenciais exclusivamente; nenhum gateway. Rotas anteriores preservadas para compatibilidade até validação da integração; novo painel não navega para elas.
- QA integrado e publicação pendentes nesta etapa.

- Testes de integração ampliados: confirmar, recusar, cancelar, concluir crédito, pagamento misto, cadastro manual, bloqueio/desbloqueio, CRM e aprovação de alteração no mesmo documento, navegação e limpeza de sessão. Testes browser usam fixtures; não registram pagamentos reais.

## Signature Experience 5.0
- Base 9af6551a; Pages/CI anteriores aprovados. Documento integral de 7 páginas lido. PR #1 em rascunho preservada; sem CMS na lista de arquivos do PR. 24 tabelas Luence com RLS; três serviços verificados.
- P1: layout editorial com acervo original, rail Lookbook, busca e filtros, links de estilo, escolha como referência no WhatsApp (não persistida no banco), acessibilidade de lightbox, fallback sem JS, catálogo sincronizado e filtro por tempo, próximos horários, reserva separada do WhatsApp, CTA mobile, FAQ com regras existentes. Corrigida corrida de disponibilidade por geração.
- A01/A02: fila de ações de hoje e sugestão de primeiro horário no admin3 com disponibilidade real. Não é reserva.
- Bloqueio: ferramenta recusou a migração de Lookbook persistente antes de confirmação. Não alterar banco nem ativar favoritos, uploads, idempotência ou waitlist sem validação. OTP, CMS, materiais, consentimento e notificações persistentes pendentes. Sem novos preços, serviços, pagamentos online ou rastreadores.
- QA e publicação: pendentes até resultado dos workflows.

- Ajustes: reagendamento rápido dentro do portal autenticado (preseleção de serviço, nova data e nova consulta; mantém escolha avulso/crédito), metadados renderizados com textContent, timeout da API, estado de envio protegido, melhor contraste em resumo. Visual QA: screenshots antes/depois Chromium local com mock e fontes fallback em artefato CI. Sem medição de campo, sem homologação WCAG completa.

- Primeira execução 47158047621: public signature e portal anteriores passaram; admin3 falhou na seleção ambígua de data-view (atalho novo e menu). Corrigida sem retirar cobertura; teste de sugestão de intervalo adicionado. Versionamento de membership.js atualizado em todos os pontos de entrada.

- Capturas da execução 47158482024 inspecionadas em 390 e 1440 px; hero e controles renderizados, mas as fotos da galeria estavam em carregamento no momento do screenshot. Corrigida a coleta para aguardar decode, acrescentadas capturas do rail, e CTA mobile agora só aparece após hero e fora da região de agendamento. Não constitui homologação visual completa.

## Admin Experience & CMS 6.0
- Base 5704771; CI e deploy V5 confirmados. PR #1 preservado. 24 tabelas Luence com RLS, nenhum bucket Luence; bucket HAUS não tocado.
- Migração 20261203201738: duas tabelas privadas RLS, seed exato dos oito trabalhos, rascunho/publicação e revisões, validação de metadados e allowlist de imagens, concorrência otimista, RPCs admin autorizadas. Testes SQL rollback de bootstrap, rejeição de asset, privacidade, edição, publicação, versão stale, vazio e restauração aprovados.
- P1: seis grupos no admin3, subviews de agenda, disponibilidade, solicitações, clientes, planos, atribuição, contratos, relatórios, caixa, recebimentos, despesas, auditoria; preservação de IDs e RPCs. Hash routes existentes preservadas. P2: editor de catálogo com imagens existentes, categorias, legendas, alt, título, descrição, ordem, destaque, vínculo serviço, ocultar/arquivar/duplicar; salvar rascunho, publicar e restaurar. P3: edição de textos selecionados de início, portfólio, sobre e rodapé; prévia simplificada. Público lê publicação; fallback inicial ou última publicação no navegador. Serviço e identidade somente consulta.
- Pendentes: upload novo com decodificação confiável e armazenamento privado, publicação de fotos inéditas, preview integral, editor operacional de serviços, FAQ/contato/identidade, batch e drag/drop, cadastro de cliente detalhado, fila de espera, estoque, notificações e gestão de papéis. Sem alterações de Auth ou pagamentos.
- QA browser e deploy condicionados à aprovação.

- Corrigido comportamento da gaveta mobile e teste de navegação. Cadastro/vinculação de contas recebe subview própria, sem alterar RPCs. Seleção preservada ao recarregar dados. CMS com aviso de saída e fechamento sem salvar. Teste browser de salvar/publicar e retenção de draft; imagens novas seguem bloqueadas.

- CI 47195975607: checks, provider-readonly e browser passaram; 8 públicos + 22 cliente/gestão de assinaturas + 14 admin3 (inclui edição, salvar/publicar simulados e retenção de rascunho) e sem JS. Capturas 320,390,768,1024,1440,1920 inspecionadas; indicadores compactados em mobile e ações de foto agrupadas após revisão. Nova coleta antes/depois do admin usa base V5 e reducedMotion para capturas sem transição.
- Readback real: versão=1, published_version=1, 8+8 trabalhos, 1 revisão, zero usuários QA, sem SELECT autenticado direto ou EXECUTE anônimo de gravação. Advisor INFO para duas tabelas privadas sem políticas (acesso direto negado), WARN para RPCs SECURITY DEFINER expostas com grants explícitos e require_admin. Revisão integral de segurança e Auth real pendentes.

### Gate V6 — evidências finais
- CI 47196746204: browser, checks e provider-readonly aprovados após acabamento final. 44 cenários em Chromium com backend simulado + teste sem JS. Artefato 15769802943: 30 capturas (12 públicas, 6 visão geral V5, 6 visão geral V6, 6 portfólio V6); inspeção dos seis tamanhos, fontes fallback e reduced motion. Não é QA autenticado real nem comparação de performance de campo.
- 13 suítes SQL executadas sem erro (10 anteriores + bootstrap/revisões/metadados CMS); teste de revisões inicialmente falhou na cópia versionada por END IF indevido, corrigido e reexecutado; migração 20261203203325 endurece tipos e campos permitidos, aplicada depois de ensaio com rollback. Três suítes CMS reexecutadas após migração. Readback: publicação v1, oito trabalhos, zero usuários QA, anon admin/save=false.
- API real via CI: catálogo público CMS HTTP 200, admin CMS HTTP 401; serviços/planos HTTP 200, endpoints privados HTTP 401. Auth phone=false. DNS local indisponível; prova HTTP pelo runner.
- Entrega parcial: fotos novas não habilitadas (necessita armazenamento dedicado e decodificação/validação confiável no servidor com QA autenticado); troca de foto apenas entre oito assets aprovados. Sem alteração de bucket HAUS. Preservação de regras e serviços existentes; não habilitar novos preços, horários, OTP, cobrança ou uploads não homologados.

## Color Showcase & Motion 7.0
- Base V6 c4d285c; publicação/CI anteriores confirmados. Documento 5 páginas, sem imagens A/B/C incorporadas nem catálogo real; não semear cores fictícias. Página dedicada cores.html, CTA hero/serviços/portfólio, catálogo real, filtros por família/acabamento/efeito/marca/coleção, destaque, detalhes, seleção de referência no WhatsApp e vínculo opcional com portfólio.
- Migrações 20261203211648 e 20261203212421 aplicadas após rollback aprovado. Duas tabelas privadas RLS, drafts separados de published, controle otimista, validação de campos e imagens obrigatórias, entrega de imagens somente admin ou referências publicadas, deduplicação e limites (400 imagens/200 cores); sem uso de bucket HAUS. Edge function luence-color7-image ACTIVE v1, JWT obrigatório, verificação de admin, decoder JPEG pinado e reencode server-side; frontend reduz resolução. Pipeline também aceita upload no CMS6, sem remover acervo/revisões existentes. Originais devem ser mantidos externamente. Upload real autenticado ainda não homologado.
- Motion: curvas ambientes lentas, entradas discretas, pausa persistente, reduced motion, conteúdo sempre visível. Pagamentos e regras de agenda preservados. CI: regressão anterior + 6 larguras color7, mock de editor/decodificação local e screenshots; API real anônima separada. Catálogo permanece vazio até cadastro/publicação reais; imagens sintéticas QA jamais são semeadas.

- CI 47206818923: 18/18 checks/decoder, API real 200 public/401 admin/401 upload anon; site público 8/8 + color7 6/6 + pausa persistente + 22 cenários portal. Admin falhou em img.decode() antes de completar carregamento lazy; teste aguarda naturalWidth. Estado vazio aprimorado com CTA e filtros ocultos sem dados.

### Gate V7 — evidências finais
- CI 47207187741: checks, provider-readonly e browser aprovados. 18/18 testes de estrutura/decoder; 50 cenários responsivos (8 site, 6 cores, 22 portal cliente/admin, 14 admin3) + sem JS e pausa de movimento. Nos seis tamanhos selecionados o admin também testa upload mock das duas imagens, publicação, ocultação e upload de portfólio. A falha inicial de decode lazy foi corrigida aguardando naturalWidth. Capturas: 54 arquivos no artefato 15775921509; inspeção das seis larguras do catálogo, editor e comparação do hero. Fixtures exclusivamente de teste, fontes fallback, sem medição de campo.
- SQL real: color7_catalog e color7_portfolio_images reexecutados após migração; cms6_revisions e cms6_strict_metadata também passaram. 0 cores, 0 imagens e 0 usuários QA no banco; anon_write=false, authenticated_direct_upload=false, service_upload=true. Advisor INFO para duas tabelas privadas e WARN para RPCs privilegiadas; sem afirmar homologação integral de segurança.
- API real: luence_color7_public HTTP 200, luence_color7_admin HTTP 401, luence-color7-image upload anônimo HTTP 401. Edge function ACTIVE v1, decoder exercitado localmente; upload autenticado de ponta a ponta não homologado devido a DNS local e ausência de credenciais QA seguras. Nenhuma extensão compartilhada adicionada.
- Catálogo inicia vazio por ausência de lista de esmaltes e fotos A/B/C no DOCX. Sem estoque ou disponibilidade fictícia; original deve ser mantido externamente; até 400 imagens normalizadas compartilhadas entre cores/portfólio e 200 cores. Upload individual implementado; batch, retenção/limpeza de arquivos não referenciados, favoritos persistentes e medição de performance real pendentes. Imagens já baixadas/capturadas não podem ser revogadas do dispositivo do visitante. Seleção de cor é referência no WhatsApp, não reserva de estoque nem vínculo persistente na agenda. Pagamentos apenas presenciais.
- Links: cores.html, admin3.html#site/colors. Preservar admin3.html, rotas anteriores, contratos, agenda, caixa, autenticação e dados HAUS/GNG. Deploy final deve ser verificado separadamente do CI.

## Always-on Motion & Dark Theme V8
- Base V7 00f3068; Pages 47208015743 and CI 47208017673 approved. Root cause: prior motion gated by persisted pause preference and reduced-motion conditions, low-opacity cropped contours. Removed control and gating; shared CSS-native SVG ribbons, arcs, luminous points, glow and image frame, infinite transform loops. Reduced-motion OS preference uses smaller, slower excursions, no entrance motion; no user-facing motion switch. Public theme persists across index/cores, default light, no image filters or admin schema changes. Cores and CMS preserved. Tests compare computed transforms across elapsed time, both themes and six widths; screenshot evidence and regression pending CI.

- CI 47210219759 aprovado integralmente: 56 cenários responsivos (8 site, 6 cores, 6 motion/theme, 22 portal/admin, 14 admin3), mais dois cenários sem JS. Capturas reais iniciais inspecionadas em 390 e 1440 px: linhas visíveis em ambos os temas, fotografias preservadas; uma captura escura do hero foi feita durante retorno de rolagem, corrigido no teste com scroll instantâneo e verificação do enquadramento. Ajuste de contraste dos inputs focados e screenshots de catálogo preenchido no dark na revisão c11b2e0. Banco real: 8 trabalhos, 3 serviços, 0 cores; gravação anônima bloqueada. Nenhuma migração necessária.

### V8.1 — correção localizada do monograma
- Asset original `luence-space-symbol.png` inspecionado e apresenta blocos/resíduos. Novo `luence-hero-monogram.svg` recorta o monograma da logo oficial limpa `luence-footer-logo-clean.png` (150 × 150, transparente), sem redesenhar a marca. Mesmo asset nos dois temas; removidos filtros de contraste/saturação/sombra da imagem. Cache CSS atualizado. Teste de regressão verifica imagem decodificada, dimensões, ausência de filtros e captura do selo nas seis larguras e dois temas.

## Color Atelier V9 — revisão incremental
- Base b3d8a9f; Pages e QA da logo aprovados. 31 originais recuperados; 12 códigos D&Z e 39 posições de frascos (não 51 SKUs) importados como 51 candidatos privados, 46 provisórios/5 bloqueados; segunda importação 0. Nenhuma imagem comercial autorizada nem par completo comprovado. Manifesto e auditoria em docs/COLOR9_INVENTORY_AUDIT.md e docs/color9-inventory.json.
- Migrações 20261203224619 e 20261203224741: revisão privada RLS, importação transacional idempotente, confirmação administrativa por versão, duas imagens distintas e chave de identidade única; código público por versão publicada. UI revisão, fontes, filtros sem foto/revisão e importação JSON com prévia. Público: código pesquisável, paginação local 12, chips, comparação até 3 e favoritos locais (não sincronizados por conta). Testes atualizados. Não alterar serviços, pagamentos ou Auth. QA e deploy pendentes.

- P1 serviço: renderização de cards pelo ID estável do catálogo ativo, títulos/preços/duração atualizados, novos IDs renderizados e desativados removidos; erro não mantém preço promocional estático. Seleção persistida na URL; cor em validação bloqueia envio até confirmação ou remoção. Reduced motion usa alternativa estática conforme V9; normal continua ativo. QA pendente.

- CI 47221410286: checks/provider/browser aprovados antes da revisão de serviços. CI 47221681951: checks/provider e 8 larguras públicas aprovados; falha de teste em texto da tonalidade agora inclui 001. Corrigida asserção para verificar código; WhatsApp inclui código e URL estável. Reexecução pendente.
