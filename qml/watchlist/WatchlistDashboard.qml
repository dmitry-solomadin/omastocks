import QtQuick
import QtQuick.Layouts
import qs.Commons
import ".."

ColumnLayout {
    id: root
    objectName: "watchlistDashboard"
    property var verticalFlickable
    spacing: Style.space(12)
    readonly property var sections: [{label: "Overview", target: summaryHeading},
        {label: "Calendar", target: calendarHeading}]
    function refresh() { overview.refresh(); calendar.refresh() }
    SectionHeading { id: summaryHeading; text: "OVERVIEW"; Layout.fillWidth: true }
    WatchlistOverview { id: overview; objectName: "watchlistOverviewSection"; Layout.fillWidth: true; verticalFlickable: root.verticalFlickable }
    SectionHeading { id: calendarHeading; text: "CALENDAR"; Layout.fillWidth: true; Layout.topMargin: Style.space(12) }
    EarningsCalendar { id: calendar; objectName: "watchlistCalendarSection"; Layout.fillWidth: true; verticalFlickable: root.verticalFlickable }
}
