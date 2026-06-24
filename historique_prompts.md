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

## 2026-06-24 — #3 — Liste d'applis vide + question sur le skill

**Prompt :** L'appli se lance mais aucune appli n'apparaît (même avec une vidéo YouTube). Et : les futures conversations verront-elles le skill automatiquement, ou faut-il toujours le rappeler ? Que faire pour qu'il s'applique automatiquement ?

**Réponse (résumé) :** Diagnostic : Core Audio renvoie bien 30 applis (vérifié via logs), donc la couche données est OK. Le vrai bug est l'affichage — dans une fenêtre `MenuBarExtra`, une `ScrollView` n'a pas de hauteur intrinsèque et s'effondre à 0 px → lignes invisibles. Corrigé avec une hauteur calculée. Côté skill : il est dans le bon dossier ; il n'était pas chargé ici car créé (01:47) après le début de la session (~01:34). Les futures conversations le verront automatiquement ; pour fiabiliser le *déclenchement*, sa `description` a été rendue explicite.

**Modifications :**
- `ContentView.swift` : hauteur calculée sur la `ScrollView` (`min(count*58+12, 460)`) pour qu'elle ne s'effondre plus.
- `AudioProcess.swift` : filtre durci (`bundleID` non vide), logs de debug ajoutés puis retirés.
- `AppMixerApp.swift` : AppDelegate de diagnostic ajouté puis retiré.
- Skill `structure-projet-base` : `description` réécrite pour un déclenchement automatique fiable.

**Objectif :** Afficher réellement la liste des applis dans le mélangeur, et clarifier/fiabiliser le chargement automatique du skill pour les prochaines sessions.

---

## 2026-06-24 — #4 — FaceTime coupé au toggle + VU-mètre + sécurité moteur

**Prompt :** Les sliders fonctionnent. Mais quand j'active le toggle d'une appli, le son de l'appel FaceTime est coupé immédiatement, sans même toucher au slider (les appels sont détectés comme "avconferenced"). Aussi : la description du skill n'a pas changé, donne-moi le texte à copier-coller.

**Réponse (résumé) :** Cause : activer le toggle crée le tap qui coupe la sortie d'origine de l'appli ; si notre moteur n'arrive pas à rejouer le son (échec de l'aggregate ou format), l'appli reste muette — et le code laissait le tap actif même en cas d'échec. Corrigé : teardown complet en cas d'erreur (l'appli retrouve son son) + ajout d'un VU-mètre par appli pour voir si le tap capte réellement l'audio. Skill : le fichier est dans un dossier de session (copie probablement non canonique), d'où l'absence de changement visible → texte fourni pour copier-coller dans l'éditeur de skills.

**Modifications :**
- `ProcessTapEngine.swift` : `rebuild()` fait un teardown complet si l'aggregate/démarrage échoue (plus d'appli laissée muette) ; mesure du niveau crête capté par tap (`inputPeaks`) ; `peakByProcess()`.
- `MixerViewModel.swift` : `@Published levels` + timer VU-mètre ~12 Hz.
- `ContentView.swift` : composant `LevelMeter` (barre de niveau) affiché sous le slider des applis contrôlées.

**Objectif :** Empêcher qu'activer une appli ne coupe définitivement son son, et donner un moyen visuel de diagnostiquer la capture (notamment pour FaceTime/avconferenced).

---

## 2026-06-24 — #5 — Boost 200 %, filtre applis actives, reset, install + repo public

**Prompt :** Ajouter un boost de son jusqu'à 200 % ; supprimer l'ancienne appli AppMixer (dans /Applications) et la remplacer par la nôtre ; ajouter un toggle pour n'afficher que les applis qui émettent du son ; un bouton de reset de tous les sons ; passer le repo en public. + confirmation sur le déclenchement auto du skill.

**Réponse (résumé) :** Toutes les features ajoutées. Ancienne appli (datée du 19 juin, même bundle id) repérée dans /Applications, supprimée et remplacée par notre build signé. Repo passé en public. Confirmation : dans une NOUVELLE conversation (démarrée après l'enregistrement du skill), il sera chargé automatiquement et se déclenchera quand un projet de code commence — pas besoin de le rappeler.

**Modifications :**
- `MixerViewModel.swift` : `maxVolume = 2.0`, `showOnlyActive`, `resetAll()`, `visibleChannels`.
- `ContentView.swift` : slider 0–200 % (teinte orange + gras > 100 %), boutons filtre et reset dans l'en-tête, filtrage des lignes affichées.
- `ProcessTapEngine.swift` : écrêtage de sécurité ±1.0 après mixage (évite la saturation en boost).
- `install.sh` (build + installe dans /Applications), `README.md` ajoutés.
- Appli remplacée dans /Applications ; dépôt GitHub passé en public.

**Objectif :** Étendre les capacités (boost, filtrage, reset), simplifier l'usage (appli dans /Applications) et ouvrir le projet au public.

---
