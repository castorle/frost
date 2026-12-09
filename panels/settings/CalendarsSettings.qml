pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.components
import qs.config
import qs.launcher
import qs.panels.controlcenter
import qs.services
import qs.theme

// Paramètres → Outils → Emplois du temps (sorti de panels/Settings.qml).
// `root.s` et `root.go()` gardent le sens qu'ils avaient dans la fenêtre : la page
// les reçoit de `settings` (la fenêtre Paramètres).
Section {
    id: root

    required property var settings
    readonly property var s: Config.state

    function go(id: string): void {
        settings.go(id);
    }

    readonly property string draftUrl: Events.normalizeUrl(calUrl.text)
    readonly property bool duplicate: draftUrl !== "" && Events.has(draftUrl)
    readonly property bool invalid: calUrl.text.trim() !== "" && draftUrl === ""

    function addDraft(): void {
        if (Events.add(calName.text, calUrl.text)) {
            calName.text = "";
            calUrl.text = "";
        }
    }

    SettingsCard {
        title: "Agendas"
        description: {
            if (Events.syncing)
                return "Synchronisation en cours…";
            if (Events.calendars.length === 0)
                return "Aucun emploi du temps : ajoute un lien iCal ci-dessous. Les cours à venir s'affichent dans l'îlot (focus heure).";
            const s = Events.status.synced ? new Date(Events.status.synced) : null;
            if (!s || isNaN(s.getTime()))
                return "Synchronisés toutes les heures";
            const day = s.toDateString() === new Date().toDateString() ? "aujourd'hui" : Qt.locale("fr_FR").toString(s, "d MMMM");
            return `Synchronisés toutes les heures · dernière fois ${day} à ${TimeFormat.time(s, false)}`;
        }
        actions: TextButton {
            visible: Events.calendars.length > 0
            enabled: !Events.syncing
            implicitHeight: 26
            icon: "refresh-cw"
            text: Events.syncing ? "En cours…" : "Synchroniser"
            onClicked: Events.sync()
        }

        Repeater {
            model: Events.calendars

            delegate: SettingRow {
                id: calRow

                required property var modelData
                readonly property var st: Events.statusOf(modelData.url)
                readonly property int count: Events.upcomingCount(modelData.url)
                property bool confirming: false

                title: modelData.name
                opacity: modelData.enabled ? 1 : 0.6
                description: {
                    const host = modelData.url.split("/")[2] ?? "";
                    const n = count === 0 ? "aucun événement à venir" : `${count} événement${count > 1 ? "s" : ""} à venir`;
                    if (!st)
                        return `${host} · ${Events.syncing ? "synchronisation…" : "pas encore synchronisé"}`;
                    if (!st.ok)
                        return `${host} · échec : ${st.error}${count > 0 ? ` (${n} gardés)` : ""}`;
                    return `${host} · ${n}${modelData.enabled ? "" : " · masqué"}`;
                }

                TextButton {
                    visible: calRow.confirming
                    text: "Annuler"
                    onClicked: calRow.confirming = false
                }

                // Deux clics : rien n'est supprimé par erreur
                TextButton {
                    visible: calRow.confirming
                    danger: true
                    icon: "trash-2"
                    text: "Supprimer"
                    onClicked: Events.remove(calRow.modelData.url)
                }

                IconButton {
                    visible: !calRow.confirming
                    icon: "trash-2"
                    onClicked: calRow.confirming = true
                }

                Switch {
                    checked: calRow.modelData.enabled
                    onToggled: Events.setEnabled(calRow.modelData.url, !calRow.modelData.enabled)
                }
            }
        }
    }

    SettingsCard {
        title: "Ajouter un emploi du temps"
        description: "Sur l'ENT : emploi du temps → export ou abonnement iCal, puis copie le lien."

        ColumnLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            Layout.bottomMargin: 6
            spacing: 8

            InputField {
                id: calName

                Layout.fillWidth: true
                placeholder: "Nom (facultatif), par exemple « Fac »"
                onAccepted: calUrl.focusInput()
            }

            InputField {
                id: calUrl

                Layout.fillWidth: true
                placeholder: "Lien iCal (https://… ou webcal://…)"
                onAccepted: root.addDraft()
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: 8

                StyledText {
                    Layout.fillWidth: true
                    text: root.duplicate ? "Cet emploi du temps est déjà dans la liste" : root.invalid ? "Ce n'est pas un lien (il doit commencer par https:// ou webcal://)" : ""
                    color: Theme.danger
                    font.pixelSize: Theme.fontSizeSmall
                    wrapMode: Text.Wrap
                }

                TextButton {
                    enabled: root.draftUrl !== "" && !root.duplicate
                    primary: true
                    icon: "plus"
                    text: "Ajouter"
                    onClicked: root.addDraft()
                }
            }
        }
    }
}
