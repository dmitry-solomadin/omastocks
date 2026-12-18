import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Ui as Ui
import ".."

// One delegate for the details grid and the optional single-column side panel.
Rectangle {
    id: card
    required property bool vertical
    required property bool compact
    required property var quote
    required property var model
    readonly property real pad: Tone.finance ? Style.space(19) : 0
    implicitHeight: metrics.implicitHeight + pad * 2
    radius: Style.space(16)
    color: Tone.finance ? Tone.panel : "transparent"
    border.width: Tone.finance ? 1 : 0
    border.color: Tone.line
    ColumnLayout {
        id: metrics
        x: card.pad; y: card.pad
        width: Math.max(0, card.width - 2 * card.pad)
        spacing: Style.space(Tone.finance ? 12 : 18)
        SectionHeading { visible: !Tone.finance; text: "MARKET DETAILS" }
        Label { visible: Tone.finance; text: "Key statistics"; font.pixelSize: Style.space(18); font.weight: Font.DemiBold }
        GridLayout {
            objectName: "marketDetailsGrid"
            Layout.fillWidth: true
            columns: card.vertical ? 1 : card.compact ? 2 : 3
            uniformCellWidths: true
            rowSpacing: card.vertical ? 0 : Style.space(Tone.finance ? 15 : 22)
            columnSpacing: Style.space(Tone.finance ? 20 : 24)
            Repeater {
                model: card.model
                ColumnLayout {
                    required property var modelData
                    required property int index
                    objectName: "marketDetail_" + modelData.name
                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.preferredWidth: 0
                    Layout.alignment: Qt.AlignTop
                    spacing: Style.space(Tone.finance ? 7 : 6)
                    Rectangle {
                        visible: card.vertical && index > 0
                        Layout.fillWidth: true
                        Layout.preferredHeight: 1
                        color: Tone.line
                    }
                    GridLayout {
                        Layout.fillWidth: true
                        Layout.bottomMargin: card.vertical ? Style.space(7) : 0
                        columns: card.vertical && !modelData.range ? 2 : 1
                        columnSpacing: Style.space(8)
                        rowSpacing: Style.space(6)
                        Label {
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            text: modelData.name; color: Tone.muted
                            font.pixelSize: Tone.small
                            wrapMode: Text.Wrap
                        }
                        Label {
                            Layout.fillWidth: true; Layout.minimumWidth: 0
                            horizontalAlignment: card.vertical ? Text.AlignRight : Text.AlignLeft
                            visible: !modelData.range
                            text: modelData.value || "—"
                            font.weight: Tone.finance ? Font.DemiBold : Font.Bold
                            wrapMode: Text.Wrap
                        }
                        RangeGauge {
                            objectName: modelData.range ? "yearRangeGauge" : ""
                            visible: modelData.range === true
                            Layout.fillWidth: true
                            low: card.quote.yearLow; high: card.quote.yearHigh; price: card.quote.price
                        }
                    }
                    HoverHandler { id: detailHover; enabled: !!modelData.hint }
                    Ui.PanelToolTip { visible: detailHover.hovered && !!modelData.hint; text: modelData.hint || "" }
                }
            }
        }
    }
}
