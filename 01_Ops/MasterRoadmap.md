# Master Roadmap — `kinect-metal` *(vivante & ajustable librement)*

> **Note de flexibilité :** Aucune durée ni date n'est figée. Le développeur principal peut réordonner, fusionner ou modifier n'importe quel lot ou ticket directement ici ou via `01_Ops/CHANGE_REQUESTS.md`.

---

## PARTIE 1 — Socle d'acquisition, déport Mac Studio & fusion volumétrique (VVDB / GVDB)

### Lot 1A — Socle commun & contrat Redis (Lancement)
- [ ] `T-001` : Figer `ARCHITECTURE.md` + format binaire Redis (`i16_mm` vs `f32`, cf. `CR-001`) et types `cam-core`
- [ ] `T-002` : Implémenter `RayLut` (Brown-Conrady 6KT / Wide FoV + LegacyRadial3) et extrinsèques TOML
- [ ] `T-003` : Implémenter `cam-metal` (`objc2-metal` unproject + compaction + triple buffering `Shared`)
- [ ] `T-004` : Implémenter `cam-redis` (Unix socket `/tmp/redis.sock`, `SET+PUB` / `XADD MAXLEN`) + `cam-replay`

### Lot 1B — Caméras disponibles immédiatement (Azure Kinect & Kinect v2)
- [ ] `T-101B` : **Azure Kinect DK** — Voie rapide Edge-Bridge réseau (depth officielle → Mac) ou spike natif `fcjr/dk-link` + `jncronin/no-de`
- [ ] `T-201` : **Kinect v2** — Spike USB 3 isochrone (`libusb1-sys` 4×128 vs IOKit) + oracle `libfreenect2` (`-DENABLE_VIDEOTOOLBOX=OFF`) + portage Metal

### Lot 1C — Arrivée Orbbec Femto Mega (PoE Gigabit)
- [ ] `T-101` : Backend `OrbbecSDK v2` (`orbbec-sdk-rs` / C FFI `libobsensor`), découverte PoE, ring buffer FPS, test `CoordinateTransformHelper` (Wide FoV)
- [ ] `T-102` : Profils bande passante 1 GbE (depth-only / MJPG + HW D2C) & test rapide `ofxOrbbec` v0.12 si pertinent

### Lot 1D — Framework Apple Silicon & fusion VVDB / GVDB
- [ ] `T-150` : Arbitrage `CR-002` : projet **openFrameworks 0.12 arm64** lecteur Redis (`redis-plus-plus` dans `ofThread`) + bridge `.mm`/`.metal` pour les kernels volumétriques (portage GVDB / NanoVDB sur mémoire unifiée Apple Silicon)

---

## PARTIE 2 — Calibration initiale & Zone d'interaction

- [ ] `T-250` : **Calibration initiale multi-caméras** — Cible commune (ChArUco / AprilTag) + raffinement ICP (Open3D / Uni Bremen / `k4a-calibration`), export matrices `4×4` TOML/JSON + sync GPIO 8 broches Orbbec (1 maître / 8 esclaves)
- [ ] `T-260` : **Zone d'interaction** — Trackpad virtuel longitudinal adapté à un espace **CARRÉ / RECTANGLE**, projeté depuis la VDB dans le repère monde calibré

---

## PARTIE 3 — Gestion des zones dynamiques *(prochaine phase de développement)*

- [ ] `T-350` : Définition, redimensionnement et suivi à chaud de zones d'interaction dynamiques au-dessus de la VDB (sans toucher aux drivers ni à la calibration)
