import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import ".."

Controls.Button {
    id: root
    HoverHandler { cursorShape: Qt.PointingHandCursor }
    property bool selected: false
    property bool underline: false
    property string hint: ""
    property color ink: selected ? Tone.accent : Tone.ink
    // On a page header's sky, the same backdrop as the benchmark tiles.
    property bool backdrop: false
    implicitHeight: Style.space(34)
    implicitWidth: label.implicitWidth + Style.space(24)
    padding: Style.space(10)
    font.family: Tone.family
    font.pixelSize: Tone.body
    hoverEnabled: true
    Ui.PanelToolTip { visible: root.hovered && root.hint !== ""; text: root.hint }
    Accessible.name: hint || text
    background: Rectangle {
        radius: Tone.finance ? Math.min(height / 2, Style.space(9)) : Style.cornerRadius
        border.width: !root.underline && Tone.finance && (root.backdrop || root.visualFocus) ? 1 : 0
        border.color: root.visualFocus ? Tone.accent : Tone.border
        Rectangle {
            visible: root.underline && (root.selected || root.visualFocus)
            anchors.bottom: parent.bottom
            width: parent.width
            height: Style.space(2)
            color: Tone.accent
        }
        color: root.underline ? "transparent" : root.down ? Util.alpha(Tone.ink, .16) : root.selected ? Util.alpha(Tone.accent, .12)
            : root.hovered ? (root.backdrop ? Tone.backdropHovered : Util.alpha(Tone.ink, .07))
            : root.backdrop ? Tone.backdrop : "transparent"
    }
    contentItem: Label {
        id: label
        text: root.text
        color: root.ink
        font.family: root.font.family
        font.pixelSize: root.font.pixelSize
        font.weight: root.selected ? (Tone.finance ? Font.DemiBold : Font.Bold) : root.font.weight
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
        opacity: root.enabled ? 1 : .4
    }
}
