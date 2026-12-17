# Dock façon macOS pour Windows 11

Transforme la barre des tâches de Windows 11 en dock de style macOS, en verre dépoli sombre :

- un seul bloc centré, sur chaque écran : applications, séparateur, icônes système et horloge ;
- le dock se cache quand une fenêtre est agrandie, qui occupe alors tout l'écran ;
- il revient quand la souris touche le bas de l'écran, à l'endroit du dock.

C'est une **version modifiée** du mod Windhawk [MacOS Style Dock](https://github.com/zachvdev/MacOS-Style-Dock) 1.2.7 de Zach Vaughn. Ce n'est pas la version officielle : signale ici les problèmes de cette version, pas à l'auteur d'origine.

## Pourquoi une version modifiée

Sous Windows 11 26H2, l'horloge et les icônes système font partie de la rangée d'icônes de la barre des tâches. Quand le mod déplace cette rangée, leur zone cliquable suit, mais leur image reste en place : elles ne répondent plus aux clics (tickets [2](https://github.com/zachvdev/MacOS-Style-Dock/issues/2) et [25](https://github.com/zachvdev/MacOS-Style-Dock/issues/25) du projet d'origine).

Le correctif ajoute deux valeurs au réglage *Hot Corners > bottomRight* :

| Valeur | Effet |
| --- | --- |
| `inDock` | Horloge et icônes système dans le dock (utilisée ici) |
| `withDock` | Horloge et icônes système à part, cachées et affichées avec le dock |

Il corrige aussi le retour du dock derrière une fenêtre agrandie, surtout sur l'écran secondaire : Windows retire à cette barre son statut « toujours au premier plan », et le mod le lui rend tant que le dock est affiché.

Enfin, chaque écran cache et affiche son dock indépendamment des autres, alors que le mod d'origine les fait bouger tous ensemble.

Le détail des changements est dans [mod/26h2-tray-in-dock.patch](mod/26h2-tray-in-dock.patch).

## Installation

Il faut Windows 11 x64. Le correctif a été mis au point sur la 26H2 (build 26300) et n'a pas été essayé sur d'autres versions.

```powershell
git clone https://github.com/Koroshibi/windows-11-macos-dock.git
cd windows-11-macos-dock
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Sans git : **Code > Download ZIP**, puis lance la dernière commande dans le dossier extrait.

Le script demande les droits administrateur, puis :

1. installe [Windhawk](https://windhawk.net) avec winget s'il n'est pas là ;
2. compile le mod sur ta machine avec le compilateur de Windhawk ;
3. sauvegarde la configuration existante du mod dans `sauvegardes\`, s'il y en a une ;
4. installe le mod et les réglages de [config/settings.json](config/settings.json) ;
5. ajoute les dossiers de Riot Vanguard et de BattlEye aux exclusions de Windhawk ;
6. désactive le mod si l'Explorateur Windows redémarre dans les 20 secondes.

Pour vérifier les prérequis et la compilation sans rien installer :

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun
```

## Réglages

Ils se changent dans Windhawk, dans l'onglet *Settings* du mod. Les plus utiles :

| Réglage | Valeur ici | Rôle |
| --- | --- | --- |
| `dockSize.size` | 50 | Taille des icônes |
| `dockSize.autoHide` | `hybrid` | Cache le dock quand une fenêtre est agrandie |
| `dockColor.opacity` | 35 | Opacité du verre |
| `dockColor.blur` | 30 | Flou du verre |

## À savoir

- **Mises à jour :** n'installe pas celles que Windhawk propose pour ce mod, elles remplaceraient le correctif. Pour le remettre, relance `install.ps1`.
- **Plusieurs écrans :** chaque écran a son propre dock. Une fenêtre agrandie ne cache que celui de son écran, et la souris ne fait revenir que celui de l'écran où elle se trouve. Avec deux écrans de même taille, l'animation peut être décalée tant que la souris n'est pas passée sur chaque dock.
- **Vrai plein écran :** le dock ne revient pas devant un jeu ou une vidéo en plein écran (touche F11, par exemple), sauf si une autre fenêtre est active.
- **Jeux avec anti-triche :** non testés. En cas de souci, ajoute le dossier du jeu aux exclusions de Windhawk.

## Désinstallation

Désactive ou supprime le mod dans Windhawk : la barre des tâches d'origine revient. Windhawk se désinstalle ensuite depuis les paramètres de Windows.

## Licence

[GPL-3.0](LICENSE), comme le mod d'origine. Mod d'origine : Zach Vaughn. Modifications du 16 décembre 2026 : Koroshibi.
