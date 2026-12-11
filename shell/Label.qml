import QtQuick

Text {
    property bool mono: false
    property bool caps: false

    color: Theme.text
    font.family: mono ? Theme.mono : Theme.sans
    font.pixelSize: 12
    font.capitalization: caps ? Font.AllUppercase : Font.MixedCase
    font.letterSpacing: caps ? 1.6 : 0
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
