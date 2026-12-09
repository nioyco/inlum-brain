# Master Roadmap — `kinect-metal` *(vivante & ajustable librement)*

> **Note de flexibilité :** Aucune durée ni date n'est figée. Le développeur principal peut réordonner, fusionner ou modifier n'importe quel lot ou ticket directement ici ou via `01_Ops/CHANGE_REQUESTS.md`.
>
> **Révision du 9 déc. 2026 (`CR-003`, `CR-004`, `CR-005`) :** pas d'Orbbec pour l'instant, on démarre sur Kinect v2 et Azure ; le format Redis de kinbim (v1) devient une cible de compatibilité ; le dépôt de code vit sur GitHub (privé) pour le relais entre les deux Mac et le cloud.

---

## PARTIE 1 — Socle d'acquisition, déport Mac & fusion volumétrique (VVDB)

### Lot 0 — Sans caméra (faisable tout de suite, sur n'importe quelle machine)
- [ ] `T-000` : Dépôt privé `kinect-metal` sur GitHub, CI (clippy, tests, compilation `.metal` sur runner macOS), `CLAUDE.md` / `AGENTS.md` / `GEMINI.md`
- [ ] `T-005` : `cam-legacy` — codec Rust du format Redis v1 de kinbim (`validPts` / `validContent`), tests sur fichiers de référence
- [ ] `T-006` : `kin-replay` — rejouer un dump Redis réel (séance de production) dans un Redis local à la cadence d'origine
- [ ] `T-001` : Figer `ARCHITECTURE.md` + types `cam-core` (format v2 : `CR-001`)
- [ ] `T-002` : `RayLut` (Brown-Conrady 6KT + LegacyRadial3) et extrinsèques TOML
- [ ] `T-003` : `cam-metal` (unproject + compaction + triple buffering `Shared`)
- [ ] `T-004` : `cam-redis` (v1 + v2, TCP et Unix socket) + `cam-replay`
- [ ] `T-150` : kinbim (Verlatour-3) recompilé tel quel sur openFrameworks 0.12 arm64, alimenté par `kin-replay` — référence de non-régression

### Lot 1 — Kinect v2 (matériel disponible)
- [ ] `T-201` : `libfreenect2` natif Apple Silicon (`-DENABLE_VIDEOTOOLBOX=OFF`), Protonect à 30 i/s sur le Mac cible, arrêt propre ; évaluer `kinect4metal`
- [ ] `T-205` : `backend-kinectv2` étape A — FFI vers `libfreenect2` → `DepthSource` → Redis v1 ; **kinbim affiche une Kinect v2 branchée au Mac**
- [ ] `T-202` : Captures de référence `.krec` + sortie oracle CPU
- [ ] `T-203` / `T-204` : étape B — décodage ToF en Rust puis Metal, transport `libusb1-sys` / IOKit, comparés à l'oracle
- [ ] `T-206` : Deux Kinect v2 sur une machine (hub / second contrôleur) — test de faisabilité

### Lot 2 — Azure Kinect (matériel disponible, périmètre limité)
- [ ] `T-301` : Spike transport macOS (`fcjr/dk-link` + SDK MIT) : trames brutes à plein débit + dump de calibration
- [ ] `T-302` : R0 — audit licence/qualité `jncronin/no-de`, portage CPU puis Metal (NFOV non binné), mesure physique
- [ ] `T-303` / `T-304` : RE sous pare-feu puis R1 — **seulement** après Go/No-Go R0 et avis juridique

### Lot 3 — Orbbec Femto Mega (à réception)
- [ ] `T-101` : Backend `OrbbecSDK v2` (C FFI `libobsensor`), découverte PoE, ring buffer
- [ ] `T-102` : Profils bande passante 1 GbE & sync GPIO

### Lot 4 — Moteur volumétrique sur Apple Silicon
- [ ] `T-160` : Extraire le cœur de kinbim (décodage, filtres, VVDB, trackers) et le porter sur Metal, à sorties identiques au `T-150` (`CR-002`)

---

## PARTIE 2 — Calibration initiale & Zone d'interaction

- [ ] `T-250` : **Calibration multi-caméras** — cible commune (ChArUco / AprilTag) + raffinement Colored ICP (Open3D actuel, Python 3), export `4×4` TOML rechargé à chaud ; remplace les matrices codées en dur de kinbim
- [ ] `T-260` : **Zone d'interaction** — trackpad virtuel longitudinal (espace carré / rectangle), généralisation des zones public et trackers de kinbim

---

## PARTIE 3 — Zones dynamiques *(phase suivante)*

- [ ] `T-350` : Définition, redimensionnement et suivi à chaud de zones d'interaction au-dessus de la VVDB
