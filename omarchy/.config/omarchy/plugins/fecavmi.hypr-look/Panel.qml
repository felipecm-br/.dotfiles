import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// Standalone floating panel plugin for Hyprland active border gradients and
// animation curves. No bar icon — summoned via hotkey or menu with an optional
// payload: {"tab": "borders"} or {"tab": "animations"}.
//
// Live-previews every move without mutating saved configs; Enter / Apply writes
// through Stow symlinks cleanly, and Esc / backdrop click restores what was
// saved on disk with zero theme-reload flash.
Item {
  id: root

  property string omarchyPath: Quickshell.env("OMARCHY_PATH")
  property var shell: null
  property var manifest: null

  readonly property string helperScript: String(Qt.resolvedUrl("hypr-look.sh")).replace(/^file:\/\//, "")
  readonly property string fontFamily: Style.font.family
  readonly property color fg: Commons.Color.popups.text
  readonly property color fgDim: Qt.darker(Commons.Color.popups.text, 1.45)
  readonly property color bg: Commons.Color.popups.background
  readonly property color hoverFill: Style.hoverFillFor(fg, Commons.Color.accent)
  readonly property color selectedFill: Style.selectedFillFor(fg, Commons.Color.accent)

  property bool opened: false
  property string activeTab: "borders"  // "borders" | "animations"
  property var borders: []
  property var animations: []
  property int borderIdx: 0
  property int animIdx: 0
  property int savedBorderIdx: 0
  property int savedAnimIdx: 0

  // Discrete speed stops matching Hyprland borderangle speeds (0 = static).
  readonly property var speedSteps: [0, 200, 100, 50, 25, 10]
  property int speedIdx: 2          // 100 (Smooth 10s)
  property int angleDeg: 45         // 0..315 in 45-deg steps
  property bool animationsEnabled: true

  property bool dirtyBorder: false
  property bool dirtyAnim: false
  property bool pendingPreviewBorder: false
  property bool pendingPreviewAnim: false

  readonly property int currentSpeed: speedSteps[Math.max(0, Math.min(speedSteps.length - 1, speedIdx))]
  readonly property var currentBorder: (borderIdx >= 0 && borderIdx < borders.length) ? borders[borderIdx] : null
  readonly property var currentAnim: (animIdx >= 0 && animIdx < animations.length) ? animations[animIdx] : null

  function speedLabel(sp) {
    if (sp === 0) return "Static"
    if (sp === 200) return "Zen · 20s"
    if (sp === 100) return "Smooth · 10s"
    if (sp === 50) return "Dynamic · 5s"
    if (sp === 25) return "Fast · 2.5s"
    if (sp === 10) return "Turbo · 1s"
    return String(sp)
  }

  function speedToIndex(sp) {
    var best = 2
    var bestDist = 999999
    for (var i = 0; i < speedSteps.length; i++) {
      var d = Math.abs(speedSteps[i] - sp)
      if (d < bestDist) { bestDist = d; best = i }
    }
    return best
  }

  function animIcon(id) {
    if (id.indexOf("fast") !== -1) return "⚡"
    if (id.indexOf("mac") !== -1) return "󰀵"
    if (id.indexOf("bouncy") !== -1) return "󰔟"
    if (id.indexOf("win") !== -1) return "󰖳"
    if (id.indexOf("minimal") !== -1) return "󰄬"
    return "󰚀"
  }

  function open(payloadJson) {
    var payload = {}
    try { payload = JSON.parse(payloadJson || "{}") || {} } catch (e) {}
    if (payload.tab === "animations" || payload.tab === "borders") {
      root.activeTab = payload.tab
    }
    root.dirtyBorder = false
    root.dirtyAnim = false
    refreshStatus()
    root.opened = true
    Qt.callLater(function() {
      if (root.opened) keyCatcher.forceActiveFocus()
    })
  }

  function close() {
    previewBorderTimer.stop()
    previewAnimTimer.stop()
    if (root.dirtyBorder || root.dirtyAnim) {
      root.dirtyBorder = false
      root.dirtyAnim = false
      Quickshell.execDetached([root.helperScript, "restore"])
    }
    root.opened = false
  }

  function dismiss() {
    if (root.shell && typeof root.shell.hide === "function")
      root.shell.hide((root.manifest && root.manifest.id) || "fecavmi.hypr-look")
    else close()
  }

  function refreshStatus() {
    if (!statusProc.running) statusProc.running = true
  }

  function schedulePreviewBorder() {
    if (!currentBorder) return
    dirtyBorder = true
    previewBorderTimer.restart()
  }

  function schedulePreviewAnim() {
    if (!currentAnim) return
    dirtyAnim = true
    previewAnimTimer.restart()
  }

  function stepBorder(delta) {
    if (borders.length === 0) return
    borderIdx = (borderIdx + delta + borders.length) % borders.length
    schedulePreviewBorder()
  }

  function stepAnim(delta) {
    if (animations.length === 0) return
    animIdx = (animIdx + delta + animations.length) % animations.length
    schedulePreviewAnim()
  }

  function stepSpeed(delta) {
    var next = Math.max(0, Math.min(speedSteps.length - 1, speedIdx + delta))
    if (next === speedIdx) return
    speedIdx = next
    schedulePreviewBorder()
  }

  function rotateAngle(delta) {
    angleDeg = (angleDeg + delta + 360) % 360
    schedulePreviewBorder()
  }

  function toggleAnimations() {
    animationsEnabled = !animationsEnabled
    dirtyAnim = true
    Quickshell.execDetached([root.helperScript, "toggle-anims", animationsEnabled ? "true" : "false"])
  }

  function applyAndClose() {
    previewBorderTimer.stop()
    previewAnimTimer.stop()
    var borderArg = (activeTab === "borders" || dirtyBorder) && currentBorder
      ? String(currentBorder.path)
      : "-"
    var animArg = (activeTab === "animations" || dirtyAnim) && currentAnim
      ? String(currentAnim.path)
      : "-"
    dirtyBorder = false
    dirtyAnim = false
    Quickshell.execDetached([
      root.helperScript, "apply",
      borderArg,
      animArg,
      String(currentSpeed),
      String(angleDeg),
      animationsEnabled ? "true" : "false"
    ])
    dismiss()
  }

  Process {
    id: statusProc
    command: [root.helperScript, "status"]
    stdout: StdioCollector {
      waitForEnd: true
      onStreamFinished: {
        try {
          var data = JSON.parse(String(text))
          if (!data) return
          if (Array.isArray(data.borders)) {
            root.borders = data.borders.slice(0, 64)
            var bi = 0
            for (var i = 0; i < root.borders.length; i++) {
              if (root.borders[i].isActive) { bi = i; break }
            }
            root.borderIdx = bi
            root.savedBorderIdx = bi
          }
          if (Array.isArray(data.animations)) {
            root.animations = data.animations.slice(0, 32)
            var ai = 0
            for (var j = 0; j < root.animations.length; j++) {
              if (root.animations[j].isActive) { ai = j; break }
            }
            root.animIdx = ai
            root.savedAnimIdx = ai
          }
          if (typeof data.speed === "number") root.speedIdx = root.speedToIndex(data.speed)
          if (typeof data.angle === "number") root.angleDeg = ((Math.round(data.angle / 45) * 45) % 360 + 360) % 360
          if (typeof data.animationsEnabled === "boolean") root.animationsEnabled = data.animationsEnabled
        } catch (e) {}
      }
    }
  }

  Process {
    id: previewBorderProc
    property string tplPath: ""
    property string speedArg: "100"
    property string angleArg: "45"
    command: [root.helperScript, "preview-border", tplPath, speedArg, angleArg]
    onExited: {
      if (root.pendingPreviewBorder && root.currentBorder) {
        root.pendingPreviewBorder = false
        previewBorderProc.tplPath = String(root.currentBorder.path)
        previewBorderProc.speedArg = String(root.currentSpeed)
        previewBorderProc.angleArg = String(root.angleDeg)
        previewBorderProc.running = true
      }
    }
  }

  Timer {
    id: previewBorderTimer
    interval: 40
    onTriggered: {
      if (!root.currentBorder) return
      if (previewBorderProc.running) {
        root.pendingPreviewBorder = true
        return
      }
      previewBorderProc.tplPath = String(root.currentBorder.path)
      previewBorderProc.speedArg = String(root.currentSpeed)
      previewBorderProc.angleArg = String(root.angleDeg)
      previewBorderProc.running = true
    }
  }

  Process {
    id: previewAnimProc
    property string animPath: ""
    property string speedArg: "100"
    command: [root.helperScript, "preview-anim", animPath, speedArg]
    onExited: {
      if (root.pendingPreviewAnim && root.currentAnim) {
        root.pendingPreviewAnim = false
        previewAnimProc.animPath = String(root.currentAnim.path)
        previewAnimProc.speedArg = String(root.currentSpeed)
        previewAnimProc.running = true
      }
    }
  }

  Timer {
    id: previewAnimTimer
    interval: 50
    onTriggered: {
      if (!root.currentAnim) return
      if (previewAnimProc.running) {
        root.pendingPreviewAnim = true
        return
      }
      previewAnimProc.animPath = String(root.currentAnim.path)
      previewAnimProc.speedArg = String(root.currentSpeed)
      previewAnimProc.running = true
    }
  }

  OverlayWindow {
    shown: root.opened
    WlrLayershell.namespace: "fecavmi-hypr-look"

    // Transparent backdrop so the active window's live border and animation
    // remain unobstructed while tuning. Clicking outside cancels and restores.
    MouseArea {
      anchors.fill: parent
      onClicked: root.dismiss()
    }

    Item {
      id: keyCatcher
      anchors.fill: parent
      focus: true

      Keys.onPressed: function(event) {
        if (event.key === Qt.Key_Escape || event.text === "q") {
          root.dismiss()
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
          root.applyAndClose()
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Tab || event.key === Qt.Key_Backtab) {
          root.activeTab = root.activeTab === "borders" ? "animations" : "borders"
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Down || event.text === "j"
            || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_J)) {
          if (root.activeTab === "borders") root.stepBorder(1)
          else root.stepAnim(1)
          event.accepted = true
          return
        }
        if (event.key === Qt.Key_Up || event.text === "k"
            || ((event.modifiers & Qt.ControlModifier) && event.key === Qt.Key_K)) {
          if (root.activeTab === "borders") root.stepBorder(-1)
          else root.stepAnim(-1)
          event.accepted = true
          return
        }
        if (event.text === "g") {
          if (root.activeTab === "borders") { root.borderIdx = 0; root.schedulePreviewBorder() }
          else { root.animIdx = 0; root.schedulePreviewAnim() }
          event.accepted = true
          return
        }
        if (event.text === "G") {
          if (root.activeTab === "borders" && root.borders.length > 0) {
            root.borderIdx = root.borders.length - 1; root.schedulePreviewBorder()
          } else if (root.activeTab === "animations" && root.animations.length > 0) {
            root.animIdx = root.animations.length - 1; root.schedulePreviewAnim()
          }
          event.accepted = true
          return
        }
        if (root.activeTab === "borders") {
          if (event.key === Qt.Key_Right || event.text === "l" || event.text === "+" || event.text === "=") {
            root.stepSpeed(1)
            event.accepted = true
            return
          }
          if (event.key === Qt.Key_Left || event.text === "h" || event.text === "-") {
            root.stepSpeed(-1)
            event.accepted = true
            return
          }
          if (event.text === "r" || event.text === "R") {
            root.rotateAngle(event.text === "R" ? -45 : 45)
            event.accepted = true
            return
          }
        } else {
          if (event.text === "m" || event.text === "M" || event.key === Qt.Key_Space) {
            root.toggleAnimations()
            event.accepted = true
            return
          }
        }
      }

      BorderSurface {
        id: card
        anchors.centerIn: parent
        width: Math.min(Style.space(430), Math.max(Style.space(280), parent.width - Style.space(32)))
        height: Math.min(cardColumn.implicitHeight + Style.space(28), parent.height - Style.space(48))
        radius: Style.cornerRadius
        color: root.bg
        borderSpec: Border.surfaceSpec("popups", "border", Commons.Color.popups.border, Math.max(1, Style.space(2)))

        opacity: root.opened ? 1 : 0
        scale: root.opened ? 1 : 0.96
        Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
        Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.Bezier; easing.bezierCurve: Style.easeOut } }

        // Swallow clicks on the card surface so only clicks outside dismiss.
        MouseArea { anchors.fill: parent; onClicked: {} }

        Column {
          id: cardColumn
          anchors.left: parent.left
          anchors.right: parent.right
          anchors.top: parent.top
          anchors.margins: Style.space(14)
          spacing: Style.space(12)

          // ---------- Header + segmented tabs ----------
          Item {
            width: parent.width
            implicitHeight: Math.max(headerLeft.implicitHeight, tabSwitch.implicitHeight)

            Row {
              id: headerLeft
              anchors.left: parent.left
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(10)

              Text {
                textFormat: Text.PlainText
                text: root.activeTab === "borders" ? "󰏘" : "󰚀"
                color: Commons.Color.accent
                font.family: root.fontFamily
                font.pixelSize: Style.font.heading
                anchors.verticalCenter: parent.verticalCenter
              }

              Text {
                textFormat: Text.PlainText
                text: "Hyprland Look"
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: Style.font.title
                font.bold: true
                anchors.verticalCenter: parent.verticalCenter
              }
            }

            Row {
              id: tabSwitch
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(4)

              TabPill {
                label: "Borders"
                active: root.activeTab === "borders"
                onClicked: root.activeTab = "borders"
              }
              TabPill {
                label: "Animations"
                active: root.activeTab === "animations"
                onClicked: root.activeTab = "animations"
              }
            }
          }

          PanelSeparator { foreground: root.fg }

          // ---------- Tab 1: Borders ----------
          Column {
            visible: root.activeTab === "borders"
            width: parent.width
            spacing: Style.space(10)

            ListView {
              id: borderList
              width: parent.width
              height: Math.min(contentHeight, Style.space(276))
              clip: true
              spacing: Style.space(3)
              model: root.borders
              currentIndex: root.borderIdx
              boundsBehavior: Flickable.StopAtBounds
              onCurrentIndexChanged: positionViewAtIndex(currentIndex, ListView.Contain)

              ScrollBar.vertical: ScrollBar {
                policy: borderList.contentHeight > borderList.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
              }

              delegate: CursorSurface {
                id: bRow
                required property var modelData
                required property int index

                width: borderList.width - (borderList.contentHeight > borderList.height ? Style.space(8) : 0)
                implicitHeight: bRowInner.implicitHeight + Style.spacing.xl
                hasCursor: root.borderIdx === index
                current: !!modelData.isActive
                foreground: root.fg
                fill: root.hoverFill
                currentFill: root.selectedFill

                readonly property var swatchColors: (modelData && Array.isArray(modelData.colors) && modelData.colors.length > 0)
                  ? modelData.colors
                  : [String(Commons.Color.accent)]

                Item {
                  id: bRowInner
                  anchors.left: parent.left
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                  anchors.leftMargin: Style.space(8)
                  anchors.rightMargin: Style.space(8)
                  implicitHeight: Math.max(swatch.height, bTextCol.implicitHeight)

                  Rectangle {
                    id: swatch
                    width: Style.space(38)
                    height: Style.space(14)
                    radius: height / 2
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    border.width: 1
                    border.color: Util.alpha(root.fg, 0.22)

                    gradient: Gradient {
                      orientation: Gradient.Horizontal
                      GradientStop {
                        position: 0.0
                        color: bRow.swatchColors[0]
                      }
                      GradientStop {
                        position: bRow.swatchColors.length >= 3 ? 0.5 : 1.0
                        color: bRow.swatchColors.length >= 3
                          ? bRow.swatchColors[1]
                          : bRow.swatchColors[bRow.swatchColors.length - 1]
                      }
                      GradientStop {
                        position: 1.0
                        color: bRow.swatchColors[bRow.swatchColors.length - 1]
                      }
                    }
                  }

                  Column {
                    id: bTextCol
                    anchors.left: swatch.right
                    anchors.leftMargin: Style.space(10)
                    anchors.right: bCheck.visible ? bCheck.left : parent.right
                    anchors.rightMargin: bCheck.visible ? Style.space(8) : 0
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Style.space(1)

                    Text {
                      textFormat: Text.PlainText
                      text: bRow.modelData.title
                      color: root.fg
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: bRow.hasCursor || bRow.current
                      elide: Text.ElideRight
                      width: parent.width
                    }

                    Text {
                      visible: bRow.modelData.subtitle !== ""
                      textFormat: Text.PlainText
                      text: bRow.modelData.subtitle
                      color: root.fgDim
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.caption
                      elide: Text.ElideRight
                      width: parent.width
                    }
                  }

                  Text {
                    id: bCheck
                    visible: !!bRow.modelData.isActive
                    textFormat: Text.PlainText
                    text: "✓"
                    color: Commons.Color.accent
                    font.family: root.fontFamily
                    font.pixelSize: Style.font.body
                    font.bold: true
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                  }
                }

                MouseArea {
                  anchors.fill: parent
                  hoverEnabled: true
                  cursorShape: Qt.PointingHandCursor
                  onClicked: {
                    root.borderIdx = bRow.index
                    root.schedulePreviewBorder()
                  }
                  onDoubleClicked: {
                    root.borderIdx = bRow.index
                    root.dirtyBorder = true
                    root.applyAndClose()
                  }
                }
              }
            }

            PanelSeparator { foreground: root.fg }

            // Speed control
            Column {
              width: parent.width
              spacing: Style.space(4)

              Item {
                width: parent.width
                implicitHeight: Math.max(speedHdr.implicitHeight, speedVal.implicitHeight)

                PanelSectionHeader {
                  id: speedHdr
                  text: "ROTATION SPEED"
                  foreground: root.fg
                  fontFamily: root.fontFamily
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                  id: speedVal
                  textFormat: Text.PlainText
                  text: root.speedLabel(root.currentSpeed)
                  color: root.fgDim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                }
              }

              PanelSlider {
                width: parent.width
                minimum: 0
                maximum: root.speedSteps.length - 1
                step: 1
                integer: true
                tickCount: root.speedSteps.length
                value: root.speedIdx
                trackColor: root.selectedFill
                fillColor: Commons.Color.accent
                knobColor: root.fg
                tickColor: root.bg
                onMoved: function(v) {
                  var idx = Math.round(v)
                  if (idx !== root.speedIdx) {
                    root.speedIdx = idx
                    root.schedulePreviewBorder()
                  }
                }
              }
            }

            // Angle control
            Column {
              width: parent.width
              spacing: Style.space(4)
              opacity: (root.currentBorder && !root.currentBorder.hasAngle) ? 0.45 : 1.0

              Item {
                width: parent.width
                implicitHeight: Math.max(angleHdr.implicitHeight, angleVal.implicitHeight)

                PanelSectionHeader {
                  id: angleHdr
                  text: "BASE ANGLE"
                  foreground: root.fg
                  fontFamily: root.fontFamily
                  anchors.left: parent.left
                  anchors.verticalCenter: parent.verticalCenter
                }

                Text {
                  id: angleVal
                  textFormat: Text.PlainText
                  text: root.angleDeg + "°"
                  color: root.fgDim
                  font.family: root.fontFamily
                  font.pixelSize: Style.font.caption
                  font.bold: true
                  anchors.right: parent.right
                  anchors.verticalCenter: parent.verticalCenter
                }
              }

              PanelSlider {
                width: parent.width
                minimum: 0
                maximum: 315
                step: 45
                integer: true
                tickCount: 8
                enabled: !root.currentBorder || root.currentBorder.hasAngle
                value: root.angleDeg
                trackColor: root.selectedFill
                fillColor: Commons.Color.accent
                knobColor: root.fg
                tickColor: root.bg
                onMoved: function(v) {
                  var deg = Math.round(v / 45) * 45
                  if (deg !== root.angleDeg) {
                    root.angleDeg = deg
                    root.schedulePreviewBorder()
                  }
                }
              }
            }
          }

          // ---------- Tab 2: Animations ----------
          Column {
            visible: root.activeTab === "animations"
            width: parent.width
            spacing: Style.space(10)

            Item {
              width: parent.width
              implicitHeight: Math.max(animToggleLbl.implicitHeight, animSwitch.implicitHeight)

              Text {
                id: animToggleLbl
                textFormat: Text.PlainText
                text: "Window Animations"
                color: root.fg
                font.family: root.fontFamily
                font.pixelSize: Style.font.body
                font.bold: true
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
              }

              ToggleSwitch {
                id: animSwitch
                checked: root.animationsEnabled
                foreground: root.fg
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                onToggled: root.toggleAnimations()
              }
            }

            PanelSeparator { foreground: root.fg }

            Column {
              width: parent.width
              spacing: Style.space(3)
              opacity: root.animationsEnabled ? 1.0 : 0.5

              Repeater {
                model: root.animations

                CursorSurface {
                  id: aRow
                  required property var modelData
                  required property int index

                  width: parent.width
                  implicitHeight: aRowInner.implicitHeight + Style.spacing.xl
                  hasCursor: root.animIdx === index
                  current: !!modelData.isActive
                  foreground: root.fg
                  fill: root.hoverFill
                  currentFill: root.selectedFill

                  Item {
                    id: aRowInner
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.leftMargin: Style.space(8)
                    anchors.rightMargin: Style.space(8)
                    implicitHeight: Math.max(aGlyph.implicitHeight, aTextCol.implicitHeight)

                    Text {
                      id: aGlyph
                      textFormat: Text.PlainText
                      text: root.animIcon(aRow.modelData.id)
                      color: aRow.hasCursor ? Commons.Color.accent : root.fg
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.title
                      width: Style.space(22)
                      horizontalAlignment: Text.AlignHCenter
                      anchors.left: parent.left
                      anchors.verticalCenter: parent.verticalCenter
                    }

                    Column {
                      id: aTextCol
                      anchors.left: aGlyph.right
                      anchors.leftMargin: Style.space(8)
                      anchors.right: aCheck.visible ? aCheck.left : parent.right
                      anchors.rightMargin: aCheck.visible ? Style.space(8) : 0
                      anchors.verticalCenter: parent.verticalCenter
                      spacing: Style.space(1)

                      Text {
                        textFormat: Text.PlainText
                        text: aRow.modelData.title
                        color: root.fg
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.body
                        font.bold: aRow.hasCursor || aRow.current
                        elide: Text.ElideRight
                        width: parent.width
                      }

                      Text {
                        textFormat: Text.PlainText
                        text: aRow.modelData.summary
                        color: root.fgDim
                        font.family: root.fontFamily
                        font.pixelSize: Style.font.caption
                        elide: Text.ElideRight
                        width: parent.width
                      }
                    }

                    Text {
                      id: aCheck
                      visible: !!aRow.modelData.isActive
                      textFormat: Text.PlainText
                      text: "✓"
                      color: Commons.Color.accent
                      font.family: root.fontFamily
                      font.pixelSize: Style.font.body
                      font.bold: true
                      anchors.right: parent.right
                      anchors.verticalCenter: parent.verticalCenter
                    }
                  }

                  MouseArea {
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.animIdx = aRow.index
                      root.schedulePreviewAnim()
                    }
                    onDoubleClicked: {
                      root.animIdx = aRow.index
                      root.dirtyAnim = true
                      root.applyAndClose()
                    }
                  }
                }
              }
            }
          }

          PanelSeparator { foreground: root.fg }

          // ---------- Footer: hints + Cancel / Apply ----------
          Item {
            width: parent.width
            implicitHeight: Math.max(footerHints.implicitHeight, footerActions.implicitHeight)

            Text {
              id: footerHints
              textFormat: Text.PlainText
              text: root.activeTab === "borders"
                ? "j/k style · h/l speed · r angle · Tab switch"
                : "j/k curve · m toggle · Tab switch · Esc undo"
              color: root.fgDim
              font.family: root.fontFamily
              font.pixelSize: Style.font.caption
              elide: Text.ElideRight
              anchors.left: parent.left
              anchors.right: footerActions.left
              anchors.rightMargin: Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
            }

            Row {
              id: footerActions
              anchors.right: parent.right
              anchors.verticalCenter: parent.verticalCenter
              spacing: Style.space(6)

              ActionPill {
                label: "Cancel"
                primary: false
                onClicked: root.dismiss()
              }
              ActionPill {
                label: "Apply"
                primary: true
                onClicked: root.applyAndClose()
              }
            }
          }
        }
      }
    }
  }

  component TabPill: Rectangle {
    id: pill
    required property string label
    required property bool active
    signal clicked()

    implicitWidth: pillLbl.implicitWidth + Style.space(18)
    implicitHeight: pillLbl.implicitHeight + Style.space(8)
    radius: Style.cornerRadius
    color: active ? root.selectedFill : (pillMouse.containsMouse ? root.hoverFill : "transparent")
    border.width: active ? 1 : 0
    border.color: Util.alpha(Commons.Color.accent, 0.45)

    Text {
      id: pillLbl
      textFormat: Text.PlainText
      text: pill.label
      color: pill.active ? root.fg : root.fgDim
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: pill.active
      anchors.centerIn: parent
    }

    MouseArea {
      id: pillMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: pill.clicked()
    }
  }

  component ActionPill: Rectangle {
    id: btn
    required property string label
    required property bool primary
    signal clicked()

    implicitWidth: btnLbl.implicitWidth + Style.space(18)
    implicitHeight: btnLbl.implicitHeight + Style.space(8)
    radius: Style.cornerRadius
    color: primary
      ? (btnMouse.containsMouse ? Qt.lighter(Commons.Color.accent, 1.1) : Commons.Color.accent)
      : (btnMouse.containsMouse ? root.hoverFill : root.selectedFill)

    Text {
      id: btnLbl
      textFormat: Text.PlainText
      text: btn.label
      color: btn.primary ? Commons.Color.background : root.fg
      font.family: root.fontFamily
      font.pixelSize: Style.font.caption
      font.bold: true
      anchors.centerIn: parent
    }

    MouseArea {
      id: btnMouse
      anchors.fill: parent
      hoverEnabled: true
      cursorShape: Qt.PointingHandCursor
      onClicked: btn.clicked()
    }
  }
}
