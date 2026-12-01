import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui

Panel {
  id: root
  moduleName: "jdelgadillo.radios"
  ipcTarget: "jdelgadillo.radios"

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  readonly property string helperPath: Qt.resolvedUrl("radios-helper.py").toString().replace(/^file:\/\//, "")

  property var adapters: []
  property bool busy: false
  property int cursorIndex: -1

  readonly property color foreground: bar ? bar.foreground : Commons.Color.foreground
  readonly property color dim: Qt.darker(foreground, 1.5)
  readonly property color accent: Commons.Color.accent
  readonly property string fontFamily: bar ? bar.fontFamily : Style.font.family
  readonly property color hoverFill: bar ? Style.hoverFillFor(bar.foreground, accent) : "transparent"

  readonly property var btAdapters: adapters.filter(function(a) { return a.type === "bluetooth" })
  readonly property var wifiAdapters: adapters.filter(function(a) { return a.type === "wlan" })

  readonly property bool hasUsb: adapters.some(function(a) { return a.source === "usb" })
  readonly property bool hasInternal: adapters.some(function(a) { return a.source === "internal" })
  readonly property bool anyEnabled: adapters.some(function(a) { return a.enabled })

  readonly property string activePreset: {
    if (adapters.length === 0) return ""
    var usbOn = adapters.filter(function(a) { return a.source === "usb" && a.enabled }).length
    var usbTotal = adapters.filter(function(a) { return a.source === "usb" }).length
    var intOn = adapters.filter(function(a) { return a.source === "internal" && a.enabled }).length
    var intTotal = adapters.filter(function(a) { return a.source === "internal" }).length

    if (usbTotal > 0 && intTotal > 0) {
      if (usbOn === usbTotal && intOn === 0) return "usb"
      if (intOn === intTotal && usbOn === 0) return "internal"
      if (usbOn === usbTotal && intOn === intTotal) return "all"
    }
    return ""
  }

  readonly property string barTooltip: {
    if (!anyEnabled) return strings.t("tooltip.none")
    var parts = []
    if (activePreset === "usb") parts.push(strings.t("preset.usb"))
    else if (activePreset === "internal") parts.push(strings.t("preset.internal"))
    else if (activePreset === "all") parts.push(strings.t("preset.all"))
    else {
      var enabledCount = adapters.filter(function(a) { return a.enabled }).length
      parts.push(Commons.I18n.formatNumber(enabledCount) + "/" + Commons.I18n.formatNumber(adapters.length))
    }
    return strings.t("tooltip.prefix").arg(parts.join(", "))
  }

  function applyJson(raw) {
    try {
      var parsed = JSON.parse(raw)
      if (parsed && parsed.adapters instanceof Array) {
        adapters = parsed.adapters
      }
    } catch (e) {
      // Ignore transient parse errors
    }
  }

  function refresh() {
    if (listProc.running) return
    listProc.command = ["python3", helperPath, "list"]
    listProc.running = true
  }

  function setAdapter(rfId, enabled) {
    if (actionProc.running) return
    busy = true
    actionProc.command = ["python3", helperPath, "set", String(rfId), enabled ? "on" : "off"]
    actionProc.running = true
  }

  function applyPreset(mode) {
    if (actionProc.running) return
    busy = true
    actionProc.command = ["python3", helperPath, "preset", String(mode)]
    actionProc.running = true
  }

  function sourceLabel(source) {
    return source === "usb" ? strings.t("source.usb") : strings.t("source.internal")
  }

  Component.onCompleted: refresh()

  onOpenedChanged: {
    if (opened) {
      cursorIndex = -1
      refresh()
    }
  }

  Process {
    id: listProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyJson(text)
    }
  }

  Process {
    id: actionProc
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: root.applyJson(text)
    }
    onExited: {
      root.busy = false
      root.refresh()
    }
  }

  Timer {
    interval: 3000
    running: root.opened
    repeat: true
    onTriggered: root.refresh()
  }

  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: "󰀂"
    dimmed: !root.anyEnabled
    tooltipText: root.barTooltip
    onPressed: function(b) {
      if (b === Qt.RightButton) root.refresh()
      else root.toggle()
    }
  }

  KeyboardPanel {
    id: panel
    anchorItem: button
    owner: root
    bar: root.bar
    open: root.opened
    focusTarget: panel.loadedContent
    contentWidth: panel.fittedContentWidth(Style.space(350))
    contentHeight: panel.fittedContentHeight(panel.loadedContentHeight)

    content: PanelKeyCatcher {
      id: keyCatcher
      anchors.fill: parent
      implicitHeight: column.implicitHeight

      onCloseRequested: root.close()
      onMoveRequested: function(dx, dy) {
        if (root.adapters.length === 0) return
        if (dy !== 0) {
          if (root.cursorIndex < 0) root.cursorIndex = 0
          else root.cursorIndex = (root.cursorIndex + dy + root.adapters.length) % root.adapters.length
        }
      }
      onActivateRequested: {
        if (root.cursorIndex >= 0 && root.cursorIndex < root.adapters.length) {
          var item = root.adapters[root.cursorIndex]
          if (!item.hardBlocked) root.setAdapter(item.id, !item.enabled)
        }
      }

      ColumnLayout {
        id: column
        width: parent.width
        spacing: Style.space(10)

        // Header
        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(8)

          Text {
            textFormat: Text.PlainText
            text: strings.t("title")
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: Style.font.title
            font.bold: true
            Layout.fillWidth: true
          }

          Button {
            iconText: "󰑐"
            foreground: root.foreground
            accent: root.accent
            onClicked: root.refresh()
          }
        }

        // Quick presets (shown when both USB and internal adapters exist)
        RowLayout {
          Layout.fillWidth: true
          spacing: Style.space(6)
          visible: root.hasUsb && root.hasInternal

          Button {
            Layout.fillWidth: true
            text: strings.t("preset.usb")
            bordered: true
            selected: root.activePreset === "usb"
            foreground: root.foreground
            accent: root.accent
            onClicked: root.applyPreset("usb")
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("preset.internal")
            bordered: true
            selected: root.activePreset === "internal"
            foreground: root.foreground
            accent: root.accent
            onClicked: root.applyPreset("internal")
          }

          Button {
            Layout.fillWidth: true
            text: strings.t("preset.all")
            bordered: true
            selected: root.activePreset === "all"
            foreground: root.foreground
            accent: root.accent
            onClicked: root.applyPreset("all")
          }
        }

        // Empty state
        Text {
          visible: root.adapters.length === 0
          textFormat: Text.PlainText
          text: strings.t("empty")
          color: root.dim
          font.family: root.fontFamily
          font.pixelSize: Style.font.body
          Layout.fillWidth: true
        }

        // Bluetooth section
        PanelSeparator {
          visible: root.btAdapters.length > 0
          Layout.fillWidth: true
          foreground: root.foreground
        }

        PanelSectionHeader {
          visible: root.btAdapters.length > 0
          text: strings.t("section.bluetooth")
          foreground: root.foreground
          fontFamily: root.fontFamily
        }

        ColumnLayout {
          visible: root.btAdapters.length > 0
          Layout.fillWidth: true
          spacing: Style.space(4)

          Repeater {
            model: root.btAdapters

            delegate: Rectangle {
              required property var modelData
              readonly property bool hovered: rowMouse.containsMouse
              readonly property bool isCursor: root.cursorIndex >= 0 && root.adapters[root.cursorIndex] && root.adapters[root.cursorIndex].id === modelData.id

              Layout.fillWidth: true
              implicitHeight: btRow.implicitHeight + Style.space(12)
              radius: Style.cornerRadius
              color: (hovered || isCursor) ? root.hoverFill : "transparent"

              MouseArea {
                id: rowMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: modelData.hardBlocked ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                onClicked: {
                  if (!modelData.hardBlocked) root.setAdapter(modelData.id, !modelData.enabled)
                }
              }

              RowLayout {
                id: btRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                spacing: Style.space(10)

                Text {
                  textFormat: Text.PlainText
                  text: "󰂯"
                  color: modelData.enabled ? root.accent : root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.icon
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(2)

                  Text {
                    textFormat: Text.PlainText
                    text: String(modelData.label || modelData.name)
                    color: modelData.enabled ? root.foreground : root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: modelData.hardBlocked
                      ? strings.t("state.hardBlocked")
                      : (root.sourceLabel(modelData.source) + " · " + String(modelData.iface))
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }
                }

                ToggleSwitch {
                  checked: modelData.enabled
                  busy: root.busy
                  interactive: false
                  foreground: root.foreground
                  accent: root.accent
                }
              }
            }
          }
        }

        // Wi-Fi section
        PanelSeparator {
          visible: root.wifiAdapters.length > 0
          Layout.fillWidth: true
          foreground: root.foreground
        }

        PanelSectionHeader {
          visible: root.wifiAdapters.length > 0
          text: strings.t("section.wifi")
          foreground: root.foreground
          fontFamily: root.fontFamily
        }

        ColumnLayout {
          visible: root.wifiAdapters.length > 0
          Layout.fillWidth: true
          spacing: Style.space(4)

          Repeater {
            model: root.wifiAdapters

            delegate: Rectangle {
              required property var modelData
              readonly property bool hovered: wifiMouse.containsMouse
              readonly property bool isCursor: root.cursorIndex >= 0 && root.adapters[root.cursorIndex] && root.adapters[root.cursorIndex].id === modelData.id

              Layout.fillWidth: true
              implicitHeight: wifiRow.implicitHeight + Style.space(12)
              radius: Style.cornerRadius
              color: (hovered || isCursor) ? root.hoverFill : "transparent"

              MouseArea {
                id: wifiMouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: modelData.hardBlocked ? Qt.ForbiddenCursor : Qt.PointingHandCursor
                onClicked: {
                  if (!modelData.hardBlocked) root.setAdapter(modelData.id, !modelData.enabled)
                }
              }

              RowLayout {
                id: wifiRow
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.leftMargin: Style.space(8)
                anchors.rightMargin: Style.space(8)
                spacing: Style.space(10)

                Text {
                  textFormat: Text.PlainText
                  text: "󰖩"
                  color: modelData.enabled ? root.accent : root.dim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.icon
                }

                ColumnLayout {
                  Layout.fillWidth: true
                  spacing: Style.space(2)

                  Text {
                    textFormat: Text.PlainText
                    text: String(modelData.label || modelData.name)
                    color: modelData.enabled ? root.foreground : root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }

                  Text {
                    textFormat: Text.PlainText
                    text: modelData.hardBlocked
                      ? strings.t("state.hardBlocked")
                      : (root.sourceLabel(modelData.source) + " · " + String(modelData.iface))
                    color: root.dim
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.caption
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                  }
                }

                ToggleSwitch {
                  checked: modelData.enabled
                  busy: root.busy
                  interactive: false
                  foreground: root.foreground
                  accent: root.accent
                }
              }
            }
          }
        }
      }
    }
  }
}
