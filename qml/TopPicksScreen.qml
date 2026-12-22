import QtQuick

Item {
    id: root
    property var repo: null
    property url imageSource: ""
    property int position: 0      // 0-based within the top 10, -1 when opened from a click
    property int total: 10
    property bool active: false
    property string modelNote: ""

    readonly property var c: repo && repo.classification ? repo.classification : ({})
    readonly property color qc: Theme.quadrantColor[c.quadrant] || Theme.accent
    readonly property color rc: Theme.ringColor[c.ring] || Theme.textDim

    onActiveChanged: if (active) enter.restart()
    onRepoChanged: if (active) enter.restart()

    property real reveal: 1
    SequentialAnimation {
        id: enter
        PropertyAction { target: root; property: "reveal"; value: 0 }
        PauseAnimation { duration: 250 }
        NumberAnimation { target: root; property: "reveal"; to: 1; duration: 1400; easing.type: Easing.OutCubic }
    }
    // stagger helper: element k appears as reveal passes k/10
    function stage(k) { return Math.max(0, Math.min(1, (reveal * 1.6) - k * 0.09)) }

    // ---------------------------------------------------------------- image side
    Rectangle {
        id: imgCard
        x: 48; y: 16
        width: root.width * 0.52; height: root.height - 32
        radius: 22
        color: Theme.panel
        border.color: Qt.alpha(root.qc, 0.35); border.width: 1
        clip: true
        opacity: root.stage(0)
        transform: Translate { x: (1 - root.stage(0)) * -40 }

        Image {
            id: img
            anchors.fill: parent
            anchors.margins: img.status === Image.Ready && sourceSize.width / Math.max(1, sourceSize.height) > 1.6 ? 0 : 36
            source: root.imageSource
            fillMode: Image.PreserveAspectFit
            asynchronous: true
            smooth: true; mipmap: true
            // Ken Burns drift while the page is up
            scale: kb.value
            QtObject { id: kb; property real value: 1.0 }
        }
        NumberAnimation {
            target: kb; property: "value"; from: 1.0; to: 1.07
            duration: Theme.screenSeconds * 1000; running: root.active; easing.type: Easing.InOutSine
        }
        Text {
            anchors.centerIn: parent
            visible: img.status !== Image.Ready
            text: root.repo ? root.repo.full_name : ""
            color: Theme.textFaint; font { family: Theme.font; pixelSize: 28 }
        }
        // bottom fade with the repo path
        Rectangle {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            height: 120
            gradient: Gradient {
                GradientStop { position: 0; color: "#00000000" }
                GradientStop { position: 1; color: "#cc0b0f17" }
            }
            Text {
                anchors { left: parent.left; leftMargin: 28; bottom: parent.bottom; bottomMargin: 22 }
                text: root.repo ? root.repo.url.replace("https://", "") : ""
                color: Theme.textDim; font { family: Theme.mono; pixelSize: 15 }
            }
        }
    }

    // ---------------------------------------------------------------- info side
    Item {
        id: info
        x: imgCard.x + imgCard.width + 48
        y: 16
        width: root.width - x - 48
        height: root.height - 32

        Column {
            width: parent.width
            spacing: 18

            Row {
                spacing: 14
                opacity: root.stage(1)
                Text {
                    text: root.position >= 0 ? "TOP PICK " + (root.position + 1) + " / " + root.total : "SELECTED"
                    color: Theme.accent
                    font { family: Theme.font; pixelSize: 14; weight: Font.Bold; letterSpacing: 2.5 }
                }
                Row {     // progress dots through the top 10
                    spacing: 6; anchors.verticalCenter: parent.verticalCenter
                    visible: root.position >= 0
                    Repeater {
                        model: root.total
                        Rectangle {
                            width: index === root.position ? 18 : 6; height: 6; radius: 3
                            color: index === root.position ? Theme.accent : Theme.line
                            Behavior on width { NumberAnimation { duration: 400 } }
                        }
                    }
                }
            }

            Row {
                spacing: 18
                opacity: root.stage(2)
                transform: Translate { y: (1 - root.stage(2)) * 30 }
                Text {
                    text: root.repo ? root.repo.rank : ""
                    color: Qt.alpha(root.qc, 0.9)
                    font { family: Theme.font; pixelSize: 88; weight: Font.Black }
                }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: info.width - 140
                    Text {
                        width: parent.width; elide: Text.ElideRight
                        text: root.repo ? root.repo.full_name.split("/")[0] + " /" : ""
                        color: Theme.textDim; font { family: Theme.font; pixelSize: 20 }
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WrapAnywhere; maximumLineCount: 2; elide: Text.ElideRight
                        text: root.repo ? root.repo.full_name.split("/")[1] : ""
                        color: Theme.text; font { family: Theme.font; pixelSize: 40; weight: Font.Bold }
                    }
                }
            }

            Text {
                width: parent.width; wrapMode: Text.WordWrap
                opacity: root.stage(3)
                text: root.c.summary || (root.repo ? root.repo.description : "")
                color: "#c9d1e4"; font { family: Theme.font; pixelSize: 20 }
                lineHeight: 1.15
            }

            // classification
            Rectangle {
                width: parent.width; height: clsCol.implicitHeight + 36
                radius: 16; color: Theme.panel
                border.color: Qt.alpha(root.rc, 0.4); border.width: 1
                opacity: root.stage(4)
                transform: Translate { y: (1 - root.stage(4)) * 30 }
                Column {
                    id: clsCol
                    x: 20; y: 18; width: parent.width - 40
                    spacing: 14
                    Row {
                        spacing: 10
                        Badge { label: root.c.ring || "—"; tint: root.rc; size: 16 }
                        Badge { label: root.c.quadrant || "—"; tint: root.qc; size: 16 }
                        Badge { visible: !!root.c.domain; label: root.c.domain || ""; tint: Theme.text; size: 16 }
                    }
                    // position inside the ring (Thoughtworks: radial position = confidence)
                    Row {
                        spacing: 12
                        Text { text: "position in ring"; color: Theme.textFaint; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.font; pixelSize: 12 } }
                        Rectangle {
                            width: 220; height: 6; radius: 3; color: Theme.line; anchors.verticalCenter: parent.verticalCenter
                            Rectangle {
                                width: parent.width * (root.c.confidence || 0) * root.stage(5); height: parent.height; radius: 3; color: root.rc
                            }
                        }
                        Text { text: "→ inner ring"; color: Theme.textFaint; anchors.verticalCenter: parent.verticalCenter; font { family: Theme.font; pixelSize: 12 } }
                    }
                    Text {
                        width: parent.width; wrapMode: Text.WordWrap
                        text: root.c.rationale || ""
                        color: Theme.text; font { family: Theme.font; pixelSize: 17; italic: true }
                        lineHeight: 1.15
                    }
                    Column {
                        width: parent.width; spacing: 6
                        Repeater {
                            model: root.c.evidence || []
                            Row {
                                required property string modelData
                                required property int index
                                spacing: 10
                                opacity: root.stage(5 + index * 0.6)
                                Rectangle { width: 6; height: 6; radius: 3; color: root.rc; y: 8 }
                                Text {
                                    width: clsCol.width - 20; wrapMode: Text.WordWrap
                                    text: modelData; color: Theme.textDim; font { family: Theme.font; pixelSize: 14 }
                                }
                            }
                        }
                    }
                }
            }

            // metrics
            Row {
                spacing: 36
                opacity: root.stage(6)
                Stat { label: "stars"; value: Theme.fmtNum(root.repo ? root.repo.stars : null); valueSize: 26 }
                Stat {
                    label: root.repo && root.repo.growth_measured ? "stars / day" : "stars / day (avg)"
                    value: Theme.fmtNum(root.repo ? root.repo.growth_per_day : null); valueSize: 26
                    valueColor: root.repo && root.repo.growth_measured ? "#86efac" : Theme.text
                }
                Stat { label: "forks"; value: Theme.fmtNum(root.repo ? root.repo.forks : null); valueSize: 26 }
                Stat { label: "age"; value: root.repo ? root.repo.age_days + " d" : ""; valueSize: 26 }
                Stat { label: "language"; value: root.repo && root.repo.language ? root.repo.language : "—"; valueSize: 26 }
                Stat { label: "license"; value: root.repo && root.repo.license ? root.repo.license : "—"; valueSize: 26 }
            }

            // discovery score breakdown
            Row {
                spacing: 28
                opacity: root.stage(7)
                Repeater {
                    model: [["acceleration", 40], ["quality", 30], ["antispam", 30]]
                    Column {
                        required property var modelData
                        spacing: 6
                        readonly property real v: root.repo && root.repo.scores ? (root.repo.scores[modelData[0]] || 0) : 0
                        Text { text: modelData[0].toUpperCase() + "  " + v + "/" + modelData[1]; color: Theme.textFaint; font { family: Theme.font; pixelSize: 11; weight: Font.Bold; letterSpacing: 1.2 } }
                        Rectangle {
                            width: 170; height: 6; radius: 3; color: Theme.line
                            Rectangle { height: 6; radius: 3; color: root.qc; width: parent.width * parent.parent.v / parent.parent.modelData[1] * root.stage(8) }
                        }
                    }
                }
                Stat { label: "discovery score"; value: root.repo ? root.repo.scores.total + " / 100" : ""; valueSize: 18 }
            }

            Flow {
                width: parent.width; spacing: 8
                opacity: root.stage(8)
                Repeater {
                    model: root.repo ? root.repo.topics.slice(0, 10) : []
                    Badge { required property string modelData; label: modelData; tint: Theme.textDim; size: 12 }
                }
            }
        }

        Text {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
            wrapMode: Text.WordWrap
            text: root.modelNote + (root.c.model ? " (" + root.c.model + ")" : "")
            color: Theme.textFaint; font { family: Theme.font; pixelSize: 12 }
        }
    }
}
