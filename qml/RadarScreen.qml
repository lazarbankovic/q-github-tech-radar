import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property var repos: []
    property bool active: false
    property var hoveredRepo: null
    // Compare by name: JS objects passed through var properties/model data lose identity.
    readonly property string hoveredName: hoveredRepo ? hoveredRepo.full_name : ""
    readonly property bool hovering: hoveredRepo !== null
    signal repoClicked(var repo)

    // radar geometry
    readonly property real radarSize: Math.min(height - 40, width * 0.42)
    readonly property real rad: radarSize / 2
    readonly property real cx: width / 2
    readonly property real cy: height / 2
    readonly property real blipR: Math.max(10, rad * 0.032)

    property var positions: []
    onReposChanged: relayout()
    onRadChanged: relayout()

    function demoHover(i) { if (repos.length > i) hoveredRepo = repos[i] }

    // Angular span (degrees, maths convention, y up) per Thoughtworks quadrant placement.
    function quadrantStart(q) {
        switch (q) {
        case "Tools": return 0                    // top-right
        case "Techniques": return 90              // top-left
        case "Platforms": return 180              // bottom-left
        default: return 270                       // Languages & Frameworks, bottom-right
        }
    }
    function hash(s) {
        let h = 2166136261
        for (let i = 0; i < s.length; ++i) { h ^= s.charCodeAt(i); h = Math.imul(h, 16777619) }
        return ((h >>> 0) % 10000) / 10000
    }

    // Radial position = confidence (FAQ); angle has no meaning, so blips are spread for legibility.
    function relayout() {
        if (!repos || !repos.length || rad <= 0) { positions = []; return }
        // derive locally: the blipR binding may still be stale inside onRadChanged
        const blipR = Math.max(10, rad * 0.032)
        const cells = {}
        const pts = repos.map((r, i) => {
            const c = r.classification || {}
            const ringIdx = Math.max(0, Theme.rings.indexOf(c.ring))
            const r0 = (ringIdx === 0 ? 0.08 : Theme.ringRadius[ringIdx - 1]) * rad
            const r1 = Theme.ringRadius[ringIdx] * rad
            const conf = (c.confidence === undefined ? 0.5 : c.confidence)
            const pad = blipR * 1.3
            const rr = r0 + pad + (r1 - r0 - 2 * pad) * (1 - conf)
            const key = c.quadrant + "|" + ringIdx
            ;(cells[key] = cells[key] || []).push(i)
            return { i: i, q: c.quadrant, r: rr, r0: r0 + pad, r1: r1 - pad, a: 0, a0: 0, a1: 0 }
        })
        const minD = blipR * 2.5
        for (const key in cells) {
            // inner lanes = higher confidence (closer to the inner ring), per the FAQ
            const idx = cells[key].slice().sort((x, y) => {
                const cx_ = repos[x].classification.confidence ?? 0.5, cy_ = repos[y].classification.confidence ?? 0.5
                return cy_ - cx_
            })
            const P0 = pts[idx[0]]
            const s = quadrantStart(P0.q)
            const r0 = P0.r0, r1 = P0.r1
            const marginAt = r => Math.min(30, (blipR * 1.6 / Math.max(r, 1)) * 180 / Math.PI)
            const capAt = r => Math.max(1, Math.floor(r * (90 - 2 * marginAt(r)) * Math.PI / 180 / minD))
            const n = idx.length
            let k = 1
            const maxK = Math.max(1, Math.floor((r1 - r0) / minD) + 1)
            const laneR = (j, kk) => kk === 1 ? (r0 + r1) / 2 : r0 + (r1 - r0) * j / (kk - 1)
            while (k < maxK) {
                let cap = 0
                for (let j = 0; j < k; ++j) cap += capAt(laneR(j, k))
                if (cap >= n) break
                ++k
            }
            if (k === 1) {
                // sparse cell: radius straight from confidence, angles spread evenly
                idx.forEach((pi, m) => {
                    const p = pts[pi]
                    const mg = marginAt(p.r)
                    p.a0 = s + mg; p.a1 = s + 90 - mg
                    const t = (m + 0.5 + (hash(repos[pi].full_name) - 0.5) * 0.5) / n
                    p.a = p.a0 + (p.a1 - p.a0) * t
                })
                continue
            }
            // crowded cell: split into k lanes proportional to lane capacity
            const caps = [], counts = []
            let capSum = 0
            for (let j = 0; j < k; ++j) { caps.push(capAt(laneR(j, k))); capSum += caps[j] }
            let left = n
            for (let j = 0; j < k; ++j) {
                const c = j === k - 1 ? left : Math.min(left, Math.round(n * caps[j] / capSum))
                counts.push(c); left -= c
            }
            let cursor = 0
            for (let j = 0; j < k; ++j) {
                const rr = laneR(j, k), mg = marginAt(rr), cnt = counts[j]
                for (let m = 0; m < cnt; ++m) {
                    const p = pts[idx[cursor++]]
                    p.r = rr
                    p.a0 = s + mg; p.a1 = s + 90 - mg
                    const stagger = (j % 2) * 0.5
                    p.a = p.a0 + (p.a1 - p.a0) * Math.min(1, (m + 0.5 + stagger * (cnt > 1 ? 0.5 : 0)) / cnt)
                    p.fixed = true       // lane spacing is already guaranteed
                }
            }
        }
        // relax remaining overlaps, staying inside each blip's ring/quadrant cell
        for (let it = 0; it < 80; ++it) {
            for (let a = 0; a < pts.length; ++a) for (let b = a + 1; b < pts.length; ++b) {
                const A = pts[a], B = pts[b]
                const ax = A.r * Math.cos(A.a * Math.PI / 180), ay = A.r * Math.sin(A.a * Math.PI / 180)
                const bx = B.r * Math.cos(B.a * Math.PI / 180), by = B.r * Math.sin(B.a * Math.PI / 180)
                const dx = bx - ax, dy = by - ay, d = Math.hypot(dx, dy)
                if (d >= minD || d === 0) continue
                const push = (minD - d) / 2
                const ux = dx / d, uy = dy / d
                const move = (P, sx, sy) => {
                    let x = P.r * Math.cos(P.a * Math.PI / 180) + sx, y = P.r * Math.sin(P.a * Math.PI / 180) + sy
                    let rr = Math.min(P.r1, Math.max(P.r0, Math.hypot(x, y)))
                    let ang = Math.atan2(y, x) * 180 / Math.PI; if (ang < 0) ang += 360
                    if (P.a0 >= 270 && ang < 90) ang += 360
                    P.r = rr; P.a = Math.min(P.a1, Math.max(P.a0, ang))
                }
                if (A.fixed && B.fixed) continue
                if (A.fixed) move(B, ux * push * 2, uy * push * 2)
                else if (B.fixed) move(A, -ux * push * 2, -uy * push * 2)
                else { move(A, -ux * push, -uy * push); move(B, ux * push, uy * push) }
            }
        }
        positions = pts.map(p => ({ x: p.r * Math.cos(p.a * Math.PI / 180), y: -p.r * Math.sin(p.a * Math.PI / 180) }))
    }

    function reposIn(quadrant) {
        const out = []
        for (const ring of Theme.rings) {
            const items = repos.filter(r => r.classification && r.classification.quadrant === quadrant && r.classification.ring === ring)
            if (items.length) out.push({ ring: ring, items: items })
        }
        return out
    }

    // ---------------------------------------------------------------- radar background
    Item {
        id: radar
        x: root.cx - root.rad; y: root.cy - root.rad
        width: root.radarSize; height: root.radarSize
        opacity: root.active ? 1 : 0.0
        scale: root.active ? 1 : 0.9
        Behavior on opacity { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: 1100; easing.type: Easing.OutBack } }

        Canvas {
            id: bgCanvas
            anchors.fill: parent
            onWidthChanged: requestPaint()
            onPaint: {
                const c = getContext("2d"); c.reset()
                const R = width / 2
                for (let i = Theme.rings.length - 1; i >= 0; --i) {
                    const rr = Theme.ringRadius[i] * R
                    c.beginPath(); c.arc(R, R, rr, 0, Math.PI * 2)
                    c.fillStyle = Qt.rgba(1, 1, 1, 0.018 + (3 - i) * 0.012)
                    c.fill()
                    c.lineWidth = 1.2
                    c.strokeStyle = Qt.alpha(Theme.ringColor[Theme.rings[i]], 0.35)
                    c.stroke()
                }
                c.strokeStyle = Qt.rgba(1, 1, 1, 0.10); c.lineWidth = 1.5
                c.beginPath(); c.moveTo(0, R); c.lineTo(width, R); c.moveTo(R, 0); c.lineTo(R, height); c.stroke()

                // quadrant identity: faint sector tint + a coloured arc on the outer edge
                // canvas angles run clockwise from +x (y points down)
                const spans = {
                    "Tools": [-Math.PI / 2, 0],
                    "Techniques": [-Math.PI, -Math.PI / 2],
                    "Platforms": [Math.PI / 2, Math.PI],
                    "Languages & Frameworks": [0, Math.PI / 2]
                }
                const gap = 0.025
                for (const q in spans) {
                    const [a0, a1] = spans[q]
                    const col = Theme.quadrantColor[q]
                    c.beginPath(); c.moveTo(R, R); c.arc(R, R, R - 1, a0, a1); c.closePath()
                    c.fillStyle = Qt.alpha(col, 0.035); c.fill()
                    c.beginPath(); c.arc(R, R, R - 3, a0 + gap, a1 - gap)
                    c.lineWidth = 5; c.lineCap = "round"
                    c.strokeStyle = Qt.alpha(col, 0.85); c.stroke()
                }
            }
        }

        // slow radar sweep
        Shape {
            id: sweep
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            opacity: 0.55
            ShapePath {
                strokeColor: "transparent"
                fillGradient: ConicalGradient {
                    centerX: radar.width / 2; centerY: radar.height / 2; angle: 0
                    GradientStop { position: 0.0; color: Qt.alpha(Theme.accent, 0.22) }
                    GradientStop { position: 0.10; color: Qt.alpha(Theme.accent, 0.0) }
                    GradientStop { position: 1.0; color: Qt.alpha(Theme.accent, 0.0) }
                }
                PathAngleArc {
                    centerX: radar.width / 2; centerY: radar.height / 2
                    radiusX: radar.width / 2; radiusY: radar.height / 2
                    startAngle: 0; sweepAngle: 360
                    moveToStart: true
                }
            }
            transform: Rotation { origin.x: radar.width / 2; origin.y: radar.height / 2
                NumberAnimation on angle { from: 360; to: 0; duration: 12000; loops: Animation.Infinite } }
        }

        // ring labels along the horizontal axis
        Repeater {
            model: Theme.rings
            Text {
                readonly property real r0: index === 0 ? 0 : Theme.ringRadius[index - 1]
                readonly property real r1: Theme.ringRadius[index]
                x: radar.width / 2 + (r0 + r1) / 2 * root.rad - width / 2
                y: radar.height / 2 - height - 4
                text: modelData.toUpperCase()
                color: Theme.ringColor[modelData]
                opacity: 0.75
                font { family: Theme.font; pixelSize: Math.max(14, root.rad * 0.036); weight: Font.Bold; letterSpacing: 2 }
            }
        }
        // quadrant names in the free corners of the radar's bounding square
        Repeater {
            model: Theme.quadrants
            Text {
                required property string modelData
                required property int index
                readonly property bool isLeft: index === 0 || index === 2
                readonly property bool isTop: index < 2
                x: isLeft ? 0 : radar.width - width
                y: isTop ? 0 : radar.height - height
                width: radar.width * 0.30
                horizontalAlignment: isLeft ? Text.AlignLeft : Text.AlignRight
                verticalAlignment: isTop ? Text.AlignTop : Text.AlignBottom
                wrapMode: Text.WordWrap
                text: modelData.toUpperCase()
                color: Theme.quadrantColor[modelData]
                font { family: Theme.font; pixelSize: Math.max(16, root.rad * 0.048); weight: Font.Bold; letterSpacing: 2 }
            }
        }
    }

    // ---------------------------------------------------------------- blips
    Repeater {
        id: blips
        model: root.repos
        Item {
            id: blip
            required property var modelData
            required property int index
            readonly property var p: root.positions[index] || { x: 0, y: 0 }
            readonly property bool hot: root.hoveredName === modelData.full_name
            readonly property bool dim: root.hoveredName !== "" && !hot
            readonly property color qc: Theme.quadrantColor[modelData.classification ? modelData.classification.quadrant : ""] || Theme.accent
            x: root.cx + p.x - width / 2
            y: root.cy + p.y - height / 2
            width: root.blipR * 2; height: width
            z: hot ? 5 : 1

            property real pop: 0
            scale: pop * (hot ? 1.45 : 1)
            opacity: dim ? 0.35 : 1
            Behavior on opacity { NumberAnimation { duration: 200 } }
            Behavior on x { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }
            Behavior on y { NumberAnimation { duration: 700; easing.type: Easing.OutCubic } }

            Connections {
                target: root
                function onActiveChanged() { if (root.active) { blip.pop = 0; popAnim.restart() } }
            }
            Component.onCompleted: popAnim.restart()
            SequentialAnimation {
                id: popAnim
                PauseAnimation { duration: 350 + blip.index * 28 }
                NumberAnimation { target: blip; property: "pop"; to: 1; duration: 450; easing.type: Easing.OutBack }
            }

            Rectangle {   // halo
                anchors.centerIn: parent
                width: parent.width * 2.2; height: width; radius: width / 2
                color: Qt.alpha(blip.qc, 0.18)
                visible: blip.hot
            }
            Rectangle {
                anchors.fill: parent; radius: width / 2
                color: blip.qc
                border.color: Qt.lighter(blip.qc, 1.4); border.width: blip.hot ? 2 : 0
            }
            Text {
                anchors.centerIn: parent
                text: blip.modelData.rank
                color: "#0b0f17"
                font { family: Theme.font; pixelSize: root.blipR * 0.95; weight: Font.Bold }
            }
            MouseArea {
                anchors.fill: parent; anchors.margins: -3
                hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                onEntered: root.hoveredRepo = blip.modelData
                onExited: if (root.hoveredName === blip.modelData.full_name) root.hoveredRepo = null
                onClicked: root.repoClicked(blip.modelData)
            }
        }
    }

    // ---------------------------------------------------------------- legends (one per quadrant)
    // Flat entry list per quadrant: ring headers + repos, so it can flow into columns.
    function legendEntries(quadrant) {
        const out = []
        for (const g of reposIn(quadrant)) {
            out.push({ header: true, ring: g.ring })
            for (const r of g.items) out.push({ header: false, repo: r })
        }
        return out
    }
    readonly property real legendRowH: 27
    readonly property real legendTitleH: 48
    readonly property real legendColW: Math.max(260, (width - radarSize) / 2 - 64)
    // The two quadrants on one side share its height in proportion to their entry counts.
    function legendHeight(quadrant, partner) {
        const avail = height - 48 - 24
        const a = legendEntries(quadrant).length + 3, b = legendEntries(partner).length + 3
        return Math.max(110, avail * a / (a + b))
    }

    Repeater {
        model: Theme.quadrants
        Item {
            id: legend
            required property string modelData
            required property int index
            readonly property bool isLeft: index === 0 || index === 2
            readonly property bool isTop: index < 2
            readonly property string partner: Theme.quadrants[isTop ? index + 2 : index - 2]
            readonly property var entries: root.legendEntries(modelData)
            readonly property real topH: root.legendHeight(Theme.quadrants[isLeft ? 0 : 1], Theme.quadrants[isLeft ? 2 : 3])
            readonly property int rowsFit: Math.max(1, Math.floor((height - root.legendTitleH) / root.legendRowH))
            readonly property int cols: entries.length > rowsFit ? 2 : 1
            x: isLeft ? 32 : root.width - 32 - root.legendColW
            y: isTop ? 16 : 16 + topH + 24
            width: root.legendColW
            height: isTop ? topH : root.height - y - 8
            clip: true
            opacity: root.active ? 1 : 0
            Behavior on opacity { NumberAnimation { duration: 800 } }

            Row {
                spacing: 10
                Rectangle { width: 14; height: 14; radius: 7; color: Theme.quadrantColor[legend.modelData]; anchors.verticalCenter: parent.verticalCenter }
                Text { text: legend.modelData; color: Theme.text; font { family: Theme.font; pixelSize: 25; weight: Font.DemiBold } }
                Text {
                    text: legend.entries.filter(e => !e.header).length
                    color: Theme.textFaint; font { family: Theme.mono; pixelSize: 16 }
                }
            }

            Row {
                y: root.legendTitleH
                spacing: 12
                Repeater {
                    // split entries into columns up front (no Grid row/column race on reload)
                    model: {
                        const per = Math.ceil(legend.entries.length / legend.cols)
                        const out = []
                        for (let c = 0; c < legend.cols; ++c) out.push(legend.entries.slice(c * per, (c + 1) * per))
                        return out
                    }
                    Column {
                        required property var modelData
                        readonly property var chunk: modelData
                Repeater {
                    model: chunk
                    Rectangle {
                        id: entry
                        required property var modelData
                        readonly property bool hot: !modelData.header && root.hoveredName === modelData.repo.full_name
                        width: (legend.width - (legend.cols - 1) * 12) / legend.cols
                        height: root.legendRowH; radius: 4
                        color: hot ? Theme.panelHi : "transparent"
                        Text {
                            visible: entry.modelData.header
                            anchors.bottom: parent.bottom; anchors.bottomMargin: 3; x: 4
                            text: entry.modelData.header ? entry.modelData.ring.toUpperCase() : ""
                            color: Theme.ringColor[entry.modelData.ring] || Theme.textDim
                            font { family: Theme.font; pixelSize: 14; weight: Font.Bold; letterSpacing: 1.5 }
                        }
                        Row {
                            visible: !entry.modelData.header
                            anchors.verticalCenter: parent.verticalCenter
                            x: 2; spacing: 8
                            Text {
                                width: 28; horizontalAlignment: Text.AlignRight
                                text: entry.modelData.header ? "" : entry.modelData.repo.rank
                                color: Theme.textDim; font { family: Theme.mono; pixelSize: 15 }
                            }
                            Text {
                                width: entry.width - 46; elide: Text.ElideRight
                                text: entry.modelData.header ? "" : entry.modelData.repo.full_name.split("/")[1]
                                color: entry.hot ? Theme.text : "#c3cbe0"
                                font { family: Theme.font; pixelSize: 17 }
                            }
                        }
                        MouseArea {
                            anchors.fill: parent; enabled: !entry.modelData.header
                            hoverEnabled: true; cursorShape: Qt.PointingHandCursor
                            onEntered: root.hoveredRepo = entry.modelData.repo
                            onExited: if (root.hoveredName === entry.modelData.repo.full_name) root.hoveredRepo = null
                            onClicked: root.repoClicked(entry.modelData.repo)
                        }
                    }
                }
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- tooltip
    Rectangle {
        id: tip
        property var repo: root.hoveredRepo
        property var shown: null
        onRepoChanged: if (repo) shown = repo
        readonly property int idx: shown ? root.repos.findIndex(r => r.full_name === shown.full_name) : -1
        readonly property var p: idx >= 0 && root.positions[idx] ? root.positions[idx] : { x: 0, y: 0 }
        readonly property var c: shown && shown.classification ? shown.classification : ({})
        width: 520
        height: tipCol.implicitHeight + 32
        radius: 14
        color: Qt.rgba(0.08, 0.11, 0.17, 0.97)
        border.color: Theme.quadrantColor[c.quadrant] || Theme.line; border.width: 1
        z: 50
        opacity: repo ? 1 : 0
        scale: repo ? 1 : 0.94
        visible: opacity > 0.01
        Behavior on opacity { NumberAnimation { duration: 180 } }
        Behavior on scale { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
        x: Math.max(16, Math.min(root.width - width - 16, root.cx + p.x + (p.x > 0 ? -width - 28 : 28)))
        y: Math.max(16, Math.min(root.height - height - 16, root.cy + p.y - 40))

        Column {
            id: tipCol
            x: 16; y: 16; width: parent.width - 32
            spacing: 10
            Row {
                spacing: 10
                Text { text: "#" + (tip.shown ? tip.shown.rank : ""); color: Theme.textDim; font { family: Theme.mono; pixelSize: 19 } }
                Text {
                    width: tipCol.width - 60; elide: Text.ElideRight
                    text: tip.shown ? tip.shown.full_name : ""
                    color: Theme.text; font { family: Theme.font; pixelSize: 22; weight: Font.DemiBold }
                }
            }
            Row {
                spacing: 8
                Badge { label: tip.c.ring || ""; tint: Theme.ringColor[tip.c.ring] || Theme.textDim; size: 14 }
                Badge { label: tip.c.quadrant || ""; tint: Theme.quadrantColor[tip.c.quadrant] || Theme.textDim; size: 14 }
                Badge { visible: !!tip.c.domain; label: tip.c.domain || ""; tint: Theme.text; size: 14 }
                Badge { label: "score " + (tip.shown ? tip.shown.scores.total : ""); tint: Theme.textDim; size: 14 }
            }
            Text {
                width: tipCol.width; wrapMode: Text.WordWrap
                text: tip.c.summary || (tip.shown ? tip.shown.description : "")
                color: "#c3cbe0"; font { family: Theme.font; pixelSize: 17 }
            }
            Row {
                spacing: 22
                Stat { label: "stars"; value: Theme.fmtNum(tip.shown ? tip.shown.stars : null); valueSize: 20 }
                Stat { label: tip.shown && tip.shown.growth_measured ? "stars/day" : "stars/day avg"; value: Theme.fmtNum(tip.shown ? tip.shown.growth_per_day : null); valueSize: 20 }
                Stat { label: "age"; value: tip.shown ? tip.shown.age_days + " d" : ""; valueSize: 20 }
                Stat { label: "lang"; value: tip.shown && tip.shown.language ? tip.shown.language : "—"; valueSize: 20 }
            }
            Rectangle { width: tipCol.width; height: 1; color: Theme.line }
            Text {
                width: tipCol.width; wrapMode: Text.WordWrap
                text: tip.c.rationale || ""
                color: Theme.textDim; font { family: Theme.font; pixelSize: 16; italic: true }
                maximumLineCount: 6; elide: Text.ElideRight
            }
        }
    }
}
