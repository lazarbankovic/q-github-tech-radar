import QtQuick

Rectangle {
    property string label: ""
    property color tint: Theme.textDim
    property int size: 12
    width: t.implicitWidth + size * 1.4
    height: t.implicitHeight + size * 0.6
    radius: height / 2
    color: Qt.alpha(tint, 0.14)
    border.color: Qt.alpha(tint, 0.55); border.width: 1
    Text {
        id: t
        anchors.centerIn: parent
        text: parent.label
        color: parent.tint
        font { family: Theme.font; pixelSize: parent.size; weight: Font.DemiBold; letterSpacing: 0.5 }
    }
}
