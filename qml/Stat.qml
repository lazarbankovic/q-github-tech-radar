import QtQuick

Column {
    property string label: ""
    property string value: ""
    property int valueSize: 16
    property color valueColor: Theme.text
    spacing: 2
    Text { text: parent.value; color: parent.valueColor; font { family: Theme.font; pixelSize: parent.valueSize; weight: Font.DemiBold } }
    Text { text: parent.label.toUpperCase(); color: Theme.textFaint; font { family: Theme.font; pixelSize: 10; weight: Font.Bold; letterSpacing: 1.2 } }
}
