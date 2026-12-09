> **Remplacée par [`PROPOSITION_ORGANISATION_v4.md`](PROPOSITION_ORGANISATION_v4.md)** (9 déc. 2026) : départ sur Kinect v2 / Azure, compatibilité du format Redis kinbim, relais GitHub. Ce fichier reste pour historique.

# Proposition d'organisation du projet — `kinect-metal` *(change le nom si tu veux ;))*

**Démarrage, architecture cible, stratégie IA & workflow local**  
*Portage & évolution Apple Silicon (Mac Studio / MacBook) — Multi-caméras (Azure Kinect, Kinect v2, puis Orbbec Femto Mega PoE), Redis, Metal & openFrameworks / GVDB*

> [!IMPORTANT]
> **L'essentiel de la proposition**
> 1. **On capitalise sur l'existant :** ton moteur actuel en **openFrameworks** (multi-caméras, fusion de nuages de points, adaptation maison de **NVIDIA GVDB**) tourne déjà en conditions réelles. L'objectif est de **déporter et pérenniser cette chaîne sur Apple Silicon** sans tout casser, en découplant proprement l'acquisition capteur du moteur volumétrique.
> 2. **On démarre immédiatement avec le matériel dispo :** **Kinect Azure** et **Kinect v2** sont déjà là pour attaquer dès maintenant ; l'**Orbbec Femto Mega PoE** arrive bientôt et se branchera sur le même contrat de données (aucune durée ni date figée — on avance au rythme du terrain).
> 3. **Stratégie IA maîtrisée :** **Google AI Pro (Neon)** + **Claude Pro (Opus/Sonnet)** + **10–20 \$ prépayés sur OpenRouter** pour **Fable 5.2** via `dispatch.py` *(pas besoin de Claude Ultra à 200 \$ dès le début — on verra comment on éclate les barres de quota)*.
> 4. **100 % local & flexible :** install auto en **1 seule commande** depuis `github.com/nioyco/inlum-brain`, tout tourne en local sur ton Mac et tu gardes la main totale pour faire évoluer le plan en cours de route.

---

## 1. Vision globale & stratégie par lots *(sans durées figées)*

Pour passer proprement de l'existant (**openFrameworks + GVDB/CUDA**) au **Mac Studio Apple Silicon** tout en absorbant des caméras hétérogènes (**Azure Kinect / Kinect v2 maintenant, Orbbec Femto Mega PoE ensuite**), voici le découpage proposé en 3 Parties et petits lots découplés :

### PARTIE 1 — Socle d'acquisition, déport sur Mac Studio & fusion volumétrique (VVDB / GVDB)

| Lot | Objectif concret | Stratégie technique proposée *(à valider ensemble)* |
| :--- | :--- | :--- |
| **1A. Socle commun & contrat Redis** *(Lancement)* | Absorber les différences de formats *(données Redis / Orbbec = autre format !)* et prouver Metal → Redis avant le matériel. | Un démon d'acquisition unifié (`kinect-metal` en Rust + Metal) qui normalise **toutes** les caméras vers un **seul format binaire Redis** (nuage 3D repère monde `i16` mm ou `f32`, timestamp, `cam_id`) sur Unix socket. Le consommateur Mac ne voit plus qu'un flux unique. |
| **1B. Caméras dispo tout de suite** *(Azure Kinect & Kinect v2)* | Faire tourner les capteurs déjà disponibles et envoyer les nuages au Mac. | **Kinect v2 :** oracle `libfreenect2` (`-DENABLE_VIDEOTOOLBOX=OFF`) + USB 3 isochrone (`libusb1-sys` / plan B IOKit).<br>**Azure Kinect :** voie rapide **Edge-Bridge** (mini-nœud/PC existant qui pousse la depth officielle sur le réseau vers le Mac) pour tourner tout de suite à 100 % de précision, ou piste native `fcjr/dk-link` + `jncronin/no-de`. |
| **1C. Arrivée Orbbec Femto Mega** *(PoE Gigabit)* | Brancher la Femto Mega sans réécrire le pipeline aval. | SDK officiel macOS arm64 (`OrbbecSDK v2` + bindings Rust `orbbec-sdk-rs` ou C API `libobsensor`) — profondeur déjà calculée sur le Jetson Nano embarqué. Compatible aussi avec `ofxOrbbec` (v0.12) pour prototypage rapide. Sync matérielle GPIO 8 broches (1 maître + jusqu'à 8 esclaves). |
| **1D. Framework Mac Apple Silicon & fusion VVDB / GVDB** | Faire tourner le projet applicatif et la fusion volumétrique sur Mac Studio. | **Point d'arbitrage clé :** sous macOS arm64, CUDA n'existe pas et OpenGL est plafonné à 4.1 (pas de compute shaders GLSL via `ofShader`). Deux voies à trancher avec toi :<br>• **Voie 1 (recommandée) :** nouveau projet **openFrameworks 0.12+ (arm64)** qui lit Redis via `redis-plus-plus` dans un `ofThread` + fichiers `.metal` / wrapper `.mm` dans `src/` pour porter les kernels volumétriques GVDB/NanoVDB sur mémoire unifiée Apple Silicon (`MTLResourceStorageModeShared`).<br>• **Voie 2 (hybride transitoire) :** garder le calcul CUDA sur la machine actuelle pendant le basculement, le temps de valider le portage Metal sur Mac Studio. |

> [!NOTE]
> **Proposition / choix d'architecture clé *(check et dis moi)* :** un **seul shader Metal** côté acquisition pour les 3 caméras. Le CPU précalcule une fois au démarrage une LUT 2D de rayons (`float2`) qui absorbe les différences de distorsion (Brown-Conrady 6KT / Wide FoV Orbbec `CoordinateTransformHelper` vs radial 3 termes Kinect v2). Le pipeline GPU (unproject + matrice monde 4×4 + compaction des points valides) est ainsi 100 % commun et zéro-copie sur mémoire unifiée Apple Silicon.

### PARTIE 2 — Calibration initiale & Zone d'interaction

- **Calibration initiale des caméras :**
  - Calibration extrinsèque multi-caméras par cible commune (ChArUco / AprilTag) + **raffinement ICP / Colored ICP** (Open3D, `k4a-calibration`, méthode Uni Bremen — *cf. fichier Sources dédié*).
  - Export d'une matrice rigide `4×4` par caméra (fichier TOML/JSON rechargé à chaud) appliquée directement dans le shader Metal avant fusion dans la VDB.
  - Sur Orbbec Femto Mega : synchronisation matérielle **GPIO 8 broches** (câble + hub dédié, 1 maître / jusqu'à 8 esclaves) + alignement RGB/Profondeur (paramètres de luminosité/exposition fixés) + ring buffer côté FPS.
- **Zone d'interaction :**
  - **Trackpad virtuel longitudinal** adapté à un espace **CARRÉ / RECTANGLE**.
  - Projection des voxels/clusters actifs de la VDB (repère monde calibré) dans le volume utile de la zone d'interaction, indépendamment du modèle ou du nombre de caméras qui couvrent l'espace.

### PARTIE 3 — Gestion des zones dynamiques *(prochaine phase de développement)*

- Étape ultérieure : définition, redimensionnement et suivi de zones d'interaction dynamiques à chaud.
- **Préparation dès la Partie 1–2 :** le découplage `Capteurs → Repère monde unifié (Redis) → VDB → Zones` garantit que les zones dynamiques s'ajouteront au-dessus de la VDB sans jamais toucher aux drivers caméras ni à la calibration.

---

## 2. Stratégie IA & maîtrise des coûts

| Rôle | Outil & Modèle | Coût | Usage concret |
| :--- | :--- | :--- | :--- |
| **Build principal & gros contexte** | **Antigravity** *(Gemini 4 Neon, Hydrogen, Flash)* | Inclus *(Google AI Pro)* | `cam-core` (LUT), `cam-metal` (shaders MSL + `objc2-metal`), portage kernels GVDB → Metal, lecture SDK Orbbec / `libfreenect2`, revues multi-fichiers. |
| **Dev système / FFI & suivi quotidien** | **Claude Desktop & Claude Code** *(Opus / Sonnet / Haiku)* | Inclus *(Claude Pro)* | Contrats `cam-core`, `cam-redis` / `cam-replay`, code `unsafe`/FFI C/C++, architecture & revues dans Claude Desktop, maintien de `Now.md` et `MasterRoadmap.md`. |
| **CTO / Arbitrage critique** | **OpenRouter + Fable 5.2** via `00_Control/dispatch.py` | 10–20 \$ prépayés *(cap 9,50 \$/mois)* | Appels ponctuels one-shot sur note courte : validation ADR, audit `unsafe`/sync GPU, déblocage après 2 échecs. |

> [!TIP]
> **Règle de bascule vers Claude Ultra (200 \$/mois) :** uniquement plus tard si OpenRouter dépasse 30–40 \$ sur 1 mois ou si Claude Pro bloque trop souvent sur sa fenêtre de 5 h.

---

## 3. Organisation des dossiers, suivi & flexibilité totale

```text
~/work/inlum/
├── brain/                       # Vault Obsidian local (repo GitHub nioyco/inlum-brain)
│   ├── 00_Control/              # dispatch.py (OpenRouter Fable), règles, quota ledger
│   ├── 01_Ops/                  # MasterRoadmap.md, Now.md, Kanban.md
│   │   ├── DEV_LOG.md           # Journal terrain (mesures FPS, tests caméras, remarques)
│   │   ├── CHANGE_REQUESTS.md   # Boîte à ajustements / pivots de roadmap (CR-XXX)
│   │   ├── tasks/               # Tickets atomiques T-XXX.md
│   │   └── reports/             # Rapports par dev/agent + TEMPLATE_RAPPORT_DEV.md
│   ├── 02_Checkpoints/          # Snapshots CHK-*.md en cas de coupe-circuit
│   ├── 03_Architecture/         # ARCHITECTURE.md, SOURCES_TECHNIQUES.md & ADRs
│   └── bootstrap/               # setup_all.sh + verify_setup.sh
├── replays/                     # Captures brutes .krec / dumps en local (HORS GIT)
├── repos/kinect-metal/          # Dépôt Git principal (Workspace Cargo)
└── worktrees/                   # Isolation totale par agent en local
    ├── wt-cto/                  # Claude Code (dev système / FFI)
    ├── wt-antigravity/          # Antigravity (Neon / Hydrogen)
    └── wt-codex/                # Optionnel (Codex)
```

### Comment garder toute la flexibilité pour ajuster le plan en cours de route ?
Le plan n'est **jamais figé** — c'est toi le développeur principal :
1. **Signaler un changement en 30 secondes (`01_Ops/CHANGE_REQUESTS.md`) :** dès que tu vois sur le terrain un meilleur choix technique, un lot à déplacer ou un format à ajuster, ajoute 3 lignes dans `CHANGE_REQUESTS.md` (dans Obsidian) puis dis simplement à Antigravity ou Claude : *« Lis `CHANGE_REQUESTS.md` et mets à jour la roadmap et les tickets en conséquence. »*
2. **Modifier librement la roadmap ou un ticket :** tu peux éditer directement `MasterRoadmap.md`, `Now.md` ou n'importe quel `T-XXX.md`. Les agents relisent ces fichiers à chaque session et suivent tes nouvelles directives sans friction.
3. **Tracer ce qui est développé et mesuré :** chaque test matériel ou étape terminée se consigne dans `01_Ops/DEV_LOG.md` et dans un rapport court basé sur `01_Ops/reports/TEMPLATE_RAPPORT_DEV.md` (les agents peuvent aussi pré-remplir ces rapports pour toi à la fin de chaque ticket).

**Garde-fous anti-gaspillage :**
- **Vérification gratuite d'abord :** `cargo clippy -- -D warnings && cargo test` avant toute revue IA.
- **Coupe-circuit strict :** Max 120k–150k tokens, 15–20 min ou 2 échecs de tests → **STOP** → checkpoint `CHK-*.md` → session fraîche ou passe Fable via `dispatch.py`.
- **Isolation Git & `graphify` :** Chaque agent code dans son worktree (aucun `git push` autonome) et interroge le graphe `graphify` avant de parcourir le code brut.

---

## 4. Installation Mac (en 1 seule commande)

Tout est prêt sur GitHub (`github.com/nioyco/inlum-brain`). Ouvre **Terminal** ou **Ghostty** et lance :

```bash
mkdir -p ~/work/inlum
git clone [https://github.com/nioyco/inlum-brain.git](https://github.com/nioyco/inlum-brain.git) ~/work/inlum/brain
bash ~/work/inlum/brain/bootstrap/setup_all.sh
```

`setup_all.sh` exécute automatiquement : **(1)** audit complet `[OK]`/`[MISSING]`, **(2)** une seule confirmation `[y/N]`, **(3)** installation uniquement des outils manquants + `MetalToolchain` + Redis + workspace Cargo + worktrees, **(4)** preuve réelle (`cargo test` + compilation d'un shader Metal + `Redis PING`) → affiche **`[READY]`**.

### Les 2 réglages manuels après `[READY]` (2 minutes)

1. **Clé OpenRouter (pour Fable 5.2) :**
   ```bash
   echo 'OPENROUTER_API_KEY=sk-or-v1-TA_CLE' >> ~/.config/inlum/secrets.env && chmod 600 ~/.config/inlum/secrets.env
   ```
2. **GitHub & Obsidian :**
   - Lance `gh auth login` dans le terminal.
   - Ouvre `~/work/inlum/brain` comme vault dans **Obsidian** (et active *Obsidian Git* auto-push si tu veux sauvegarder automatiquement `Now.md`, `DEV_LOG.md` et `Kanban.md`).

---

## 5. Workflow local au quotidien

| Action | Comment faire sur ton Mac |
| :--- | :--- |
| **Piloter & ajuster le projet** | Ouvre `~/work/inlum/brain` dans Obsidian (`Now.md`, `MasterRoadmap.md`, `DEV_LOG.md`, `CHANGE_REQUESTS.md`, `tasks/T-XXX.md`). |
| **Coder avec Antigravity** | Ouvre le dossier `~/work/inlum/worktrees/wt-antigravity` dans Antigravity (Neon / Hydrogen). |
| **Coder avec Claude (Desktop)** | Ouvre **Claude Desktop** pointé sur `~/work/inlum/worktrees/wt-cto` (ou `~/work/inlum/brain`) pour coder, éditer les specs/ADRs, relire des modules ou mettre à jour les rapports. |
| **Coder avec Claude Code (CLI)** | Ouvre un terminal dans `~/work/inlum/worktrees/wt-cto` et lance `claude`. |
| **Vérifier le code (local)** | Dans le worktree actif : `cargo clippy -- -D warnings && cargo test`. |
| **Appeler le CTO (Fable 5.2)** | Sur une note courte (ADR, bug bloquant ou revue GPU/`unsafe`) : `uv run ~/work/inlum/brain/00_Control/dispatch.py <chemin_note.md> 0` |
| **Redis en local** | Lancé automatiquement par `setup_all.sh` (`brew services start redis`), joignable sur le socket Unix ou `localhost:6379`. |

---

## 6. Déroulé concret de lancement (Phase 0 → Partie 1)

1. **Trancher les 2 points d'entrée dans `01_Ops/CHANGE_REQUESTS.md`** *(5 min entre nous)* :
   - **`CR-001` :** Format binaire exact du blob Redis attendu côté consommateur (`i16` mm vs `f32` m) pour coller directement à ton ingestion VDB/GVDB.
   - **`CR-002` :** Stratégie Apple Silicon pour la VDB : nouveau projet **openFrameworks 0.12+ arm64** + bridge `.mm`/`.metal` pour porter les kernels GVDB vers Metal (ou passerelle hybride transitoire).
2. **Exécuter le Lot 1A (`T-001` à `T-004`)** *(confirme moi que c'est bien cet ordre de missions)* :
   - `T-001` (`cam-core`) et `T-004` (`cam-redis` / `cam-replay`) sur **Claude Pro** (`wt-cto`, Desktop ou Code) ;
   - `T-002` (`RayLut`) et `T-003` (`cam-metal`) sur **Antigravity / Neon** (`wt-antigravity`).
   - *À la fin de chaque ticket : un court rapport dans `01_Ops/reports/` + une entrée dans `DEV_LOG.md`.*
3. **Première passe Fable 5.2 (OpenRouter) :** à la fin de `T-003` (audit sync GPU / `unsafe`) :
   ```bash
   uv run ~/work/inlum/brain/00_Control/dispatch.py ~/work/inlum/brain/02_Checkpoints/review-metal.md 0
   ```
4. **Go/No-Go Socle → Capteurs réels :**
   - Dès que **3 flux synthétiques `640×576 @ 30 FPS`** passent `Metal → Redis` sans drop en local sur ton Mac :
   - **Branchement immédiat** des capteurs disponibles (**Azure Kinect / Kinect v2**) pour valider la boucle réelle `Caméra → Redis → openFrameworks / VDB` ;
   - **À réception de l'Orbbec Femto Mega PoE :** branchement du backend `OrbbecSDK v2` (`orbbec-sdk-rs` / C FFI + test `ofxOrbbec` si utile) directement sur le pipeline déjà prouvé, puis enchaînement sur la **Partie 2** (calibration multi-cam + trackpad virtuel longitudinal).

*Toutes les références techniques, SDKs, repos GitHub et pistes GVDB/Metal sont regroupés dans le fichier séparé `03_Architecture/SOURCES_TECHNIQUES.md` (fourni aussi en Word).*
