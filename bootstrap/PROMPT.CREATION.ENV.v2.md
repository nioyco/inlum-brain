# PROMPT CREATION D'ENVIRONNEMENT (v2 — Multi-Harnais, Collaboratif & Extensible)

Ce prompt permet de générer un environnement de travail complet, local sur un Mac hôte et exploitable à distance en collaboration à deux, pilotable indifféremment depuis **Antigravity**, **Claude Code** ou **Claude Desktop**.

---

## 0. Paramètres à adapter avant exécution

Remplace ces valeurs avant de lancer le prompt :

- `WORKSPACE_ROOT`: `$HOME/work/inlum` (racine commune dans le dossier utilisateur du Mac hôte — **ne pas** utiliser `/work/...` car `/` est en lecture seule sous macOS SIP, ni `~/Documents` pour éviter les blocages Full Disk Access de `sshd`)
- `PROJECT_NAME`: `core` (nom du premier dépôt projet)
- `GITHUB_ORG_OR_USER`: `<ton-compte-ou-org-github>`
- `SUBSCRIPTION_TIER`: `starter_40eur` (`Claude Pro 20 EUR` + `Google AI Pro 20 EUR`, évolutif vers Ultra)
- `ENABLE_OPENROUTER`: `false` (passer à `true` si clé OpenRouter ajoutée pour overflow / Grok 4.6 / GPT-6.2)
- `ENABLE_PHASE2_DOMAINS`: `false` (`false` = projet d'abord ; `true` = ajoute les 6 domaines business/hardware)

---

## 1. Instructions selon le harnais utilisé

Exécute la procédure ci-dessous selon l'outil dans lequel tu reçois ce prompt :

- **Si tu es dans Claude Code (terminal)** :
  1. Exécute d'abord `bash bootstrap_host.sh --check-only` pour auditer les programmes déjà installés et ceux qui manquent.
  2. Présente le bilan `[OK]` / `[MISSING]` à l'utilisateur et demande validation avant d'installer les paquets manquants (`--install`).
  3. Crée l'arborescence, les fichiers de contrôle, les règles agents, les skills et les hooks Git.
- **Si tu es dans Antigravity (IDE ou CLI)** :
  1. Utilise `run_command` pour lancer `bash bootstrap_host.sh --check-only`.
  2. Installe uniquement les composants manquants validés par l'utilisateur.
  3. Génère les fichiers avec `write_file` (ou via `bootstrap_host.sh`), initialise `graphify` sur le repo projet et vérifie la configuration MCP locale (`graphify`, `Context7`, etc.).
- **Si tu es dans Claude Desktop** :
  1. Si un serveur MCP Filesystem / Terminal (ou mode Cowork/Code) est actif, exécute la même séquence que Claude Code.
  2. Si aucun accès shell n'est disponible, génère les fichiers demandés (ou fournis le bloc prêt à exécuter) et donne à l'utilisateur les commandes exactes à lancer dans Ghostty/Terminal :
     - `cd <dossier-contenant-bootstrap_host.sh>`
     - `bash bootstrap_host.sh --check-only`
     - `bash bootstrap_host.sh --install --root "$HOME/work/inlum" --project <PROJECT_NAME>` (ajouter `--with-phase2` si `ENABLE_PHASE2_DOMAINS=true`)

---

## 2. Audit et installation des prérequis (ne rien réinstaller inutilement)

Avant toute installation, vérifie la présence de chaque outil et n'installe que ce qui manque :

- **Socle développeur macOS** : `xcode-select`, `brew`, `git`, `gh`, `uv`, `python3`, `node`, `rg` (ripgrep), `fd`, `jq`
- **Collaboration & accès distant** : `tmux`, `mosh`, `tailscale`, macOS Remote Login (SSH), anti-veille (`caffeinate` / `pmset`)
- **Harnais IA & contexte partagé** :
  - `claude` (Claude Code)
  - `codex` (optionnel en Phase 1, prêt si installé)
  - `agy` / Antigravity (mode CLI sans IDE pour workers + IDE optionnel pour review visuelle et panneaux MCP)
  - `graphify` (CLI + MCP, partage de la carte du code entre tous les agents)
- **Applications GUI** : `Obsidian`, `Ghostty` (terminal principal), `Cursor` ou `Antigravity IDE` (review de diffs visuels)

---

## 3. Architecture des dossiers et du Vault Obsidian

Séparer le **Brain** (vault Obsidian, repo Git privé dédié) des **repos de code** et des **worktrees** d'isolation :

```text
<WORKSPACE_ROOT>/
├── brain/                            # Vault Obsidian (repo Git prive dedie)
│   ├── 00_Control/
│   │   ├── 01_Arbitrator_Prompt.md   # Regles d'arbitrage et routage du CTO
│   │   ├── 02_Checkpoint_Template.md # Modele Stop & Restart (CHK-YYYYMMDD-HHmm)
│   │   ├── 03_Quota_Ledger.md        # Suivi quotas & declencheurs d'upgrade
│   │   ├── 04_Worker_Codex.md        # Prompt de demarrage worker Codex
│   │   ├── 05_Worker_Antigravity.md  # Prompt de demarrage worker Antigravity
│   │   └── dispatch.py               # Optionnel : appels API one-shot (OpenRouter/Gemini)
│   ├── 01_Ops/
│   │   ├── MasterRoadmap.md          # Vision & jalons (ecriture CTO uniquement)
│   │   ├── Now.md                    # Etat courant (ecriture CTO uniquement)
│   │   ├── Kanban.md                 # Board Obsidian Kanban par lanes
│   │   ├── tasks/                    # 1 fichier par ticket (T-001.md) — remplace team.md unique
│   │   └── reports/
│   │       ├── claude/               # Rapports lanes Claude
│   │       ├── codex/                # Rapports Codex
│   │       └── antigravity/          # Rapports Antigravity
│   ├── 02_Checkpoints/               # Snapshots de coupe-circuit
│   ├── 03_Architecture/              # ADR numerotes & schemas techniques
│   ├── 04_Domains/                   # Phase 1 : Software, Web, Algo_Math
│   │                                 # Phase 2 (a la demande) : Electronics, Physical_Design,
│   │                                 #   Jurism_FR_EU, Accounting_PCG_TVA, Sourcing_Prod, Admin_Ops
│   └── 99_Archive/                   # Archives de milestones
├── repos/
│   └── <PROJECT_NAME>/               # Repo Git prive du projet
│       ├── AGENTS.md                 # Source de verite unique pour tous les agents
│       ├── CLAUDE.md                 # Pointeur vers AGENTS.md + regles CTO Claude Code
│       ├── GEMINI.md                 # Pointeur vers AGENTS.md + regles Antigravity
│       ├── .agents/skills/           # Skills projet partages (handoff, adr)
│       └── graphify-out/             # Graphe de connaissance (mis a jour par hook git)
└── worktrees/                        # Isolation git worktree (1 branche par agent/humain)
    ├── wt-cto/
    ├── wt-codex/
    ├── wt-antigravity/
    └── wt-human-remote/
```

---

## 4. Règles à écrire dans `AGENTS.md` (source unique) et `CLAUDE.md`

### Gouvernance CTO & Bus de communication
- **CTO unique** : Claude Code (Fable 5.2 en mode Ultra, ou Opus/Sonnet en mode Starter 40 EUR) est le **seul** autorisé à modifier `MasterRoadmap.md`, `Now.md` et à distribuer des tickets dans `brain/01_Ops/tasks/`.
- **Pas de `team.md` monolithique** : chaque tâche est un fichier `brain/01_Ops/tasks/T-XXX.md`. Chaque worker écrit son compte-rendu uniquement dans son dossier `brain/01_Ops/reports/<agent>/T-XXX-report.md`.
- **Aucune communication inter-workers** : Codex et Antigravity ne dialoguent jamais entre eux ; tout remonte au CTO.
- **Archivage régulier** : à chaque milestone validé, le CTO archive les tickets/rapports terminés dans `brain/99_Archive/` pour garder un contexte propre.

### Routage des modèles & Coupe-circuits
| Lane | Usage | Modèles cibles (Full) | Modèles Starter (40 EUR) | Cap strict |
| :--- | :--- | :--- | :--- | :--- |
| **Lane 0 — CTO / Arbitrage** | Découpage, specs, dispatch, revue d'archi | Fable 5.2 (Medium) | Opus / Sonnet (Claude Pro) | 3–5 min |
| **Lane 1 — Hyper-complexe** | Algo dur, bugs bloquants, archi critique | Fable 5.2 (High) / Neon (Effort élevé) | Neon (Google AI Pro) / Opus | 20 min ou 2 échecs tests |
| **Lane 2 — Complexe** | Code cœur, refacto multi-fichiers, revue croisée | Opus 5.5 / Neon (Std) / Astra 6.2 | Opus / Neon | 12–15 min ou 3 échecs |
| **Lane 3 — Standard** | Features, UI, CRUD, tests, data/docs | Sonnet / Hydrogen | Sonnet / Hydrogen | 6–10 min |
| **Lane 4 — Bâtisseurs** | Scraping, recherche ciblée, boilerplate, résumés | Haiku / Flash | Haiku / Flash | 5 min |

- **Fallback quota** : `Fable -> Neon High -> Astra` ; `Opus -> Astra -> Neon` ; `Sonnet -> Hydrogen` ; `Haiku -> Flash`.
- **Coupe-circuit de contexte (obligatoire)** : ne jamais laisser une session dépasser **120k–150k tokens actifs**, **15–20 minutes** ou **2–3 échecs de tests consécutifs**. En cas de dépassement : `STOP` -> créer un checkpoint `CHK-YYYYMMDD-HHmm.md` dans `brain/02_Checkpoints/` (faits vérifiés, cause racine, impasses à ne pas répéter, prochaine action atomique) -> relancer une session fraîche.

### Standards d'ingénierie, langue et sécurité
- **Langue** : répondre à l'utilisateur dans sa langue (principalement français, ou anglais). Utiliser strictement l'**anglais** pour le code, la documentation, les commits, les commentaires et le vault Obsidian.
- **Emoji** : aucun emoji dans le code, la doc, les commits et le vault.
- **Qualité du code** : fonctions courtes et faciles à déboguer ; découper les gros fichiers monolithiques en modules lisibles ; aucun TODO ni mock stub laissé en place ; exécuter le compilateur/linter/tests après chaque modification.
- **Sécurité Git** : jamais de `git push`, `git push --force`, `gh repo` ou `git reset --hard` autonome sans validation humaine. Chaque agent travaille dans son `git worktree` sur une branche `agent/<agent>-<task-id>`.
- **Contexte partagé (Graphify)** : toujours interroger `graphify query` / MCP `graphify` avant de parcourir le repo en brut ; `graphify-out/` est gitignoré par worktree et mis à jour automatiquement par hook Git `post-commit` / `post-merge` (AST-only, zéro coût API, zéro conflit de merge entre worktrees).
- **Délégation à des sous-agents** : tout sous-agent interne lancé par Claude Code ou Antigravity doit recevoir explicitement la règle `graphify query` et son chemin de `worktree` dédié.
- **Secrets** : jamais dans Git ni dans `brain/`. Stocker dans `~/.config/inlum/secrets.env` (`chmod 600`), chargé automatiquement par `dispatch.py`.

---

## 5. Prompts de démarrage des Workers (à sauvegarder dans `brain/00_Control/`)

### Prompt Worker Codex (`04_Worker_Codex.md`)
- Lire `AGENTS.md` et le contexte projet dans `<WORKSPACE_ROOT>/brain/01_Ops/Now.md`.
- Travailler uniquement dans le worktree `<WORKSPACE_ROOT>/worktrees/wt-codex`.
- Traiter uniquement les tickets assignés dans `brain/01_Ops/tasks/` avec `assignee: codex`.
- Utiliser `graphify` avant d'explorer le code brut et lancer les tests avant chaque rapport.
- Écrire le rapport uniquement dans `brain/01_Ops/reports/codex/<task-id>-report.md`. Ne jamais modifier `MasterRoadmap.md` ni `Now.md`, et ne jamais communiquer directement avec Antigravity.

### Prompt Worker Antigravity (`05_Worker_Antigravity.md`)
- Lire `AGENTS.md` et `<WORKSPACE_ROOT>/brain/01_Ops/Now.md`.
- Travailler uniquement dans le worktree `<WORKSPACE_ROOT>/worktrees/wt-antigravity`.
- Traiter uniquement les tickets assignés dans `brain/01_Ops/tasks/` avec `assignee: antigravity`.
- Interroger le MCP `graphify` en priorité, respecter le coupe-circuit (15–20 min / 150k tokens) et exécuter les tests.
- Écrire le rapport uniquement dans `brain/01_Ops/reports/antigravity/<task-id>-report.md`. Ne jamais modifier `MasterRoadmap.md` ni `Now.md`, et ne jamais communiquer directement avec Codex.

---

## 6. Collaboration locale + accès distant sur le Mac hôte

Configurer le Mac hôte (où travaille physiquement l'associé) pour permettre le travail collaboratif à distance :
1. **Modèle de compte macOS** : utiliser le **même compte macOS** sur le Mac hôte via Tailscale + SSH (partage propre de `~/work/inlum`, `tmux`, `gh`, `claude`, `~/.config/inlum/secrets.env`). L'associé distant signe ses commits avec son identité Git dans son worktree `wt-human-remote`.
2. **Réseau** : Tailscale (`tailscale-app`) actif sur le Mac hôte et sur le poste distant (zéro port exposé).
3. **Énergie** : branché sur secteur + réglage `pmset` / Amphetamine (un simple `caffeinate` ne survit pas à la fermeture du capot ou à un redémarrage).
4. **Accès SSH + `tmux` groupé** : activer Remote Login (SSH) sur macOS ; lancer la session principale `tmux new -s inlum`, et pour le second poste se connecter en session groupée (`tmux new-session -t inlum`) afin de ne pas rétrécir la fenêtre de l'autre écran. Si le pare-feu macOS bloque les ports UDP `60000-61000` de `mosh`, utiliser `ssh + tmux` en repli.
5. **IDE distant** : Cursor / Antigravity / VS Code en Remote-SSH sur le worktree dédié (`wt-human-remote`).
6. **Obsidian sans conflits Git** : faire le commit initial dans `brain/` et lier le repo privé GitHub. Activer **Obsidian Git** en auto-push sur **une seule machine** (le Mac hôte) et en pull/édition ponctuelle côté distant (ou lecture via Remote-SSH) pour éviter les conflits sur `Kanban.md` et `Now.md`.

---

## 7. Validation finale attendue

Avant de conclure l'installation, vérifier et afficher :
1. Le tableau `[OK]` / `[MISSING]` des outils installés.
2. L'arborescence créée sous `<WORKSPACE_ROOT>`.
3. La confirmation que `git status`, `graphify` et les hooks Git sont opérationnels.
4. Les éventuelles actions manuelles restantes (connexion `gh auth login`, connexion Tailscale, activation des plugins dans Obsidian).
