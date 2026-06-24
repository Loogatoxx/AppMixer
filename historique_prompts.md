# Historique des prompts — AppMixer

> Fichier maintenu automatiquement (skill `structure-projet-base`).
> Pour chaque requête : le prompt, le résumé de la réponse, les modifications, l'objectif.

---

## 2026-06-24 — #1 — Création du mélangeur de son

**Prompt :** Faire un mélangeur de son pour régler le volume des différentes applis sur Mac, surtout les appels FaceTime, avec une interface à sliders.

**Réponse (résumé) :** Expliqué que macOS n'offre pas de volume par appli via API publique. Plutôt que de réutiliser Background Music (refus du user), on construit la solution maison avec les **process taps** de Core Audio (macOS 14.2+) — pas de pilote kernel à signer. Vérifié que l'API fonctionne sur macOS 26.

**Modifications :**
- Création du package Swift `AppMixer` (`Package.swift`).
- `CoreAudio+Helpers.swift` : helpers de lecture des propriétés Core Audio.
- `AudioProcess.swift` : énumération des applis audio (`kAudioHardwarePropertyProcessObjectList`).
- `OutputDevice.swift` : liste des périphériques de sortie.
- `ProcessTapEngine.swift` : moteur de tap + aggregate device + IOProc temps réel appliquant le gain par appli.
- `MixerViewModel.swift` + `ContentView.swift` + `AppMixerApp.swift` : UI SwiftUI menu-bar avec sliders/mute par appli.
- `build.sh` : assemblage et signature ad-hoc de `AppMixer.app`.

**Objectif :** Permettre de régler le volume de chaque appli (dont FaceTime) indépendamment, via une interface à sliders.

---

## 2026-06-24 — #2 — Correction du crash au clic + détection du skill

**Prompt :** Au clic depuis le Finder/terminal, rien ne se passe — régler le problème. Et : peux-tu voir le nouveau skill créé (à propos de github) ?

**Réponse (résumé) :** Diagnostic via crash logs : `readArray` plantait sur un `unsafeBitCast` entre types de tailles différentes (`UInt` 8o vs `AudioObjectID` 4o), au moment de l'init du modèle (différée au clic). Corrigé. Skill `structure-projet-base` trouvé (porte sur l'init GitHub + ce fichier d'historique) ; appliqué à partir de maintenant.

**Modifications :**
- `CoreAudio+Helpers.swift` : `readArray` réécrit avec un buffer brut correctement aligné/typé (fin du crash).
- `.gitignore` créé.
- `historique_prompts.md` créé (ce fichier).
- Initialisation du dépôt GitHub (privé).

**Objectif :** Rendre l'appli lançable, et mettre en place le workflow GitHub + journalisation demandé par le user.

---
