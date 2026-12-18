import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import ".."
import "PixelSprites.js" as Sprites

Item {
    id: root
    objectName: "marketMood"
    property var session: null
    // Friday's move is not the market's mood on a Saturday or Sunday.
    visible: !Tone.finance && !(session && session.weekend)
    readonly property var quote: StockStore.marketQuotes["^SPX"] || {}
    readonly property var change: quote.percent
    readonly property bool known: Number.isFinite(change) && !StockStore.marketQuotesRequest.data.stale && !StockStore.marketQuotesRequest.data.error
    implicitWidth: art.implicitWidth
    implicitHeight: art.implicitHeight
    PixelArt {
        id: art
        anchors.centerIn: parent
        pixels: !root.known || root.change === 0 ? Sprites.neutral : root.change < 0 ? Sprites.bear : Sprites.bull
        ink: !root.known || root.change === 0 ? Tone.muted : StockStore.direction(root.change)
        shade: Commons.Color.foreground
        opacity: root.known ? 1 : .35
    }
    HoverHandler { id: hover }
    Ui.PanelToolTip { visible: hover.hovered; text: root.known ? "S&P 500 · latest daily change " + StockStore.percent(root.change) : "Waiting for market direction" }
    Accessible.role: Accessible.StaticText
    Accessible.name: root.known ? "S&P 500 " + StockStore.percent(root.change) : "Market direction unavailable"
}
