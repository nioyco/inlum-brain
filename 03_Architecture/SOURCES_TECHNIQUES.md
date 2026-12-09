# Sources & références techniques — `kinect-metal`

*Répertoire vivant des liens, SDKs, dépôts GitHub et pistes techniques pour le portage Apple Silicon (Mac Studio / MacBook) : openFrameworks, GVDB/NanoVDB → Metal, Redis, Orbbec Femto Mega PoE, Kinect v2, Azure Kinect DK, et calibration multi-caméras.*

---

## 1. OpenFrameworks (Apple Silicon) & Compute Metal

- **ofxOrbbec** *(compatible openFrameworks v0.12)* : https://github.com/design-io/ofxOrbbec
- **Point d'attention Apple Silicon (OpenGL 4.1 vs Metal) :** sous macOS arm64, OpenGL est plafonné à la version 4.1 (pas de compute shaders GLSL via `ofShader`). Pour exécuter du compute GPU depuis openFrameworks 0.12 sur Mac Studio :
  - écrire les kernels dans des fichiers `.metal` + un wrapper Objective-C++ (`.mm`) directement dans `src/` du projet Xcode OF, en liant `Metal.framework` et `MetalKit.framework` ;
  - ou explorer **TrussC** *(alternative inspirée d'openFrameworks ciblant nativement Metal via Sokol)* : https://trussc.org
- **Client Redis C++ pour openFrameworks sur macOS :**
  - **redis-plus-plus** *(C++17, `brew install hiredis redis-plus-plus`)* : https://github.com/sewenew/redis-plus-plus
  - **hiredis** *(base C)* : https://github.com/redis/hiredis
  - *Conseil intégration OF :* utiliser un `ofThread` dédié pour la lecture binaire sur Unix Socket (`/tmp/redis.sock`) afin de ne jamais bloquer `ofApp::update()`, avec double-buffer vers `ofMesh` / VDB.

---

## 2. Portage / Alternatives à NVIDIA GVDB (VDB GPU sur Apple Silicon Metal)

NVIDIA GVDB repose sur CUDA (non disponible sur Apple Silicon). Pistes exploitables sur mémoire unifiée M1–M4 :
- **OpenVDB / NanoVDB (AcademySoftwareFoundation)** — structure de grille voxel creuse orientée GPU (`NanoVDB.h`, C++11/C99 portable CPU + mapping mémoire linéaire direct vers `MTLBuffer`) : https://github.com/AcademySoftwareFoundation/openvdb
- **nanovdb-rs** *(parser & sampler `.nvdb` zero-copy natif en Rust, compile directement en arm64)* : https://github.com/ototoi/nanovdb-rs
- **Avantage Mémoire Unifiée Apple Silicon :** pas de transfert PCIe hôte ↔ GPU. Un buffer linéaire VDB/grille creuse alloué en `MTLResourceStorageModeShared` est directement lisible/modifiable par les shaders Metal (`.metal`) et par le CPU (C++ / Rust).

---

## 3. Orbbec Femto Mega (PoE) — SDK, Rust FFI, transformation & modes

- **OrbbecSDK v2 (officiel, support natif macOS Apple Silicon arm64)** : https://github.com/orbbec/OrbbecSDK_v2
- **Bindings Rust pour OrbbecSDK v2 :**
  - **orbbec-sdk-rs** *(API Rust sûre haut niveau sur C FFI v2, crate `orbbec-sdk`)* : https://github.com/danielstuart14/orbbec-sdk-rs
  - **orbbec-sdk-sys** *(bindings bas niveau FFI compilant la C API v2)* : https://crates.io/crates/orbbec-sdk-sys
- **Exemple `Sample-Transformation` (Orbbec SDK C++)** : https://github.com/orbbec/OrbbecSDK/blob/main/examples/cpp/Sample-Transformation/Transformation.cpp
- **Spécifications matérielles & modes Depth (Orbbec Femto Mega)** : https://doc.orbbec.com/documentation/Orbbec%20Femto%20Mega%20Documentation/Femto%20Mega%20Hardware%20Specifications#bkmrk-4.-depth-camera-supp

### Notes techniques Orbbec à garder en tête
- **Orbbec SDK > v1.9.3 :** correction automatique intégrée.
- **Distorsion Wide FoV :** à tester avec `CoordinateTransformHelper`.
- **FPS / Fluidité :** gestion par **ring buffer**.
- **Synchronisation matérielle via connecteur GPIO 8 broches :**
  - 1 maître et jusqu'à 8 esclaves possibles ;
  - synchronisation par câble et hub dédié ;
  - synchronisation RGB + profondeur *(paramètres de luminosité/exposition à fixer)*.

---

## 4. Synchronisation & calibration extrinsèque multi-caméras

- **Documentation officielle — Synchronize Multiple Femto Mega Devices** : https://doc.orbbec.com/documentation/Orbbec%20Femto%20Mega%20Documentation/Synchronize%20Multiple%20Femto%20Mega%20Devices
- **Tutoriel Timestamps (`OrbbecSDK_v2`)** : https://github.com/orbbec/OrbbecSDK_v2/blob/main/docs/tutorial/timestamp.md
- **Exemple officiel Orbbec — Multi-Device Synchronization** : https://github.com/orbbec/Multi-Device-Synchronization-Example
- **Orbbec Multi-Camera (GitHub)** : https://github.com/AKL717/Orbbec-multi-camera
- **OrbbecSDK Multicam Extrinsic Calibration (GitHub)** : https://github.com/Deep-In-Sight/OrbbecSDK_Multicam_Extrinsic
- **k4a-calibration (Azure Kinect — ChArUco/AprilTag + Open3D Colored ICP → JSON/PLY)** : https://github.com/stytim/k4a-calibration
- **extrinsicCalibration (scripts Python ChArUco → matrice rigide 3D)** : https://github.com/t-walker-21/extrinsicCalibration
- **Publication Uni Bremen — *Fast, Accurate and Robust Registration of Multiple Depth Sensors Without Need*** *(calibration avec cible + ICP de raffinement)* : https://cgvr.cs.uni-bremen.de/papers/the_visual_computer/tvc_registration.pdf

---

## 5. Socle projet, Kinect v2 & Azure Kinect DK

- **Repo bootstrap & vault du projet (`inlum-brain`)** : https://github.com/nioyco/inlum-brain
- **libfreenect2 (Kinect v2 — compiler sous macOS arm64 avec `-DENABLE_VIDEOTOOLBOX=OFF`)** : https://github.com/OpenKinect/libfreenect2
- **fcjr/dk-link (transport USB Azure Kinect sous macOS Apple Silicon)** : https://github.com/fcjr/dk-link
- **jncronin/no-de (décodage ToF Azure Kinect open-source)** : https://github.com/jncronin/no-de
- **Azure-Kinect-Sensor-SDK (Microsoft, MIT)** : https://github.com/microsoft/Azure-Kinect-Sensor-SDK
