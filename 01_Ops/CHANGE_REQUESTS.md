# Ajustements, pivots & demandes d'évolution (`CHANGE_REQUESTS.md`)

> **Règle d'or :** le plan initial est une **proposition vivante**, jamais une prison.
> Dès que tu repères en codant ou sur le matériel réel un meilleur choix technique, une étape à déplacer, un format à simplifier ou une nouvelle contrainte (ex. côté openFrameworks / GVDB / calibration), note-le ici en 3 lignes.
> Ensuite, dis simplement à **Antigravity** ou **Claude** : *« Lis `01_Ops/CHANGE_REQUESTS.md` et mets à jour la roadmap et les tickets en conséquence. »*

---

## En cours de discussion / À arbitrer au lancement

### CR-001 — Format binaire exact du blob Redis consommé par la VDB
- **Statut :** `À valider`
- **Question :** Préfère-t-on recevoir dans openFrameworks/VDB des nuages en `i16` (millimètres, 6 octets/pt, -50 % bande passante) ou directement en `f32` (mètres, 12 octets/pt, zéro conversion côté lecteur) ?
- **Décision retenue :** *(à compléter ensemble)*

### CR-002 — Stratégie Apple Silicon pour la VDB (existant GVDB/CUDA)
- **Statut :** `À valider`
- **Question :**
  - Option A : Nouveau projet **openFrameworks 0.12 arm64** + bridge `.mm`/`.metal` pour porter les kernels critiques de la VDB vers Metal Compute.
  - Option B : Hybride transitoire (garder la machine CUDA actuelle en consommateur temporaire pendant qu'on valide le flux Redis multi-caméras, puis basculer sur Mac Studio).
- **Décision retenue :** *(à compléter ensemble)*

### CR-003 — Démarrer sur Kinect v2 / Azure (pas d'Orbbec pour l'instant)
- **Statut :** `Validé` (bob, 9 déc. 2026)
- **Impact :** Partie 1 / Architecture
- **Constat terrain :** les Femto Mega ne sont pas encore livrées ; le parc disponible est Kinect v2 + Azure.
- **Changement souhaité :** première chaîne réelle = Kinect v2 via `libfreenect2` natif (FFI) → Redis, portage Rust/Metal ensuite avec `libfreenect2` en oracle. Azure : spike transport + calibration seulement. Orbbec à réception.

### CR-004 — Compatibilité avec le format Redis actuel de kinbim (v1)
- **Statut :** `Proposé`
- **Impact :** Architecture
- **Constat terrain :** kinbim lit déjà `latest:` / `second:` / `validPts:` / `validContent:` ; le format v2 prévu (`cloud:<cam>:latest`, xyz monde) casserait toutes les productions.
- **Changement souhaité :** le démon publie v1 (crate `cam-legacy`) et v2 côte à côte ; la pose monde reste côté consommateur en v1.

### CR-005 — Dépôt de code privé sur GitHub + relais entre machines
- **Statut :** `Proposé`
- **Impact :** Organisation
- **Constat terrain :** `setup_all.sh` crée `repos/kinect-metal` en local seulement ; le suivi à distance dépend d'un accès SSH au Mac hôte. `inlum-brain` est public.
- **Changement souhaité :** dépôt privé `kinect-metal` sur GitHub, une PR par ticket, CI ; `setup_all.sh` clone le dépôt s'il existe ; passer `inlum-brain` en privé ou n'y laisser aucune donnée de production.

---

## Modèle pour ajouter un ajustement

```markdown
### CR-XXX — <Titre court>
- **Statut :** `Proposé` | `Validé` | `Rejeté`
- **Impact :** Partie 1 / Partie 2 / Partie 3 / Architecture
- **Constat terrain :** (ce que tu as observé)
- **Changement souhaité :** (ce qu'on modifie dans le plan, un ticket ou le code)
```
