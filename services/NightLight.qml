pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config

// Veilleuse (SPEC §12) : hyprsunset, 2500 à 6000 K, état et température persistés ;
// automatique du coucher au lever du soleil (Sun.qml) si demandé.
//
// Tout passe par un niveau de 0 (jour, écran neutre) à 1 (nuit) :
// - automatique : le niveau suit le soleil, en fondu autour du coucher et du lever
//   (Paramètres → Écran → Transition) ;
// - à la main : fondu court (~1,5 s) vers 0 ou 1.
// Température et luminosité perçue (gamma) en découlent ; hyprsunset est réglé à chaud
// par son IPC, sans redémarrage, donc sans saut.
Singleton {
    id: root

    readonly property bool auto: Config.state.nightLightAuto
    readonly property int temperature: Config.state.nightLightTemp
    // Luminosité perçue la nuit, en % (100 : inchangée)
    readonly property int dim: Config.state.nightLightDim
    // Durée du fondu du soir, en minutes (0 : bascule immédiate) ; le matin, moitié
    readonly property int fade: Config.state.nightLightFade

    // Niveau voulu, et niveau appliqué qui le rejoint pas à pas
    property real autoLevel: Sun.factor(fade)
    readonly property real target: auto ? autoLevel : Config.state.nightLight ? 1 : 0
    property real level: 0
    property bool started: false

    // Allumée dès que le fondu a commencé (icône de la barre, tuile du centre de contrôle)
    readonly property bool enabled: target > 0
    readonly property bool transitioning: auto && autoLevel > 0 && autoLevel < 1

    // Valeurs envoyées à hyprsunset (6500 K et 100 % : écran neutre)
    readonly property int appliedTemp: Math.round((6500 - level * (6500 - temperature)) / 10) * 10
    readonly property int appliedGamma: Math.round(100 - level * (100 - dim))

    // Basculer à la main reprend la main sur l'automatique
    function toggle(): void {
        const next = !enabled;
        Config.state.nightLightAuto = false;
        Config.state.nightLight = next;
    }

    // Couper l'automatique éteint la veilleuse (rallumable à la main)
    function setAuto(value: bool): void {
        if (!value)
            Config.state.nightLight = false;
        Config.state.nightLightAuto = value;
    }

    function setTemperature(k: real): void {
        Config.state.nightLightTemp = Math.round(Math.max(2500, Math.min(6000, k)) / 100) * 100;
    }

    // Suit le soleil : toutes les 15 s pendant un fondu (pas de ~0,4 % pour 1 h, soit
    // une dizaine de kelvins : invisible), sinon chaque minute
    Timer {
        running: root.auto
        repeat: true
        interval: root.transitioning ? 15000 : 60000
        onTriggered: root.autoLevel = Sun.factor(root.fade)
    }

    onFadeChanged: autoLevel = Sun.factor(fade)

    Connections {
        target: Sun

        function onSunsetChanged(): void {
            root.autoLevel = Sun.factor(root.fade);
        }

        function onSunriseChanged(): void {
            root.autoLevel = Sun.factor(root.fade);
        }
    }

    // Rejoint le niveau voulu : au plus 1/12 par pas de 120 ms (≈ 1,5 s d'un bout à
    // l'autre). Les petits pas de l'automatique sont faits en une fois.
    Timer {
        id: stepper

        interval: 120
        repeat: true
        running: root.started && Math.abs(root.level - root.target) > 0.0005
        onTriggered: {
            const d = root.target - root.level;
            root.level = Math.abs(d) <= 1 / 12 ? root.target : root.level + Math.sign(d) / 12;
        }
    }

    // Réglage à chaud via l'IPC de hyprsunset, au plus une fois par pas
    onAppliedTempChanged: push()
    onAppliedGammaChanged: push()

    function push(): void {
        if (sunset.running && !retune.running)
            retune.start();
    }

    Timer {
        id: retune

        interval: 120
        onTriggered: Quickshell.execDetached(["sh", "-c", 'hyprctl hyprsunset temperature "$1" >/dev/null; hyprctl hyprsunset gamma "$2" >/dev/null', "sh", String(root.appliedTemp), String(root.appliedGamma)])
    }

    // Un hyprsunset laissé par un shell tué (SIGKILL au redémarrage) garderait l'écran
    // orangé : arrêté avant d'en lancer un, et à l'extinction. Lancé avec les valeurs du
    // moment (presque neutres au début d'un fondu) : pas de saut à l'allumage.
    Process {
        id: sunset

        running: root.level > 0 && Config.ready
        command: ["sh", "-c", "pkill -x hyprsunset; exec hyprsunset -t \"$1\" -g \"$2\"", "sh", String(root.appliedTemp), String(root.appliedGamma)]
        onRunningChanged: {
            // Démarré pendant un fondu : rattrape les pas faits entre-temps
            if (running)
                retune.start();
        }
    }

    onLevelChanged: {
        if (level <= 0)
            Quickshell.execDetached(["pkill", "-x", "hyprsunset"]);
    }

    // Au démarrage du shell : directement au bon niveau, sans fondu
    Connections {
        target: Config

        function onReadyChanged(): void {
            root.start();
        }
    }

    function start(): void {
        if (started || !Config.ready)
            return;
        autoLevel = Sun.factor(fade);
        level = target;
        started = true;
        if (level <= 0)
            Quickshell.execDetached(["pkill", "-x", "hyprsunset"]);
    }

    Component.onCompleted: start()
}
