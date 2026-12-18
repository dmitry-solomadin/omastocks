import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "."
import "charts/ChartMath.js" as ChartMath

FloatingWindow {
    id: window
    // Divides the Stock page's sections; the column adds its spacing on both sides.
    component SectionDivider: Rectangle {
        Layout.fillWidth: true
        Layout.topMargin: Style.space(6)
        Layout.bottomMargin: Style.space(2)
        height: 1
        color: Util.alpha(Commons.Color.foreground, .1)
    }
    property var shell: null
    readonly property bool analysisOpen: moveAnalysisPopup.opened
    readonly property bool bullBearOpen: bullBearPopup.opened
    readonly property bool marketBriefOpen: marketBriefPopup.opened
    // AI reports are modal: keys and shortcuts stay with them while one is open.
    readonly property bool reportOpen: analysisOpen || bullBearOpen || marketBriefOpen
    readonly property var popupContents: [settingsMenu.contentItem, moveAnalysisPopup.contentItem, bullBearPopup.contentItem, marketBriefPopup.contentItem]
    title: "Stocks"
    visible: false
    implicitWidth: Style.space(Tone.finance ? 1250 : 1100)
    implicitHeight: Style.space(740)
    minimumSize: Qt.size(Style.space(720), Style.space(500))
    color: Tone.paper
    // A compositor close must also clear FloatingWindow's requested visibility.
    onClosed: visible = false
    onMinimizedChanged: StockStore.windowMinimized = minimized
    onVisibleChanged: {
        StockStore.windowOpen = visible
        if (visible) wordmark.play()
        if (!visible) { settingsMenu.close(); moveAnalysisPopup.close(); bullBearPopup.close(); marketBriefPopup.close(); watchlistMenu.close(); watchlistSelector.close(); list.cancelDrag() }
    }
    readonly property var quote: StockStore.quote
    // The session decides the header's caption: "At close" above the price out
    // of session. The stock's own quote has
    // it; until that arrives, the session its market is known to be in, so the
    // layout is right at once. When that is unknown (a foreign listing), it is
    // laid out as closed with the caption left blank until the quote says.
    readonly property string session: quote.marketState || StockStore.expectedSession(StockStore.selected)
    readonly property bool regularSession: session === "REGULAR"
    // While a new range of the same stock loads, the chart last drawn stays,
    // dimmed, instead of blanking. A new stock starts blank: another stock's
    // line would be wrong. A failed load ends the hold like any reply.
    readonly property var liveSeries: MarketStore.extendedChart ? MarketStore.extended : StockStore.visibleChart
    property var drawnSeries: ({})
    onLiveSeriesChanged: if ((liveSeries.points || []).length) drawnSeries = liveSeries
    readonly property bool holdingChart: !(liveSeries.points || []).length && StockStore.chartLoading
        && drawnSeries.symbol === StockStore.selected && (drawnSeries.points || []).length > 0
    readonly property var series: holdingChart ? drawnSeries : liveSeries
    // The range of the data drawn, which lags the range buttons while holding.
    readonly property string chartPeriod: series.range || StockStore.period
    readonly property var points: series.points || []
    readonly property var rangeChange: points.length > 1 && points[0][1] !== 0
        ? (points[points.length - 1][1] - points[0][1]) / points[0][1] * 100 : null
    readonly property color chartColor: StockStore.direction(chartPeriod === "1D" && !(series.sessions || []).length ? quote.percent : rangeChange)
    // The one change line, under the price, follows the range drawn: on 1D the
    // live quote's change since the previous close, on other ranges the chart's
    // from its first point to its last.
    readonly property bool dayRange: chartPeriod === "1D"
    readonly property var periodChange: dayRange ? quote.change : points.length > 1 ? points[points.length - 1][1] - points[0][1] : null
    readonly property var periodPercent: dayRange ? quote.percent : rangeChange
    readonly property bool hasPeriodChange: periodChange !== null && periodChange !== undefined
    readonly property string periodChangeText: hasPeriodChange
        ? (periodChange >= 0 ? "+" : "") + StockStore.price(periodChange) + " (" + StockStore.percent(periodPercent) + ")"
        : dayRange ? "Daily change unavailable" : ""
    readonly property string periodPhraseText: hasPeriodChange
        ? ChartMath.periodPhrase(chartPeriod, dayRange ? (quote.updated ? [[quote.updated, 0]] : []) : points, Date.now() / 1000) : ""
    // While a company's valuation loads, Market details keeps placeholder slots
    // in their final order, so the grid does not grow or reshuffle on arrival.
    readonly property var valuationLabels: ["Market cap", "P/E (TTM)", "Price / sales", "Price / book", "EV / EBITDA"]
    readonly property bool valuationPending: MarketStore.companyResearchActive
        && (MarketStore.valuation.symbol !== StockStore.selected || (MarketStore.valuationRequest.busy && !(MarketStore.valuation.metrics || []).length))
    // Ownership slots follow the same rule, and stay hidden for funds without it.
    readonly property var ownership: MarketStore.ownership
    readonly property bool ownershipKnown: [ownership.institutionsPercent, ownership.insidersPercent, ownership.shortPercentFloat].some(Number.isFinite)
    readonly property bool ownershipPending: MarketStore.companyResearchActive
        && (ownership.symbol !== StockStore.selected || (MarketStore.ownershipRequest.busy && !ownershipKnown))
    readonly property var ownershipDetails: {
        if (!ownershipPending && !ownershipKnown) return []
        const percent = value => StockStore.financial(value, "percent")
        const day = value => value ? Qt.formatDate(new Date(value + "T12:00:00"), "d MMM yyyy") : ""
        const holders = (ownership.holders || []).map(row => row.name + " · " + percent(row.percent))
        const reported = (ownership.holders || []).length && ownership.holders[0].date ? day(ownership.holders[0].date) : ""
        return [
            {name: "Institutional ownership", value: percent(ownership.institutionsPercent), hint: [
                Number.isFinite(ownership.institutionsFloatPercent) ? percent(ownership.institutionsFloatPercent) + " of float" : "",
                Number.isFinite(ownership.institutionsCount) ? Number(ownership.institutionsCount).toLocaleString(Qt.locale(), 'f', 0) + " institutions" : "",
                "Shorted shares are counted twice, by the lender and the buyer,\nso heavily shorted stocks can exceed 100%",
                holders.length ? "\nLargest holders" + (reported ? " · " + reported : "") + "\n" + holders.join("\n") : ""
            ].filter(line => !!line).join("\n")},
            {name: "Insider ownership", value: percent(ownership.insidersPercent)},
            {name: "Other holders (est.)", value: percent(ownership.othersPercent), hint: Number.isFinite(ownership.othersPercent) ? [
                "Shares not held by institutions or insiders, mostly individual investors",
                "Estimated after removing the short-sale double count",
                [reported ? "Holdings as of " + reported : "", ownership.shortDate ? "short interest " + day(ownership.shortDate) : ""]
                    .filter(part => !!part).join(" · ")
            ].filter(line => !!line).join("\n") : ""},
            {name: "Short interest", value: Number.isFinite(ownership.shortPercentFloat) ? percent(ownership.shortPercentFloat) + " of float" : "—", hint: [
                Number.isFinite(ownership.shortRatio) ? ownership.shortRatio.toFixed(2) + " days to cover" : "",
                Number.isFinite(ownership.shortShares) ? StockStore.compact(ownership.shortShares) + " shares short"
                    + (Number.isFinite(ownership.shortPriorShares) ? " · prior month " + StockStore.compact(ownership.shortPriorShares) : "") : "",
                ownership.shortDate ? "Reported " + day(ownership.shortDate) : ""
            ].filter(line => !!line).join("\n")}
        ]
    }
    // Dividends arrive with the valuation, so they hold a slot while it loads.
    readonly property var dividendDetails: {
        if (valuationPending) return [{name: "Dividend yield", value: "—"}]
        const dividend = MarketStore.valuation.dividend
        if (!dividend) return []
        if (!dividend.yield) return [{name: "Dividend yield", value: "None"}]
        return [
            {name: "Dividend yield (TTM)", value: StockStore.financial(dividend.yield, "percent"), hint: [
                Number.isFinite(dividend.payoutRatio) ? "Payout ratio " + StockStore.financial(dividend.payoutRatio, "percent") + " of earnings" : "",
                dividend.years ? "Paid " + dividend.years + " years in a row" + (dividend.growthYears ? " · raised " + dividend.growthYears : "") : ""
            ].filter(line => !!line).join("\n")}
        ]
    }
    readonly property string warning: StockStore.error || series.error || quote.error ||
        (quote.stale && quote.price !== undefined ? "Showing saved prices. Refresh to check for updates." : "")
    function refresh() {
        StockStore.marketQuotesRequest.reload(true)
        if (StockStore.view !== "stock") workspace.refresh()
        else {
            StockStore.refresh(true)
            if (MarketStore.compareMode) fundamentalComparison.refresh()
            else companyActivity.refresh()
        }
    }

    // Only one copy is loaded. A narrow window places the same numbers below the plot.
    Component {
        id: facts
        MarketDetails {
            vertical: content.railShown
            compact: Tone.finance ? width < Style.space(610) : window.width < Style.space(900)
            quote: window.quote
            model: [
                {name: "Open", value: StockStore.price(window.quote.open)},
                {name: "Previous close", value: StockStore.price(window.quote.previous)},
                {name: "52-week range", range: true}
            ].concat((window.valuationPending ? window.valuationLabels.map(label => ({label: label})) : MarketStore.valuation.metrics || [])
                .map(metric => ({name: metric.label, value: StockStore.financial(metric.value, metric.kind, metric.currency)})))
            .concat([{name: "Volume", value: StockStore.compact(window.quote.volume)}])
            .concat(window.ownershipDetails).concat(window.dividendDetails)
            .concat([{name: "Exchange", value: window.quote.exchange || "—"}])
            .concat(MarketStore.valuation.sector || window.valuationPending ? [{name: "Sector", value: MarketStore.valuation.sector || "—"},
                {name: "Industry", value: MarketStore.valuation.industry || "—"}] : [])
        }
    }

    Item {
        id: content
        anchors.fill: parent
        readonly property bool wide: Tone.finance && width - sidebar.width >= Style.space(885)
        readonly property bool railShown: wide && StockStore.view === "stock" && !MarketStore.compareMode && !!StockStore.selected
        function jump(target) {
            if (target === financials && !MarketStore.financialsOpen) MarketStore.toggleFinancials()
            if (target === analysts && !MarketStore.analystsOpen) MarketStore.toggleSection("analysts")
            if (target === feedTabs) MarketStore.socialOpen = false
            // A disclosure can change the scroll extent. Wait for the layout pass.
            const view = StockStore.view
            Qt.callLater(() => {
                if (StockStore.view !== view) return
                const flick = (view === "stock" ? detailScroll : workspace).contentItem
                const y = target ? target.mapToItem(flick.contentItem, 0, 0).y - Style.space(12) : 0
                flick.cancelFlick()
                flick.contentY = flick.originY + Math.max(0, Math.min(y, flick.contentHeight - flick.height))
            })
        }
        Connections {
            target: StockStore
            function onViewChanged() { if (Tone.finance && StockStore.view !== "stock") content.jump(null) }
            function onSelectedChanged() {
                if (!Tone.finance || StockStore.view !== "stock") return
                content.jump(null)
                factsScroll.contentItem.contentY = 0
            }
        }
        Rectangle { visible: Tone.finance; anchors.fill: parent; color: Tone.paper }
        focus: true
        readonly property var chartRanges: ["1D", "1W", "1M", "3M", "YTD", "1Y", "2Y", "5Y", "ALL"]
        function moveRange(step) {
            if (StockStore.view !== "stock" || settingsMenu.opened || window.reportOpen || watchlistMenu.opened || rowMenu.opened || watchlistSelector.popupOpen) return
            const index = chartRanges.indexOf(StockStore.period) + step
            if (index >= 0 && index < chartRanges.length) StockStore.range(chartRanges[index])
        }
        Shortcut { sequence: "Ctrl+S"; context: Qt.ApplicationShortcut; enabled: content.Window.active && !settingsMenu.opened && !window.reportOpen && !watchlistMenu.opened; onActivated: { search.forceActiveFocus(); search.selectAll() } }
        Shortcut { sequence: "Ctrl+R"; context: Qt.ApplicationShortcut; enabled: content.Window.active; onActivated: window.refresh() }
        Shortcut { sequence: "Escape"; context: Qt.ApplicationShortcut; enabled: content.Window.active && !settingsMenu.opened && !window.reportOpen && !watchlistMenu.opened && !watchlistSelector.popupOpen; onActivated: {
            if (list.dragSymbol) list.cancelDrag()
            else if (detailChart.hasSelection) detailChart.clearSelection()
            else if (MarketStore.compareMode) MarketStore.closeComparison()
            else { search.clear(); content.forceActiveFocus() }
        } }
        Keys.onDownPressed: list.moveSelection(1)
        Keys.onUpPressed: list.moveSelection(-1)
        Keys.onLeftPressed: content.moveRange(-1)
        Keys.onRightPressed: content.moveRange(1)
        // Typing an English letter or digit outside a text field starts a new
        // search with it. Text fields take their own keys, so none reach here.
        Keys.onPressed: event => {
            if (event.modifiers & ~(Qt.ShiftModifier | Qt.KeypadModifier) || !/^[A-Za-z0-9]$/.test(event.text)) return
            if (settingsMenu.opened || window.reportOpen || watchlistMenu.opened || rowMenu.opened || watchlistSelector.popupOpen) return
            search.forceActiveFocus()
            search.text = event.text
            search.cursorPosition = search.text.length
            event.accepted = true
        }
        SettingsMenu { id: settingsMenu; parent: content; shell: window.shell }
        MoveAnalysis { id: moveAnalysisPopup; parent: content }
        BullBearReport { id: bullBearPopup; parent: content }
        MarketBrief { id: marketBriefPopup; parent: content }
        WatchlistMenu { id: watchlistMenu; parent: content }
        StockRowMenu { id: rowMenu; parent: content }
        Shortcut { sequence: "Ctrl+Z"; context: Qt.ApplicationShortcut; enabled: content.Window.active && !window.reportOpen && !!StockStore.lastRemoved && !search.activeFocus; onActivated: StockStore.undoRemove() }
        Connections { target: StockStore; function onActiveWatchlistChanged() { search.clear(); list.cancelDrag() } }
        Connections {
            target: StockStore
            function onStockAdded(ticker) {
                search.clear()
                content.forceActiveFocus()
                Qt.callLater(() => {
                    list.currentIndex = list.rows.findIndex(row => row.symbol === ticker)
                    if (list.currentIndex >= 0) list.positionViewAtIndex(list.currentIndex, ListView.Contain)
                })
            }
        }
        Connections {
            target: MarketStore
            function onCompareModeChanged() {
                Qt.callLater(() => detailScroll.contentItem.contentY = detailScroll.contentItem.originY || 0)
            }
        }
        Rectangle {
            id: sidebar
            width: Style.space(window.width < Style.space(900) ? (Tone.finance ? 238 : 245) : (Tone.finance ? 280 : 300))
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            color: Tone.rail
            Rectangle { anchors.right: parent.right; width: 1; height: parent.height; color: Util.alpha(Commons.Color.foreground, .1) }
            ColumnLayout {
                anchors.fill: parent
                anchors.margins: Style.space(Tone.finance ? 14 : 18)
                spacing: Style.space(Tone.finance ? 10 : 16)
                RowLayout {
                    Layout.fillWidth: true
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: wordmark.implicitHeight
                        // The icon glyphs sit slightly high in their buttons; lift the logo to
                        // share their visual centre line.
                        StocksLogo { id: wordmark; unit: Style.space(Tone.finance && sidebar.width < Style.space(255) ? 16 : 20); anchors.left: parent.left; anchors.verticalCenter: parent.verticalCenter; anchors.verticalCenterOffset: -Style.space(1) }
                    }
                    IconButton { text: "󰑐"; hint: window.warning || "Refresh prices · Ctrl+R"; ink: window.warning ? Commons.Color.urgent : Commons.Color.foreground; enabled: !StockStore.refreshing; onClicked: window.refresh() }
                    IconButton { objectName: "openSettings"; text: "󰒓"; hint: "Settings"; onClicked: settingsMenu.open() }
                }
                WatchlistSelector { id: watchlistSelector; Layout.fillWidth: true; onEditRequested: watchlistMenu.open() }
                InputField {
                    id: search
                    objectName: "stockSearch"
                    Layout.fillWidth: true
                    placeholderText: Tone.finance ? "Search stocks" : "Type to search · Ctrl+S"
                    leftPadding: Style.space(Tone.finance ? 37 : 12)
                    Label {
                        visible: Tone.finance
                        anchors.left: parent.left; anchors.leftMargin: Style.space(12)
                        anchors.verticalCenter: parent.verticalCenter
                        text: "󰍉"; font.family: Style.font.family; font.pixelSize: Style.space(18); color: Tone.muted
                    }
                    Label {
                        anchors.right: parent.right; anchors.rightMargin: Style.space(12)
                        anchors.verticalCenter: parent.verticalCenter
                        visible: Tone.finance && !search.text && !search.activeFocus
                        text: "Ctrl+S"; font.pixelSize: Style.space(12); color: Tone.muted
                    }
                    rightPadding: clearSearch.visible ? clearSearch.width + Style.space(8) : Style.space(12)
                    ActionButton {
                        id: clearSearch
                        objectName: "clearSearch"
                        anchors.right: parent.right
                        anchors.rightMargin: Style.space(2)
                        anchors.verticalCenter: parent.verticalCenter
                        width: Style.space(36)
                        height: parent.height - Style.space(4)
                        padding: 0
                        text: "×"
                        font.pixelSize: Style.font.body * 2
                        hint: "Clear search"
                        visible: !!search.text
                        onClicked: { search.clear(); search.forceActiveFocus() }
                    }
                    onTextChanged: { list.cancelDrag(); StockStore.search(text) }
                    onAccepted: list.acceptIndex(0)
                    Keys.onDownPressed: list.selectIndex(0)
                    Keys.onUpPressed: list.selectIndex(list.count - 1)
                    Accessible.name: "Search stocks by name or ticker"
                }
                ListView {
                    id: list
                    FastWheel { flickable: list }
                    objectName: "stockList"
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    clip: true
                    spacing: Style.space(4)
                    readonly property var rows: {
                        const query = StockStore.searchQuery.toLowerCase()
                        if (!query) return StockStore.sortedEntries
                        const local = StockStore.sortedEntries.filter(entry => (entry.symbol + " " + entry.name).toLowerCase().indexOf(query) >= 0)
                        // Results outside the watchlist show their price once it arrives.
                        const results = StockStore.results.map(result =>
                            StockStore.entries.find(entry => entry.symbol === result.symbol)
                            || Object.assign({}, result, StockStore.previewQuotes[result.symbol] || {}))
                        const symbols = results.map(entry => entry.symbol)
                        return results.concat(local.filter(entry => symbols.indexOf(entry.symbol) < 0))
                    }
                    model: rows
                    keyNavigationEnabled: false
                    property string dragSymbol: ""
                    property string dragName: ""
                    property bool reordering: false
                    property real pressX: 0
                    property real pressY: 0
                    property real dragX: 0
                    property real dragY: 0
                    readonly property real rowHeight: Style.space(64)
                    readonly property real rowStep: rowHeight + spacing
                    readonly property bool dropInside: dragX >= 0 && dragX <= width && dragY >= 0 && dragY <= height
                    readonly property int insertionIndex: Math.max(0, Math.min(count,
                        Math.floor((contentY - originY + dragY + rowHeight / 2) / rowStep)))
                    function beginDrag(entry, point) {
                        if (StockStore.searchQuery || StockStore.sortMode !== "custom") return
                        // Keep the grabbed delegate alive while edge scrolling.
                        currentIndex = rows.findIndex(row => row.symbol === entry.symbol)
                        dragSymbol = entry.symbol
                        dragName = entry.name || entry.symbol
                        pressX = dragX = point.x
                        pressY = dragY = point.y
                    }
                    function updateDrag(point) {
                        if (!dragSymbol) return
                        dragX = point.x
                        dragY = point.y
                        if (Math.abs(dragY - pressY) > Style.space(6) || Math.abs(dragX - pressX) > Style.space(6)) reordering = true
                    }
                    function cancelDrag() { reordering = false; dragSymbol = ""; dragName = "" }
                    function finishDrag() {
                        const ticker = dragSymbol
                        const before = insertionIndex < rows.length ? rows[insertionIndex].symbol : ""
                        const accepted = reordering && dropInside
                        cancelDrag()
                        if (accepted) StockStore.move(ticker, before)
                    }
                    Timer {
                        interval: 30
                        repeat: true
                        running: list.reordering && list.dropInside
                        onTriggered: {
                            const edge = Style.space(32)
                            const direction = list.dragY < edge ? -1 : list.dragY > list.height - edge ? 1 : 0
                            if (direction) list.contentY = Math.max(list.originY, Math.min(
                                list.originY + Math.max(0, list.contentHeight - list.height), list.contentY + direction * Style.space(10)))
                        }
                    }
                    // Arrow keys open the next stock at once. Presses repeating faster than
                    // 150 ms, as when a key is held, only move the highlight, and the stock
                    // opens where they stop: two stocks load, not every row passed.
                    property string keyTarget: ""
                    property Timer keyPause: Timer {
                        interval: 150
                        onTriggered: if (list.keyTarget) list.selectIndex(list.rows.findIndex(row => row.symbol === list.keyTarget))
                    }
                    function selectIndex(index) {
                        keyTarget = ""
                        if (index < 0 || index >= rows.length) return
                        currentIndex = index
                        forceActiveFocus()
                        positionViewAtIndex(index, ListView.Contain)
                        if (StockStore.selected !== rows[index].symbol || StockStore.view !== "stock") StockStore.select(rows[index].symbol)
                    }
                    function acceptIndex(index) {
                        if (index < 0 || index >= rows.length) return
                        const ticker = rows[index].symbol
                        selectIndex(index)
                        if (StockStore.searchQuery && StockStore.entries.some(entry => entry.symbol === ticker)) {
                            search.clear()
                            Qt.callLater(() => {
                                list.currentIndex = list.rows.findIndex(row => row.symbol === ticker)
                                if (list.currentIndex >= 0) list.positionViewAtIndex(list.currentIndex, ListView.Contain)
                            })
                        }
                    }
                    function moveSelection(step) {
                        const from = rows.findIndex(entry => entry.symbol === (keyTarget || StockStore.selected))
                        const index = from < 0 ? (step > 0 ? 0 : rows.length - 1) : Math.max(0, Math.min(rows.length - 1, from + step))
                        if (index < 0) return
                        if (keyPause.running) {
                            keyTarget = rows[index].symbol
                            currentIndex = index
                            positionViewAtIndex(index, ListView.Contain)
                        } else selectIndex(index)
                        keyPause.restart()
                    }
                    onModelChanged: currentIndex = rows.findIndex(entry => entry.symbol === StockStore.selected)
                    Controls.ScrollBar.vertical: Controls.ScrollBar { policy: Controls.ScrollBar.AsNeeded }
                    delegate: Item {
                        id: stockRow
                        required property var modelData
                        required property int index
                        objectName: "stockRow_" + modelData.symbol
                        function activate() { list.selectIndex(index) }
                        width: list.width
                        height: Style.space(64)
                        opacity: list.reordering && list.dragSymbol === modelData.symbol ? .35 : 1
                        readonly property bool hasQuote: modelData.price !== undefined
                        readonly property bool tracked: StockStore.entries.some(entry => entry.symbol === modelData.symbol)
                        Rectangle {
                            anchors.fill: parent
                            radius: Tone.finance ? Style.space(10) : Style.cornerRadius
                            color: stockRow.modelData.symbol === (list.keyTarget || StockStore.selected) ? Util.alpha(Tone.accent, .1) : rowMouse.containsMouse ? Util.alpha(Commons.Color.foreground, .05) : "transparent"
                        }
                        MouseArea {
                            id: rowMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            property bool wasDragged: false
                            preventStealing: !StockStore.searchQuery
                            acceptedButtons: stockRow.tracked ? Qt.LeftButton | Qt.RightButton : Qt.LeftButton
                            cursorShape: list.reordering ? Qt.ClosedHandCursor : StockStore.searchQuery || StockStore.sortMode !== "custom" ? Qt.PointingHandCursor : Qt.OpenHandCursor
                            onPressed: mouse => {
                                wasDragged = false
                                if (mouse.button === Qt.RightButton) return
                                list.beginDrag(stockRow.modelData, mapToItem(list, mouse.x, mouse.y))
                            }
                            onPositionChanged: mouse => {
                                if (!pressed) return
                                list.updateDrag(mapToItem(list, mouse.x, mouse.y))
                                if (list.reordering) wasDragged = true
                            }
                            onReleased: list.finishDrag()
                            onCanceled: list.cancelDrag()
                            onClicked: mouse => {
                                if (mouse.button === Qt.RightButton) rowMenu.openFor(stockRow.modelData)
                                else if (!wasDragged) list.selectIndex(stockRow.index)
                            }
                        }
                        Column {
                            anchors.left: parent.left; anchors.leftMargin: Style.space(12)
                            anchors.right: parent.right; anchors.rightMargin: addResult.visible ? addResult.width + Style.space(14) : Style.space(12)
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: Style.space(7)
                            RowLayout {
                                width: parent.width
                                spacing: Style.space(6)
                                Label { text: "★"; visible: stockRow.modelData.favorite === true; color: Tone.accent; font.pixelSize: Style.font.bodySmall }
                                Label { text: stockRow.modelData.symbol; font.bold: true }
                                EventBadge {
                                    objectName: "earnings_" + stockRow.modelData.symbol
                                    readonly property var report: stockRow.tracked ? StockStore.upcomingEarnings(stockRow.modelData.symbol) : null
                                    visible: !!report
                                    text: "E"
                                    strong: !!report && report.days <= 1
                                    hint: !report ? "" : "Earnings " + (report.days === 0 ? "today" : report.days === 1 ? "tomorrow"
                                        : Qt.formatDate(new Date(report.date + "T12:00:00"), "ddd, MMM d")) + (report.timing ? " · " + report.timing : "")
                                }
                                Item { Layout.fillWidth: true }
                                Label { text: StockStore.price(stockRow.modelData.price); visible: stockRow.hasQuote; font.bold: true }
                                Label { text: StockStore.watchlistMetricText(stockRow.modelData); color: StockStore.watchlistDisplay === "marketCap" ? Tone.muted : StockStore.direction(StockStore.watchlistMetric(stockRow.modelData)); font.pixelSize: Tone.finance ? Style.space(12) : Style.font.bodySmall; visible: stockRow.hasQuote }
                                Label { text: stockRow.modelData.exchange || ""; color: Tone.muted; font.pixelSize: Style.font.bodySmall; visible: !stockRow.hasQuote }
                            }
                            RowLayout {
                                width: parent.width
                                spacing: Style.space(8)
                                Label { text: stockRow.modelData.name; color: Tone.muted; font.pixelSize: Tone.small; Layout.fillWidth: true }
                                PriceChart {
                                    Layout.preferredWidth: Style.space(45)
                                    Layout.preferredHeight: Style.space(20)
                                    miniature: true
                                    points: stockRow.modelData.points || []
                                    sessionStart: stockRow.modelData.sessionStart ?? null
                                    sessionEnd: stockRow.modelData.sessionEnd ?? null
                                    lineColor: StockStore.direction(stockRow.modelData.percent)
                                    visible: stockRow.hasQuote
                                }
                            }
                        }
                        ActionButton {
                            id: addResult
                            objectName: "addResult_" + stockRow.modelData.symbol
                            anchors.right: parent.right
                            anchors.rightMargin: Style.space(4)
                            anchors.verticalCenter: parent.verticalCenter
                            width: Style.space(32)
                            padding: 0
                            text: "+"
                            font.pixelSize: Style.space(24)
                            ink: Tone.accent
                            hint: "Add " + stockRow.modelData.symbol + " to watchlist"
                            visible: !!StockStore.searchQuery && !stockRow.tracked
                            enabled: !StockStore.adding(stockRow.modelData.symbol)
                            onClicked: StockStore.add(stockRow.modelData.symbol, stockRow.modelData.name)
                        }
                        Accessible.role: Accessible.ListItem
                        Accessible.name: modelData.symbol + " " + modelData.name
                        Accessible.description: StockStore.searchQuery ? "" : "Drag to reorder your watchlist · right-click for actions"
                    }
                    Rectangle {
                        parent: list
                        z: 3
                        visible: list.reordering && list.dropInside
                        x: Style.space(4)
                        y: Math.max(0, Math.min(list.height - height,
                            list.insertionIndex * list.rowStep - (list.contentY - list.originY) - list.spacing / 2))
                        width: list.width - Style.space(8)
                        height: Style.space(2)
                        color: Tone.accent
                    }
                    Rectangle {
                        parent: list
                        z: 2
                        visible: list.reordering
                        x: Style.space(8)
                        y: Math.max(0, Math.min(list.height - height, list.dragY - height / 2))
                        width: list.width - Style.space(16)
                        height: list.rowHeight
                        radius: Style.cornerRadius
                        color: Tone.paper
                        border.width: 1
                        border.color: Tone.accent
                        Column {
                            anchors.fill: parent
                            anchors.margins: Style.space(10)
                            spacing: Style.space(4)
                            Label { text: list.dragSymbol; font.bold: true; width: parent.width }
                            Label { text: list.dragName; color: Tone.muted; font.pixelSize: Style.font.bodySmall; width: parent.width }
                        }
                    }
                    Keys.onReturnPressed: acceptIndex(currentIndex)
                    Keys.onEnterPressed: acceptIndex(currentIndex)
                    Keys.onDownPressed: moveSelection(1)
                    Keys.onUpPressed: moveSelection(-1)
                    Keys.onDeletePressed: if (StockStore.tracked && !StockStore.editing) StockStore.remove()
                    // Search states sit directly below the search box, not centred
                    // in a long list. An empty watchlist shows nothing here.
                    MarketLoading {
                        objectName: "searchLoading"
                        anchors.top: parent.top
                        anchors.topMargin: Style.space(16)
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.leftMargin: Style.space(10)
                        active: StockStore.searching && list.count === 0
                        text: "Searching markets…"
                    }
                    Label {
                        objectName: "searchNoMatches"
                        anchors.top: parent.top
                        anchors.topMargin: Style.space(24)
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: parent.width - Style.space(20)
                        visible: list.count === 0 && !!StockStore.searchQuery && !StockStore.searching
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                        color: Tone.muted
                        font.pixelSize: Style.font.bodySmall
                        text: StockStore.searchError || "No matches · try a company name"
                    }
                }
                Label { visible: !!StockStore.searchQuery && !StockStore.searching; text: StockStore.searchError || list.count + " RESULTS"; color: Tone.muted; font.pixelSize: Style.font.bodySmall; Layout.fillWidth: true }
                Rectangle {
                    objectName: "removedBar"
                    visible: !!StockStore.lastRemoved
                    Layout.fillWidth: true
                    implicitHeight: Style.space(40)
                    radius: Style.cornerRadius
                    color: Util.alpha(Commons.Color.foreground, .06)
                    border.width: 1
                    border.color: Tone.border
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: Style.space(12)
                        anchors.rightMargin: Style.space(4)
                        Label {
                            Layout.fillWidth: true
                            text: StockStore.lastRemoved ? "Removed " + StockStore.lastRemoved.symbol : ""
                            font.pixelSize: Style.font.bodySmall
                        }
                        ActionButton {
                            objectName: "undoRemove"
                            text: "Undo"
                            ink: Tone.accent
                            hint: "Put it back · Ctrl+Z"
                            enabled: !StockStore.editing
                            onClicked: StockStore.undoRemove()
                        }
                    }
                }
            }
        }
        // Yahoo Finance limiting requests or out of reach, above the right
        // panel's tabs. The panel moves only when it appears or clears.
        Rectangle {
            id: yahooBanner
            objectName: "yahooStatusBanner"
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: parent.top
            visible: StockStore.yahooStatus.message !== ""
            height: visible ? yahooMessage.implicitHeight + Style.space(16) : 0
            color: Util.alpha(Commons.Color.urgent, .12)
            Label {
                id: yahooMessage
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: Style.space(16)
                text: StockStore.yahooStatus.message
                color: Commons.Color.urgent
            }
        }
        Item {
            id: viewNavigation
            objectName: "viewNavigation"
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: yahooBanner.bottom
            anchors.margins: Tone.finance ? 0 : Style.space(12)
            height: Style.space(Tone.finance ? 55 : 34)
            Rectangle { visible: Tone.finance; anchors.bottom: parent.bottom; width: parent.width; height: 1; color: Tone.line }
            Row {
                id: mainTabs
                anchors.left: parent.left
                anchors.leftMargin: Tone.finance ? Style.space(26) : 0
                height: parent.height
                spacing: Style.space(Tone.finance ? 26 : 4)
                Repeater {
                    model: [{id:"stock",label:"Stock"},{id:"market",label:"Market"},{id:"watchlist",label:"Watchlist"}]
                    ActionButton {
                        required property var modelData
                        objectName: "view_" + modelData.id
                        text: modelData.label
                        height: mainTabs.height
                        underline: Tone.finance
                        width: underline ? contentItem.implicitWidth + Style.space(4) : implicitWidth
                        padding: underline ? 0 : Style.space(10)
                        font.pixelSize: underline ? Style.space(15) : Style.font.bodySmall
                        selected: StockStore.view === modelData.id
                        ink: selected ? Tone.accent : !underline || hovered ? Tone.ink : Tone.muted
                        onClicked: {
                            if (underline && selected) content.jump(null)
                            StockStore.view = modelData.id
                        }
                    }
                }
            }
            Row {
                id: links
                visible: content.wide && (StockStore.view !== "stock" || (!MarketStore.compareMode && !!StockStore.selected))
                anchors.left: mainTabs.right
                anchors.leftMargin: Style.space(22)
                anchors.verticalCenter: parent.verticalCenter
                spacing: Style.space(5)
                Rectangle { width: 1; height: Style.space(18); color: Tone.line; anchors.verticalCenter: parent.verticalCenter }
                Repeater {
                    model: !links.visible ? [] : StockStore.view !== "stock" ? workspace.sections
                        : StockStore.selectedIsNonCompany ? [{label: "News", target: feedTabs}]
                        : [{label: "Earnings", target: earnings}, {label: "Financials", target: financials},
                           {label: "Analysts", target: analysts}, {label: "News", target: feedTabs}]
                    ActionButton {
                        required property var modelData
                        objectName: "jump_" + modelData.label
                        text: modelData.label
                        font.pixelSize: Style.space(14)
                        ink: hovered ? Tone.accent : Tone.muted
                        onClicked: content.jump(modelData.target)
                    }
                }
            }
            MarketStatus {
                id: navStatus
                visible: Tone.finance && StockStore.view === "stock" && !MarketStore.compareMode && parent.width > (links.visible ? links.x + links.width : mainTabs.x + mainTabs.width) + implicitWidth + Style.space(45)
                anchors.right: parent.right; anchors.rightMargin: Style.space(26)
                anchors.verticalCenter: parent.verticalCenter
                session: stockHeader.session
            }
        }
        Controls.ScrollView {
            id: factsScroll
            objectName: "factsScroll"
            visible: content.railShown
            anchors.top: viewNavigation.bottom
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            width: visible ? Math.min(Style.space(340), (content.width - sidebar.width) * .325) : 0
            clip: true
            contentWidth: availableWidth
            FastWheel { flickable: factsScroll.contentItem }
            ColumnLayout {
                width: factsScroll.availableWidth
                Loader {
                    active: content.railShown
                    sourceComponent: facts
                    Layout.fillWidth: true
                    Layout.rightMargin: Style.space(22)
                    Layout.topMargin: Style.space(22)
                    Layout.bottomMargin: Style.space(18)
                }
            }
        }
        WatchlistWorkspace {
            id: workspace
            visible: StockStore.view !== "stock"
            anchors.left: sidebar.right
            anchors.right: parent.right
            anchors.top: viewNavigation.bottom
            anchors.topMargin: Style.space(8)
            anchors.bottom: parent.bottom
        }
        Controls.ScrollView {
            FastWheel { flickable: detailScroll.contentItem }
            id: detailScroll
            objectName: "detailScroll"
            anchors.left: sidebar.right
            anchors.right: factsScroll.left
            anchors.top: viewNavigation.bottom
            anchors.topMargin: Style.space(Tone.finance ? 4 : 8)
            anchors.bottom: parent.bottom
            visible: StockStore.view === "stock"
            clip: true
            contentWidth: availableWidth
            ColumnLayout {
                width: detailScroll.availableWidth
                spacing: 0
                SessionHeader {
                    id: stockHeader
                    objectName: "stockHeader"
                    visible: !MarketStore.compareMode
                    Layout.fillWidth: true
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: Style.space(6)
                        Label {
                            text: Tone.finance ? (window.quote.name || StockStore.selected) : StockStore.selected
                            wrapMode: Text.Wrap
                            maximumLineCount: Tone.finance ? 2 : 1
                            font.pixelSize: Style.space(!Tone.finance ? 22 : detailScroll.width < Style.space(630) ? 18 : 24)
                            font.weight: Tone.finance ? Font.DemiBold : Font.Bold
                            Layout.fillWidth: true
                            Layout.minimumWidth: 0
                        }
                        Label {
                            visible: Tone.finance
                            text: [StockStore.selected, window.quote.exchange].filter(Boolean).join("   ·   ")
                            font.pixelSize: Style.space(13)
                            color: Tone.muted
                            Layout.fillWidth: true
                        }
                        MarketStatus {
                            visible: !navStatus.visible
                            compact: Tone.finance && detailScroll.width < Style.space(570)
                            session: stockHeader.session
                        }
                    }
                    ActionButton { text: StockStore.starred ? "★" : "☆"; hint: StockStore.starred ? "Remove from bar favorites" : "Show in bar favorites"; ink: StockStore.starred ? Tone.accent : Commons.Color.foreground; backdrop: true; visible: StockStore.tracked; onClicked: StockStore.request(["favorite", StockStore.selected]) }
                    AiButton {
                        objectName: "bullBearCase"
                        visible: AnalysisStore.enabled && !!StockStore.selected && !StockStore.selectedIsNonCompany
                        text: "Bull & bear"
                        hint: "Research the bull and bear case with your agent · Opens a shareable report"
                        backdrop: true
                        ready: BullBearStore.ready
                        onClicked: BullBearStore.show()
                    }
                    ActionButton { text: StockStore.tracked ? "Remove" : "+ Watchlist"; hint: StockStore.tracked ? "Remove from watchlist" : "Add to watchlist"; backdrop: true; visible: !!StockStore.selected; enabled: !StockStore.editing; onClicked: StockStore.tracked ? StockStore.remove() : StockStore.add() }
                }
                ColumnLayout {
                    visible: !!StockStore.selected
                    Layout.fillWidth: true
                    Layout.margins: Style.space(Tone.finance ? 26 : 28)
                    Layout.topMargin: Tone.finance ? 0 : Style.space(28)
                    spacing: Style.space(10)
                    ColumnLayout {
                        objectName: "stockQuoteSummary"
                        visible: !MarketStore.compareMode
                        Layout.fillWidth: true
                        spacing: Style.space(10)
                        Label { visible: !Tone.finance; text: window.quote.name || StockStore.selected; font.pixelSize: Style.space(18); color: Tone.muted; Layout.fillWidth: true }
                        // The regular price and today's change, with any extended-hours
                        // quote at the row's right edge rather than on a line of its own.
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.topMargin: Style.space(8)
                            spacing: Style.space(24)
                            // Out of session the price is the close, captioned like the
                            // extended quote so the two captions share a line.
                            ColumnLayout {
                                Layout.alignment: Qt.AlignTop
                                spacing: Style.space(4)
                                Label {
                                    objectName: "closeLabel"
                                    visible: !window.regularSession
                                    text: window.session ? "AT CLOSE" : ""
                                    color: Tone.muted
                                    font.pixelSize: Style.font.bodySmall
                                    font.letterSpacing: 1
                                }
                                RowLayout {
                                    spacing: Style.space(12)
                                    // Rolls its changed digits when a new quote moves the price.
                                    RollingNumber {
                                        objectName: "headerPrice"
                                        text: StockStore.price(window.quote.price)
                                        value: window.quote.price || 0
                                        key: StockStore.selected
                                        font.family: Tone.family
                                        font.pixelSize: Style.space(!Tone.finance ? 48 : detailScroll.width < Style.space(600) ? 34 : 44)
                                        font.weight: Tone.finance ? Font.DemiBold : Font.Bold
                                        color: Tone.ink
                                        font.features: { "tnum": 1 }
                                    }
                                    Label { text: window.quote.currency || ""; color: Tone.muted; Layout.alignment: Qt.AlignBottom; Layout.bottomMargin: Style.space(8) }
                                }
                                // The change in bold and its colour, then the span it covers, muted like "At close".
                                // Keeps its line while a new stock's chart loads, so nothing shifts.
                                Row {
                                    objectName: "periodChange"
                                    Layout.topMargin: Style.space(6)
                                    spacing: Style.space(6)
                                    Label {
                                        text: window.periodChangeText || " "
                                        color: window.hasPeriodChange ? StockStore.direction(window.periodPercent) : Tone.muted
                                        font.bold: window.hasPeriodChange
                                    }
                                    Label { visible: text !== ""; text: window.periodPhraseText; color: Tone.muted }
                                }
                            }
                            Item { Layout.fillWidth: true }
                            ExtendedQuote { Layout.alignment: Qt.AlignTop | Qt.AlignRight; Layout.fillHeight: false }
                        }
                    }
                    ChartTools { visible: MarketStore.compareMode; Layout.fillWidth: true; chart: detailChart }
                    Item {
                        Layout.fillWidth: true
                        implicitHeight: Style.space(34)
                        Layout.topMargin: Tone.finance ? Style.space(10) : 0
                        Row {
                            id: rangeButtons
                            width: Tone.finance ? Math.min(parent.width, Style.space(530)) : parent.width
                            height: parent.height
                            spacing: Style.space(3)
                            readonly property real cellWidth: Math.max(0, Math.floor((width - spacing * 8) / 9))
                            Repeater {
                                model: content.chartRanges
                                ActionButton {
                                    required property string modelData
                                    required property int index
                                    objectName: "range_" + modelData
                                    padding: Style.space(Tone.finance ? 3 : 10)
                                    text: modelData
                                    width: index === 8 ? rangeButtons.width - 8 * (rangeButtons.cellWidth + rangeButtons.spacing) : rangeButtons.cellWidth
                                    font.pixelSize: Tone.finance ? Tone.small : Style.font.body
                                    ink: selected ? Tone.accent : !Tone.finance || hovered ? Tone.ink : Tone.muted
                                    selected: StockStore.period === modelData
                                    onHoveredChanged: StockStore.hoverRange(modelData, hovered)
                                    onClicked: StockStore.range(modelData)
                                }
                            }
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                        Layout.preferredHeight: Math.max(Style.space(300), Math.min(Style.space(Tone.finance ? 460 : 450), window.height - Style.space(Tone.finance ? 420 : 480)))
                        PriceChart {
                            id: detailChart
                            objectName: "detailChart"
                            anchors.fill: parent
                            opacity: window.holdingChart ? .4 : 1
                            hoverReach: Style.space(28)
                            // Earnings load after prices; reserve their lane where a report is
                            // likely in range. ALL shows only splits, which come with the prices.
                            reserveEvents: MarketStore.showEvents && !StockStore.selectedIsNonCompany
                                && ["3M", "YTD", "1Y", "2Y", "5Y"].indexOf(window.chartPeriod) >= 0
                            points: window.points
                            symbol: StockStore.selected
                            dates: window.series.dates || []
                            sessions: window.series.sessions || []
                            volumes: window.series.volumes || []
                            showVolume: MarketStore.showVolume
                            compareMode: MarketStore.compareMode
                            comparisons: MarketStore.comparisons
                            primaryColor: MarketStore.compareColors[0]
                            averages: (MarketStore.averages.series || []).filter(series => MarketStore.averageWindows.indexOf(series.window) >= 0)
                                .map(series => Object.assign({}, series, {color: MarketStore.averageColor(series.window)}))
                            events: MarketStore.showEvents ? (window.series.events || []).concat(MarketStore.earnings.events || [])
                                .concat(MarketStore.earnings.next ? [MarketStore.earnings.next] : []) : []
                            sessionStart: window.series.sessionStart === undefined ? null : window.series.sessionStart
                            sessionEnd: window.series.sessionEnd === undefined ? null : window.series.sessionEnd
                            currency: window.quote.currency || ""
                            referencePrice: window.chartPeriod === "1D" ? window.series.previous : null
                            period: window.chartPeriod
                            lineColor: window.chartColor
                            note: StockStore.staleNote(window.series)
                            reservedRight: chartOptions.visible ? chartOptions.width : 0
                        }
                        // On the readout's line at the chart's right edge, which stays put as
                        // the price axis resizes to each range's labels; hidden while a
                        // dragged selection's readout may need the width.
                        ChartOptions {
                            id: chartOptions
                            visible: !MarketStore.compareMode && !detailChart.hasSelection
                            anchors.right: detailChart.right
                            y: -Style.space(4)
                        }
                        Label {
                            anchors.centerIn: parent
                            text: StockStore.chartBusy ? "Loading chart…" : window.series.error ? "Chart unavailable · Refresh to retry" : "No chart data available"
                            visible: window.points.length === 0
                            color: Tone.muted
                        }
                    }
                    FundamentalComparison {
                        id: fundamentalComparison
                        Layout.fillWidth: true
                        visible: MarketStore.compareMode && chosen.length > 0
                        verticalFlickable: detailScroll.contentItem
                        chosen: MarketStore.compareMode && StockStore.selected ? [StockStore.selected].concat(MarketStore.compareSymbols).filter(ticker => !StockStore.isNonCompany(ticker)) : []
                    }
                    ColumnLayout {
                        objectName: "individualStockDetails"
                        visible: !MarketStore.compareMode
                        Layout.fillWidth: true
                        spacing: Style.space(10)
                        SectionDivider { visible: !Tone.finance; Layout.topMargin: 0 }
                        Loader {
                            active: !content.railShown && !MarketStore.compareMode && !!StockStore.selected
                            visible: active
                            Layout.fillWidth: true
                            Layout.topMargin: Tone.finance ? Style.space(12) : 0
                            sourceComponent: facts
                        }
                        SectionDivider { visible: !StockStore.selectedIsNonCompany }
                        EarningsPanel { id: earnings; visible: !StockStore.selectedIsNonCompany; Layout.fillWidth: true }
                        SectionDivider { visible: !StockStore.selectedIsNonCompany }
                        FinancialsPanel { id: financials; visible: !StockStore.selectedIsNonCompany; Layout.fillWidth: true; verticalFlickable: detailScroll.contentItem }
                        SectionDivider { visible: !StockStore.selectedIsNonCompany }
                        AnalystsPanel { id: analysts; visible: !StockStore.selectedIsNonCompany; Layout.fillWidth: true }
                        SectionDivider { visible: !StockStore.selectedIsNonCompany }
                        CompanyActivity { id: companyActivity; visible: !StockStore.selectedIsNonCompany; Layout.fillWidth: true }
                        SectionDivider {}
                        RowLayout {
                            id: feedTabs
                            Layout.fillWidth: true
                            ActionButton {
                                objectName: "newsTab"
                                text: "Latest News"
                                font.pixelSize: Style.font.bodySmall
                                Layout.minimumWidth: implicitWidth
                                selected: !MarketStore.socialOpen
                                onClicked: MarketStore.socialOpen = false
                            }
                            ActionButton {
                                objectName: "socialTab"
                                text: "Social"
                                font.pixelSize: Style.font.bodySmall
                                Layout.minimumWidth: implicitWidth
                                selected: MarketStore.socialOpen
                                onClicked: MarketStore.socialOpen = true
                            }
                            Item { Layout.fillWidth: true }
                            ActionButton {
                                visible: !MarketStore.socialOpen
                                text: "Yahoo ↗"
                                hint: "Open company news on Yahoo Finance"
                                onClicked: Qt.openUrlExternally("https://finance.yahoo.com/quote/" + encodeURIComponent(StockStore.selected) + "/news/")
                            }
                            ActionButton {
                                text: "↻"
                                hint: MarketStore.socialOpen ? "Refresh Stocktwits posts and Reddit buzz" : "Refresh company news"
                                enabled: MarketStore.socialOpen ? !MarketStore.socialRequest.busy && !MarketStore.buzzRequest.busy : !MarketStore.newsRequest.busy
                                onClicked: {
                                    if (MarketStore.socialOpen) { MarketStore.socialRequest.reload(true); MarketStore.buzzRequest.reload(true) }
                                    else MarketStore.newsRequest.reload(true)
                                }
                            }
                        }
                        Item {
                            objectName: "feedBody"
                            Layout.fillWidth: true
                            readonly property bool loading: MarketStore.socialOpen
                                ? MarketStore.socialRequest.busy || MarketStore.buzzRequest.busy : MarketStore.newsRequest.busy
                            // While a feed loads, keep a viewport below the tabs so the Flickable
                            // does not clamp contentY as the old feed disappears. Once loaded, take
                            // the feed's own height so there is no empty space at the bottom.
                            Layout.preferredHeight: Math.max(
                                MarketStore.socialOpen ? socialFeed.implicitHeight : newsFeed.implicitHeight,
                                loading ? detailScroll.availableHeight - feedTabs.height - Style.space(10) : 0)
                            CompanyNews { id: newsFeed; objectName: "newsFeed"; width: parent.width; height: implicitHeight; visible: !MarketStore.socialOpen }
                            SocialPanel { id: socialFeed; width: parent.width; height: implicitHeight; visible: MarketStore.socialOpen }
                        }
                    }
                }
                // Centred in the panel below the header.
                TickerDemo {
                    id: tickerDemo
                    visible: !StockStore.selected
                    Layout.alignment: Qt.AlignHCenter
                    Layout.preferredWidth: Math.min(implicitWidth, detailScroll.availableWidth - Style.space(64))
                    Layout.topMargin: Math.max(Style.space(32), (detailScroll.availableHeight - stockHeader.height - tickerDemo.implicitHeight) / 2)
                }
            }
        }
    }
}
