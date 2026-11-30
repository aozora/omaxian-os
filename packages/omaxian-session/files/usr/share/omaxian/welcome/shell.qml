// Omaxian OS welcome window, a standalone Quickshell config:
//   quickshell -p /usr/share/omaxian/welcome      (use: omaxian-welcome)
// All text and buttons come from content.json next to this file.
import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import Quickshell
import Quickshell.Io

ShellRoot {
    id: root

    property var content: ({ title: "Welcome to Omaxian OS", intro: "", sections: [] })
    // Omaxian defaults, replaced by the current theme's colors.toml
    property var colors: ({
        background: "#0B0517", foreground: "#E9D6E7", accent: "#8773b5"
    })
    readonly property string fontFamily: "JetBrainsMono Nerd Font"

    function parseColors(text) {
        const next = Object.assign({}, root.colors)
        for (const line of text.split("\n")) {
            const m = line.match(/^\s*([a-z_]+)\s*=\s*["'](#[0-9a-fA-F]{6})["']/)
            if (m && m[1] in next) next[m[1]] = m[2]
        }
        root.colors = next
    }

    FileView {
        id: contentFile
        path: Qt.resolvedUrl("content.json")
        blockLoading: true
    }
    FileView {
        id: colorsFile
        path: Quickshell.env("OMAXIAN_WELCOME_COLORS") || ""
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        if (colorsFile.path != "") parseColors(colorsFile.text())
        content = JSON.parse(contentFile.text())
    }

    FloatingWindow {
        id: win
        // i3 matches this title (omaxian-welcome floats and centres it)
        title: "Welcome to Omaxian OS"
        color: root.colors.background
        implicitWidth: 760
        implicitHeight: 660
        minimumSize: Qt.size(560, 420)
        onClosed: Qt.quit()

        Item {
            anchors.fill: parent
            focus: true
            Keys.onEscapePressed: Qt.quit()
            Keys.onUpPressed: scroller.scrollBy(-60)
            Keys.onDownPressed: scroller.scrollBy(60)

            Flickable {
                id: scroller
                function scrollBy(d) {
                    contentY = Math.max(0, Math.min(contentY + d, Math.max(0, contentHeight - height)))
                }
                anchors { left: parent.left; right: parent.right; top: parent.top; bottom: footer.top }
                anchors.margins: 24
                clip: true
                contentWidth: width
                contentHeight: column.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                ScrollBar.vertical: ScrollBar {}

                ColumnLayout {
                    id: column
                    width: scroller.width - 14
                    spacing: 14

                    Text {
                        text: root.content.title
                        color: root.colors.accent
                        font { family: root.fontFamily; pixelSize: 26; bold: true }
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }
                    Text {
                        text: root.content.intro
                        color: root.colors.foreground
                        font { family: root.fontFamily; pixelSize: 13 }
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                    }

                    Repeater {
                        model: root.content.sections
                        delegate: Rectangle {
                            required property var modelData
                            Layout.fillWidth: true
                            implicitHeight: card.implicitHeight + 28
                            // a faint wash of the text colour: readable in every theme
                            // (selection_background is light in some)
                            color: Qt.alpha(root.colors.foreground, 0.07)
                            radius: 8

                            ColumnLayout {
                                id: card
                                anchors { left: parent.left; right: parent.right; top: parent.top; margins: 14 }
                                spacing: 8

                                Text {
                                    text: modelData.title
                                    color: root.colors.accent
                                    font { family: root.fontFamily; pixelSize: 16; bold: true }
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                }
                                Text {
                                    text: modelData.text
                                    color: root.colors.foreground
                                    font { family: root.fontFamily; pixelSize: 13 }
                                    lineHeight: 1.25
                                    Layout.fillWidth: true
                                    wrapMode: Text.Wrap
                                }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: 8
                                    visible: modelData.buttons.length > 0
                                    Repeater {
                                        model: modelData.buttons
                                        delegate: WelcomeButton {
                                            required property var modelData
                                            label: modelData.label
                                            // setsid: the program outlives this window
                                            onActivated: Quickshell.execDetached(["setsid", "-f", "bash", "-c", modelData.command])
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            Item {
                id: footer
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom; margins: 24 }
                height: close.height
                WelcomeButton {
                    id: close
                    anchors.right: parent.right
                    label: "Close"
                    onActivated: Qt.quit()
                }
            }
        }
    }

    component WelcomeButton: Rectangle {
        id: button
        property string label
        signal activated()
        readonly property bool lit: mouse.containsMouse || activeFocus
        implicitWidth: caption.implicitWidth + 28
        implicitHeight: caption.implicitHeight + 14
        radius: 6
        color: lit ? root.colors.accent : "transparent"
        border { width: 1; color: root.colors.accent }
        activeFocusOnTab: true
        Keys.onReturnPressed: activated()
        Keys.onSpacePressed: activated()
        Text {
            id: caption
            anchors.centerIn: parent
            text: button.label
            color: button.lit ? root.colors.background : root.colors.foreground
            font { family: root.fontFamily; pixelSize: 13 }
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: button.activated()
        }
    }
}
