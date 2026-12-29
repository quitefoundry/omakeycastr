pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.Commons as Commons
import "Model.js" as Model

// Zero-lag, click-through KeyCastr overlay surface.
// Uses a lightweight PanelWindow directly (avoiding OverlayWindow's 250ms
// scaleReady remap delay on fractional displays) so entrances, ListView
// upward glides, pointer ripples, and fade-outs run smoothly at full framerate.
PanelWindow {
  id: overlay

  required property var modelData
  property QtObject bar: null
  property string focusedScreenName: ""
  property bool casting: false
  property var pills: []
  property var ripples: []
  property var activeMods: []
  property string visualizer: "default"
  property string symbolStyle: "text"
  property string bezelTheme: "theme"
  property string textTheme: "auto"
  property string corner: "bottom-left"
  property int fontSize: 22
  property int fadeMs: 200
  property bool minimalDisplayModifiers: true
  property bool minimalAnchorRight: false
  property int minimalBezelSize: 80
  property int minimalFontSize: 58
  property int minimalBorderRadius: 10

  property bool remapping: false
  property bool closeRecoveryAttempted: false
  property bool surfaceWarm: false

  readonly property bool hasActiveContent: pillModel.count > 0 || svelteVisible || minimalVisible || rippleModel.count > 0

  Timer {
    id: surfaceIdleTimer
    interval: 3500
    repeat: false
    running: false
    onTriggered: overlay.surfaceWarm = false
  }

  onHasActiveContentChanged: {
    if (hasActiveContent) {
      surfaceIdleTimer.stop()
      surfaceWarm = true
    } else if (surfaceWarm && casting) {
      surfaceIdleTimer.restart()
    } else {
      surfaceIdleTimer.stop()
      surfaceWarm = false
    }
  }

  function isRealScreen(candidate) {
    return !!candidate && !!candidate.name && candidate.name !== "FALLBACK"
      && candidate.width > 0 && candidate.height > 0
  }

  readonly property var targetScreen: isRealScreen(modelData) ? modelData : null
  readonly property string targetScreenName: targetScreen ? String(targetScreen.name || "") : ""
  readonly property bool hasLiveScreen: targetScreen !== null
  readonly property bool isFocusedScreen: targetScreenName !== "" && focusedScreenName === targetScreenName
  readonly property var activeMonitor: targetScreen ? Hyprland.monitorFor(targetScreen) : null

  function remap() {
    if (remapping) return
    remapping = true
    Qt.callLater(function() {
      if (overlay) overlay.remapping = false
    })
  }

  readonly property bool isSvelte: visualizer === "svelte"
  readonly property bool isMinimal: visualizer === "minimal"
  readonly property bool isStackedDefault: !isSvelte && !isMinimal
  readonly property bool anchoredTop: corner === "top-left" || corner === "top-right"
  readonly property bool anchoredRight: corner === "bottom-right" || corner === "top-right"
  readonly property bool anchoredCenter: corner === "bottom-center"

  readonly property string barPosition: bar ? String(bar.position || "top") : "top"
  readonly property bool barVisible: bar ? !bar.barHidden : false
  readonly property int barSize: bar ? Number(bar.barSize || 0) : 0
  readonly property int edgeMargin: Commons.Style.space(22)
  readonly property int topClearance: edgeMargin + (barVisible && barPosition === "top" ? barSize : 0)
  readonly property int bottomClearance: edgeMargin + (barVisible && barPosition === "bottom" ? barSize : 0)
  readonly property int leftClearance: edgeMargin + (barVisible && barPosition === "left" ? barSize : 0)
  readonly property int rightClearance: edgeMargin + (barVisible && barPosition === "right" ? barSize : 0)

  // Proportional sans-serif font keeps symbol chords like ⌘␣ and ⌃⌥⇧⌘K balanced
  // stay balanced while Qt falls back cleanly to Nerd Font glyphs for pointer/touch icons.
  readonly property string fontFamily: {
    const preferred = "Adwaita Sans"
    const fams = Qt.fontFamilies()
    for (let i = 0; i < fams.length; i++) {
      if (fams[i] === preferred) return preferred
    }
    return bar && bar.fontFamily ? bar.fontFamily : Commons.Style.font.family
  }
  readonly property int bezelRadius: Math.max(Commons.Style.cornerRadius, Commons.Style.space(10))
  readonly property int badgeFontSize: Math.max(10, Math.round(overlay.fontSize * 0.52))
  readonly property int svelteModFontSize: Math.max(16, Math.round(overlay.fontSize * 0.82))

  readonly property color bezelBg: {
    if (bezelTheme === "dark") return Qt.rgba(0.10, 0.11, 0.13, 0.84)
    if (bezelTheme === "black") return Qt.rgba(0.0, 0.0, 0.0, 0.80)
    if (bezelTheme === "cyan") return Qt.rgba(0.11, 0.86, 0.92, 0.90)
    if (bezelTheme === "accent") return Commons.Util.alpha(Commons.Color.accent, 0.90)
    return Commons.Util.alpha(Commons.Color.background, 0.88)
  }
  readonly property color bezelFg: {
    if (textTheme === "white") return "#ffffff"
    if (textTheme === "accent") return Commons.Color.accent
    if (textTheme === "dark") return "#111318"
    if (bezelTheme === "dark" || bezelTheme === "black") return "#ffffff"
    if (bezelTheme === "cyan") return "#0b1016"
    if (bezelTheme === "accent") return Commons.Color.background
    return Commons.Color.foreground
  }
  readonly property color bezelChordFg: {
    if (textTheme === "auto" && bezelTheme === "theme") return Commons.Color.accent
    return bezelFg
  }
  readonly property color bezelBorder: {
    if (bezelTheme === "dark" || bezelTheme === "black") return Qt.rgba(1, 1, 1, 0.18)
    if (bezelTheme === "cyan") return Qt.rgba(0, 0, 0, 0.20)
    if (bezelTheme === "accent") return Commons.Util.alpha(Commons.Color.background, 0.25)
    return Commons.Util.alpha(Commons.Color.popups.border, 0.42)
  }
  readonly property color bezelChordBorder: {
    if (bezelTheme === "theme") return Commons.Util.alpha(Commons.Color.accent, 0.72)
    return bezelBorder
  }

  readonly property var latestPill: {
    const list = Array.isArray(pills) ? pills : []
    for (let i = list.length - 1; i >= 0; i--) {
      const p = list[i]
      if (!p) continue
      if (!p.screen || !targetScreenName || p.screen === targetScreenName) return p
    }
    return null
  }
  readonly property bool svelteVisible: isSvelte && (latestPill !== null || (isFocusedScreen && Array.isArray(activeMods) && activeMods.length > 0))
  readonly property var minimalActiveMods: {
    if (!minimalDisplayModifiers) return []
    const srcMods = (isFocusedScreen && Array.isArray(activeMods) && activeMods.length > 0)
      ? activeMods
      : (minimalHasPill && latestPill.preview === true && Array.isArray(latestPill.mods) ? latestPill.mods : [])
    const useSymbols = Model.normalizeSymbolStyle(symbolStyle) === "symbols"
    const out = []
    for (let i = 0; i < Model.MOD_ORDER.length; i++) {
      const m = Model.MOD_ORDER[i]
      if (srcMods.indexOf(m) !== -1) {
        out.push(useSymbols ? (Model.MOD_SYMBOLS[m] || m) : (Model.MOD_TEXT[m] || m))
      }
    }
    return out
  }
  readonly property bool minimalHasPill: isMinimal && latestPill !== null && latestPill.fading !== true
  readonly property bool minimalVisible: isMinimal && (minimalHasPill || minimalActiveMods.length > 0)
  readonly property var svelteModSlots: Model.svelteModifierSlots(symbolStyle)

  readonly property real monitorOriginX: activeMonitor ? Number(activeMonitor.x || 0) : 0
  readonly property real monitorOriginY: activeMonitor ? Number(activeMonitor.y || 0) : 0

  ListModel {
    id: pillModel
  }

  ListModel {
    id: rippleModel
  }

  function syncPillModel() {
    const src = (overlay.isStackedDefault && Array.isArray(overlay.pills)) ? overlay.pills : []
    // Newest-first so index 0 sits at the anchor edge and older bezels glide outward.
    const desired = []
    const wantedIds = {}
    for (let i = src.length - 1; i >= 0; i--) {
      const p = src[i]
      if (!p) continue
      if (p.screen && overlay.targetScreenName && p.screen !== overlay.targetScreenName) continue
      desired.push(p)
      wantedIds[p.id] = true
    }

    for (let j = pillModel.count - 1; j >= 0; j--) {
      const row = pillModel.get(j)
      if (!wantedIds[row.pillId]) pillModel.remove(j)
    }

    for (let k = 0; k < desired.length; k++) {
      const d = desired[k]
      let found = -1
      for (let m = k; m < pillModel.count; m++) {
        if (pillModel.get(m).pillId === d.id) {
          found = m
          break
        }
      }
      if (found === -1) {
        pillModel.insert(k, {
          pillId: Number(d.id),
          pillText: String(d.text || ""),
          pillCount: Number(d.count || 1),
          isChord: d.isChord === true,
          isMouse: d.isMouse === true,
          fading: d.fading === true
        })
      } else {
        if (found !== k) pillModel.move(found, k, 1)
        const existing = pillModel.get(k)
        const nextText = String(d.text || "")
        const nextCount = Number(d.count || 1)
        const nextChord = d.isChord === true
        const nextMouse = d.isMouse === true
        const nextFading = d.fading === true
        if (existing.pillText !== nextText) pillModel.setProperty(k, "pillText", nextText)
        if (existing.pillCount !== nextCount) pillModel.setProperty(k, "pillCount", nextCount)
        if (existing.isChord !== nextChord) pillModel.setProperty(k, "isChord", nextChord)
        if (existing.isMouse !== nextMouse) pillModel.setProperty(k, "isMouse", nextMouse)
        if (existing.fading !== nextFading) pillModel.setProperty(k, "fading", nextFading)
      }
    }
  }

  function syncRippleModel() {
    const src = Array.isArray(overlay.ripples) ? overlay.ripples : []
    const wanted = {}
    for (let i = 0; i < src.length; i++) {
      const r = src[i]
      if (!r) continue
      if (r.screen && overlay.targetScreenName && r.screen !== overlay.targetScreenName) continue
      wanted[r.id] = r
    }
    for (let j = rippleModel.count - 1; j >= 0; j--) {
      const row = rippleModel.get(j)
      if (!wanted[row.rippleId]) rippleModel.remove(j)
    }
    const present = {}
    for (let k = 0; k < rippleModel.count; k++) {
      present[rippleModel.get(k).rippleId] = true
    }
    for (let m = 0; m < src.length; m++) {
      const r = src[m]
      if (!r || present[r.id]) continue
      rippleModel.append({
        rippleId: Number(r.id),
        rx: Number(r.x || 0),
        ry: Number(r.y || 0),
        rbutton: String(r.button || "left")
      })
    }
  }

  onPillsChanged: syncPillModel()
  onRipplesChanged: syncRippleModel()
  onVisualizerChanged: syncPillModel()
  Component.onCompleted: {
    syncPillModel()
    syncRippleModel()
  }
  Component.onDestruction: {
    pillModel.clear()
    rippleModel.clear()
  }

  onCastingChanged: {
    if (casting) {
      closeRecoveryAttempted = false
    } else {
      surfaceIdleTimer.stop()
      surfaceWarm = false
    }
  }
  onTargetScreenChanged: {
    closeRecoveryAttempted = false
    syncPillModel()
    syncRippleModel()
  }
  onClosed: {
    if (hasLiveScreen && (hasActiveContent || surfaceWarm)
        && !remapping && !closeRecoveryAttempted) {
      closeRecoveryAttempted = true
      remap()
    }
  }
  Connections {
    target: Quickshell
    function onScreensChanged() {
      overlay.closeRecoveryAttempted = false
      if (!overlay.remapping && overlay.hasLiveScreen && overlay.visible && !overlay.backingWindowVisible) {
        overlay.remap()
      }
    }
  }

  screen: targetScreen
  visible: hasLiveScreen && !remapping && (hasActiveContent || surfaceWarm)
  anchors { top: true; left: true; bottom: true; right: true }
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  WlrLayershell.layer: WlrLayer.Overlay
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  WlrLayershell.namespace: "omarchy-omakeycastr"
  // Empty input mask: pointer clicks always pass straight through to windows below.
  mask: Region {}

  // Mouse pointer click rings (drawn incrementally so overlapping clicks never restart earlier ripples)
  Item {
    anchors.fill: parent

    Repeater {
      model: rippleModel

      delegate: Item {
        id: rippleItem
        required property int rippleId
        required property real rx
        required property real ry
        required property string rbutton

        property bool expanded: false
        Component.onCompleted: Qt.callLater(function() {
          if (rippleItem) rippleItem.expanded = true
        })

        readonly property real ringDiameter: Commons.Style.space(54)
        readonly property color ringColor: rippleItem.rbutton === "right"
          ? Commons.Color.urgent
          : (overlay.bezelTheme === "cyan" ? "#1cdbe9" : Commons.Color.accent)

        width: ringDiameter
        height: ringDiameter
        x: (rippleItem.rx - overlay.monitorOriginX) - width / 2
        y: (rippleItem.ry - overlay.monitorOriginY) - height / 2
        transformOrigin: Item.Center
        scale: rippleItem.expanded ? 1.0 : 0.34
        opacity: rippleItem.expanded ? 0.0 : 0.90

        Behavior on scale {
          NumberAnimation { duration: Commons.Style.duration(380); easing.type: Easing.OutCubic }
        }
        Behavior on opacity {
          NumberAnimation { duration: Commons.Style.duration(380); easing.type: Easing.OutCubic }
        }

        Rectangle {
          anchors.fill: parent
          radius: width / 2
          color: Commons.Util.alpha(rippleItem.ringColor, 0.14)
          border.width: Math.max(2, Commons.Style.space(2))
          border.color: rippleItem.ringColor
        }
      }
    }
  }

  Item {
    id: stage
    anchors.fill: parent
    anchors.topMargin: overlay.topClearance
    anchors.bottomMargin: overlay.bottomClearance
    anchors.leftMargin: overlay.leftClearance
    anchors.rightMargin: overlay.rightClearance
    LayoutMirroring.enabled: Commons.I18n.rightToLeft
    LayoutMirroring.childrenInherit: true

    // DEFAULT VISUALIZER: Incremental ListView for smooth rising/fading bezels (lazy-loaded)
    Loader {
      id: defaultLoader
      anchors.fill: parent
      active: overlay.isStackedDefault
      sourceComponent: defaultVisualizerComponent
    }

    // SVELTE VISUALIZER: Single bezel with live lit 4-quarter modifier footer (lazy-loaded)
    Loader {
      id: svelteLoader
      anchors.fill: parent
      active: overlay.isSvelte
      sourceComponent: svelteVisualizerComponent
    }

    // MINIMAL VISUALIZER: KeyCastr MinimalVisualizer slot-based HUD (lazy-loaded)
    Loader {
      id: minimalLoader
      anchors.fill: parent
      active: overlay.isMinimal
      sourceComponent: minimalVisualizerComponent
    }
  }

  Component {
    id: defaultVisualizerComponent

    ListView {
      id: stackList
      anchors.fill: parent
      interactive: false
      clip: false
      spacing: Commons.Style.space(8)
      verticalLayoutDirection: overlay.anchoredTop ? ListView.TopToBottom : ListView.BottomToTop
      model: pillModel

      add: Transition {
        NumberAnimation {
          property: "opacity"
          from: 0.0
          to: 1.0
          duration: Commons.Style.duration(120)
          easing.type: Easing.OutCubic
        }
      }

      displaced: Transition {
        NumberAnimation {
          properties: "y"
          duration: Commons.Style.duration(180)
          easing.type: Easing.OutCubic
        }
      }

      delegate: Item {
        id: pillSlot
        required property int pillId
        required property string pillText
        required property int pillCount
        required property bool isChord
        required property bool isMouse
        required property bool fading

        width: stackList.width
        height: pillSurface.implicitHeight

        // Linear opacity fade matching KeyCastr KCBezelAnimation avoids abrupt brightness drops.
        Rectangle {
          id: pillSurface
          radius: overlay.bezelRadius
          color: overlay.bezelBg
          border.width: Math.max(1, Commons.Style.space(1))
          border.color: pillSlot.isChord ? overlay.bezelChordBorder : overlay.bezelBorder
          implicitWidth: pillRow.implicitWidth + Commons.Style.space(22)
          implicitHeight: pillRow.implicitHeight + Commons.Style.space(14)
          width: implicitWidth
          height: implicitHeight
          x: overlay.anchoredRight
            ? Math.max(0, pillSlot.width - width)
            : (overlay.anchoredCenter ? Math.max(0, (pillSlot.width - width) / 2) : 0)

          opacity: pillSlot.fading ? 0.0 : 1.0
          Behavior on opacity {
            NumberAnimation {
              duration: Commons.Style.duration(Math.max(40, overlay.fadeMs))
              easing.type: Easing.Linear
            }
          }

          Row {
            id: pillRow
            anchors.centerIn: parent
            spacing: Commons.Style.space(8)

            Text {
              id: keyText
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: pillSlot.pillText
              color: pillSlot.isChord ? overlay.bezelChordFg : overlay.bezelFg
              font.family: overlay.fontFamily
              font.pixelSize: overlay.fontSize
              font.bold: !!(pillSlot.isChord || pillSlot.isMouse)
            }

            Rectangle {
              visible: pillSlot.pillCount > 1
              anchors.verticalCenter: parent.verticalCenter
              radius: Math.max(Commons.Style.cornerRadius, Commons.Style.space(6))
              color: Commons.Util.alpha(pillSlot.isChord ? overlay.bezelChordFg : overlay.bezelFg, 0.18)
              implicitWidth: countText.implicitWidth + Commons.Style.space(10)
              implicitHeight: countText.implicitHeight + Commons.Style.space(4)

              Text {
                id: countText
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: "×" + Commons.I18n.formatNumber(pillSlot.pillCount)
                color: pillSlot.isChord ? overlay.bezelChordFg : overlay.bezelFg
                font.family: overlay.fontFamily
                font.pixelSize: overlay.badgeFontSize
                font.bold: true
              }
            }
          }
        }
      }
    }
  }

  Component {
    id: svelteVisualizerComponent

    Item {
      Rectangle {
        id: svelteBox
      visible: opacity > 0
      radius: overlay.bezelRadius
      color: overlay.bezelBg
      border.width: Math.max(1, Commons.Style.space(1))
      border.color: overlay.bezelBorder

      readonly property int minBoxWidth: overlay.symbolStyle === "text"
        ? Math.max(Commons.Style.space(264), (overlay.svelteModFontSize + Commons.Style.space(38)) * 4)
        : Math.max(Commons.Style.space(220), (overlay.svelteModFontSize + Commons.Style.space(32)) * 4)
      implicitWidth: Math.max(minBoxWidth, svelteMainRow.implicitWidth + Commons.Style.space(32))
      implicitHeight: svelteContentCol.implicitHeight
      width: implicitWidth
      height: implicitHeight

      x: overlay.anchoredRight
        ? Math.max(0, stage.width - width)
        : (overlay.anchoredCenter ? Math.max(0, (stage.width - width) / 2) : 0)
      y: overlay.anchoredTop ? 0 : Math.max(0, stage.height - height)

      readonly property bool heldModsActive: overlay.isFocusedScreen && Array.isArray(overlay.activeMods) && overlay.activeMods.length > 0
      readonly property bool latestFading: overlay.latestPill ? overlay.latestPill.fading === true : false
      readonly property bool cardOpaque: heldModsActive || (overlay.latestPill !== null && !latestFading)

      opacity: overlay.svelteVisible ? (cardOpaque ? 1.0 : 0.0) : 0.0

      Behavior on opacity {
        NumberAnimation {
          duration: svelteBox.cardOpaque
            ? Commons.Style.duration(110)
            : Commons.Style.duration(Math.max(40, overlay.fadeMs))
          easing.type: svelteBox.cardOpaque ? Easing.OutCubic : Easing.Linear
        }
      }

      Column {
        id: svelteContentCol
        width: parent.width

        Item {
          width: parent.width
          height: Math.max(Commons.Style.space(52), Math.round(overlay.fontSize * 2.25))

          Row {
            id: svelteMainRow
            anchors.centerIn: parent
            spacing: Commons.Style.space(8)
            opacity: overlay.latestPill && overlay.latestPill.fading !== true ? 1.0 : (overlay.latestPill ? 0.35 : 0.0)

            Behavior on opacity {
              NumberAnimation { duration: Commons.Style.duration(110); easing.type: Easing.OutCubic }
            }

            Text {
              textFormat: Text.PlainText
              anchors.verticalCenter: parent.verticalCenter
              text: overlay.latestPill ? String(overlay.latestPill.text || "") : ""
              color: overlay.latestPill && overlay.latestPill.isChord
                ? overlay.bezelChordFg : overlay.bezelFg
              font.family: overlay.fontFamily
              font.pixelSize: Math.round(overlay.fontSize * 1.55)
              font.bold: true
            }

            Rectangle {
              visible: !!(overlay.latestPill && Number(overlay.latestPill.count || 1) > 1)
              anchors.verticalCenter: parent.verticalCenter
              radius: Math.max(Commons.Style.cornerRadius, Commons.Style.space(6))
              color: Commons.Util.alpha(overlay.latestPill && overlay.latestPill.isChord ? overlay.bezelChordFg : overlay.bezelFg, 0.18)
              implicitWidth: svelteCountText.implicitWidth + Commons.Style.space(10)
              implicitHeight: svelteCountText.implicitHeight + Commons.Style.space(4)

              Text {
                id: svelteCountText
                textFormat: Text.PlainText
                anchors.centerIn: parent
                text: "×" + Commons.I18n.formatNumber(overlay.latestPill ? Number(overlay.latestPill.count || 1) : 1)
                color: overlay.latestPill && overlay.latestPill.isChord ? overlay.bezelChordFg : overlay.bezelFg
                font.family: overlay.fontFamily
                font.pixelSize: overlay.badgeFontSize
                font.bold: true
              }
            }
          }
        }

        Rectangle {
          width: parent.width
          height: 1
          color: Commons.Util.alpha(overlay.bezelFg, 0.22)
        }

        Row {
          id: svelteModsRow
          width: parent.width
          height: Math.max(Commons.Style.space(32), overlay.svelteModFontSize + Commons.Style.space(14))

          Repeater {
            model: overlay.svelteModSlots

            delegate: Item {
              id: svelteSlotItem
              required property var modelData
              required property int index
              readonly property bool isHeld: overlay.isFocusedScreen
                && Array.isArray(overlay.activeMods)
                && overlay.activeMods.indexOf(modelData.id) !== -1
              readonly property bool isCtrlSymbol: overlay.symbolStyle === "symbols" && modelData.id === "ctrl"

              width: Math.floor(svelteModsRow.width / 4)
              height: svelteModsRow.height

              Rectangle {
                visible: svelteSlotItem.index > 0
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                width: 1
                color: Commons.Util.alpha(overlay.bezelFg, 0.18)
              }

              Text {
                textFormat: Text.PlainText
                anchors.centerIn: parent
                anchors.verticalCenterOffset: svelteSlotItem.isCtrlSymbol ? Math.round(overlay.svelteModFontSize * 0.16) : 0
                text: svelteSlotItem.modelData.label
                color: svelteSlotItem.isHeld ? overlay.bezelChordFg : overlay.bezelFg
                opacity: svelteSlotItem.isHeld ? 1.0 : 0.42
                font.family: overlay.fontFamily
                font.pixelSize: overlay.symbolStyle === "text"
                  ? Math.max(12, Math.round(overlay.svelteModFontSize * 0.72))
                  : (svelteSlotItem.isCtrlSymbol ? Math.round(overlay.svelteModFontSize * 1.18) : overlay.svelteModFontSize)
                font.bold: true

                Behavior on opacity {
                  NumberAnimation { duration: Commons.Style.duration(80); easing.type: Easing.OutCubic }
                }
              }
            }
          }
        }
      }
      }
    }
  }

  Component {
    id: minimalVisualizerComponent

    Item {
      Rectangle {
        id: minimalBox
      visible: opacity > 0
      radius: overlay.minimalBorderRadius
      color: overlay.bezelBg
      border.width: Math.max(1, Commons.Style.space(1))
      border.color: overlay.bezelBorder

      readonly property color activeFg: overlay.minimalHasPill && overlay.latestPill && overlay.latestPill.isChord
        ? overlay.bezelChordFg : overlay.bezelFg

      implicitWidth: minimalSlotsRow.implicitWidth
      implicitHeight: overlay.minimalBezelSize
      width: implicitWidth
      height: implicitHeight

      x: overlay.minimalAnchorRight
        ? Math.max(0, stage.width - width)
        : (overlay.anchoredCenter ? Math.max(0, (stage.width - width) / 2) : 0)
      y: overlay.anchoredTop ? 0 : Math.max(0, stage.height - height)

      opacity: overlay.minimalVisible ? 1.0 : 0.0
      Behavior on opacity {
        NumberAnimation { duration: Commons.Style.duration(90); easing.type: Easing.Linear }
      }

      Row {
        id: minimalSlotsRow
        height: parent.height

        Repeater {
          model: overlay.minimalActiveMods
          delegate: Item {
            id: minModSlot
            required property string modelData
            readonly property bool isCtrlSymbol: overlay.symbolStyle === "symbols" && modelData === "⌃"
            width: Math.max(overlay.minimalBezelSize, Math.ceil(minModText.implicitWidth + overlay.minimalBezelSize * 0.30))
            height: overlay.minimalBezelSize

            Text {
              id: minModText
              textFormat: Text.PlainText
              anchors.centerIn: parent
              anchors.verticalCenterOffset: minModSlot.isCtrlSymbol ? Math.round(overlay.minimalFontSize * 0.14) : 0
              text: minModSlot.modelData
              color: minimalBox.activeFg
              font.family: overlay.fontFamily
              font.pixelSize: overlay.symbolStyle === "text"
                ? Math.max(16, Math.round(overlay.minimalFontSize * 0.52))
                : (minModSlot.isCtrlSymbol ? Math.round(overlay.minimalFontSize * 1.16) : overlay.minimalFontSize)
              font.bold: true
            }
          }
        }

        Item {
          visible: overlay.minimalHasPill
          width: visible
            ? Math.max(overlay.minimalBezelSize, Math.ceil(minimalKeyText.implicitWidth + overlay.minimalBezelSize * 0.36))
            : 0
          height: overlay.minimalBezelSize

          Text {
            id: minimalKeyText
            textFormat: Text.PlainText
            anchors.centerIn: parent
            text: overlay.latestPill ? String(overlay.latestPill.text || "") : ""
            color: minimalBox.activeFg
            font.family: overlay.fontFamily
            font.pixelSize: overlay.symbolStyle === "text" && text.length > 2
              ? Math.max(18, Math.round(overlay.minimalFontSize * 0.56))
              : overlay.minimalFontSize
            font.bold: true
          }
        }
      }
      }
    }
  }
}
