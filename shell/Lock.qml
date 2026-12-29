import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pam
import Quickshell.Wayland

// Lock screen over the ext-session-lock protocol: black, the logo in white with a
// soft accent glow, the time, and a password field checked through PAM (service
// "facet-lock"). If the shell dies while locked, the compositor keeps the session
// locked.
//
// Locks on: `facet ipc call lock lock` (Super+L, quick settings), 10 minutes of
// idle, before suspend, and on `loginctl lock-session`.
Scope {
    id: root

    // Message under the password field, e.g. after a failed attempt.
    property string status: ""
    property bool busy: false
    property string pendingPassword: ""

    function lock() {
        status = "";
        session.locked = true;
    }

    function submit(password) {
        if (busy || password === "") return;
        busy = true;
        status = "";
        pendingPassword = password;
        pam.start();
    }

    Connections {
        target: Ui

        function onLockRequested() {
            root.lock();
        }
    }

    WlSessionLock {
        id: session

        onLockedChanged: {
            if (!locked) {
                pam.abort();
                root.busy = false;
            }
        }

        surface: Component {
            WlSessionLockSurface {
                id: surface

                color: Theme.bg

                SystemClock {
                    id: clock

                    precision: SystemClock.Minutes
                }

                Column {
                    anchors.centerIn: parent
                    spacing: 28

                    Item {
                        id: logoBox

                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 180
                        height: 180

                        readonly property string logo: Quickshell.env("FACET_LOGO") ?? ""

                        Image {
                            id: logo

                            anchors.fill: parent
                            visible: false
                            source: logoBox.logo ? "file://" + logoBox.logo : ""
                            sourceSize: Qt.size(360, 360)
                            fillMode: Image.PreserveAspectFit
                            smooth: true
                            mipmap: true
                        }

                        MultiEffect {
                            anchors.fill: parent
                            source: logo
                            visible: logo.status === Image.Ready
                            shadowEnabled: true
                            shadowColor: Theme.accent
                            shadowBlur: 1.0
                            shadowOpacity: 0.55
                            shadowHorizontalOffset: 0
                            shadowVerticalOffset: 0
                            blurMax: 48
                            autoPaddingEnabled: true
                        }

                        Mark {
                            anchors.centerIn: parent
                            visible: logo.status !== Image.Ready
                            size: 120
                            color: Theme.text
                        }
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        mono: true
                        text: Qt.formatDateTime(clock.date, "h:mm AP")
                        font.pixelSize: 44
                        font.weight: Font.Light
                        color: Theme.text
                    }

                    Item {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320
                        height: 44

                        NeonPanel {
                            anchors.fill: parent
                            cut: 8
                            fill: Theme.alpha(Theme.bg, 1)
                            edge: root.status ? Theme.alert : Theme.accent
                            glow: root.busy ? 0.9 : 0.45
                        }

                        TextInput {
                            id: field

                            anchors.fill: parent
                            anchors.leftMargin: 18
                            anchors.rightMargin: 18
                            verticalAlignment: TextInput.AlignVCenter
                            horizontalAlignment: TextInput.AlignHCenter
                            echoMode: TextInput.Password
                            passwordCharacter: "◆"
                            color: Theme.accent
                            font.family: Theme.mono
                            font.pixelSize: 14
                            font.letterSpacing: 4
                            enabled: !root.busy
                            focus: true
                            Component.onCompleted: forceActiveFocus()

                            Keys.onReturnPressed: { root.submit(text); text = ""; }
                            Keys.onEnterPressed: { root.submit(text); text = ""; }
                            Keys.onEscapePressed: text = ""

                            Label {
                                anchors.centerIn: parent
                                visible: !field.text && !root.busy
                                caps: true
                                text: "password"
                                font.pixelSize: 10
                                color: Theme.faint
                            }
                        }
                    }

                    Label {
                        anchors.horizontalCenter: parent.horizontalCenter
                        caps: true
                        text: root.busy ? "checking" : root.status
                        font.pixelSize: 10
                        color: root.busy ? Theme.muted : Theme.alert
                    }
                }
            }
        }
    }

    PamContext {
        id: pam

        config: "facet-lock"
        configDirectory: "/etc/pam.d"

        onResponseRequiredChanged: {
            if (responseRequired && root.pendingPassword !== "") {
                respond(root.pendingPassword);
                root.pendingPassword = "";
            }
        }
        onCompleted: result => {
            root.busy = false;
            if (result === PamResult.Success) session.locked = false;
            else root.status = "wrong password";
        }
        onError: error => {
            root.busy = false;
            root.pendingPassword = "";
            root.status = "authentication error";
        }
    }

    IpcHandler {
        target: "lock"

        function lock(): void {
            root.lock();
        }
    }

    IdleMonitor {
        timeout: 600
        respectInhibitors: true
        onIsIdleChanged: if (isIdle) root.lock()
    }

    // Lock before suspend and on `loginctl lock-session` by watching logind.
    Process {
        id: logind

        readonly property string sessionId: Quickshell.env("XDG_SESSION_ID") ?? ""
        // logind object paths escape a leading digit: session "2" is "_32".
        readonly property string sessionPath: sessionId
            ? "/org/freedesktop/login1/session/_" + sessionId.charCodeAt(0).toString(16) + sessionId.slice(1)
            : ""

        running: true
        command: ["gdbus", "monitor", "--system", "--dest", "org.freedesktop.login1"]
        stdout: SplitParser {
            onRead: line => {
                if (line.includes("PrepareForSleep (true,)")) root.lock();
                else if (logind.sessionPath && line.startsWith(logind.sessionPath + ": org.freedesktop.login1.Session.Lock")) root.lock();
            }
        }
        onExited: logindRestart.start()
    }

    Timer {
        id: logindRestart

        interval: 5000
        onTriggered: logind.running = true
    }
}
