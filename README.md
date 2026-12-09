# frost ✦

Un rice **Hyprland** complet, écrit avec **Quickshell** : barre, lanceur, centre de contrôle,
notifications, écran de verrouillage et paramètres, le tout en verre dépoli. Le bureau
entier, terminal et applis compris, prend les couleurs du fond d'écran.

Pensé pour **CachyOS**, sur un PC fixe comme sur un portable. Interface en français.

- **Autonome** : toute la config Hyprland est dans le dépôt (`hypr/`), sans dépendre
  d'autres dots.
- **Rapide** : rien n'est lancé pendant la lecture de la config, le shell démarre en premier
  et les raccourcis réagissent sans passer par un processus intermédiaire.
- **Tout se règle à la souris** : écrans, veille, clavier, applis par défaut, design…
  appliqués en direct, sans éditer de fichier.

> Versions testées : Quickshell 0.3, Hyprland 0.57 (config en Lua). L'installeur prend
> `quickshell-git`, qui avance sans prévenir : une notification signale une version
> différente de celles-ci ([`services/Versions.qml`](services/Versions.qml)).

---

## Sommaire

- [Ce qu'il y a dedans](#ce-quil-y-a-dedans)
- [Installation](#installation)
- [Raccourcis](#raccourcis)
- [Paramètres](#paramètres)
- [Thèmes d'applis](#thèmes-dapplis)
- [Plusieurs machines](#plusieurs-machines)
- [Sous le capot](#sous-le-capot)
- [Revenir en arrière](#revenir-en-arrière)
- [Développement](#développement)
- [Limites connues](#limites-connues)
- [Crédits](#crédits)
- [Licence](#licence)

---

## Ce qu'il y a dedans

**Barre**
- Barre et panneaux forment une seule surface de verre : chaque panneau sort de la barre,
  le lanceur monte du bas de l'écran. Désactivable dans Paramètres → Verre et animations.
- Workspaces, disposition du clavier, zone de notification, mises à jour disponibles
  (dépôts et AUR).
- Au centre, une pilule média (égaliseur cava) · heure · météo qui ouvre l'**îlot central** :
  un dashboard dont chaque tuile mène à une vue détaillée (lecteur et paroles synchronisées,
  calendrier et prochains événements, météo heure par heure ou sur 7 jours). Molette sur le
  titre : volume du lecteur. Échap remonte d'un niveau.
- Calendrier de l'îlot : flèches, molette ou ←/→ pour changer de mois, la pastille du milieu
  ramène à aujourd'hui. Un point marque les jours avec un événement ; clic sur un jour : ses
  événements.
- Événements : `~/.config/frost/events.json`, par exemple
  `[{ "title": "TD stats", "start": "2026-11-13T16:00" }]` (`end` facultatif).
  Emplois du temps iCal (fac…) : Paramètres → Emplois du temps pour ajouter un lien,
  l'afficher ou le masquer, le supprimer. Liste dans `~/.config/frost/calendars.json`
  (hors du dépôt) ; `tools/sync-calendar.py` remplit `events.json` à chaque changement et
  toutes les heures (`frost-calendar.timer`, installé au premier ajout). Les récurrences
  courantes sont développées (hebdomadaire, mensuelle…, avec exceptions et séances
  déplacées). Les liens restent dans `calendars.json` : `events.json` ne garde qu'un
  identifiant par agenda, et les deux fichiers ne sont lisibles que par toi.

**Lanceur** (`Super` seul)
- Applis triées par usage (les plus utilisées et récentes d'abord), recherche floue
  insensible aux accents.
- Préfixes : `>` commandes, `=` calcul, `:` emoji et kaomoji, `?` recherche web. Une adresse
  (`github.com`) s'ouvre directement, et la recherche web est toujours proposée en dernière
  ligne.
- Historique du presse-papier avec aperçu des images, fonds d'écran, liste des raccourcis.

**Centre de contrôle et panneaux**
- Wi-Fi, Bluetooth, son par appli, luminosité, veilleuse, modes (Studio, VR, profils
  d'énergie sur portable), captures et enregistrement d'écran.
- **VPN NordVPN** : pays et villes avec drapeaux, favoris, serveurs spéciaux, pause, kill
  switch ; un bouclier dans la barre. frost sert d'interface à l'appli officielle de Nord
  (étape 13 de l'installeur).
- Notifications groupées, Ne pas déranger, règles par appli.

**Fichiers synchronisés** (Syncthing, étape 14 de l'installeur)
- Dossiers gardés identiques entre tes machines, sans serveur ni compte. Tout se règle dans
  Paramètres → Fichiers synchronisés : appareils, dossiers, anciennes versions, conflits.
- Rien dans la barre tant que tout va bien. Une icône seulement si un conflit, une erreur
  ou une invitation attend ; une notification aussi.
- Pause automatique pendant une partie, et sur batterie si tu veux.

**Écran de verrouillage**
- Horloge, lecteur, météo, applis qui t'ont écrit pendant ton absence (jamais le contenu).

**Fond et couleurs**
- Fonds du dossier `Images/Wallpapers`, ou fond aléatoire depuis Wallhaven. Les 30 derniers
  fonds Wallhaven (`wallhaven-….jpg`) sont gardés, le fond affiché toujours : renomme un
  fichier pour le garder pour de bon.
- Thème « Auto » : couleurs tirées du fond par matugen, ou accents fixes (Menthe, Lavande,
  Océan, Pêche). Mode sombre, clair, ou « Soleil » (clair le jour, sombre la nuit).

**Petits plus**
- Mode jeu automatique : en plein écran, Ne pas déranger, veille suspendue, flou et
  animations coupés, puis résumé des notifications à la fin de la partie.
- Coins actifs, sons d'interface (coupés par défaut), capture de texte (OCR), pipette.
- Écran de connexion SDDM et démarrage Plymouth assortis (facultatifs).

---

## Installation

### Prérequis

- **CachyOS**, ou Arch avec les dépôts CachyOS (plusieurs paquets en viennent), et `paru` ;
- une connexion internet (paquets, police).

Une config Hyprland existante est sauvegardée avant d'être remplacée.

### Lancer l'installeur

```sh
git clone https://github.com/castorle/frost.git
cd Frost
./install.sh --dry-run   # facultatif : montre tout ce qui serait fait, sans rien modifier
./install.sh             # chaque étape s'explique et demande confirmation
```

- `./install.sh --yes` accepte toutes les étapes d'un coup ; seul le type de machine reste
  demandé.
- L'installeur affiche sa version (commit) au départ.
- Il se relance sans risque : ce qui est déjà en place n'est pas refait.
- Chaque fichier modifié est d'abord copié dans `~/.local/state/frost/install-backup/<date>/`.

### Les étapes

| # | Étape | Ce qu'elle fait |
|---|---|---|
| 1 | Paquets | Installe avec `paru -S --needed` Quickshell, les outils du shell (captures, OCR, enregistrement, presse-papier, veilleuse, cava…) et le thème du bureau (kitty, Thunar avec ses miniatures et ses archives, icônes MacTahoe, curseur macOS, qt6ct-kde…). Au choix, les applis thémées : VSCodium, Vesktop, Obsidian, Zen, Spicetify, Jupyter. |
| 2 | Police | Installe Manrope dans `~/.local/share/fonts`. |
| 3 | Fichiers du shell | Copie le dépôt dans `~/.config/quickshell/frost`. |
| 4 | Hyprland | Réduit `~/.config/hypr/hyprland.lua` à un chargeur de `hypr/hyprland.lua`, avec des raccourcis de secours si frost est absent. |
| 5 | Terminal | Configure kitty en verre dépoli, fish sans message d'accueil (dans `conf.d`, ton `config.fish` reste à toi), le prompt starship en pastilles, btop et fastfetch. |
| 6 | Bureau | Règle la police, le curseur et le mode sombre GTK, Thunar pour les dossiers, File Roller pour les archives, les menus « Convertir » de Thunar, le sélecteur de fichiers GTK et qt6ct-kde (applis Qt et KDE). |
| 7 | Applis thémées | Applique les thèmes de VSCodium, Vesktop, Obsidian, Spotify, et le raccourci Jupyter. Seules les applis installées sont touchées. |
| 8 | Type de machine | Choix entre fixe, portable, ou détection d'après la batterie. |
| 9 | Lancement | Recharge Hyprland et démarre frost, qui génère les couleurs de toutes les applis. |
| 10 | Connexion et démarrage | *Facultatif, sudo.* Installe le thème SDDM et l'écran Plymouth. |
| 11 | Limite de charge | *Facultatif, portable, sudo.* Arrête la charge de la batterie à 60, 80 ou 90 %, ou active le mode conservation des Lenovo IdeaPad (vers 80 %). |
| 12 | Entretien automatique | *Facultatif, sudo.* Vide le cache pacman chaque semaine (2 versions gardées par paquet) et exclut les instantanés snapper de l'index plocate. |
| 13 | VPN NordVPN | *Facultatif, sudo.* Installe l'appli officielle de Nord (`nordvpn-bin`) et son service. Faisable aussi plus tard depuis Paramètres → VPN. |
| 14 | Synchro de fichiers | *Facultatif, sudo.* Installe Syncthing (et `qrencode`) et démarre son service. À faire sur chaque machine. |
| 15 | Bluetooth Realtek | *Facultatif, sudo, seulement si la puce est là.* La puce Bluetooth Realtek 13d3:3558 n'est pas encore reconnue par le noyau (casque connecté mais muet) : installe un pilote corrigé, refait tout seul à chaque mise à jour du noyau. |

Ensuite :
1. Déconnecte-toi puis reconnecte-toi, pour que les variables d'environnement et qt6ct
   soient pris en compte.
2. Appuie sur `Ctrl + Super + T` pour choisir un fond : tout le bureau prend ses couleurs.
3. Ouvre `Super + I` pour régler le reste.

Thème Steam (facultatif) : `paru -S millennium`, puis dans Steam : Paramètres → Millennium
→ Thèmes → « Material », option **Color : Matugen**.

---

## Raccourcis

`Super + F1` affiche la liste complète, générée depuis la config Hyprland.

**Général**

| Raccourci | Action |
|---|---|
| `Super` seul, `Super + R` | lanceur |
| `Super + A` | centre de contrôle |
| `Super + I` | paramètres |
| `Super + T` / `Super + Entrée` | terminal |
| `Super + W` / `E` / `C` | navigateur / fichiers / éditeur de code |
| `Super + L` | verrouiller |
| `Super + Maj + L` | mettre en veille |
| `Super + Échap`, `Ctrl + Alt + Suppr` | menu session |
| `Alt + Maj` | disposition de clavier suivante |
| `Ctrl + Super + V` | mixeur de volume |
| `Ctrl + Maj + Échap` | moniteur système (celui de KDE, sinon btop) |
| `Ctrl + Super + R` | redémarrer le shell |

**Fenêtres et workspaces**

| Raccourci | Action |
|---|---|
| `Super + Q` | fermer |
| `Super + F` | plein écran |
| `Super + Maj + Espace` | flottante / en tuile |
| `Super + P` | épingler sur tous les workspaces |
| `Super + clic gauche / droit` | déplacer / redimensionner |
| `Super + Alt + ← / →` | déplacer la séparation entre deux tuiles |
| `Alt + Tab` | changer de fenêtre |
| `Super + 1…0` (touches `& é " ' …`) | aller au workspace |
| `Super + Maj + 1…0` | envoyer la fenêtre sur ce workspace |
| `Super + M` / `D` / `N` / `S` | workspaces spéciaux : musique, discussion, notes, brouillon |

**Outils**

| Raccourci | Action |
|---|---|
| `Super + V` | historique du presse-papier |
| `Super + .` | emoji et kaomoji |
| `Super + Maj + S` | capture d'une zone |
| `Impr.` / `Ctrl + Impr.` | capture de l'écran / de la fenêtre active |
| `Super + Maj + X` | copier le texte d'une zone (OCR) |
| `Super + Maj + R` | démarrer / arrêter l'enregistrement |
| `Super + Maj + C` | pipette (couleur copiée) |
| `Ctrl + Super + T` | fonds d'écran (`+ Alt` : fond aléatoire) |
| `Ctrl + Super + Maj + D` | mode clair / sombre |
| `Super + =` / `Super + )` | zoom avant / arrière |

Tous les raccourcis sont dans [`hypr/keybinds.lua`](hypr/keybinds.lua).

---

## Paramètres

Tout se règle dans **Paramètres** (`Super + I`) et s'applique tout de suite. Les réglages
sont rangés en cartes, par thème ; la fenêtre rouvre la dernière section consultée.

- **Recherche** : taper n'importe où (ou `Ctrl + F`) cherche dans tous les réglages, sans
  tenir compte des accents ; `↑ ↓` puis `Entrée` ouvre la section et met le réglage en
  évidence. `Échap` vide la recherche, puis ferme.
- `Ctrl + Tab` / `Ctrl + Maj + Tab` : section suivante / précédente.
- Les remises à zéro (section, tout le design, presse-papier, agendas) demandent deux clics.

| Groupe | Page | Réglages |
|---|---|---|
| Connexions | Wi-Fi, Bluetooth | réseaux, appareils |
| | VPN | connexion, connexion automatique, protocole, kill switch, protection en temps réel, compte Nord |
| | Fichiers synchronisés | appareils et invitations, dossiers, anciennes versions, fichiers ignorés, conflits, débit, relais, pause en jeu ou sur batterie, notifications |
| Appareils | Son | sorties et entrées, volume par appli, sons d'interface |
| | Écran | luminosité, veilleuse ; par écran : résolution et fréquence (annulées sans confirmation sous 15 s), échelle ; VRR |
| | Clavier | dispositions et variantes (bépo, dvorak…), Verr. Maj en Échap, touche Compose, raccourcis |
| | Souris et pavé tactile | vitesse et accélération, défilement, pavé tactile, coins actifs |
| | Machine et synchro | fixe ou portable, limite de charge, profil d'énergie, réglages partagés, tout réinitialiser |
| Personnalisation | Thème et fond d'écran | thème, mode, fond, fonds Wallhaven, curseur, taille du texte |
| | Verre et animations | opacités, transparence des applis, reflets, ombres (et celle de la surface, par machine : coupée sur portable en Auto), surface d'un seul tenant, arrondis, animations |
| | Barre | hauteur, workspaces, icône du lanceur, éléments affichés |
| | Fenêtres | focus à la souris ou au clic, disposition spirale ou maître + pile, flottantes, arrondis, espacements, bordure, flou |
| Bureau | Notifications | Ne pas déranger, position et durée des popups, règle par appli (normale, silencieuse, bloquée), mode jeu |
| | Veille et verrouillage | caféine, délais (séparés sur batterie), ce que montre l'écran de verrouillage |
| | Applis | terminal, navigateur, fichiers et éditeur des raccourcis ; moteur de recherche du lanceur ; applis au démarrage |
| Outils | Date, heure et météo | 24 h / 12 h, secondes, premier jour de la semaine, ville et unités de la météo |
| | Emplois du temps | agendas iCal de l'îlot : ajout, affichage, suppression, synchro |
| | Capture | zone, délai, éditeur ; format PNG / JPG, dossiers ; qualité, images par seconde et curseur des enregistrements |
| | Presse-papier | historique activé ou non, taille, vider |
| Système | Temps d'écran | temps au premier plan par appli, par jour (par heure) ou par semaine, empilé par catégorie ; catégorie corrigeable par appli ; suivi activé ou non ; effacer l'historique |
| | À propos | machine, OS et noyau, processeur, carte graphique, mémoire, écrans, volumes, batterie (portable), versions d'Hyprland, de Quickshell et du rice ; copier un résumé |

`qs -c frost ipc call panels settings <page>` ouvre directement une page (`display`,
`idle`, `keyboard`, `mouse`, `appearance`, `effects`, `datetime`, `calendars`, `machine`,
`vpn`, `screentime`, `about`…).

**Temps d'écran** : seule l'appli de la fenêtre active compte, et seulement si la session
est déverrouillée et que tu es là (clavier ou souris dans les 2 dernières minutes, ou vidéo
en plein écran, ou lecteur de l'appli active qui joue). Les 2 minutes d'inactivité sont
retirées. Un fichier par jour dans `~/.local/state/frost/screentime/` (classe de l'appli
et secondes par heure, jamais de titre de fenêtre), gardé 90 jours, jamais synchronisé.
La page À propos lit `fastfetch` à son ouverture seulement.

---

## Thèmes d'applis

Une seule source de couleurs : [`matugen/config.toml`](matugen/config.toml), relancé à chaque
changement de fond, de thème ou de mode. Les applis qui ne relisent pas leurs couleurs seules
sont prévenues par [`tools/apply-app-themes.sh`](tools/apply-app-themes.sh).

| Appli | Thème | Couleurs mises à jour |
|---|---|---|
| kitty, btop, fastfetch | palette complète, fond translucide | à chaud (kitty) |
| Thunar | GTK 3, icônes style macOS (MacTahoe), dossiers à la couleur de l'accent, miniatures des images, vidéos et PDF (tumbler) | au lancement |
| Thunar : « Convertir » | clic droit sur des images, sons ou vidéos : PNG/JPG/WebP/AVIF, MP3/FLAC/Opus/WAV, MP4/WebM/MKV, GIF, compression, 720p, extraction du son (`tools/convert.sh`, ImageMagick + ffmpeg) | au lancement |
| File Roller (archives) | GTK 4, couleurs de l'accent ; clic droit « Compresser » / « Extraire ici » dans Thunar | au lancement |
| VSCodium | extension « Frost » / « Frost Clair » | à chaud |
| Vesktop (Discord) | thème `frost` (base Midnight), fenêtre transparente | à chaud |
| Obsidian | snippet `frost.css` dans chaque coffre | à chaud |
| Spotify | thème Spicetify `frost` | au lancement |
| Zen | accent et transparence (`user.js`) | au lancement |
| Steam | Millennium + Material, option « Matugen » | au lancement |
| Applis Qt et KDE | qt6ct-kde avec le schéma « Frost » (sous Hyprland seulement) | au lancement |
| SDDM, Plymouth | fond et couleurs du moment | à la réinstallation |

« Transparence des applis » (Paramètres → Verre et animations) règle d'un coup kitty, Vesktop et la
translucidité des autres fenêtres. Le flou est coupé par défaut et activé seulement pour les
applis thémées ([`hypr/rules.lua`](hypr/rules.lua)).

Après une mise à jour de Spotify : `spicetify restore backup apply` (spotify-launcher), ou
`sh tools/spicetify-flatpak.sh` (Flatpak : la mise à jour remplace les fichiers, droits compris).
Le thème est appliqué au Spotify Flatpak avec un droit d'écriture pour ton compte seul (ACL).

---

## Plusieurs machines

**Profils** : [`config/machines.json`](config/machines.json) décrit le `fixe` et le
`portable` (batterie, luminosité, modes, VR…). La machine est choisie dans Paramètres →
Machine et synchro, sinon détectée : portable s'il y a une batterie. Sur le portable,
l'ombre de la surface est coupée par défaut (`surfaceShadow`) : c'est un flou plein écran
recalculé à chaque image d'animation, cher pour un GPU intégré.

**Réglages partagés** : activés dans Paramètres → Machine et synchro, les réglages communs sont écrits
dans `config/shared.json` (design, barre, horloge, clavier, fenêtres, notifications, sons,
captures).
1. Sur une machine : commit puis push.
2. Sur l'autre : `git pull`. Les réglages s'appliquent aussitôt.

Restent propres à chaque machine : écrans, veille, batterie, applis, souris, dossiers, fond,
ombre de la surface,
et la ville de la météo, qui n'est jamais écrite dans le dépôt.

**Fichiers synchronisés** (Syncthing) : pour tes dossiers (cours, documents…), pas pour les
réglages du shell.
1. Installe Syncthing sur les deux machines (étape 14 de l'installeur).
2. Sur l'une : Paramètres → Fichiers synchronisés → Identifiant de cette machine → Copier.
3. Sur l'autre : Ajouter un appareil, colle l'identifiant.
4. Sur la première : accepte l'invitation (une notification la signale).
5. Ajoute un dossier et coche l'autre machine ; accepte-le de l'autre côté.

Sur un réseau qui isole les appareils (résidence, Wi-Fi public), la synchro passe par un
relais : « Par relais » s'affiche, ce n'est pas une erreur. Ne synchronise pas un dépôt git
ouvert sur les deux machines : ignore son dossier `.git`.

**État local** : `config/state.json` (ignoré par git) contient tous les réglages de la
machine. Les fichiers générés pour Hyprland sont dans `~/.local/state/frost/`.

---

## Sous le capot

### Organisation

```
shell.qml        point d'entrée : barres, panneaux, overlays, raccourcis globaux
config/          profils (machines.json), modes (modes.json), animations d'Hyprland
                 (animations.json), état (state.json)
theme/           tokens de design (couleurs, tailles, durées), liés aux paramètres
services/        toute la logique : audio, réseau, notifications, réglages, synchro…
bar/ launcher/ panels/ overlays/ lock/    interface (une page des Paramètres par fichier
                 dans panels/settings/)
components/      composants réutilisables (GlassSurface, Tile, Slider, Icon…)
hypr/            config Hyprland : hyprland.lua, rules.lua, keybinds.lua, hypridle, hyprlock
matugen/         modèles de couleurs des applis
apps/            thèmes VSCodium, SDDM, Plymouth, config fish, starship, fastfetch
tools/           scripts : thèmes d'applis, thèmes système, limite de charge, icônes…
install.sh       installeur
```

Principes :
- les widgets affichent, les services font le travail ;
- les actions passent par des raccourcis globaux `frost:<action>`
  ([`services/Shortcuts.qml`](services/Shortcuts.qml)), sans lancer de processus à chaque
  appui ;
- les surfaces floutées ne sont jamais animées en opacité : la carte se déplie et seul le
  contenu apparaît en fondu ;
- une seule fenêtre dessine le fond de la barre et des panneaux ouverts
  ([`services/Surface.qml`](services/Surface.qml)), et ne se redessine que quand un panneau
  bouge.

### Démarrage et latence

- Pendant la lecture de la config, qui bloque Hyprland, aucun processus n'est lancé.
- Les réglages (arrondis, flou, animations, clavier, écrans, applis…) sont lus dès la config
  dans `state.json` et `~/.local/state/frost/hyprland.lua` : tout est en place avant le
  shell, sans saut quand il les réapplique.
- Au démarrage, seulement le nécessaire :
  - le shell en premier ;
  - le curseur et l'environnement D-Bus ;
  - hypridle ;
  - les observateurs du presse-papier ;
  - les applis au démarrage choisies.
- Le flou des fenêtres est en `xray` (le fond n'est flouté qu'une fois) et les tuiles n'ont
  pas d'ombre.
- Pour les jeux : `direct_scanout` et déchirure autorisée.
- Le branchement d'une souris (pour couper le pavé tactile) est suivi par événements udev,
  sans scrutation.

### IPC

`qs -c frost ipc call <cible> <fonction>` :

| Cible | Fonctions |
|---|---|
| `panels` | `toggle <nom>`, `close`, `settings <page>` |
| `notifs` | `toggleDnd`, `clear` |
| `capture` | `region`, `window`, `screen`, `ocr` |
| `recorder` | `toggle`, `stop` |
| `switcher` | `next`, `cancel` |
| `updates` | `check`, `upgrade` |
| `lock` | `lock`, `state` (`locked` confirmé par Hyprland, `locking`, `unlocked`) |
| `brightness` | `increment`, `decrement` |
| `vpn` | `toggle`, `open` (page VPN), `connect <lieu>` (`France`, `France/Paris`, vide : le plus rapide), `disconnect`, `state` |
| `syncthing` | `toggle` (pause ou reprise de la synchro de fichiers), `open` (page des Paramètres), `state` |
| `shell` | `prepareRestart` (avant `Ctrl + Super + R` : enregistrement arrêté, temps d'écran écrit) |

Exemple : un raccourci pour mettre en pause la synchro de fichiers, à ajouter dans
[`hypr/keybinds.lua`](hypr/keybinds.lua) (`Super + Maj + S` est libre) :

```lua
hl.bind("SUPER + SHIFT + S", exec("qs -c frost ipc call syncthing toggle"), { description = "Outils: Synchro de fichiers en pause ou reprise" })
```

---

## Revenir en arrière

- Les fichiers d'origine modifiés par l'installeur sont dans
  `~/.local/state/frost/install-backup/<date>/`.
- L'ancienne config Hyprland est dans le sous-dossier `hypr`. Pour la retrouver, recopie-la
  dans `~/.config/hypr`, puis reconnecte-toi.
- Pour les thèmes système :
  - SDDM : `sudo rm /etc/sddm.conf.d/frost.conf` ;
  - Plymouth : `sudo plymouth-set-default-theme -R cachyos` ;
  - limite de charge : `sudo rm /etc/udev/rules.d/90-frost-battery.rules` ;
  - VPN : `sudo systemctl disable --now nordvpnd`, puis `paru -R nordvpn-bin`.
  - fichiers synchronisés : `systemctl --user disable --now syncthing`, puis
    `paru -R syncthing` (tes dossiers restent en place).

<details>
<summary>Fichiers modifiés hors du dépôt</summary>

| Fichier | Modification |
|---|---|
| `~/.config/hypr/hyprland.lua` | chargeur de `hypr/hyprland.lua` |
| `~/.config/kitty/kitty.conf` | fond translucide, onglets en pilules, couleurs générées |
| `~/.config/fish/conf.d/frost.fish`, `~/.config/starship.toml` | pas de message d'accueil, prompt en pastilles (ton `config.fish` n'est pas modifié, sauf un `fastfetch` d'un autre rice, mis en commentaire) |
| `~/.config/btop/`, `~/.config/fastfetch/config.jsonc` | thème `frost`, logo Arch |
| `~/.config/gtk-3.0/gtk.css`, `~/.config/gtk-4.0/gtk.css` | générés par matugen |
| `~/.icons/default/index.theme`, gsettings | curseur, mode sombre, icônes, police |
| `~/.config/qt6ct/`, `~/.local/share/color-schemes/Frost.colors` | applis Qt et KDE |
| `~/.config/hyprland-mimeapps.list`, `~/.config/xdg-desktop-portal/hyprland-portals.conf` | Thunar pour les dossiers, File Roller pour les archives, sélecteur de fichiers GTK |
| `~/.config/Thunar/uca.xml` | menus « Convertir » du clic droit (actions `frost-…` seulement, les tiennes sont gardées) |
| `~/.vscode-oss/extensions/`, `~/.config/VSCodium/User/settings.json` | extension et thème Frost |
| `~/.config/vesktop/` | thème, fenêtre transparente |
| `~/.config/spicetify/` | thème `frost` |
| `<coffre>/.obsidian/snippets/frost.css` | snippet |
| `~/.config/zen/<profil>/user.js` | accent et transparence |
| `~/.local/share/icons/MacTahoe-Frost-*` | icônes MacTahoe, dossiers à la couleur de l'accent |
| `~/.local/state/frost/` | fichiers générés (couleurs, Hyprland, hypridle) |
| `~/.local/state/frost/screentime/` | temps d'écran, un fichier par jour (90 jours) |
| `/usr/share/sddm/themes/frost`, `/usr/share/plymouth/themes/frost` | après l'étape 10 |
| `/etc/udev/rules.d/90-frost-battery.rules` | après l'étape 11 |
| `~/.local/share/applications/frost-nordvpn.desktop`, `~/.config/mimeapps.list` | liens `nordvpn://` (retour de la connexion au compte) ouverts par frost |

Un dossier de `~/.config` qui pointe (lien) vers un autre rice est d'abord remplacé par une
copie : l'autre rice n'est jamais modifié.

</details>

---

## Développement

- Quickshell recharge le shell à chaque modification de fichier. Pour un redémarrage
  complet : `Ctrl + Super + R`.
- N'utilise pas `qs kill` : avec Quickshell 0.3.2, un arrêt « propre » peut planter.
- Journal : `qs log -c frost`. Les avertissements `qt.qpa.wayland.textinput` sont sans
  effet.
- Pour vérifier la config Hyprland : `Hyprland --verify-config -c ~/.config/hypr/hyprland.lua`.
- Chaque push est vérifié sur GitHub ([`.github/workflows/verifications.yml`](.github/workflows/verifications.yml)) :
  shellcheck, JSON, syntaxe Lua et QML, structure QML (`tools/check-qml.py` : un `id` ou
  une propriété posés deux fois empêchent le shell de démarrer), et concordance des valeurs par défaut entre
  `config/Config.qml`, `services/Design.qml` et `hypr/*.lua`
  (`python3 -I tools/check-defaults.py`, à lancer aussi en local).
- Un réglage lu par Hyprland au démarrage : valeur par défaut identique dans `Config.qml`
  et dans le repli `num/bool/str` du Lua (sinon la vérification échoue).
- Pour ajouter une icône : ajoute son nom dans [`tools/gen-icons.py`](tools/gen-icons.py),
  puis lance
  `python3 -I tools/gen-icons.py <lucide-static/package> <dossier simple-icons>`.

---

## Limites connues

- Pas de luminosité logicielle pour un écran externe : il faudrait `ddcutil` (DDC/CI).
- Spotify peut échapper au workspace « Musique » : il donne sa classe de fenêtre trop tard.
- `tools/maintenance-systeme.sh` est un nettoyage écrit pour la machine de l'auteur :
  ni l'installeur ni le shell ne le lancent.
- Le multi-écran n'est pas testé. Les dispositions complexes se règlent avec
  `nwg-displays`, dont les fichiers sont chargés automatiquement.
- Sous Plasma, les applis Qt gardent le thème de KDE : qt6ct-kde ne s'applique que sous
  Hyprland.

---

## Crédits

- [Quickshell](https://quickshell.outfoxxed.me), [Hyprland](https://hyprland.org),
  [matugen](https://github.com/InioX/matugen)
- Icônes [Lucide](https://lucide.dev) (ISC, voir `components/LUCIDE-LICENSE`) et logos
  [simple-icons](https://simpleicons.org) (CC0)
- Police [Manrope](https://fonts.google.com/specimen/Manrope) (OFL)
- Thème Vesktop basé sur [Midnight](https://github.com/refact0r/midnight-discord) de refact0r
- Liste d'emoji reprise des dots [illogical-impulse](https://github.com/end-4/dots-hyprland) d'end-4 (GPL-3.0)
- Paroles : [lrclib.net](https://lrclib.net) · météo : [Open-Meteo](https://open-meteo.com) ·
  fonds : [Wallhaven](https://wallhaven.cc)

---

## Licence

frost est sous licence [GPL-3.0](LICENSE). Les éléments repris gardent leur licence :
icônes Lucide (ISC, `components/LUCIDE-LICENSE`), logos simple-icons (CC0), police
Manrope (OFL), base Midnight du thème Vesktop (MIT, importée depuis son dépôt).
