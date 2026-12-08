# Limiar 2

**Survival Horror Isométrico Investigativo** desenvolvido em **Godot `4.4.1-stable`** (`GL Compatibility`, `640×360` pixel-perfect, Web single-threaded).

🌐 **Versão Web (GitHub Pages):** https://oliveira846.github.io/limiar2/

---

## Premissa & Vertical Slice

Você joga como **Miriam**, restauradora de áudio forense que retorna à cidade abandonada de **Santa Áurea** após receber uma fita cassete contendo a voz de uma irmã que ela não se lembra de ter tido.

O **Vertical Slice** se passa na **Recepção do Sanatório & Hotel Santa Áurea**:
- Explore o saguão sob penumbra com lanterna direcional e luminária de tungstênio;
- Recupere e reproduza a **Fita #01 ("Voz de Clara")** sobre o balcão da recepção;
- Gerencie suprimentos escassos no **inventário em grade `6×4`**;
- Sobreviva ao **Eco da Triagem** usando a **mira cadenciada** (paciência e posicionamento superam disparos em pânico);
- Localize a **Chave da Ala Oeste** no arquivo dos fundos e destranque a saída.

---

## Os Cinco Pilares

- **Eastward:** Pixel art densa em `640×360` (`Nearest`), sombras frias em azul-ardósia e luz quente de tungstênio.
- **Resident Evil:** Escassez de munição, portas trancadas com chaves temáticas e gerenciamento tático de recursos.
- **The Last of Us:** Movimentação com peso corporal, postura lenta de mira, recuo palpável e punição a tiros apressados.
- **Signalis:** Interface diegética fria em grade, monitor cardíaco ECG e horror psicológico industrial/clínico.
- **Enigma do Medo:** Exploração investigativa guiada pela lanterna e escuta ativa de fitas magnéticas.

---

## Controles

| Tecla / Botão | Ação |
| :--- | :--- |
| `W A S D` / `Setas` | Mover Miriam (com inércia e peso) |
| `RMB` / `Shift` | Mirar (converge o foco até **Foco Crítico**) |
| `LMB` / `Espaço` | Disparar Revólver `.38` |
| `F` | Ligar / Desligar Lanterna Forense |
| `E` | Interagir (fitas, armários, mesa, porta) |
| `Tab` / `I` | Abrir / Fechar Inventário em Grade `6×4` |
| `R` | Recarregar tambor `.38` (em jogo) / Girar item (no inventário) |
| `Esc` | Pausar / Fechar inventário |

---

## Fluxo de Desenvolvimento (`preview/` antes de `src/`)

Este projeto segue governança rígida definida em [`AGENTS.md`](AGENTS.md) e [`docs/contexto.md`](docs/contexto.md):
1. Toda nova mecânica, UI ou direção de arte nasce em [`preview/`](preview/README.md) (`vertical_slice_spec.md` + protótipo visual `640×360`).
2. Um **Avaliador Independente** audita contra a rubrica objetiva — promoção para `src/` exige nota **`>= 9.0 / 10`**.
3. O Vertical Slice foi aprovado no **`PG-02` (`9.5 / 10`)** e promovido para `src/`, com áudio `AudioStreamWAV` pré-sintetizado em memória (zero `AudioStreamGenerator`, 100% compatível com Web single-threaded sem COOP/COEP).

---

## Executar Localmente (Godot `4.4.1-stable` no Windows / PowerShell)

Na **primeira vez após `git clone`** (ou após baixar novas texturas), gere o cache `.godot/` uma única vez dentro da pasta `limiar2`:

```powershell
& "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --headless --path "$PWD\src" --import --quit
```

Depois, rode normalmente:

```powershell
& "C:\Users\deoli\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.4.1-stable_win64.exe" --path "$PWD\src"
```
