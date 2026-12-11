# Trickshot Arena

Jogo de combate 1v1 estilo **Tsunami / Arena Shooter** no Roblox, focado em **espetáculo visual e sonoro no cliente**, movimentação aérea fluida, ricochetes estilosos e progressão viciante por tiers.

---

## Principais Recursos

### 4 Armas Únicas
1. **[1] Pulse Railgun** — Rifle de precisão com raio neon de alta velocidade, zoom ADS (botão direito) e múltiplos ricochetes.
2. **[2] Scatter Cannon** — Escopeta energética de curto alcance com rajada de projéteis e forte impacto.
3. **[3] Plasma Disc** — Lança um disco de plasma giratório que quica nas paredes da arena e explode ao atingir o alvo.
4. **[4] Cyber Katana** — Lâmina corpo a corpo ultrarrápida com corte neon e alto dano de finalização.

### Ricochetes & Trickshots
- **Bankshot:** Acerte oponente ou cristais após ricochetear em paredes/obstáculos para multiplicar pontos (`BANKSHOT x2!`).
- **360° Spin:** O cliente rastreia a rotação da câmera nos últimos `0.75s` para detectar giros completos antes do disparo (`360° SPIN!`).
- **Airborne:** Eliminações ou acertos no ar concedem bônus de estilo (`AIRBORNE!`).
- **Headshot:** Acerto crítico na cabeça com hitmarker dourado/vermelho, dano flutuante em 3D e áudio dedicado (`HEADSHOT!`).

### Progressão de 7 Tiers (Estilo Tsunami)
- Sequências de eliminações e trickshots aumentam sua **Streak** e evoluem seu **Tier** (7 níveis progressivos, com banners animados no topo da tela, badge no HUD e multiplicadores de pontuação).
- **Killfeed / Style Feed** animado no canto superior direito exibindo eliminações, tags de estilo, quebras de cristal, Tier-Ups e vencedor da partida.

### Arena, Cristais Bônus & Iluminação
- **Cristais Bônus:** Alvos espalhados pela arena que se estilhaçam com partículas e anéis de choque ao serem atingidos, rendendo pontos extras e mantendo o ritmo frenético.
- **Jump Pads:** Plataformas de impulso com anel de choque ciano e trilha ascendente para ganhar altura instantânea.
- **Iluminação & Arena:** Ambiente estilizado com iluminação neon/futurista (`Iluminacao`) e layout vertical propício para ricochetes e duelos aéreos (`ArenaBuilder`).

### Movimentação Avançada
- **Double Jump:** Pule uma segunda vez no ar (`Espaço`) com anel de energia nos pés.
- **Air Dash:** Impulso direcional rápido (`LeftShift` ou `E`) com recarga de `1.6s`, indicador no HUD e FOV punch.

---

## Controles

| Tecla / Ação | Função |
|---|---|
| `W A S D` | Movimentação |
| `Espaço` (no chão / no ar) | Pular / **Double Jump** |
| `LeftShift` ou `E` | **Air Dash** (cooldown de 1.6s) |
| `Botão Esquerdo do Mouse` | Disparar / Atacar com a arma equipada |
| `Botão Direito do Mouse` (segurar) | Mira ADS (Zoom) na **Pulse Railgun** |
| `1` `2` `3` `4` (ou clicar no hotbar) | Trocar de arma |

---

## Como Executar no Roblox Studio

1. Abra um **Place vazio** no Roblox Studio.
2. Abra a **Command Bar** (*View > Command Bar*), cole o conteúdo de `InstallInStudio.lua` e execute-o para criar automaticamente todos os `Remotes`, `Modules` (`MatchConfig`, `WeaponConfig`) e a estrutura inicial.
3. Posicione os scripts do projeto nas pastas corretas:
   - **`ServerScriptService`** (Scripts de servidor):
     - `Iluminacao` (`Script`)
     - `ArenaBuilder` (`Script`)
     - `MatchService` (`Script`)
     - `CombatService` (`Script`)
   - **`StarterPlayer > StarterPlayerScripts`** (`LocalScripts` do cliente):
     - `LobbyClient` (`LocalScript` — de `src/StarterPlayer/StarterPlayerScripts/LobbyClient.client.lua`)
     - `CombatClient` (`LocalScript` — de `src/StarterPlayer/StarterPlayerScripts/CombatClient.client.lua`)
   - **`ReplicatedStorage > Modules`** (`ModuleScripts`):
     - `MatchConfig`
     - `WeaponConfig`
4. Pressione **Play** (ou use *Test > Local Server* com 2 jogadores para testar a fila 1v1 e o combate completo).

