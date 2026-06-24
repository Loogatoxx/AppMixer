# AppMixer

Un **mélangeur de son par application** pour macOS — règle le volume de chaque appli
indépendamment (Safari, Spotify, Discord, et même les appels FaceTime), directement
depuis une petite fenêtre dans la barre de menus, avec des sliders.

macOS n'offre pas de volume par application via une API publique. AppMixer le fait
**sans pilote kernel** grâce aux **process taps** de Core Audio (macOS 14.2+) : pour
chaque appli contrôlée, on capte son audio via un *tap* (qui coupe sa sortie d'origine),
puis on le rejoue au volume choisi vers le périphérique de sortie. Un *aggregate device*
privé et un IOProc temps réel font le mixage.

## Fonctionnalités
- 🎚️ Volume par appli, de 0 à **200 %** (mode boost).
- 🔇 Mute individuel.
- 📊 VU-mètre par appli (niveau réellement capté).
- 🎧 Choix du périphérique de sortie.
- 👁️ Filtre « n'afficher que les applis qui jouent du son ».
- ↩️ Bouton de réinitialisation de tous les volumes.

## Prérequis
- macOS 14.2 ou plus récent (testé sur macOS 26).
- Xcode Command Line Tools (Swift 6+). Xcode complet non requis.

## Construire et installer
```bash
./install.sh        # build + installe dans /Applications + lance
# ou seulement construire le bundle :
./build.sh release  # produit .build/release/AppMixer.app
```

Au premier contrôle d'une appli, macOS demande l'autorisation de **capture audio** —
il faut l'accepter (Réglages Système → Confidentialité et sécurité).

## Architecture
| Fichier | Rôle |
|---|---|
| `ProcessTapEngine.swift` | Taps + aggregate device + IOProc temps réel (gain, mix, écrêtage, VU-mètre). |
| `AudioProcess.swift` | Énumération des applis audio du système. |
| `OutputDevice.swift` | Liste des périphériques de sortie. |
| `MixerViewModel.swift` | État et logique de l'UI. |
| `ContentView.swift` | Interface SwiftUI (sliders, mute, VU-mètre). |
| `AppMixerApp.swift` | App `MenuBarExtra`. |

## Licence
MIT.
