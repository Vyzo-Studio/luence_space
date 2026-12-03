# Color Showcase & Motion Experience 7.0
Base V6 c4d285ce5bbca60841c6e886d333af0ca059c12b. Página pública cores.html; painel canônico admin3.html#site/colors. PT-BR; pagamento presencial.

| Escopo | Status |
|---|---|
| Hero, motion ambiente, pausa e reduced motion | Implementado/testado |
| CTAs e menu Cores | Implementado/testado |
| Catálogo, pesquisa, família, acabamento, efeito, marca, coleção, ordenação | Implementado/testado |
| Embalagem + referência na unha, detalhe, destaque | Implementado/testado com fixtures |
| Seleção de cor → agendamento/WhatsApp | Implementado/testado; sem estoque reservado |
| Admin cadastro, edição, ordem, duplicação, ocultar/arquivar, publicar | Implementado; testes browser dos fluxos principais |
| Vínculo opcional com portfólio | Implementado/testado |
| Upload de fotos de cores/portfólio | Pipeline real implantado; codec testado, SQL validado, upload anônimo negado, E2E autenticado pendente |
| Dados reais do catálogo | Pendente do cadastro da Luence; sem seed fictício |
| Estoque e disponibilidade em tempo real | Não habilitado; sem fonte de estoque |
| Favoritos persistentes, batch, limpeza segura de ativos | Pendente |
| QA | CI 47207187741 aprovado: 18 checks/decoder, 50 browser responsivos + 2 adicionais, 4 suítes SQL reexecutadas |
| Capturas | Artefato 15775921509, 54 arquivos, fixtures |
| Deploy | Verificar Pages após integração à main |

Migrações 20261203211648_luence_color7_catalog e 20261203212421_luence_color7_portfolio_images. Edge Function luence-color7-image v1, ACTIVE, verify_jwt=true. Sem alteração de HAUS/GNG ou Auth compartilhado. Não declarar upload real autenticado homologado.

Evidência: https://github.com/Vyzo-Studio/luence_space/actions/runs/47207187741
Capturas: https://github.com/Vyzo-Studio/luence_space/actions/runs/47207187741/artifacts/15775921509
