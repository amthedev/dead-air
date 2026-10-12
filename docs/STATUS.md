# STATUS — DEAD AIR

_Atualize este arquivo ao fim de cada bloco de trabalho. Uma sessão nova deve conseguir continuar só a partir dele._

## Fase atual

**Fase 0 — Pré-produção: CONCLUÍDA.** Parado no **Portão A**, esperando as decisões do Allan.

## Próxima tarefa

1. Receber as respostas do Allan no Portão A:
   - (a) voz da Mara;
   - (b) nome do jogo;
   - (c) LFS;
   - (d) créditos que expiram em 11/11;
   - (e) downloads da Fase 1.
2. Registrar as respostas em "Decisões".
3. Começar a **Fase 1** (protótipo greybox), nesta ordem:
   1. Instalar o GUT 9.6.1 e configurar o comando de testes headless.
   2. Spike do Dialogue Manager 3.10.4 (meia sessão). Se falhar, usar o grafo próprio em JSON (veja `TECH_DESIGN.md` §9).
   3. `scripts/sim/`: `MissionClock`, `PowerGrid`, `SignalGraph`, `Condition`, `EventScheduler` e os dados de `data/missions/m01/`, com testes.
   4. `MaraAgent`, `RouteModel` e `OutcomeResolver`, com testes de cenário para cada rota, para a armadilha e para o tempo esgotado.
   5. Greybox da estação (5 salas), jogador em primeira pessoa e modo de foco nos consoles.
   6. Telas no mundo: câmeras (sets da cidade em greybox), mapa, Quadro de Sinais, painel de energia e rádio com legendas.
   7. Robô no túnel de serviço.
   8. Save/load, pausa, configurações mínimas, i18n PT-BR/EN.
   9. Instruções para o Allan jogar e Portão B.

## Feito

### 12/10/2026 — Fase 0 (pré-produção)

**Documentos**
- `docs/TECH_DESIGN.md`. Arquitetura completa:
  - simulação pura em `scripts/sim/` e intenções (padrão Command);
  - autoloads e save/load em JSON versionado;
  - Causalidade de Sinal: fatos, sinais, dependências, conflitos, grafo de eventos e resolução de desfecho;
  - energia e relógio; câmeras (sets 3D em SubViewport, gravações como linhas do tempo); mapa, rádio e diálogo, robô;
  - idiomas, configurações e entrada;
  - desempenho e plugins.
- `docs/MISSION_01.md`. "A Ponte Norte":
  - verdade do mundo, mapa, 3 câmeras e 13 sinais;
  - 3 rotas viáveis (passarela, túnel, rota longa) e 1 armadilha (pista);
  - tabela de energia, linha do tempo até o Eco (04:12), Mara com paciência e confiança;
  - argumentos por evidência, 4 desfechos e 23 falas de Mara em rascunho.
- `docs/ART_BIBLE.md`:
  - paleta, regras de luz (com os valores testados) e materiais;
  - pós-processamento e tratamento dos feeds de câmera;
  - tipografia, prefixo fixo do Meshy (versão longa e curta), polycount por categoria e correções de importação.
- `docs/ASSET_LIST.md`:
  - P1 do vertical slice com 24 assets (704 créditos + ~105 de reserva) e P2 com 507 créditos;
  - o que é feito no Godot;
  - orçamento por mês e estimativa de disco e LFS.
- `docs/CREDITS.md`: criado.

**Teste de estilo (57 créditos)**
- Console de rádio: conceito `nano-banana-pro` (9) → image-to-3d 4k (30).
  - 35.791 tris, 1,29 × 1,20 × 0,84 m.
  - Promovido para `assets/models/station/radio_console.glb`.
- Microfone: conceito `nano-banana` (3) → `meshy-t2` com textura (15).
  - 3.933 tris, 30 cm.
  - Promovido para `assets/models/props/desk_microphone.glb`.
- Cena `dev/style_test/style_test.tscn`, que monta tudo por script: sala greybox, luz proposta, CRTs com shader, pós-processamento da estação e tratamento de feed de câmera.
  - Enquadramentos: `--shot=operador|detalhe|sala|feed|frente`.
- Capturas em `docs/screens/`: `estilo_*.png`, `modelo_*.png` e `conceito_*.png`.

**Ferramentas**
- `data/asset_fixes.json` + `MeshFixes.apply_material_fixes()`: corrigem metallic, roughness e normal_scale por arquivo na importação. O Meshy exagera o metallic na tinta e o normal map deixa chapas com aspecto amassado.

**Pesquisa** (com subagentes)
- **Versões compatíveis com Godot 4.6:** GUT 9.6.1 e Dialogue Manager 3.10.4. A 9.7.x e a DM 3.10.5/4.x exigem o Godot 4.7.
- **GodotSteam:** 4.18.x, agora hospedado no Codeberg.
- **Nome "DEAD AIR":** muito ocupado na Steam. Existe um "Dead Air" (2025) de terror com operador de rádio e "Interference: Dead Air" (2023), com o loop quase igual ao nosso. Alternativas livres:
  - Carrier Wave
  - Carrier Silence
  - Relay 49
  - Last Relay
  - The Silence Relay
- **LFS do GitHub (grátis):** 10 GiB de armazenamento e 10 GiB/mês de banda.

### 11/10/2026 — Preparação do ambiente (sessão de setup)

- Godot 4.6.2, `$GODOT`, git + LFS e repositório privado https://github.com/amthedev/dead-air.
- Pipeline do Meshy (`tools/meshy/meshy.py`, ledger, reserva, documentação offline, biblioteca de animações).
- `dev/capture.tscn` para capturar cenas e modelos.
- Importação que gera as normais que faltam.

## Em andamento

Nada. Esperando o Portão A.

## Decisões

| Data | Decisão | Por quê |
|---|---|---|
| 11/10/2026 | Godot 4.6 em vez de Unreal 5 | A IA edita tudo em texto e testa sozinha; o Unreal não cabe no disco nem na RAM. |
| 11/10/2026 | Estilo realista sombrio | Escolha do Allan. |
| 11/10/2026 | Sem o MCP do Meshy; geração só pelo `meshy.py` | Ledger, reserva e download antes da retenção de 3 dias. |
| 12/10/2026 | Simulação pura (`RefCounted`) + intenções; os nós só leem e enviam | Testes headless, determinismo, save sem estado escondido, reprodução de bugs. |
| 12/10/2026 | Conteúdo de missão em JSON (não `.tres`) | Diff legível, fácil de escrever e validar por testes. |
| 12/10/2026 | Dialogue Manager 3.10.4 atrás do `DialogueBridge` (plano B: JSON próprio) | Roteiro em texto, IDs estáticos para tradução e voz, funciona sem o balão; a regra continua na simulação. |
| 12/10/2026 | Feeds de câmera são sets 3D em SubViewport, não vídeo; gravação = set + linha do tempo | Estados vindos da simulação (feed congelado, chuva, postes), custo baixo e consistência. |
| 12/10/2026 | Relógio em tempo real comprimido (1 s = 2 s de jogo), com saltos nas ações demoradas | Dá pressão sem cronômetro frenético; a investigação custa tempo de verdade. |
| 12/10/2026 | Mara tem paciência própria e só aceita argumentos com as evidências descobertas | O pilar "Decidir": a pressão vem da personagem e as provas viram argumentos. |
| 12/10/2026 | Estação, ponte e túnel modulares no Godot; o Meshy só faz objetos, equipamentos e personagens | O Meshy é fraco em arquitetura; o kit modular repete materiais sem emenda. |
| 12/10/2026 | Prefixo longo do Meshy só para eletrônicos; curto para o resto | No teste, o prefixo longo pôs VU meters e uma CRT no microfone. |

## Problemas abertos

- **Export templates do Godot** não instalados (~1 GB). Instalar na fase de build.
- **Painel do console:** de perto, ainda tem um leve aspecto de chapa amassada (normal map do Meshy), mesmo com `normal_scale` 0.45. Aceitável a mais de 60 cm. Se incomodar, `retexture` custa 10 créditos.
- **Concreto:** o da cena de teste é procedural (provisório). Na Fase 3 entram texturas CC0 do ambientCG, com registro em `CREDITS.md`.
- **LFS duplicado:** o Godot extrai as texturas embutidas no GLB ao importar, então o espaço no LFS dobra. Aceito, porque é o que permite compressão de VRAM. Monitorar a cota.
- **Steam Deck:** a meta de desempenho precisa ser medida num Deck de verdade. Perguntar ao Allan se ele tem um ou se vamos usar Linux como aproximação.

## Créditos do Meshy

- **Saldo:** 1038. Renova em 11/11/2026, quando os créditos mensais **expiram**.
- **Gasto total:** 62.
  - Fase 0: 57 (console 39 + microfone 18).
  - Teste do pipeline: 5.
