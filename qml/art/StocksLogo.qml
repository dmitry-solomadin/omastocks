import QtQuick
import qs.Commons
import qs.Commons as Commons
import ".."

// Sidebar logo: vector candles beside "Stocks". The candles rise in sequence on
// play().
Row {
    id: root
    objectName: "stocksLogo"
    property real unit: Style.space(20)
    spacing: unit * .45
    Accessible.role: Accessible.StaticText
    Accessible.name: Tone.finance ? "Omastocks" : "Stocks"
    function play() { grow.restart() }
    CandleMark { id: mark; unit: root.unit; color: Tone.accent; hollow: Tone.finance ? Tone.rail : Tone.paper; anchors.verticalCenter: parent.verticalCenter }
    Text {
        anchors.verticalCenter: parent.verticalCenter
        text: root.Accessible.name
        color: Tone.ink
        font.family: "Adwaita Sans"
        font.weight: Font.Bold
        font.pixelSize: root.unit * 1.05
        textFormat: Text.PlainText
        renderType: Text.NativeRendering
    }
    NumberAnimation { id: grow; target: mark; property: "rise"; from: 0; to: 1; duration: Tone.finance ? Style.duration(190) : 520; easing.type: Easing.OutCubic }
}
