pragma Singleton
import QtQuick

// All look-and-feel values live here so styling stays easy to change or revert.
QtObject {
    readonly property color bg: "#0b0f17"
    readonly property color bg2: "#111827"
    readonly property color panel: "#151c2b"
    readonly property color panelHi: "#1c2538"
    readonly property color line: "#263149"
    readonly property color text: "#e6ebf5"
    readonly property color textDim: "#8b96ad"
    readonly property color textFaint: "#5a6580"
    readonly property color accent: "#7dd3fc"

    readonly property string font: "Inter"
    readonly property string mono: "JetBrains Mono"

    // Thoughtworks quadrant order: top-left, top-right, bottom-left, bottom-right.
    readonly property var quadrants: ["Techniques", "Tools", "Platforms", "Languages & Frameworks"]
    readonly property var quadrantColor: ({
        "Techniques": "#2dd4bf",
        "Tools": "#60a5fa",
        "Platforms": "#c084fc",
        "Languages & Frameworks": "#fbbf24"
    })

    // Centre outwards.
    readonly property var rings: ["Adopt", "Trial", "Assess", "Caution"]
    readonly property var ringColor: ({
        "Adopt": "#4ade80",
        "Trial": "#38bdf8",
        "Assess": "#facc15",
        "Caution": "#f87171"
    })
    // Outer radius of each ring as a fraction of the radar radius.
    readonly property var ringRadius: [0.34, 0.57, 0.79, 1.0]

    readonly property int screenSeconds: 20
    readonly property int transitionMs: 900

    function fmtNum(n) {
        if (n === null || n === undefined) return "—"
        if (n >= 1000000) return (n / 1000000).toFixed(1) + "M"
        if (n >= 10000) return Math.round(n / 1000) + "k"
        if (n >= 1000) return (n / 1000).toFixed(1) + "k"
        return Math.round(n).toString()
    }
}
