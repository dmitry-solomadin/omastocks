import QtQuick
import QtQuick.Controls as Controls
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import ".."

// A section's title: spaced capitals, flush with the content's left edge. A
// collapsible section sets `collapsible`; its chevron trails the title, so every
// title starts at the same x whether it folds or not. A `hint` shows on hover;
// only a collapsible title brightens and shows the hand cursor.
Controls.AbstractButton {
    id: root
    property bool collapsible: false
    property bool open: true
    property string hint: ""
    readonly property color ink: hovered && collapsible ? (Tone.finance ? Tone.accent : Tone.ink)
        : (Tone.finance ? Tone.ink : Tone.muted)
    enabled: collapsible || hint !== ""
    hoverEnabled: enabled
    padding: 0
    implicitWidth: row.implicitWidth
    implicitHeight: Style.space(34)
    font.family: Tone.family
    font.pixelSize: Tone.finance ? Style.space(17) : Style.font.bodySmall
    Accessible.name: text
    Accessible.role: collapsible ? Accessible.Button : Accessible.StaticText
    Accessible.description: hint
    HoverHandler { enabled: root.collapsible; cursorShape: Qt.PointingHandCursor }
    Ui.PanelToolTip { visible: root.hovered && root.hint !== ""; text: root.hint }
    contentItem: Item {
        Row {
            id: row
            anchors.verticalCenter: parent.verticalCenter
            spacing: Style.space(8)
            Label {
                text: Tone.finance && root.text === root.text.toUpperCase() && root.text.length > 3 && !["STOCKTWITS", "AI ANALYSIS"].includes(root.text)
                    ? root.text.slice(0, 1) + root.text.slice(1).toLowerCase() : root.text
                color: root.ink
                font.family: root.font.family
                font.pixelSize: root.font.pixelSize
                font.weight: Tone.finance ? Font.DemiBold : Font.Bold
                font.letterSpacing: Tone.finance ? 0 : Style.space(1)
            }
            Label {
                visible: root.collapsible
                anchors.verticalCenter: parent.verticalCenter
                text: root.open ? "▾" : "▸"
                color: root.ink
                font.pixelSize: root.font.pixelSize
            }
        }
    }
    background: null
}
