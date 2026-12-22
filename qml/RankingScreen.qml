import QtQuick

Item {
    id: root
    property var repos: []
    property bool active: false
    property int limit: 10
    signal repoClicked(var repo)

    readonly property var list: repos.slice(0, limit)
    readonly property real rowH: Math.max(48, Math.min(92, (height - 70) / Math.max(1, list.length)))
    readonly property real listW: width - 96
    // fixed column widths; the repository column takes the rest
    readonly property var colW: ({ rank: 80, domain: 230, ring: 150, score: 160, stars: 140, growth: 140 })
    readonly property real nameW: listW - colW.rank - colW.domain - colW.ring - colW.score - colW.stars - colW.growth

    Row {
        x: 48; y: 8
        component H: Text { color: Theme.textFaint; font { family: Theme.font; pixelSize: 13; weight: Font.Bold; letterSpacing: 1.6 } }
        H { width: root.colW.rank; text: "#"; horizontalAlignment: Text.AlignHCenter }
        H { width: root.nameW; text: "REPOSITORY" }
        H { width: root.colW.domain; text: "DOMAIN" }
        H { width: root.colW.ring; text: "RING" }
        H { width: root.colW.score; text: "SCORE" }
        H { width: root.colW.stars; text: "STARS"; horizontalAlignment: Text.AlignRight }
        H { width: root.colW.growth; text: "STARS / DAY"; horizontalAlignment: Text.AlignRight }
    }

    Repeater {
        model: root.list
        Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property var c: modelData.classification || ({})
            readonly property color qc: Theme.quadrantColor[c.quadrant] || Theme.accent
            x: 48 + slide
            y: 40 + index * root.rowH
            width: root.listW; height: root.rowH - 6
            radius: 12
            color: hover.containsMouse ? Theme.panelHi : (index % 2 ? "transparent" : Qt.rgba(1, 1, 1, 0.03))
            Behavior on color { ColorAnimation { duration: 150 } }

            // staggered entrance
            property real slide: 0
            opacity: 0
            Connections {
                target: root
                function onActiveChanged() { if (root.active) enter.restart() }
            }
            Component.onCompleted: if (root.active) enter.restart()
            SequentialAnimation {
                id: enter
                PropertyAction { target: row; property: "opacity"; value: 0 }
                PropertyAction { target: row; property: "slide"; value: 60 }
                PauseAnimation { duration: 300 + row.index * 70 }
                ParallelAnimation {
                    NumberAnimation { target: row; property: "opacity"; to: 1; duration: 500; easing.type: Easing.OutCubic }
                    NumberAnimation { target: row; property: "slide"; to: 0; duration: 650; easing.type: Easing.OutCubic }
                }
            }

            Rectangle { width: 5; height: parent.height - 16; radius: 3; anchors.verticalCenter: parent.verticalCenter; color: row.qc }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                Text {
                    width: root.colW.rank; horizontalAlignment: Text.AlignHCenter
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.modelData.rank
                    color: row.index < 3 ? Theme.accent : Theme.textDim
                    font { family: Theme.mono; pixelSize: Math.min(34, root.rowH * 0.4); weight: Font.DemiBold }
                }
                Column {
                    width: root.nameW
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 3
                    Text {
                        width: parent.width - 24; elide: Text.ElideRight
                        text: row.modelData.full_name
                        color: Theme.text; font { family: Theme.font; pixelSize: Math.min(26, root.rowH * 0.3); weight: Font.DemiBold }
                    }
                    Text {
                        width: parent.width - 24; elide: Text.ElideRight
                        text: [row.c.quadrant, row.modelData.language, row.c.summary || row.modelData.description]
                              .filter(x => x).join("  ·  ")
                        color: Theme.textDim; font { family: Theme.font; pixelSize: Math.min(17, root.rowH * 0.2) }
                    }
                }
                Text {
                    width: root.colW.domain - 16; elide: Text.ElideRight
                    anchors.verticalCenter: parent.verticalCenter
                    text: row.c.domain || "—"
                    color: "#c9d1e4"; font { family: Theme.font; pixelSize: 18; weight: Font.Medium }
                }
                Item { width: 16; height: 1 }
                Item {
                    width: root.colW.ring; height: root.rowH - 6
                    Badge { anchors.verticalCenter: parent.verticalCenter; label: row.c.ring || "—"; tint: Theme.ringColor[row.c.ring] || Theme.textDim; size: 15 }
                }
                Item {
                    width: root.colW.score; height: root.rowH - 6
                    Rectangle {
                        id: bar
                        anchors.verticalCenter: parent.verticalCenter
                        width: 100; height: 8; radius: 4; color: Theme.line
                        Rectangle {
                            height: parent.height; radius: 4; color: row.qc
                            width: root.active ? parent.width * (row.modelData.scores.total || 0) / 100 : 0
                            Behavior on width { NumberAnimation { duration: 1000; easing.type: Easing.OutCubic } }
                        }
                    }
                    Text {
                        x: bar.width + 12; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.scores.total
                        color: Theme.text; font { family: Theme.mono; pixelSize: 20 }
                    }
                }
                Text {
                    width: root.colW.stars; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: Theme.fmtNum(row.modelData.stars) + " <font color='#facc15'>★</font>"
                    textFormat: Text.StyledText
                    color: Theme.text; font { family: Theme.mono; pixelSize: 20 }
                }
                Text {
                    width: root.colW.growth; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: Theme.fmtNum(row.modelData.growth_per_day)
                    color: row.modelData.growth_measured ? "#86efac" : Theme.textDim
                    font { family: Theme.mono; pixelSize: 20 }
                }
            }
            MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.repoClicked(row.modelData) }
        }
    }
}
