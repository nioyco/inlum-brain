# Plan d'exécution révisé (100 % natif macOS) & Workflow collaboratif Local / Distant

Ce document fusionne :
1. **Les objectifs et contraintes de la conversation initiale** (100 % natif macOS sans machine ni VM Linux, Rust + Metal + Redis, Fable 5.2 en CTO, approche par oracles et replays, règles de désassemblage sous pare-feu).
2. **Les corrections techniques vérifiées** (intégration de l'Orbbec Femto Mega PoE dès la Phase 1, LUT de rayons `float2` unifiée, `libusb1-sys` / IOKit pour l'isochrone Kinect v2, `fcjr/dk-link` pour le transport Azure macOS, mémoire unifiée `MTLResourceStorageModeShared`, optimisation Redis `i16` + Unix socket).
3. **Votre socle existant `PROJETS-INLUMIN`** (`PROMPT.CREATION.ENV.v2.md` et `bootstrap_host.sh` : séparation `brain/` / `repos/` / `worktrees/`, tickets individuels `T-XXX.md`, `graphify`, coupe-circuits 120–150k tokens / 15–20 min, et accès distant Tailscale + SSH + `tmux` groupé).

---

## Partie 1 — Plan de développement exécutable (100 % natif macOS)

### 1.1. Ce qui change par rapport au premier plan (et pourquoi)

| Point du plan initial | Correction exécutable retenue | Gain concret |
| :--- | :--- | :--- |
| Démarrage par Kinect v2 (risque USB 3 isochrone dès le jour 1) | **Phase 1 = Orbbec Femto Mega (PoE)** avant Kinect v2 | Valide toute la chaîne `Rust → Metal → Redis` en 1–2 semaines sur un SDK macOS `arm64` officiel (`OrbbecSDK v2`), sans bloquer sur l'USB isochrone. |
| Crates USB Rust non tranchées (`rusb` / `nusb`) | **`libusb1-sys` (FFI direct)** reproduisant le pool macOS `4 × 128` paquets + plan B **IOKit (`IOUSBHostFamily`)** | `nusb` ne supporte pas l'isochrone (issue #47) et `rusb` l'expose mal : évite un mur en Phase 2. |
| Build oracle `libfreenect2` sur Apple Silicon non vérifié | Compilation native `arm64` via Homebrew avec **`-DENABLE_VIDEOTOOLBOX=OFF`** | Contourne le crash VideoToolbox sur les SDK macOS récents. |
| Transport Azure (`T-Az`) à porter from scratch | S'appuyer sur **`fcjr/dk-link`** (C/Swift/`libusb` Darwin, sans kext) + SDK MIT | Le transport USB macOS Apple Silicon (VID `0x045E`, PID `0x097B`/`0x097A`) est déjà prouvé en open source. |
| Modèles de distorsion incompatibles entre caméras | **LUT 2D de rayons (`float2`) précalculée sur CPU** (Brown-Conrady 6KT + LegacyRadial3) | Un **seul** shader Metal `unproject + mat4x4 + compaction` pour les 3 générations de caméras. |
| Redis en `f32` sur TCP | **Quantification `i16` en millimètres** (6 o/pt au lieu de 12) + **Unix Domain Socket** (`/tmp/redis.sock`) | Divise par 2 le débit (~43 Mo/s vs ~86 Mo/s par caméra NFOV @ 30 FPS) et réduit la latence de 30–50 %. |
| Fichier `team.md` monolithique | **Tickets unitaires `brain/01_Ops/tasks/T-XXX.md`** + rapports isolés `brain/01_Ops/reports/<agent>/` (socle `PROJETS-INLUMIN`) | Zéro conflit entre agents parallèles et contexte propre. |

> [!NOTE]
> **Respect strict de la contrainte natif macOS :** Aucune machine ni VM Linux n'est requise dans le plan principal. L'option d'une passerelle réseau Linux (*Edge-Bridge*) pour l'Azure Kinect n'est conservée que comme **porte de sortie de secours** si le Go/No-Go physique de la Phase 3 (Azure R1) ne satisfait pas votre seuil de précision RMS.

---

### 1.2. Architecture cible et arborescence dans `~/work/inlum`

On réutilise exactement l'arborescence générée par votre script `bootstrap_host.sh`, avec le projet nommé par exemple `kinect-metal` :

```text
~/work/inlum/
├── brain/                                # Vault Obsidian (repo Git privé dédié)
│   ├── 00_Control/                       # Arbitrator, Checkpoints, Quota Ledger, Worker prompts
│   ├── 01_Ops/
│   │   ├── MasterRoadmap.md              # Écrit par CTO (Fable 5.2) uniquement
│   │   ├── Now.md                        # État courant (CTO uniquement)
│   │   ├── Kanban.md                     # Board par lanes
│   │   ├── tasks/                        # T-001.md, T-002.md... (1 fichier = 1 ticket atomique)
│   │   └── reports/                      # claude/ | codex/ | antigravity/
│   ├── 02_Checkpoints/                   # CHK-YYYYMMDD-HHmm.md (coupe-circuit 120-150k tokens)
│   ├── 03_Architecture/
│   │   ├── ARCHITECTURE.md               # Contrats figés, injecté en préfixe stable (prompt cache)
│   │   └── ADR/                          # ADR-001 (LUT), ADR-002 (USB v2), ADR-003 (Azure RE)...
│   └── 99_Archive/
├── replays/                              # HORS GIT (synchro rsync/Tailscale) : captures brutes .krec
├── repos/kinect-metal/                   # Workspace Cargo principal
│   ├── AGENTS.md / CLAUDE.md / GEMINI.md
│   ├── Cargo.toml                        # Workspace Rust :
│   ├── crates/
│   │   ├── cam-core/                     # Traits DepthSource, DepthFrame, Calibration 6KT, générateur LUT
│   │   ├── cam-metal/                    # objc2-metal, buffers Shared/Private, shaders MSL communs
│   │   ├── cam-redis/                    # Sink Tokio + redis-rs (Unix socket, i16_mm / f32, XADD/SET)
│   │   ├── cam-replay/                   # Enregistrement & rejeu déterministe (permet de dev sans caméra)
│   │   ├── backend-orbbec/               # Phase 1 : FFI C OrbbecSDK v2 (Femto Mega PoE + sync GPIO)
│   │   ├── backend-kinectv2/             # Phase 2 : libusb1-sys (ou IOKit) + decode ToF Metal MSL
│   │   └── backend-azure/                # Phase 3 : transport dk-link/k4a + decode ToF (R0/R1)
│   └── graphify-out/                     # Gitignoré par worktree, MAJ par hook git
└── worktrees/                            # Isolation totale par agent et par humain
    ├── wt-cto/                           # Claude Code (Fable 5.2 CTO)
    ├── wt-antigravity/                   # Worker Antigravity (Gemini Neon / Hydrogen)
    ├── wt-codex/                         # Worker Codex (GPT Astra)
    └── wt-human-remote/                  # Votre worktree dédié en Remote-SSH
```

---

### 1.3. Phasage exécutable & routage des lanes (aligné `PROJETS-INLUMIN`)

**Règles transverses (issues de `PROJETS-INLUMIN` + conversation initiale) :**
- **Vérification gratuite d'abord** : `cargo check`, `cargo clippy -- -D warnings`, `cargo test`, `xcrun -sdk macosx metal` avant toute revue par un modèle cher.
- **Coupe-circuit strict** : 120k–150k tokens actifs, 15–20 min ou 2 échecs de tests consécutifs → `STOP` → checkpoint `brain/02_Checkpoints/CHK-*.md` → session fraîche (ou escalade au CTO).
- **Zero-copy Apple Silicon** : `MTLResourceStorageModeShared` en triple buffering (`N-1` vers Redis, `N` sur Metal, `N+1` en remplissage réseau/USB) ; `MTLResourceStorageModePrivate` pour les passes ToF internes.

#### Phase 0 — Socle, Contrats & Benchmark (Semaine 1)
| Ticket / Lane | Contenu | Juge / Critère d'acceptation | Modèle (Full / Starter) |
| :--- | :--- | :--- | :--- |
| **T-001 (Lane 0)** | Rédiger `ARCHITECTURE.md` : `DepthFrame`, modèle `BrownConrady6KT` + `LegacyRadial3`, format binaire Redis (`i16_mm` / `f32`), header `.krec` | Revue humaine + CTO | Fable 5.2 / Opus |
| **T-002 (Lane 2)** | `cam-core` : inversion Newton-Raphson → génération LUT `float2[W*H]` + chargement extrinsèques `mat4x4` TOML | Tests unitaires reprojection < 0,01 px | Opus / Neon |
| **T-003 (Lane 2)** | `cam-metal` (`objc2-metal`) : kernels MSL `unproject_transform` + `stream_compaction` (suppression `d=0`) + triple buffering `Shared` | Écart vs référence CPU < 0,05 mm ; < 1 ms/frame | Opus / Neon |
| **T-004 (Lane 3)** | `cam-redis` + `cam-replay` : sink Tokio sur `/tmp/redis.sock`, `XADD MAXLEN ~ 30` et `SET+PUB` | Bench : 3 flux synthétiques 640×576 @ 30 FPS sans drop | Sonnet / Hydrogen |

#### Phase 1 — Orbbec Femto Mega PoE (Semaines 2–3)
| Ticket / Lane | Contenu | Juge / Critère d'acceptation | Modèle (Full / Starter) |
| :--- | :--- | :--- | :--- |
| **T-101 (Lane 2)** | Spike `backend-orbbec` : `bindgen` sur `libobsensor/ObSensor.h`, découverte PoE sur sous-réseau, extraction intrinsèques/extrinsèques | Capture depth `u16` réelle à 30 FPS sur Mac | Opus / Neon |
| **T-102 (Lane 3)** | Profils bande passante 1 GbE (RGB désactivé par défaut ou MJPG, D2C matérielle embarquée) + enregistrement `.krec` | 10 min de capture stable sans perte de paquet | Sonnet / Hydrogen |
| **T-103 (Lane 2)** | Multi-caméras : config sync GPIO 8-pin (Master/Subordinate < 100 µs) + calibration extrinsèque ChArUco/ICP → `mat4x4` | Fusion de 2 nuages dans Redis avec écart plan < 5 mm | Opus / Neon |
| **Go / No-Go P1** | **Chaîne complète `Femto Mega PoE → Metal → Redis` validée en production sur Apple Silicon.** | — | Fable 5.2 (revue diff `unsafe`/sync) |

#### Phase 2 — Kinect v2 : Portage `libfreenect2` vers Rust + Metal (Semaines 4–6)
| Ticket / Lane | Contenu | Juge / Critère d'acceptation | Modèle (Full / Starter) |
| :--- | :--- | :--- | :--- |
| **T-201 (Lane 1)** | **Spike USB 3 isochrone** : vérif `system_profiler SPUSBDataType` (5 Gb/s), build oracle `libfreenect2` (`-DENABLE_VIDEOTOOLBOX=OFF`), test débit `libusb1-sys` (pool `4×128`) sur Mac cible (bascule IOKit si drops) | Paquets bruts identiques à `libfreenect2` à 30 FPS ; arrêt propre `SIGINT` sans bloquer le port USB | Fable 5.2 (cadrage) + Opus / Neon |
| **T-202 (Lane 4)** | Capture de sessions de replay brutes (`.krec` : mur plat, objets, mouvement) + sortie oracle CPU `libfreenect2` | Dataset de référence stocké dans `~/work/inlum/replays/` | Haiku / Flash |
| **T-203 (Lane 3)** | `D-CPU` : port Rust du décodage ToF (phase, dépliement, filtres) | Écart vs oracle C++ dans la tolérance flottante | Sonnet / Hydrogen |
| **T-204 (Lane 2)** | `D-GPU` : portage des kernels OpenCL de `libfreenect2` → Metal MSL (`Private` buffers intermédiaires) | Erreur max vs `D-CPU` < 0,5 mm ; branchement direct sur `cam-metal` / `cam-redis` | Opus / Neon |
| **Go / No-Go P2** | **Kinect v2 de bout en bout (`USB3 → Metal → Redis`) cohabitant avec Femto Mega.** | — | Fable 5.2 |

#### Phase 3 — Azure Kinect DK : Natif macOS (Semaines 7+, budget plafonné)
| Ticket / Lane | Contenu | Juge / Critère d'acceptation | Modèle (Full / Starter) |
| :--- | :--- | :--- | :--- |
| **T-301 (Lane 2)** | **Mini-spike `T-Az`** (exécutable dès la fin de P1) : port transport USB macOS en s'appuyant sur `fcjr/dk-link` + SDK MIT, capture trames brutes à plein débit + extraction du bloc NVRAM (~492 Ko) | Trames brutes valides + dump calibration capturés dans `replays/` | Sonnet / Opus |
| **T-302 (Lane 3)** | **`R0` (Base ouverte)** : audit licence/qualité de `jncronin/no-de`, portage Rust CPU puis Metal MSL (mode NFOV non binné) | Fidélité à la sortie CPU de `jncronin` | Sonnet / Hydrogen |
| **Go / No-Go R0** | **Mesure physique de R0** (résidu RMS mur plat + télémètre laser 3–4 distances). Si suffisant → fin. Sinon → décision de lancer R1. | Rapport métriques physiques | Fable 5.2 (arbitre) |
| **T-303 (Lane RE)** | **Analyse statique sous pare-feu** (4 règles : spec pure sans code, routage sur Opus uniquement, OpenRouter ZDR, aucun binaire/désassemblage dans Git ; vérifier d'abord si les shaders GPU sont en clair/bytecode) | Spec vérifiable (structure NVRAM, fréquences, constantes, filtres) dans `03_Architecture/` | Opus (budget plafonné) |
| **T-304 (Lane 1)** | **`R1` (Implémentation Metal depuis la spec)** : corrections ToF, filtres, autres modes (WFOV, binned) | Plan RMS et télémètre sous le seuil fixé | Opus / Neon High + Fable 5.2 (métriques seules) |

---

## Partie 2 — Comment travailler sur le projet local chez votre associé depuis votre Mac

L'objectif est que votre associé garde le projet **en local sur son Mac** (là où sont branchées les caméras Kinect / Orbbec et où tourne le CTO), tout en vous permettant de travailler **depuis votre propre Mac exactement comme sur vos autres projets locaux**.

Votre travail dans `PROJETS-INLUMIN` (`bootstrap_host.sh` + `PROMPT.CREATION.ENV.v2.md`) a déjà prévu 90 % de l'architecture idéale. Voici la mise en œuvre concrète.

### 2.1. Topologie réseau et répartition des rôles

```mermaid
flowchart LR
    subgraph Host ["Mac Hôte (Chez votre associé — Caméras branchées)"]
        CAM["Orbbec PoE + Kinect v2 + Azure"] --> CORE["~/work/inlum/repos/kinect-metal"]
        CORE --> WT1["worktrees/wt-cto (Claude Code)"]
        CORE --> WT2["worktrees/wt-antigravity"]
        CORE --> WT3["worktrees/wt-codex"]
        CORE --> WT4["worktrees/wt-human-remote (VOTRE espace)"]
        BRAIN["~/work/inlum/brain (Obsidian — Auto-push Git ICI SEULEMENT)"]
        TMUX["tmux session 'inlum'"]
        REDIS["Redis (/tmp/redis.sock + 127.0.0.1:6379)"]
    end

    subgraph Remote ["Votre Mac (Poste distant)"]
        IDE["Antigravity / Cursor / VS Code\n(Extension Remote-SSH)"]
        TERM["Ghostty / Terminal\n(tmux session groupée)"]
        LOCAL["Clone local optionnel\n(Dev hors-ligne sur Replays .krec)"]
    end

    IDE -- "Tailscale + SSH" --> WT4
    TERM -- "Tailscale + SSH" --> TMUX
    LOCAL -. "Git push/pull (GitHub) + rsync Replays" .-> CORE
```

### 2.2. Mise en place en 5 étapes concrètes

#### Étape 1 — Préparer le Mac Hôte (chez votre associé, 10 min)
1. **Installer le socle `PROJETS-INLUMIN`** en copiant `bootstrap_host.sh` sur le Mac de votre associé :
   ```bash
   bash bootstrap_host.sh --check-only
   bash bootstrap_host.sh --install --root "$HOME/work/inlum" --project kinect-metal
   ```
2. **Ajouter les dépendances spécifiques au projet caméra/Rust** sur le Mac hôte :
   ```bash
   brew install rustup cmake pkg-config libusb jpeg-turbo redis
   rustup-init -y
   brew services start redis
   ```
3. **Empêcher la mise en veille** (le Mac hôte doit rester joignable) :
   - Brancher le Mac sur secteur, installer **Amphetamine** (ou `sudo pmset -c sleep 0 disablesleep 1`).
4. **Activer SSH + Tailscale** :
   - Installer et connecter **Tailscale** sur le Mac hôte (ex. nom MagicDNS : `mac-jl`).
   - Activer *Réglages Système → Général → Partage → Session à distance (SSH)*.
   - **Important** : garder le projet dans `~/work/inlum` (et **jamais** dans `~/Documents`), sinon macOS bloque l'accès à `sshd` à cause de *Full Disk Access*.
5. **Initialiser les 4 worktrees** (après le premier commit dans `repos/kinect-metal`) :
   ```bash
   git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-cto -b agent/cto-init
   git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-antigravity -b agent/antigravity-init
   git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-codex -b agent/codex-init
   git -C ~/work/inlum/repos/kinect-metal worktree add ~/work/inlum/worktrees/wt-human-remote -b dev/remote-init
   ```

#### Étape 2 — Configurer votre Mac (5 min)
1. Installer **Tailscale** sur votre Mac et rejoindre le même tailnet (ou demander à votre associé de partager la machine `mac-jl` via *Tailscale Share*).
2. Copier votre clé SSH publique vers le compte macOS du Mac hôte :
   ```bash
   ssh-copy-id <user_associe>@mac-jl
   ```
3. Ajouter un alias propre dans votre `~/.ssh/config` :
   ```sshconfig
   Host inlum-host
       HostName mac-jl
       User <user_associe>
       ServerAliveInterval 30
       ServerAliveCountMax 3
       ForwardAgent yes
   ```
   *(Astuce : `ForwardAgent yes` vous permet d'utiliser vos propres clés GitHub si besoin.)*

#### Étape 3 — Configurer votre identité Git dans votre worktree distant
Vous utilisez le **même compte macOS** sur le Mac hôte (ce qui partage proprement `tmux`, `claude`, `gh`, `~/work/inlum` et `~/.config/inlum/secrets.env` sans aucun bug de permissions Unix), mais vous signez **vos propres commits** dans votre worktree :
```bash
ssh inlum-host "git -C ~/work/inlum/worktrees/wt-human-remote config user.name 'Votre Nom' && \
                git -C ~/work/inlum/worktrees/wt-human-remote config user.email 'votre@email.com'"
```

#### Étape 4 — Travailler comme en local au quotidien (2 modes complémentaires)

1. **Mode A — Travail direct sur la machine distante (quand vous voulez les caméras, Metal sur le Mac hôte, ou piloter les agents locaux) :**
   - **Dans votre IDE (Antigravity / Cursor / VS Code) :** ouvrez *Remote-SSH → `inlum-host`* et sélectionnez le dossier `~/work/inlum/worktrees/wt-human-remote`. Votre IDE s'ouvre exactement comme sur un projet local : explorateur de fichiers, Git diff, terminal intégré, compilation Rust/Metal et accès direct aux caméras branchées chez votre associé.
   - **Dans votre terminal (Ghostty) avec `tmux` groupé :**
     - Votre associé lance une fois : `tmux new -s inlum`
     - Vous vous connectez avec : `ssh inlum-host -t "tmux new-session -t inlum"`
     - Le flag `-t inlum` crée une **session groupée** : vous partagez les mêmes fenêtres (ex. fenêtre 1 = Claude CTO, fenêtre 2 = Worker Antigravity, fenêtre 3 = logs caméras), mais vous pouvez changer de fenêtre indépendamment **sans rétrécir ni écraser la taille d'écran de votre associé**.
   - **Pour visualiser Redis depuis votre Mac :** ouvrez un tunnel port-forward :
     ```bash
     ssh -N -L 6379:127.0.0.1:6379 inlum-host
     ```
     Votre Redis distant devient accessible sur `localhost:6379` sur votre Mac.

2. **Mode B — Travail 100 % local sur VOTRE Mac (hors-ligne ou dev rapide sur Metal/Redis) :**
   - Clonez le repo GitHub privé `kinect-metal` sur votre Mac (`~/work/inlum/repos/kinect-metal`).
   - Récupérez les fichiers de replay bruts depuis le Mac hôte via Tailscale (très rapide, incrémental) :
     ```bash
     rsync -avz --progress inlum-host:~/work/inlum/replays/ ~/work/inlum/replays/
     ```
   - Vous pouvez alors développer, compiler Metal sur votre propre Apple Silicon, lancer vos agents locaux et passer tous les tests sur les replays **sans aucune caméra branchée**, puis pousser votre branche sur GitHub pour que votre associé (ou le CTO) la merge.

#### Étape 5 — Partager le Vault Obsidian (`brain/`) sans jamais avoir de conflits
- `~/work/inlum/brain` est un **repo Git privé dédié**.
- **Règle d'or :** activer le plugin **Obsidian Git en auto-push UNIQUEMENT sur le Mac hôte** (chez votre associé, là où le CTO écrit `Now.md` et `MasterRoadmap.md`).
- **Sur votre Mac :**
  - Pour lire/éditer en direct sans risque : ouvrez `~/work/inlum/brain` dans votre fenêtre Remote-SSH.
  - Si vous voulez l'app Obsidian ouverte localement sur votre Mac : clonez `brain` en local avec Obsidian Git en **pull automatique seul** (auto-push désactivé), et ne poussez que vos propres fichiers (ex. dans `03_Architecture/` ou `01_Ops/reports/`), jamais `Now.md` ni `Kanban.md`.
