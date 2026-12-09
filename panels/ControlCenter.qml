import QtQuick
import QtQuick.Layouts
import qs.panels.controlcenter
import qs.services
import qs.theme

// Centre de contrôle (SPEC §6) : volet de 400 px sur toute la hauteur, qui glisse
// depuis la droite ; réglages, puis notifications ; sous-pages.
Panel {
    id: root

    property string page: "main"

    name: "control"
    contentWidth: Theme.controlCenterWidth
    drawer: true

    function go(p: string): void {
        page = p;
        scrollToTop();
    }

    // Ouvert sur une sous-page (Panels.showControl : Paramètres → VPN…)
    function takePage(): void {
        if (Panels.controlPage !== "") {
            go(Panels.controlPage);
            Panels.controlPage = "";
        }
    }

    Component.onCompleted: takePage()

    Connections {
        target: Panels

        function onControlPageChanged(): void {
            root.takePage();
        }
    }

    Loader {
        id: loader

        Layout.fillWidth: true
        sourceComponent: ({
                main: mainPage,
                wifi: wifiPage,
                bluetooth: bluetoothPage,
                vpn: vpnPage,
                audio: audioPage,
                modes: modesPage,
                capture: capturePage,
                record: recordPage
            })[root.page]
        onLoaded: enter.restart()

        ParallelAnimation {
            id: enter

            NumberAnimation {
                target: loader.item
                property: "opacity"
                from: 0
                to: 1
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
            NumberAnimation {
                target: loader.item
                property: "x"
                from: root.page === "main" ? -12 : 12
                to: 0
                duration: Theme.durNormal
                easing.type: Theme.easing
            }
        }
    }

    Component {
        id: mainPage

        MainPage {
            onOpenPage: p => root.go(p)
        }
    }

    Component {
        id: wifiPage

        WifiPage {
            onBack: root.go("main")
        }
    }

    Component {
        id: bluetoothPage

        BluetoothPage {
            onBack: root.go("main")
        }
    }

    Component {
        id: vpnPage

        VpnPage {
            onBack: root.go("main")
        }
    }

    Component {
        id: capturePage

        CapturePage {
            onBack: root.go("main")
        }
    }

    Component {
        id: recordPage

        RecordPage {
            onBack: root.go("main")
        }
    }

    Component {
        id: modesPage

        ModesPage {
            onBack: root.go("main")
        }
    }

    Component {
        id: audioPage

        AudioPage {
            onBack: root.go("main")
        }
    }
}
