pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.config

// Serveur de notifications (SPEC §12) : historique, popups, Ne pas déranger.
Singleton {
    id: root

    // Plus récentes d'abord
    readonly property var list: server.trackedNotifications.values.slice().reverse()
    // Notifications des sessions précédentes : le serveur ne les garde pas d'un
    // démarrage à l'autre. Copies simples (sans actions), enregistrées sur disque.
    property var archived: []
    readonly property var history: list.concat(archived)
    readonly property int count: server.trackedNotifications.values.length + archived.length
    // Manuel, imposé par le mode courant, ou plein écran automatique
    readonly property bool dnd: Config.state.dnd || (Modes.current?.dnd ?? false) || Idle.fullscreen
    readonly property string dndReason: Config.state.dnd ? "" : Modes.current?.dnd ? `Mode ${Modes.current.name}` : Idle.fullscreen ? "Plein écran" : ""
    // Notifications affichées en popup (les plus récentes d'abord)
    property var popups: []
    // Popups visibles (masqués quand le centre de contrôle, qui liste tout, est ouvert)
    // Masquées sous les panneaux ouverts au même endroit (en haut à droite)
    readonly property bool popupsVisible: popups.length > 0 && !["control", "updates", "session"].includes(Panels.open)
    // Fenêtre des popups : retirée seulement après une image vide (voir Panels.closing),
    // et après la rétraction du blob dans la barre (overlays/NotificationPopups.qml)
    property bool popupsLoaded: false

    onPopupsVisibleChanged: {
        if (popupsVisible)
            popupsLoaded = true;
        else
            popupsLinger.restart();
    }

    Timer {
        id: popupsLinger

        interval: 400
        onTriggered: root.popupsLoaded = root.popupsVisible
    }
    // Heure d'arrivée par id
    property var times: ({})
    // Notifications reçues depuis le lancement du shell (résumé du mode jeu)
    property int received: 0

    function toggleDnd(): void {
        Config.state.dnd = !Config.state.dnd;
    }

    function timeOf(n: Notification): string {
        const t = times[n.id];
        return t ? Qt.formatTime(new Date(t), "HH:mm") : "";
    }

    function iconOf(n: Notification): string {
        const icon = n.appIcon || n.desktopEntry;
        if (icon === "")
            return "";
        if (icon.startsWith("/") || icon.includes("://"))
            return icon.startsWith("/") ? `file://${icon}` : icon;
        return Quickshell.iconPath(icon, true);
    }

    // Délai d'affichage en popup : celui demandé par l'appli, sinon celui de Paramètres →
    // Notifications ; jamais pour les critiques
    function popupTimeout(n: Notification): int {
        return n && n.expireTimeout > 0 ? n.expireTimeout : Config.state.notifTimeout;
    }

    // Règle par appli (Paramètres → Notifications) : "" normale, "silent" sans popup ni son,
    // "block" ignorée (ni popup ni historique)
    function ruleOf(app: string): string {
        return Config.state.notifRules[app] ?? "";
    }

    function setRule(app: string, rule: string): void {
        const r = Object.assign({}, Config.state.notifRules);
        if (rule === "")
            delete r[app];
        else
            r[app] = rule;
        Config.state.notifRules = r;
    }

    // Applis vues, pour la liste des règles (les 40 dernières)
    function remember(app: string): void {
        const apps = Config.state.notifApps;
        if (!apps.includes(app))
            Config.state.notifApps = [app].concat(apps).slice(0, 40);
    }

    // Une notification fermée par son appli est détruite : sa référence devient nulle
    // (carte encore en animation de sortie), on l'écarte au passage
    function hidePopup(n: Notification): void {
        popups = popups.filter(p => p && p !== n);
    }

    // Fin du délai de popup : la notification reste dans l'historique, sauf si transitoire
    function popupExpired(n: Notification): void {
        hidePopup(n);
        if (n?.transient)
            n.expire();
    }

    function dismiss(n: Notification): void {
        hidePopup(n);
        n?.dismiss();
    }

    function forgetArchived(entry: var): void {
        archived = archived.filter(a => !(a.stamp === entry.stamp && a.summary === entry.summary));
    }

    function snapshot(): var {
        const live = list.map(n => ({
                    archived: true,
                    appName: n.appName,
                    summary: n.summary,
                    body: n.body,
                    icon: iconOf(n),
                    urgency: n.urgency,
                    stamp: times[n.id] ?? Date.now()
                }));
        return live.concat(archived).slice(0, 50);
    }

    function clearAll(): void {
        archived = [];
        popups = [];
        for (const n of server.trackedNotifications.values.slice())
            n.dismiss();
    }

    // Clic sur une notification : action par défaut si elle existe
    function activate(n: Notification): void {
        const action = n.actions.find(a => a.identifier === "default");
        if (!action) {
            hidePopup(n);
            return;
        }
        action.invoke();
        if (!n.resident)
            dismiss(n);
    }

    onListChanged: saveDelay.restart()
    onArchivedChanged: saveDelay.restart()

    Timer {
        id: saveDelay

        interval: 800
        onTriggered: archiveFile.setText(JSON.stringify(root.snapshot()))
    }

    // L'archive garde le texte des notifications (messages privés…) : dossier d'état du
    // shell lisible par l'utilisateur seul, comme le temps d'écran
    Component.onCompleted: Quickshell.execDetached(["sh", "-c", 'd=$(dirname "$1") && mkdir -p "$d" && chmod 700 "$d" && { [ ! -e "$1" ] || chmod 600 "$1"; }', "sh", Quickshell.statePath("notifications.json")])

    FileView {
        id: archiveFile

        path: Quickshell.statePath("notifications.json")
        printErrors: false
        onLoaded: {
            try {
                // Sans les notifications encore vivantes (rechargement à chaud du shell)
                const live = new Set(root.list.map(n => `${n.summary}|${root.times[n.id] ?? ""}`));
                root.archived = JSON.parse(text()).filter(a => !live.has(`${a.summary}|${a.stamp}`));
            } catch (e) {
                root.archived = [];
            }
        }
    }

    onDndChanged: {
        if (dnd)
            popups = popups.filter(p => p.urgency === NotificationUrgency.Critical);
    }

    NotificationServer {
        id: server

        keepOnReload: true
        persistenceSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        actionsSupported: true
        imageSupported: true

        onNotification: n => {
            const app = n.appName || "Notification";
            root.remember(app);
            const rule = root.ruleOf(app);
            // Bloquée : pas suivie, donc détruite aussitôt (les critiques passent)
            if (rule === "block" && n.urgency !== NotificationUrgency.Critical)
                return;
            n.tracked = true;
            root.received++;
            const t = Object.assign({}, root.times);
            t[n.id] = Date.now();
            root.times = t;
            n.closed.connect(() => root.hidePopup(n));
            // Les critiques passent même en Ne pas déranger et en silencieux
            if ((!root.dnd && rule !== "silent") || n.urgency === NotificationUrgency.Critical) {
                root.popups = [n].concat(root.popups.filter(p => p !== n)).slice(0, 5);
                Sounds.play("notification");
            }
        }
    }
}
