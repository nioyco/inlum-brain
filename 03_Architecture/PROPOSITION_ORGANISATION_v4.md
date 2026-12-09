# Proposition d'organisation v4 — `kinect-metal` / inlum.in

**Installation, démarrage du développement, relais entre machines** — 9 décembre 2026.
Remplace la v3. Ce qui change : départ sur **Kinect v2 et Azure** (pas d'Orbbec pour l'instant), **compatibilité avec le format Redis actuel de kinbim**, **dépôt de code sur GitHub** pour passer le relais entre les deux Mac et les sessions cloud, outillage agentique allégé pour le démarrage.

## 1. L'essentiel

1. **kinbim lit déjà Redis.** Les applications openFrameworks en production consomment des frames par caméra dans Redis (`validPts` / `validContent`). Le nouveau démon Rust + Metal doit écrire ce format (v1) en plus du nouveau (v2) : les spectacles existants tournent alors sur Mac sans modification.
2. **Première preuve matérielle : une Kinect v2 branchée au Mac, visible dans kinbim.** D'abord avec `libfreenect2` natif derrière une FFI (ça marche vite), puis remplacement progressif par le transport Rust et les kernels Metal, `libfreenect2` servant d'oracle.
3. **Azure Kinect : périmètre limité en phase 1.** Il n'existe pas de depth engine sous macOS. On capture les trames brutes et la calibration (spike), la profondeur native reste une piste de recherche plafonnée.
4. **Tout ce qui ne demande pas de caméra démarre maintenant** : dépôt, CI, codec v1, rejeu d'enregistrements réels, socle `cam-core` / `cam-metal` / `cam-redis`, kinbim recompilé en arm64.
5. **Démarrage à ~40 €/mois** (Claude Pro + Google AI Pro) + 10–20 $ OpenRouter. On monte en gamme seulement quand un quota bloque réellement.

## 2. Lots et ordre

| Lot | Contenu | Preuve de sortie | Matériel |
| :--- | :--- | :--- | :--- |
| 0 | `T-000` dépôt privé + CI · `T-005` codec Redis v1 · `T-006` rejeu · `T-001`–`T-004` socle · `T-150` kinbim en arm64 | kinbim (Verlatour-3) tourne sur le Mac à partir d'un enregistrement Redis réel | aucun |
| 1 | `T-201` libfreenect2 natif · `T-205` FFI → Redis v1 · `T-202`–`T-204` portage Rust/Metal · `T-206` deux Kinect v2 | Kinect v2 → Mac → Redis → kinbim, 30 i/s, 30 min | Kinect v2 |
| 2 | `T-301` spike transport Azure · `T-302` R0 · RE seulement après Go/No-Go | trames brutes + calibration capturées ; mesure physique de R0 | Azure |
| 3 | `T-101`–`T-102` backend Orbbec | Femto Mega → Redis, même contrat | Femto Mega (à réception) |
| 4 | `T-160` cœur kinbim (décodage, filtres, VVDB, trackers) sur Metal | sorties identiques au lot 0 sur le même rejeu | aucun |

Parties 2 (calibration, zone d'interaction) et 3 (zones dynamiques) inchangées, voir `01_Ops/MasterRoadmap.md`.

**Limite du MacBook de validation :** un seul port USB 3. Une Kinect v2 y tient ; deux caméras USB 3 en même temps sont à tester (`T-206`) et ne doivent pas bloquer le lot 1. La seconde caméra peut venir d'un rejeu.

## 3. Deux dépôts, un seul relais : GitHub

| Dépôt | Contenu | Visibilité |
| :--- | :--- | :--- |
| `inlum-brain` | vault Obsidian : roadmap, tickets, journaux, scripts d'installation | à passer en privé, ou sans aucune donnée de production |
| `kinect-metal` | code (workspace Cargo, `legacy/` kinbim, docs de format, CI) | **privé** |

Règles :

- `main` protégé, **une branche et une pull request par ticket**, le rapport du ticket dans la description de la PR.
- Celui qui s'arrête pousse sa branche ; celui qui reprend fait `git pull`. Aucun travail ne reste uniquement sur une machine en fin de session.
- Les enregistrements (`replays/`, dumps Redis) restent hors Git (rsync via Tailscale ou disque partagé).
- Obsidian Git en auto-push sur **une seule** machine pour `inlum-brain` ; l'autre en pull seul.

**bob commence avant que l'associé soit prêt :** le lot 0 se fait dans le cloud ou sur le Mac de bob, poussé sur `kinect-metal`. Quand l'associé lance `setup_all.sh`, le script clone ce dépôt au lieu d'en créer un vide, puis crée les worktrees dessus.

**L'associé commence de son côté :** il lance `setup_all.sh`, puis `gh repo create nioyco/kinect-metal --private --source ~/work/inlum/repos/kinect-metal --push` (ou sous son compte, avec bob en collaborateur). bob et les sessions cloud travaillent ensuite sur ce dépôt par PR.

## 4. Installation (Mac de l'associé)

```bash
mkdir -p ~/work/inlum
git clone https://github.com/nioyco/inlum-brain.git ~/work/inlum/brain
bash ~/work/inlum/brain/bootstrap/setup_all.sh --check-only   # audit sans rien changer
gh auth login                                                # avant l'installation, pour le clone du dépôt de code
bash ~/work/inlum/brain/bootstrap/setup_all.sh
```

Après `[READY]` :

1. `echo 'OPENROUTER_API_KEY=sk-or-v1-...' >> ~/.config/inlum/secrets.env && chmod 600 ~/.config/inlum/secrets.env`
2. OpenRouter : refuser l'entraînement sur les données, plafond mensuel à 10 $.
3. Ouvrir `~/work/inlum/brain` comme vault Obsidian.
4. Pour kinbim (`T-150`) : Xcode complet, openFrameworks 0.12.1 macOS, `brew install hiredis`.
5. Pour la Kinect v2 (`T-201`) : `brew install libusb jpeg-turbo glfw cmake`, puis build de `libfreenect2` avec `-DENABLE_VIDEOTOOLBOX=OFF`.

L'installation est vérifiée automatiquement sur un Mac vierge par le workflow GitHub Actions `verify-setup` (runner macOS Apple Silicon) à chaque modification de `bootstrap/`.

## 5. Outillage agentique : ce qu'on garde, ce qu'on allège

| Élément | Décision |
| :--- | :--- |
| Tickets atomiques `T-XXX`, critères d'acceptation exécutables | garder |
| Vérification gratuite avant toute revue (`clippy`, `test`, compilation `.metal`) | garder, et la faire tourner en CI |
| Coupe-circuit (150 k jetons / 20 min / 2 échecs → checkpoint) | garder |
| Un worktree par agent | garder, mais **2 au démarrage** (`wt-cto`, `wt-antigravity`) : 8 Go de mémoire ne tiennent pas 3 agents + Xcode |
| `CLAUDE.md` / `AGENTS.md` / `GEMINI.md` identiques dans le dépôt de code | garder ; y ajouter le format Redis v1 et les commandes de test |
| `graphify` (graphe du code, MCP + hooks git) | garder, version épinglée ; utile surtout quand kinbim et libfreenect2 seront dans le dépôt |
| Autres MCP | aucun nécessaire au départ : `gh` couvre GitHub, `redis-cli` couvre Redis. En ajouter un seulement quand un besoin répété apparaît |
| Fable 5.2 | directement dans Claude Code (`/model`) avec crédits d'usage plafonnés ; `dispatch.py` pour les autres modèles |
| Lanes 0–4 × 3 harnais, Codex, Cursor | reporter : un seul pilote (Claude Code) + Antigravity en second suffisent pour les lots 0 et 1 |
| `Now.md` + `Kanban.md` + `DEV_LOG.md` + rapports par agent | alléger : Issues/PR GitHub pour l'avancement, `DEV_LOG.md` pour les mesures terrain |
| `.claude/settings.json` (commandes autorisées, `git push` sur `main` interdit) | à ajouter (`T-000`) |

## 6. Coûts

| Poste | Coût | Usage |
| :--- | :--- | :--- |
| Claude Pro (par personne) | ~20 €/mois | Claude Code : Rust, FFI, revues, CTO léger |
| Google AI Pro (compte personnel, pas Workspace) | ~20 €/mois | Antigravity : lecture de gros SDK, MSL, revues croisées |
| OpenRouter prépayé | 10–20 $ | arbitrages ponctuels, plafonné dans `dispatch.py` |
| Crédits d'usage Claude (option) | plafond à fixer | Fable 5.2 dans Claude Code pour les points durs (USB isochrone, synchro GPU) |

Bascule vers un plan supérieur seulement si le plafond de 5 h bloque plus de 3 fois par semaine.

## 7. Premier jour

1. bob : dépôt privé `kinect-metal`, kinbim dans `legacy/`, un dump Redis d'une séance réelle, le code d'acquisition actuel (KinStream).
2. Associé : abonnements, `setup_all.sh`, `[READY]`, clone, `claude` à la racine du dépôt.
3. Ensemble : trancher `CR-001`, `CR-002`, `CR-005`.
4. Premier ticket : `T-005` (codec v1), puis `T-006` (rejeu) et `T-150` (kinbim arm64). Dès qu'une Kinect v2 est branchée : `T-201`.
