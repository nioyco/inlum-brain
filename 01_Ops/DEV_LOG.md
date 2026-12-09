# Journal de développement (DEV LOG) — `kinect-metal`

*À éditer librement (à la main dans Obsidian ou via Antigravity / Claude) après chaque session de test, d'architecture ou d'intégration matérielle. Permet de garder la mémoire terrain du projet.*

---

## Modèle d'entrée (copier-coller)

```markdown
## [AAAA-MM-JJ] — <Titre court de la session>
- **Contexte / Partie :** Partie 1 / Partie 2 / Partie 3 (Ticket `T-XXX` si applicable)
- **Matériel testé :** (ex: Mac Studio M2, 2× Azure Kinect, Kinect v2, Femto Mega PoE)
- **Ce qui a été fait / validé :**
  - ...
- **Mesures réelles :** FPS = ... | Latence = ... ms | Charge CPU/GPU = ... | Drops = ...
- **Blocages / Surprises terrain :**
  - ...
- **Décisions / Ajustements proposés :** (renvoyer vers `01_Ops/CHANGE_REQUESTS.md` si impact roadmap)
  - ...
```

---

## [Initialisation] — Mise en place du socle & vault local
- **Contexte :** Lancement du projet `kinect-metal` sur macOS Apple Silicon en s'appuyant sur le moteur existant (openFrameworks + adaptation NVIDIA GVDB).
- **Matériel dispo au démarrage :** Azure Kinect DK + Kinect v2 (Orbbec Femto Mega PoE à venir).
- **Prochaine action :** Exécuter `setup_all.sh`, valider le contrat binaire Redis + la stratégie GVDB→Metal, puis lancer `T-001` à `T-004`.
