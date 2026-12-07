//@ pragma Env QS_NO_RELOAD_POPUP=1

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland

// SUPER+S: ask a model, get only the answer, copy it, move on.
//   Enter          ask (Enter again on the same answer copies it and closes)
//   Ctrl+1..9      copy that code block and close; a click on a block does too
//   Ctrl+C         copy the answer (or the text selected in it) and close
//   Tab            next model: claude, gemini, openai (Shift+Tab back; a click on
//                  the model name also switches)
//   Esc            close; the last question and answer stay for next time
// Every colour and size comes from Style.qml, which each desktop writes from its
// own look (desktops.<name>.ask, see ./default.nix).
ShellRoot {
    id: root

    property bool shown: false
    property string asked: ""
    property string answer: ""
    property string error: ""
    property bool loading: false
    property string copied: ""
    property var backends: []
    property int backendIndex: 0
    readonly property string backend: backends[backendIndex] ?? ""

    function nextBackend(step) {
        if (backends.length)
            backendIndex = (backendIndex + step + backends.length) % backends.length;
    }

    Style {
        id: look
    }

    // The answer cut into prose and fenced code: [{ code, n, lang, text }].
    readonly property var segments: {
        const out = [];
        const re = /```([^\n`]*)\n?([\s\S]*?)(?:```|$)/g;
        let last = 0, m, n = 0;
        while ((m = re.exec(answer)) !== null) {
            if (m.index === re.lastIndex) {
                re.lastIndex++;
                continue;
            }
            const before = answer.slice(last, m.index).trim();
            if (before)
                out.push({ code: false, text: before });
            out.push({ code: true, n: n++, lang: m[1].trim(), text: m[2].replace(/\n+$/, "") });
            last = re.lastIndex;
        }
        const rest = answer.slice(last).trim();
        if (rest)
            out.push({ code: false, text: rest });
        return out;
    }
    readonly property var blocks: segments.filter(s => s.code)

    function open() {
        shown = true;
        input.selectAll();
        input.forceActiveFocus();
    }

    function hide() {
        shown = false;
    }

    function ask() {
        const q = input.text.trim();
        if (!q)
            return;
        proc.running = false;
        asked = q;
        answer = "";
        error = "";
        copied = "";
        loading = true;
        proc.command = [look.cmd, "--jsonl", "--backend", backend || "claude", q];
        proc.running = true;
    }

    // Copy, show the tick for a moment, close.
    function copy(text) {
        if (!text)
            return;
        Quickshell.execDetached(["wl-copy", "--", text]);
        copied = text;
        closeSoon.restart();
    }

    // The first code block, or the whole answer when there is none.
    function copyAnswer() {
        copy(blocks.length ? blocks[0].text : answer.trim());
    }

    Timer {
        id: closeSoon

        interval: 280
        onTriggered: root.hide()
    }

    IpcHandler {
        target: "ask"

        function toggle(): void {
            root.shown ? root.hide() : root.open();
        }
        function open(): void {
            root.open();
        }
        function close(): void {
            root.hide();
        }
        // Open and ask straight away.
        function query(q: string): void {
            root.open();
            input.text = q;
            root.ask();
        }
    }

    Process {
        running: true
        command: [look.cmd, "--backends"]
        stdout: StdioCollector {
            // Line 1: the models to switch between; line 2: the one to start on.
            onStreamFinished: {
                const lines = text.trim().split("\n");
                root.backends = (lines[0] ?? "").split(/\s+/).filter(b => b);
                root.backendIndex = Math.max(0, root.backends.indexOf((lines[1] ?? "").trim()));
            }
        }
    }

    Process {
        id: proc

        stdout: SplitParser {
            onRead: line => {
                let msg;
                try {
                    msg = JSON.parse(line);
                } catch (e) {
                    return;
                }
                if (msg.t !== undefined)
                    root.answer += msg.t;
                else if (msg.error)
                    root.error = msg.error;
            }
        }
        onExited: root.loading = false
    }

    Component.onCompleted: open()

    PanelWindow {
        id: win

        visible: root.shown
        screen: Quickshell.screens.find(s => s.name === Hyprland.focusedMonitor?.name) ?? Quickshell.screens[0]
        color: "transparent"
        anchors.top: true
        anchors.bottom: true
        anchors.left: true
        anchors.right: true
        exclusionMode: ExclusionMode.Ignore

        WlrLayershell.namespace: "quick-ask"
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

        // The backdrop (dimmed in some desktops); a click on it closes the box.
        Rectangle {
            anchors.fill: parent
            color: look.backdrop

            MouseArea {
                anchors.fill: parent
                onClicked: root.hide()
            }
        }

        Rectangle {
            id: card

            x: Math.round((parent.width - width) / 2)
            y: Math.round(parent.height * look.top)
            width: Math.min(look.width, parent.width - 32)
            implicitHeight: column.implicitHeight + 2 * look.padding
            radius: look.radius
            color: look.bg
            border.width: look.borderWidth
            border.color: look.border
            layer.enabled: look.shadow
            layer.effect: MultiEffect {
                shadowEnabled: true
                shadowColor: "#000000"
                shadowOpacity: 0.55
                shadowBlur: 0.8
                shadowVerticalOffset: 6
                blurMax: 32
            }

            // Clicks on the card stay on the card.
            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: column

                anchors.fill: parent
                anchors.margins: look.padding
                spacing: look.spacing

                // The question.
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: Math.max(look.inputHeight, inputRow.implicitHeight + 2 * look.inputPadY)
                    radius: look.inputRadius
                    color: look.inputBg
                    border.width: look.inputBorder === "transparent" ? 0 : 1
                    border.color: input.activeFocus ? look.inputBorderFocus : look.inputBorder

                    RowLayout {
                        id: inputRow

                        anchors.fill: parent
                        anchors.leftMargin: look.inputPadX
                        anchors.rightMargin: look.inputPadX
                        spacing: 10

                        Text {
                            text: root.loading ? look.spinner[spinner.i % look.spinner.length] : look.prompt
                            color: look.accent
                            font.family: look.font
                            font.pixelSize: look.inputSize
                            font.bold: true
                            visible: text !== ""

                            Timer {
                                id: spinner

                                property int i: 0
                                interval: 90
                                repeat: true
                                running: root.loading
                                onTriggered: i++
                            }
                        }

                        TextInput {
                            id: input

                            Layout.fillWidth: true
                            color: look.fg
                            selectionColor: look.selectBg
                            selectedTextColor: look.selectFg
                            font.family: look.font
                            font.pixelSize: look.inputSize
                            clip: true
                            focus: true

                            Text {
                                visible: !input.text
                                text: look.placeholder
                                color: look.hint
                                font: input.font
                            }

                            Keys.onPressed: event => {
                                const ctrl = event.modifiers & Qt.ControlModifier;
                                if (event.key === Qt.Key_Escape) {
                                    root.hide();
                                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
                                    if (root.answer && !root.loading && input.text.trim() === root.asked)
                                        root.copyAnswer();
                                    else
                                        root.ask();
                                } else if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
                                    root.nextBackend(event.key === Qt.Key_Tab ? 1 : -1);
                                } else if (ctrl && event.key >= Qt.Key_1 && event.key <= Qt.Key_9) {
                                    const b = root.blocks[event.key - Qt.Key_1];
                                    if (b)
                                        root.copy(b.text);
                                } else if (ctrl && event.key === Qt.Key_C && !input.selectedText) {
                                    root.copy(answerSelection() || (root.blocks.length ? root.blocks[0].text : root.answer.trim()));
                                } else if (event.key === Qt.Key_Down || event.key === Qt.Key_PageDown) {
                                    flick.contentY = Math.max(0, Math.min(flick.contentHeight - flick.height, flick.contentY + (event.key === Qt.Key_Down ? 40 : flick.height)));
                                } else if (event.key === Qt.Key_Up || event.key === Qt.Key_PageUp) {
                                    flick.contentY = Math.max(0, flick.contentY - (event.key === Qt.Key_Up ? 40 : flick.height));
                                } else {
                                    return;
                                }
                                event.accepted = true;
                            }

                            function answerSelection() {
                                for (let i = 0; i < segs.count; i++) {
                                    const t = segs.itemAt(i)?.selected ?? "";
                                    if (t)
                                        return t;
                                }
                                return "";
                            }
                        }

                        // The model; a click switches to the next one.
                        Text {
                            text: root.backend
                            color: modelHover.containsMouse ? look.fg : look.hint
                            font.family: look.font
                            font.pixelSize: look.smallSize

                            MouseArea {
                                id: modelHover

                                anchors.fill: parent
                                anchors.margins: -6 // a bigger target than the small text
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                acceptedButtons: Qt.LeftButton | Qt.RightButton
                                onClicked: mouse => {
                                    root.nextBackend(mouse.button === Qt.RightButton ? -1 : 1);
                                    input.forceActiveFocus();
                                }
                            }
                        }
                    }
                }

                // The answer.
                Flickable {
                    id: flick

                    visible: root.answer || root.error
                    Layout.fillWidth: true
                    Layout.preferredHeight: Math.min(answerColumn.implicitHeight, 460)
                    contentHeight: answerColumn.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds

                    ColumnLayout {
                        id: answerColumn

                        width: flick.width
                        spacing: Math.max(4, look.spacing - 2)

                        Repeater {
                            id: segs

                            model: root.segments

                            delegate: Loader {
                                required property var modelData
                                readonly property string selected: item?.selected ?? ""

                                Layout.fillWidth: true
                                sourceComponent: modelData.code ? codeBlock : prose
                            }
                        }

                        Text {
                            visible: !!root.error
                            Layout.fillWidth: true
                            text: root.error
                            color: look.error
                            font.family: look.font
                            font.pixelSize: look.textSize - 1
                            wrapMode: Text.Wrap
                        }
                    }
                }

                Text {
                    Layout.fillWidth: true
                    text: root.copied ? "copied" : root.answer ? "enter copy" + (root.blocks.length > 1 ? "  ·  ctrl+1-" + Math.min(9, root.blocks.length) + " pick" : "") + "  ·  tab model  ·  esc" : "enter ask  ·  tab model  ·  esc"
                    color: root.copied ? look.accent : look.hint
                    font.family: look.font
                    font.pixelSize: look.smallSize
                    horizontalAlignment: Text.AlignRight
                }
            }
        }
    }

    Component {
        id: prose

        TextEdit {
            readonly property string selected: selectedText

            text: parent?.modelData.text ?? ""
            textFormat: TextEdit.MarkdownText
            readOnly: true
            selectByMouse: true
            wrapMode: TextEdit.Wrap
            color: look.fg
            selectionColor: look.selectBg
            selectedTextColor: look.selectFg
            font.family: look.font
            font.pixelSize: look.textSize
        }
    }

    Component {
        id: codeBlock

        Rectangle {
            id: blockRect

            readonly property var seg: parent?.modelData ?? ({ n: 0, lang: "", text: "" })
            readonly property bool justCopied: root.copied !== "" && root.copied === seg.text
            readonly property bool lit: hover.containsMouse || justCopied

            implicitHeight: code.implicitHeight + 2 * look.codePadY
            radius: look.codeRadius
            color: lit ? look.hoverBg : look.codeBg
            border.width: look.codeBorderWidth
            border.color: lit ? look.hoverBorder : look.codeBorder

            TextEdit {
                id: code

                anchors.left: parent.left
                anchors.right: badge.left
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: look.codePadX
                anchors.rightMargin: 8
                text: blockRect.seg.text
                textFormat: TextEdit.PlainText
                readOnly: true
                wrapMode: TextEdit.WrapAtWordBoundaryOrAnywhere
                color: blockRect.lit ? look.hoverFg : look.codeFg
                font.family: look.font
                font.pixelSize: look.textSize
            }

            // A click copies the whole block (and closes).
            MouseArea {
                id: hover

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.copy(blockRect.seg.text)
            }

            Text {
                id: badge

                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.rightMargin: look.codePadX
                text: blockRect.justCopied ? "copied" : root.blocks.length > 1 ? "^" + (blockRect.seg.n + 1) : blockRect.seg.lang
                color: blockRect.lit ? look.hoverFg : look.hint
                font.family: look.font
                font.pixelSize: look.smallSize
            }
        }
    }
}
