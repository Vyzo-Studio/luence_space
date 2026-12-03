# Color Atelier V9.1 — continuidade

## Lote 01 — 03/12/2026 (BRT)
- Repositório Vyzo-Studio/luence_space; branch feat/luence-color9; base verificada 3f553d68ac9e44e0379d6127f39644eef569fb2a; main e branch iguais antes deste lote.
- Documentos V9.0 (6 páginas, biblioteca) e V9.1 (3 páginas, anexo) lidos integralmente.
- Supabase existente conferido por config.js; backend compartilhado HAUS/Luence. Nenhuma migração ou alteração persistente de banco neste lote.
- Migrações 20261203224619 e 20261203224741 presentes no histórico do banco. Drive relistado: 31 nomes e tamanhos correspondem ao manifesto, sem extras/faltantes. Isso não constitui nova inspeção visual.
- Leitura real: 51 entradas e revisões, 46 provisórias e 5 bloqueadas; 0 ativos de imagem, 0 versões confirmadas, 0 publicadas. Os 51 registros não são 51 SKUs confirmados. Manifesto sincronizado sem IDs privados.
- SQL reexecutado com rollback: luence_color9_identity_import.sql, luence_color9_inventory_review.sql (retry/deduplicação, publicação bloqueada sem revisão, reconfirmação de versão, autorização), luence_color7_catalog.sql (ciclo e acesso), luence_color7_portfolio_images.sql. Todos retornaram marcador de sucesso. Fixtures SQL não equivalem a upload real autenticado.
- CI da base: Membership QA 47223017820 (checks/browser/provider-readonly), Pages build/deploy 47223017236 aprovados no SHA base. Tentativa de abrir Pages direto falhou por acesso da ferramenta; sem verificação visual de produção. Ambiente local sem DNS GitHub.
- Implementação deste lote: color7-public.js — recuperação de falha de imagem no detalhe/comparação, sem botão aninhado no cartão; pesquisa restrita a metadados visíveis (não UUID de ativos); aviso de variação de tonalidade; retorno de foco ao sair de comparação com botão desabilitado. tests/color7-browser.cjs — fixture de falha de imagem seguida de retry, busca por UUID interno não deve retornar item. Testes novos ainda aguardam CI. Não integrar à main sem gate.

## Próximo passo exato
1. Consultar Actions do HEAD desta branch; conferir checks e browser com regressões novas. Se falhar, corrigir e repetir; somente integrar após aprovação. Verificar Pages após integração.
2. Resolver pares reais de fotos com evidência do frasco individual, código/linha e autorização comercial. D&Z 001–012 são cartela, não estoque; DAFU, Real Love e ZEM ainda sem correspondência segura. Usar manifesto existente, não duplicar import. Publicar somente confirmados; nenhum par liberado neste lote.
3. Auditar favoritos persistentes por conta, persistência de referência de cor no registro de reserva (hoje URL/WhatsApp), CRM/admin e políticas de acesso. Testar em rollback/fixtures antes de qualquer alteração produtiva. Verificar CMS de serviços/identidade, portfólio e financeiro conforme V9, sem reescrever módulos já existentes.
4. Pendente: upload autenticado real, readback público de fotos, capturas e inspeção visual em produção, métricas, regressões reservas/créditos/financeiro. Sem ativar WhatsApp OTP, sem mudanças em HAUS/GNG, sem pagamentos online.

## Lote 02 — persistência de tonalidade no agendamento (backend)
- Migração 20261203231719_luence_color9_booking_references aplicada; tabela privada RLS, RPCs guest/member, snapshot imutável, leitura pelo histórico do membro/admin. Reuso do núcleo de reservas, preços, créditos e pagamento presencial. Pré-teste DDL em rollback e teste após aplicação: aprovados.
- Lote 01: CI 47224942010 aprovado; main integrada por fast-forward no SHA 83855d58baad5a667645c6b64f4d1c1b02631a52. Interface ainda não ligada às novas RPCs. Próximo passo: script.js, membership.js/html, color7-public.js/cores.html, admin3.js, mocks e CI. Nenhuma cor de produção criada.

## Lote 03 — integração de referência na interface
- Guest envia p_color_id à nova RPC apenas quando selecionada; fluxo sem cor preservado. Catálogo oferece link de agendamento pela conta. Portal membro lista cores públicas, preserva referência da URL, não substitui automaticamente referência indisponível, usa nova RPC apenas com cor, exibe snapshot no histórico e WhatsApp. Agenda admin exibe e pesquisa título/código/marca. Cache bust dos scripts públicos, portal e admin.
- Fixtures atualizadas para verificar o ID enviado por guest e membro; CI ainda precisa confirmar. Próximo passo: verificar Actions deste HEAD, corrigir falhas se houver e integrar main somente com gate verde; executar regressões SQL de créditos/financeiro/intervalos e conferir build/deploy Pages. Resolver imagens com evidência e autorização; favoritos por conta e auditoria CMS seguem pendentes.

- Regressões SQL de reserva, financeiro e ciclo de contratos executadas em rollback sem erro; integridade de intervalos retornou `interval regression checks passed`. Tabela de referências com 0 linhas após testes. Lote 01 confirmado na main: QA 47225755475 e Pages 47225753019 aprovados. Lote 02 QA 47225933872 aprovado. Lote 03 QA 47226396842: checks falhou por expectativa estática de versão do script; corrigido neste commit mantendo versão idêntica nos três HTMLs e acrescentando teste de RPC. Browser da primeira execução ainda em andamento no momento desta gravação. Gate do novo HEAD obrigatório antes de integrar.

## Lote 04A — recuperação das referências visuais e integração anterior
- CI 47226585381 aprovado; main avançada para ef6e84e0753031437215b8a5977688562bedf16d; Pages 47227100310 aprovado. Banco conferido: 51 rascunhos, 0 ativos de catálogo, 0 tonalidades publicadas. Link Cores existe no HTML, mas menu principal fica recolhido no mobile; inspeção direta do domínio falhou pela ferramenta.
- Três fotografias originais da pasta fornecida, inspecionadas visualmente, foram incluídas como material editorial de referência do mesmo mostruário físico, sem recoloração ou associação a SKU: WhatsApp Image 2026-12-03 at 19.18.23.jpeg, foto_00003.png e foto_00020.png. Não constituem pares individuais embalagem/unha, estoque ou publicação de rascunho. Não publicar identidades não confirmadas. Próximo passo: ligar imagens ao HTML, acesso fixo Cores e testar rota via menu, sem depender de catálogo preenchido.

## Lote 04B — acesso Cores e galeria editorial
- Novo acesso Cores sempre visível no cabeçalho mobile, destaque no menu desktop, seção identificável na home com link e foto, link na área da cliente e atalho no painel legado. Página Cores com 3 fotos reais do mesmo mostruário, separadas do catálogo individual; sem publicar rascunhos nem afirmar estoque. CSS responsivo sem recoloração.
- Regressão browser ampliada: acesso direto em 320/390/768/1024/1440/1920, navegação pelo link, carga das 3 fotos, ausência de overflow, amostras visíveis quando catálogo vazio. Próximo passo: verificar CI deste HEAD, integrar main somente após aprovação e conferir Pages. Depois resolver pares individuais e demais pendências V9.

## Lote 04C — verificação de produção
- Workflow separado de leitura, executado na main após publicação de Pages. Verifica HTML HTTP 200 e marcadores da nova aba, clique real no desktop/mobile, resposta RPC pública sem mocks e decodificação das três imagens em seis larguras. Gera capturas `qa-production`. Ainda não executado neste checkpoint; nenhuma autenticação, reserva ou alteração de dados é feita pelo teste.

## Lote 05 — exposição individual das cores (V9.4)
- QA 47227743562 aprovado no SHA 4b50f4f4b379e3b908596c637638aa5de86bf14a; main avançada a esse SHA antes deste lote. Usuário relata falta de exposição individual, e não apenas falta de link/galeria geral.
- Cartela original D&Z Atração recuperada e inspecionada visualmente: 001–012, dois swatches por código. Nova seção estática com 12 cartões por código e 20 recortes do leque físico (A01–A20, IDs de referência editorial, não SKUs). Recortes SVG inline do arquivo original, sem recoloração. Nomes descritivos e filtros por família/coleção/busca. Links WhatsApp por referência e links para fonte original. Nenhum rascunho publicado como estoque, nenhum frasco atribuído por suposição. Podem existir duplicidades entre cartela e leque. Catálogo confirmado/RPC preservado separadamente.
- Testes de browser e produção ampliados: 32 cartões, 12 códigos, filtro 004, link WhatsApp e reset. Próximo passo: CI e deploy main; verificação pública de conteúdo; continuar correspondência real frasco/amostra e permissões. Sem alteração do Supabase neste lote.

- Lote 05B: recortes agora delimitados explicitamente com clipPath para evitar exposição de amostras vizinhas na área de letterbox; links do menu desktop/mobile chegam diretamente à vitrine. Testes verificam 32 regiões de recorte e decodificam as fontes fotográficas reais. Pages do lote 04 confirmado em 47228378312; versão 05 ainda exige CI/deploy. Acesso direto local ao domínio falhou por DNS. 

- Lote 05C: inspeção visual dos 32 recortes a partir das fotografias originais concluída. Verificações de HTML (32 IDs únicos, códigos, links, recortes delimitados) aprovadas. CI 47228782688 detectou erro de aspas no novo teste, não no site; corrigido e sintaxe dos dois scripts de teste e JS público validada. Novo CI necessário.

## V9.5 — Parte 03 / lote 06A — correção da vitrine
- Main recuperada em 446a46c2a6960351f0ced69000f2cd9329d766a2; feat/luence-color9 em 99e64de023ac2911435a0bf2366290fa16a2a22d, dois commits apenas de recortes e testes, superados pela instrução V9.5. Nova branch fix/luence-color9-5 baseada na main, sem reset.
- Banco lido diretamente: 51 entradas, 51 revisões, 0 ativos, 0 tonalidades públicas, 0 referências de reserva. Sem mutação SQL. CI anterior Membership QA 47229211190 sucesso; Color9 production verification 47229207670 falha.
- Em 5b71610e41e93ca5efd3acde95de630f3771013b: removidas 32 referências estáticas e três fotos de galeria; home usa foto editorial preexistente do acervo (não produto). Catálogo RPC único, estado vazio honesto, redirecionamento de âncoras antigas, par de ativos distintos, contain 4:5, cache bust 9.5. Testes browser/live substituem expectativa antiga por pares, ausência de recortes e estado vazio. Sintaxe JS validada por compilação; CI/browser ainda não confirmados.
- Próximo passo: verificar CI da branch, integrar somente se verde; confirmar Pages e QA live. Remover cópias públicas de evidências após verificar referências. Pesquisar pares exatos, comprovar direitos e elegibilidade, manter rascunhos bloqueados até evidências. Nenhuma publicação de cor neste lote.

## V9.5 — lote 06B — pesquisa e retirada de evidências públicas
- Drive relistado: 31 arquivos (27 PNG, quatro JPEG), nomes/tamanhos coincidem 100% com manifesto, originais preservados; sem nova inspeção visual de todos os arquivos.
- Manifesto atualizado em 2eaaac935defb6350f440136c942f55f699c0f5c: consultas por 20 códigos candidatos (D&Z 001–012, Real Love 01/02/03, Bella Rosa 037/023, DAFU 14/19/23), pistas de fabricantes/fornecedores e lacunas por posição para demais 31 registros. D&Z anúncio unitário confirma os códigos da coleção, não posse dos frascos nem licença. Real Love/DAFU/Bella Rosa têm variantes e numeração reaproveitada. Nenhum par validado, zero imagens licenciadas e zero publicação; não usar imagens sem autorização.
- Removidos de branch os quatro arquivos de evidência de assets/color9 e o filtro estático color9-references.js (HEAD f7ccdde3bcaae3b260a46b4b5787b9acbc49c139), preservados no histórico recuperável e Drive. Não alterados dados de reserva/serviços/financeiro ou banco. Nenhuma afirmação de remoção retroativa do histórico Git.
- Próximo passo: PR para main, CI QA; resolver falhas verificadas; integrar por fast-forward apenas após gate verde, executar QA live. Obter fotos de rótulos individuais (posição descrita no manifesto) e autorização documentada do titular para par exato. Manter rascunhos privados.
