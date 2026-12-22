import QtQuick

Item {
    id: root
    property var repos: []
    property bool active: false
    signal repoClicked(var repo)

    readonly property int perColumn: Math.ceil(repos.length / 2)
    readonly property real rowH: Math.max(28, Math.min(64, (height - 90) / Math.max(1, perColumn)))
    readonly property real maxScore: 100

    // column headers
    Repeater {
        model: 2
        Row {
            x: 48 + index * (root.width - 96) / 2
            y: 10
            width: (root.width - 96) / 2 - 24
            visible: root.repos.length > index * root.perColumn
            spacing: 0
            component H: Text { color: Theme.textFaint; font { family: Theme.font; pixelSize: 11; weight: Font.Bold; letterSpacing: 1.4 } }
            H { width: 52; text: "#" }
            H { width: parent.width - 52 - 130 - 110 - 90 - 70; text: "REPOSITORY" }
            H { width: 130; text: "RING" }
            H { width: 110; text: "SCORE" }
            H { width: 90; text: "STARS"; horizontalAlignment: Text.AlignRight }
            H { width: 70; text: "/DAY"; horizontalAlignment: Text.AlignRight }
        }
    }

    Repeater {
        model: root.repos
        Rectangle {
            id: row
            required property var modelData
            required property int index
            readonly property int col: index < root.perColumn ? 0 : 1
            readonly property int rowIdx: index - col * root.perColumn
            readonly property var c: modelData.classification || ({})
            readonly property color qc: Theme.quadrantColor[c.quadrant] || Theme.accent
            readonly property real colW: (root.width - 96) / 2 - 24
            x: 48 + col * (root.width - 96) / 2 + slide
            y: 36 + rowIdx * root.rowH
            width: colW; height: root.rowH - 4
            radius: 8
            color: hover.containsMouse ? Theme.panelHi : (rowIdx % 2 ? "transparent" : Qt.rgba(1, 1, 1, 0.025))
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
                PropertyAction { target: row; property: "slide"; value: 40 }
                PauseAnimation { duration: 300 + row.rowIdx * 35 + row.col * 120 }
                ParallelAnimation {
                    NumberAnimation { target: row; property: "opacity"; to: 1; duration: 450; easing.type: Easing.OutCubic }
                    NumberAnimation { target: row; property: "slide"; to: 0; duration: 550; easing.type: Easing.OutCubic }
                }
            }

            Rectangle { width: 4; height: parent.height - 10; radius: 2; anchors.verticalCenter: parent.verticalCenter; x: 0; color: row.qc }

            Row {
                anchors.verticalCenter: parent.verticalCenter
                x: 0
                Text {
                    width: 52; horizontalAlignment: Text.AlignHCenter
                    text: row.modelData.rank
                    color: row.index < 3 ? Theme.accent : Theme.textDim
                    font { family: Theme.mono; pixelSize: Math.min(20, root.rowH * 0.5); weight: Font.DemiBold }
                }
                Column {
                    width: row.colW - 52 - 130 - 110 - 90 - 70
                    anchors.verticalCenter: parent.verticalCenter
                    Text {
                        width: parent.width - 12; elide: Text.ElideRight
                        text: row.modelData.full_name
                        color: Theme.text; font { family: Theme.font; pixelSize: Math.min(16, root.rowH * 0.42); weight: Font.Medium }
                    }
                    Text {
                        visible: root.rowH > 40
                        width: parent.width - 12; elide: Text.ElideRight
                        text: (row.c.quadrant || "") + (row.modelData.language ? " · " + row.modelData.language : "")
                        color: Theme.textFaint; font { family: Theme.font; pixelSize: 12 }
                    }
                }
                Item {
                    width: 130; height: root.rowH - 4
                    Badge { anchors.verticalCenter: parent.verticalCenter; label: row.c.ring || "—"; tint: Theme.ringColor[row.c.ring] || Theme.textDim; size: 11 }
                }
                Item {
                    width: 110; height: root.rowH - 4
                    Rectangle {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 64; height: 6; radius: 3; color: Theme.line
                        Rectangle {
                            height: parent.height; radius: 3; color: row.qc
                            width: root.active ? parent.width * (row.modelData.scores.total || 0) / root.maxScore : 0
                            Behavior on width { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                        }
                    }
                    Text {
                        x: 72; anchors.verticalCenter: parent.verticalCenter
                        text: row.modelData.scores.total
                        color: Theme.text; font { family: Theme.mono; pixelSize: 14 }
                    }
                }
                Text {
                    width: 90; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: Theme.fmtNum(row.modelData.stars)
                    color: Theme.text; font { family: Theme.mono; pixelSize: 14 }
                }
                Text {
                    width: 70; horizontalAlignment: Text.AlignRight; anchors.verticalCenter: parent.verticalCenter
                    text: Theme.fmtNum(row.modelData.growth_per_day)
                    color: row.modelData.growth_measured ? "#86efac" : Theme.textDim
                    font { family: Theme.mono; pixelSize: 14 }
                }
            }
            MouseArea { id: hover; anchors.fill: parent; hoverEnabled: true; cursorShape: Qt.PointingHandCursor; onClicked: root.repoClicked(row.modelData) }
        }
    }
}
