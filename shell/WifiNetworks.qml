import QtQuick
import Quickshell
import Quickshell.Networking

// The Wi-Fi networks in range, each with a connect or disconnect button, and a
// password prompt below them. Scans while visible.
Section {
    id: root

    required property var device

    readonly property var networks: [...(device?.networks.values ?? [])].filter(n => n.name).sort((a, b) =>
        (b.connected - a.connected) || (b.known - a.known) || (bars(b) - bars(a)) || a.name.localeCompare(b.name))

    // The network last acted on here; failures of NetworkManager's own attempts are ignored.
    property var attempted: null
    // Whether that attempt is what saved it, so that giving up removes it again.
    property bool newlySaved: false
    property var prompting: null
    property string error

    function bars(network) {
        return Math.ceil(network.signalStrength * 4);
    }

    function usesPassword(network) {
        return [WifiSecurityType.WpaPsk, WifiSecurityType.Wpa2Psk, WifiSecurityType.Sae].includes(network.security);
    }

    function isOpen(network) {
        return [WifiSecurityType.Open, WifiSecurityType.Owe].includes(network.security);
    }

    function activate(network) {
        cancel();
        if (network.connected) {
            network.disconnect();
            return;
        }
        attempted = network;
        newlySaved = !network.known;
        if (network.known || isOpen(network)) network.connect();
        else if (usesPassword(network)) ask(network);
        else error = "Set up " + network.name + " in All settings";
    }

    function ask(network) {
        password.text = "";
        prompting = network;
        password.forceActiveFocus();
    }

    function submit() {
        if (!prompting || password.text.length < 8) return;
        const network = prompting;
        error = "";
        prompting = null;
        network.connectWithPsk(password.text);
        password.text = "";
    }

    function cancel() {
        if (prompting && newlySaved && prompting.known) prompting.forget();
        password.text = "";
        prompting = null;
        attempted = null;
        error = "";
    }

    function failed(network, reason) {
        if (network !== attempted) return;
        if (reason === ConnectionFailReason.NoSecrets && usesPassword(network)) {
            error = "Password not accepted";
            ask(network);
        } else {
            error = "Could not connect to " + network.name;
        }
    }

    title: "Networks"
    onVisibleChanged: if (!visible) cancel()

    Binding {
        target: root.device
        when: root.visible && root.device !== null
        property: "scannerEnabled"
        value: true
    }

    ListView {
        width: parent.width
        height: Math.min(count, 6) * 30
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: ScriptModel {
            values: root.networks
        }

        delegate: Item {
            id: row

            required property var modelData

            width: ListView.view.width
            height: 30

            Connections {
                target: row.modelData

                function onConnectionFailed(reason) {
                    root.failed(row.modelData, reason);
                }
            }

            Meter {
                id: signal

                x: 4
                anchors.verticalCenter: parent.verticalCenter
                value: root.bars(row.modelData) / 4
                segments: 4
                segmentWidth: 3
                segmentHeight: 9
            }

            Label {
                anchors {
                    left: signal.right
                    leftMargin: 12
                    right: action.left
                    rightMargin: 8
                    verticalCenter: parent.verticalCenter
                }
                text: row.modelData.name
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: row.modelData.connected || row.modelData.known ? Theme.text : Theme.muted
            }

            MouseArea {
                id: action

                anchors {
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }
                width: 92
                height: 24
                enabled: !row.modelData.stateChanging
                cursorShape: Qt.PointingHandCursor
                hoverEnabled: true
                onClicked: root.activate(row.modelData)

                ChamferRect {
                    anchors.fill: parent
                    cut: 5
                    fill: action.containsMouse ? Theme.surfaceHi : "transparent"
                    stroke: row.modelData.connected ? Theme.accent : Theme.line
                }

                Label {
                    anchors.centerIn: parent
                    caps: true
                    font.pixelSize: 8
                    color: row.modelData.connected ? Theme.text : Theme.muted
                    text: row.modelData.stateChanging ? "wait" : (row.modelData.connected ? "disconnect" : "connect")
                }
            }
        }
    }

    Label {
        visible: root.networks.length === 0
        text: "Searching…"
        color: Theme.muted
    }

    Label {
        visible: root.error !== ""
        width: parent.width
        text: root.error
        textFormat: Text.PlainText
        elide: Text.ElideRight
        color: Theme.alert
    }

    Item {
        visible: root.prompting !== null
        width: parent.width
        height: 34

        ChamferRect {
            anchors.fill: parent
            cut: 6
            fill: Theme.surface
            stroke: Theme.accent
        }

        TextInput {
            id: password

            anchors {
                left: parent.left
                right: parent.right
                leftMargin: 12
                rightMargin: 12
                verticalCenter: parent.verticalCenter
            }
            clip: true
            echoMode: TextInput.Password
            color: Theme.text
            selectionColor: Theme.accentDim
            font.family: Theme.sans
            font.pixelSize: 13
            onAccepted: root.submit()
            Keys.onEscapePressed: root.cancel()

            Label {
                visible: !password.text
                width: parent.width
                text: "Password for " + (root.prompting?.name ?? "")
                textFormat: Text.PlainText
                elide: Text.ElideRight
                color: Theme.faint
            }
        }
    }
}
