import QtQuick
import QtQuick.Window

Window {
    id: win
    width: 1920
    height: 1080
    visible: true
    color: Theme.bg
    title: "Tech Radar"

    // ---------------------------------------------------------------- data
    property var radar: null
    property var repos: radar ? radar.repos : []
    property string loadedStamp: ""
    property string loadError: ""
    readonly property url dataUrl: Qt.resolvedUrl("../data/radar-latest.json")

    function reload() {
        const xhr = new XMLHttpRequest()
        xhr.onreadystatechange = function () {
            if (xhr.readyState !== XMLHttpRequest.DONE) return
            if (!xhr.responseText) {
                loadError = "No data at " + dataUrl + " — run the backend first."
                return
            }
            try {
                const d = JSON.parse(xhr.responseText)
                if (d.generated_at !== loadedStamp) {
                    loadedStamp = d.generated_at
                    radar = d
                    loadError = ""
                }
            } catch (e) {
                loadError = "Bad JSON: " + e
            }
        }
        xhr.open("GET", dataUrl)
        xhr.send()
    }

    function imageUrl(repo) {
        return repo && repo.image && repo.image.file ? Qt.resolvedUrl("../data/" + repo.image.file) : ""
    }

    Timer { interval: 60000; running: true; repeat: true; onTriggered: win.reload() }
    Component.onCompleted: reload()

    // ---------------------------------------------------------------- rotation
    readonly property var screenNames: ["Radar", "Ranking", "Top Picks"]
    property int current: 0
    property int previous: -1
    property int pickIndex: 0          // which of the top 10 Top Picks shows
    property var pickOverride: null    // repo chosen by clicking a blip
    property bool userPaused: false
    readonly property bool paused: userPaused || radarScreen.hovering
    property real elapsed: 0
    readonly property real progress: Math.min(1, elapsed / (Theme.screenSeconds * 1000))

    readonly property var pickRepo: pickOverride ? pickOverride
                                   : (repos.length ? repos[pickIndex % Math.min(10, repos.length)] : null)

    function go(index, fromRotation) {
        if (index === current) return
        // advance through the top 10 when Top Picks is left by the rotation
        if (current === 2 && fromRotation && !pickOverride)
            pickIndex = (pickIndex + 1) % Math.max(1, Math.min(10, repos.length))
        if (index !== 2) pickOverride = null
        previous = current
        current = index
        elapsed = 0
    }
    function next() { go((current + 1) % 3, true) }
    function prev() { go((current + 2) % 3, false) }
    function showRepo(repo) { pickOverride = repo; go(2, false) }

    Timer {
        interval: 50; running: true; repeat: true
        onTriggered: {
            if (win.paused || snapshot.active) return
            win.elapsed += interval
            if (win.elapsed >= Theme.screenSeconds * 1000) win.next()
        }
    }

    // ---------------------------------------------------------------- background
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop { position: 0.0; color: "#0d1320" }
            GradientStop { position: 1.0; color: Theme.bg }
        }
    }
    // ---------------------------------------------------------------- header
    Item {
        id: header
        anchors { left: parent.left; right: parent.right; top: parent.top }
        height: 88
        z: 10

        Row {
            anchors { left: parent.left; leftMargin: 48; verticalCenter: parent.verticalCenter }
            spacing: 16
            Item {
                width: 34; height: 34; anchors.verticalCenter: parent.verticalCenter
                Repeater {
                    model: 3
                    Rectangle {
                        anchors.centerIn: parent
                        width: 34 - index * 11; height: width; radius: width / 2
                        color: "transparent"; border.width: 2
                        border.color: Theme.ringColor[Theme.rings[index]]
                        opacity: 0.9
                    }
                }
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                Text { text: "Tech Radar"; color: Theme.text; font { family: Theme.font; pixelSize: 26; weight: Font.DemiBold } }
                Text {
                    text: radar ? ("GitHub discovery · " + radar.date + " · " + repos.length + " repos") : "loading…"
                    color: Theme.textDim; font { family: Theme.font; pixelSize: 14 }
                }
            }
        }

        // screen tabs with a sliding underline
        Row {
            id: tabs
            anchors.centerIn: parent
            spacing: 40
            Repeater {
                model: win.screenNames
                Text {
                    id: tabText
                    text: modelData
                    color: index === win.current ? Theme.text : Theme.textFaint
                    font { family: Theme.font; pixelSize: 18; weight: index === win.current ? Font.DemiBold : Font.Normal }
                    Behavior on color { ColorAnimation { duration: 400 } }
                    MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.go(index, false) }
                }
            }
        }
        Rectangle {
            id: underline
            property Item target: tabs.children[win.current] || null
            height: 3; radius: 2; color: Theme.accent
            y: tabs.y + tabs.height + 8
            x: target ? tabs.x + target.x : 0
            width: target ? target.width : 0
            Behavior on x { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
            Behavior on width { NumberAnimation { duration: 600; easing.type: Easing.OutCubic } }
        }

        // countdown ring
        Item {
            anchors { right: parent.right; rightMargin: 48; verticalCenter: parent.verticalCenter }
            width: 44; height: 44
            Canvas {
                id: countdown
                anchors.fill: parent
                property real p: win.progress
                onPChanged: requestPaint()
                onPaint: {
                    const c = getContext("2d"); c.reset()
                    c.lineWidth = 3
                    c.strokeStyle = Theme.line
                    c.beginPath(); c.arc(22, 22, 18, 0, Math.PI * 2); c.stroke()
                    c.strokeStyle = win.paused ? Theme.textFaint : Theme.accent
                    c.beginPath(); c.arc(22, 22, 18, -Math.PI / 2, -Math.PI / 2 + Math.PI * 2 * p); c.stroke()
                }
            }
            Text {
                anchors.centerIn: parent
                text: win.paused ? "❚❚" : Math.ceil(Theme.screenSeconds * (1 - win.progress))
                color: Theme.textDim; font { family: Theme.mono; pixelSize: 13 }
            }
            MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: win.userPaused = !win.userPaused }
        }
    }

    // ---------------------------------------------------------------- screens
    Item {
        id: stage
        anchors { left: parent.left; right: parent.right; top: header.bottom; bottom: footer.top }

        component Slide: Item {
            id: slide
            required property int slot
            width: stage.width; height: stage.height
            state: slot === win.current ? "in" : (slot === win.previous ? "out" : "hidden")
            visible: opacity > 0.001
            transform: Scale { id: sc; origin.x: slide.width / 2; origin.y: slide.height / 2 }
            states: [
                State { name: "in";     PropertyChanges { slide.opacity: 1; slide.x: 0;   sc.xScale: 1;    sc.yScale: 1 } },
                State { name: "out";    PropertyChanges { slide.opacity: 0; slide.x: -90; sc.xScale: 0.96; sc.yScale: 0.96 } },
                State { name: "hidden"; PropertyChanges { slide.opacity: 0; slide.x: 90;  sc.xScale: 1.03; sc.yScale: 1.03 } }
            ]
            transitions: [
                Transition {
                    from: "out"; to: "hidden"   // reset off-screen, no animation
                },
                Transition {
                    to: "in"
                    SequentialAnimation {
                        PauseAnimation { duration: Theme.transitionMs * 0.25 }
                        ParallelAnimation {
                            NumberAnimation { target: slide; property: "opacity"; duration: Theme.transitionMs; easing.type: Easing.OutCubic }
                            NumberAnimation { target: slide; property: "x"; duration: Theme.transitionMs; easing.type: Easing.OutCubic }
                            NumberAnimation { target: sc; properties: "xScale,yScale"; duration: Theme.transitionMs; easing.type: Easing.OutCubic }
                        }
                    }
                },
                Transition {
                    from: "in"; to: "out"
                    ParallelAnimation {
                        NumberAnimation { target: slide; property: "opacity"; duration: Theme.transitionMs * 0.7; easing.type: Easing.InCubic }
                        NumberAnimation { target: slide; property: "x"; duration: Theme.transitionMs * 0.7; easing.type: Easing.InCubic }
                        NumberAnimation { target: sc; properties: "xScale,yScale"; duration: Theme.transitionMs * 0.7; easing.type: Easing.InCubic }
                    }
                }
            ]
        }

        Slide {
            slot: 0
            RadarScreen {
                id: radarScreen
                anchors.fill: parent
                repos: win.repos
                active: win.current === 0
                onRepoClicked: (repo) => win.showRepo(repo)
            }
        }
        Slide {
            slot: 1
            RankingScreen {
                anchors.fill: parent
                repos: win.repos
                active: win.current === 1
                onRepoClicked: (repo) => win.showRepo(repo)
            }
        }
        Slide {
            slot: 2
            TopPicksScreen {
                anchors.fill: parent
                repo: win.pickRepo
                total: Math.min(10, win.repos.length)
                position: win.pickOverride ? -1 : (win.pickIndex % Math.max(1, Math.min(10, win.repos.length)))
                imageSource: win.imageUrl(win.pickRepo)
                active: win.current === 2
                modelNote: win.radar ? win.radar.judgment_note : ""
            }
        }

        Text {
            anchors.centerIn: parent
            visible: win.loadError !== ""
            text: win.loadError
            color: Theme.textDim; font { family: Theme.font; pixelSize: 20 }
        }
    }

    // ---------------------------------------------------------------- footer
    Item {
        id: footer
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 40
        Rectangle {
            anchors { left: parent.left; right: parent.right; top: parent.top }
            height: 2; color: Theme.line
            Rectangle { height: parent.height; width: parent.width * win.progress; color: win.paused ? Theme.textFaint : Theme.accent }
        }
        Text {
            anchors { left: parent.left; leftMargin: 48; verticalCenter: parent.verticalCenter }
            text: "Ring, quadrant and domain: " + (win.repos.length && win.repos[0].classification ? win.repos[0].classification.model : "model")
                  + " judgment against Thoughtworks Radar definitions · " + (win.radar ? win.radar.definitions_source : "")
            color: Theme.textFaint; font { family: Theme.font; pixelSize: 12 }
        }
        Text {
            anchors { right: parent.right; rightMargin: 48; verticalCenter: parent.verticalCenter }
            text: "← → switch · space pause · F fullscreen"
            color: Theme.textFaint; font { family: Theme.font; pixelSize: 12 }
        }
    }

    // ---------------------------------------------------------------- keys
    Item {
        focus: true
        Keys.onPressed: (e) => {
            if (e.key === Qt.Key_Right) win.next()
            else if (e.key === Qt.Key_Left) win.prev()
            else if (e.key === Qt.Key_Space) win.userPaused = !win.userPaused
            else if (e.key === Qt.Key_F) win.visibility = (win.visibility === Window.FullScreen ? Window.Windowed : Window.FullScreen)
            else if (e.key === Qt.Key_Escape && win.visibility === Window.FullScreen) win.visibility = Window.Windowed
            else if (e.key === Qt.Key_Q) Qt.quit()
        }
    }

    // ---------------------------------------------------------------- snapshot mode (dev)
    // qml qml/Main.qml -- --snapshot=/abs/dir  : saves one PNG per screen, then quits.
    QtObject {
        id: snapshot
        property string dir: {
            const a = Qt.application.arguments
            for (let i = 0; i < a.length; ++i)
                if (a[i].indexOf("--snapshot=") === 0) return a[i].substring(11)
            return ""
        }
        readonly property bool active: dir !== ""
        property int step: 0
    }
    Timer {
        running: snapshot.active && win.repos.length > 0
        interval: 3500; repeat: true
        onTriggered: {
            const names = ["1-radar", "2-ranking", "3-top-picks", "4-radar-hover"]
            const s = snapshot.step
            win.contentItem.grabToImage(function (r) {
                r.saveToFile(snapshot.dir + "/" + names[s] + ".png")
                console.log("snapshot", names[s])
                if (s === 3) Qt.quit()
                else if (s < 2) win.next()
                else { win.go(0, false); radarScreen.demoHover(0) }
            })
            snapshot.step = s + 1
        }
    }
}
