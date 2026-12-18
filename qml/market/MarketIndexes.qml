import QtQuick
import QtQuick.Layouts
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import ".."
import "MarketAssets.js" as Assets

// Benchmark readouts: name above a bold price and daily change. Each opens its
// instrument in the Stock view; wraps in narrow headers. Outside the regular
// session the equity indexes show their futures, tagged FUT.
Flow {
    id: root
    property MarketSession session: null
    readonly property bool offHours: !!session && session.state !== "" && !session.opened
    spacing: Style.space(6)
    Repeater {
        model: Assets.benchmarks
        Rectangle {
            id: tile
            required property var modelData
            readonly property var asset: Assets.benchmark(modelData, root.offHours)
            readonly property var quote: StockStore.marketQuotes[asset.symbol] || {}
            readonly property var percent: Assets.benchmarkPercent(asset, quote)
            objectName: "benchmark_" + modelData.symbol
            width: lines.implicitWidth + Style.space(20)
            height: lines.implicitHeight + Style.space(12)
            radius: Tone.finance ? Style.space(10) : Style.cornerRadius
            border.width: Tone.finance ? 1 : 0
            border.color: Tone.line
            color: mouse.containsMouse ? Tone.backdropHovered : Tone.backdrop
            ColumnLayout {
                id: lines
                anchors.centerIn: parent
                spacing: Style.space(3)
                RowLayout {
                    spacing: Style.space(6)
                    Label { text: tile.asset.name; color: Util.alpha(Commons.Color.foreground, .75); font.pixelSize: Style.font.bodySmall }
                    Rectangle {
                        visible: !!tile.asset.futures
                        implicitWidth: tag.implicitWidth + Style.space(8)
                        implicitHeight: tag.implicitHeight + Style.space(2)
                        radius: Style.cornerRadius
                        color: "transparent"
                        border.width: 1
                        border.color: Util.alpha(Commons.Color.foreground, .35)
                        Label { id: tag; anchors.centerIn: parent; text: "FUT"; color: Util.alpha(Commons.Color.foreground, .75); font.pixelSize: Style.font.bodySmall * .8 }
                    }
                }
                RowLayout {
                    spacing: Style.space(8)
                    Label { text: StockStore.price(tile.quote.price); font.bold: true }
                    Label { text: StockStore.percent(tile.percent); color: StockStore.direction(tile.percent); font.bold: true }
                }
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: StockStore.select(tile.asset.symbol)
            }
            Ui.PanelToolTip {
                visible: mouse.containsMouse
                text: StockStore.marketQuotesRequest.data.error || tile.quote.error
                    || (tile.asset.futures ? tile.asset.name + " futures (" + tile.asset.symbol + "), shown while the cash index is closed. "
                        + (Number.isFinite(tile.quote.sinceClose) ? "Change since the last close.\n" : "Change since the last settlement.\n") : "")
                    + "Open " + tile.asset.symbol + (tile.quote.updated ? " · " + Qt.formatDateTime(new Date(tile.quote.updated * 1000), "d MMM hh:mm") : "")
            }
            Accessible.role: Accessible.Button
            Accessible.name: tile.asset.name + (tile.asset.futures ? " futures " : " ") + StockStore.price(tile.quote.price) + " " + StockStore.percent(tile.percent)
        }
    }
}
