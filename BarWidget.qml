pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Wayland
import qs.Commons as Commons
import qs.Ui
import "Model.js" as Model

BarWidget {
  id: root
  moduleName: "io.github.quitefoundry.omakeycastr"

  property bool casting: false
  property bool popupOpen: false
  property var pills: []
  property var ripples: []
  property var activeMods: []
  property int nextPillId: 1
  property int nextRippleId: 1
  property bool authRequired: false
  property bool authCancelled: false
  property bool helperMissing: false
  property bool helperInstalled: false
  property bool directEvdevAvailable: false
  property bool luaBusSupported: true
  property bool luaSubRegistered: false
  property bool helperOptInActive: false
  property bool userInitiatedCasting: false
  property bool sessionAllowPkexec: false
  property bool sessionStartPaused: false
  property string readerMode: ""
  property string pendingLua: ""
  property string luaOwnerToken: ""
  readonly property int luaLeaseSeconds: 8
  property string lastLuaSig: ""
  property real lastLuaStamp: -1
  property real lastLuaAt: 0
  property string statusError: ""
  property int deviceCount: 0
  property string activeLayout: "us"
  property bool copiedIpc: false
  property int testCycleIndex: 0
  property string activeTab: "display"

  property string visualizer: Model.normalizeVisualizer(setting("visualizer", "default"))
  property string mouseMode: Model.normalizeMouseMode(setting("mouseMode", "none"))
  property string displayMode: Model.normalizeDisplayMode(setting("displayMode", "command"))
  property bool applyModifiers: setting("applyModifiers", true) !== false
  property bool svelteDisplayAll: setting("svelteDisplayAll", false) === true
  property bool minimalDisplayModifiers: setting("minimalDisplayModifiers", true) !== false
  property bool minimalDisplaySpecial: setting("minimalDisplaySpecial", true) !== false
  property bool minimalDisplayAll: setting("minimalDisplayAll", false) === true
  property bool minimalAnchorRight: setting("minimalAnchorRight", false) === true
  property int minimalBezelSize: Math.round(Model.clamp(setting("minimalBezelSize", 80), 48, 160, 80))
  property int minimalFontSize: Math.round(Model.clamp(setting("minimalFontSize", 58), 20, Math.floor(0.85 * minimalBezelSize), 58))
  property int minimalBorderRadius: Math.round(Model.clamp(setting("minimalBorderRadius", 10), 0, 32, 10))
  property string symbolStyle: Model.normalizeSymbolStyle(setting("symbolStyle", "symbols"))
  property string bezelTheme: Model.normalizeBezelTheme(setting("bezelTheme", "theme"))
  property string textTheme: Model.normalizeTextTheme(setting("textTheme", "auto"))
  property string corner: Model.normalizeCorner(setting("corner", "bottom-left"))
  property int fontSize: Math.round(Model.clamp(setting("fontSize", 22), 12, 48, 22))
  property int lineBreakDelayMs: Math.round(Model.clamp(setting("lineBreakDelayMs", 500), 100, 1500, 500))
  property int lingerMs: Math.round(Model.clamp(setting("lingerMs", 2000), 200, 5000, 2000))
  property int fadeMs: Math.round(Model.clamp(setting("fadeMs", 200), 0, 1000, 200))
  property int maxRows: Math.round(Model.clamp(setting("maxRows", 5), 1, 8, 5))
  property bool autoPauseSensitive: setting("autoPauseSensitive", true) !== false
  property bool browserCommandOnly: setting("browserCommandOnly", true) !== false
  property bool terminalAuthPaused: false
  property bool applyingSync: false
  property bool primarySettled: false
  readonly property bool opened: popupOpen

  readonly property var peerWidgets: root.bar && typeof root.bar.moduleWidgets === "function"
    ? root.bar.moduleWidgets(root.moduleName) : []
  readonly property bool isPrimaryHost: !!root.bar && (peerWidgets.length === 0 || peerWidgets[0] === root)
  readonly property string focusedScreenName: Hyprland.focusedMonitor ? String(Hyprland.focusedMonitor.name || "") : ""

  readonly property var activeToplevel: ToplevelManager.activeToplevel
  readonly property string activeAppId: activeToplevel ? String(activeToplevel.appId || "") : ""
  readonly property string activeTitle: activeToplevel ? String(activeToplevel.title || "") : ""
  readonly property bool sessionStateKnown: !!root.bar && typeof root.bar.sessionLocked === "boolean"
  readonly property bool sessionLocked: !sessionStateKnown || root.bar.sessionLocked === true
  readonly property bool focusKnown: !!activeToplevel && activeAppId.trim().length > 0
  readonly property bool sensitiveFocused: root.autoPauseSensitive && (Model.isSensitiveWindow(activeAppId, activeTitle) || root.terminalAuthPaused)
  readonly property bool browserFocused: Model.isBrowserWindow(activeAppId)
  readonly property bool browserPrivacyActive: root.browserCommandOnly && root.browserFocused
  readonly property bool effectivePaused: root.sessionLocked || !root.focusKnown || root.sensitiveFocused

  readonly property string readerPath: decodeURIComponent(
    String(Qt.resolvedUrl("keycastr-reader.py")).replace(/^file:\/\//, ""))
  readonly property string helperSourcePath: decodeURIComponent(
    String(Qt.resolvedUrl("keycastr-evdev-helper.py")).replace(/^file:\/\//, ""))
  readonly property string helperInstallCommand: "sudo install -D -o root -g root -m 0755 \"" + helperSourcePath + "\" /usr/lib/omakeycastr/keycastr-evdev-helper.py"
  readonly property string stateDirPath: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/omarchy"
  readonly property string stateFilePath: stateDirPath + "/omakeycastr.json"
  readonly property string ipcToggleCommand: "omarchy-shell io.github.quitefoundry.omakeycastr toggle"
  readonly property bool readerWantMouse: root.mouseMode !== "none"
  readonly property bool readerWantCursor: root.mouseMode === "pointer" || root.mouseMode === "both"
  readonly property bool wantsPrintableKeys: (root.visualizer === "default" && root.displayMode === "all")
    || (root.visualizer === "svelte" && root.svelteDisplayAll)
    || (root.visualizer === "minimal" && root.minimalDisplayAll)
  readonly property bool wantsPrivateEvdev: root.readerWantMouse || root.wantsPrintableKeys
  readonly property bool useEvdevBackend: (root.wantsPrivateEvdev && (root.directEvdevAvailable || (root.helperInstalled && root.helperOptInActive)))
    || (!root.luaBusSupported && (root.directEvdevAvailable || (root.helperInstalled && root.helperOptInActive)))
  readonly property bool useHyprlandBus: root.luaBusSupported && !root.useEvdevBackend
  readonly property bool wantLuaSub: root.primarySettled && root.casting && !root.effectivePaused && root.useHyprlandBus && !root.authCancelled
  readonly property bool mouseNeedsOptionalHelper: root.wantsPrivateEvdev && root.useHyprlandBus && !root.directEvdevAvailable
  // Strict in-compositor filter + owner-leased lifetime:
  // - Never broadcasts bare typing, Shift+char, Right Alt (AltGr/ISO_Level3_Shift),
  //   text-producing lv3/lv5/compose modifier remaps, Ctrl+Alt on non-US/intl/lv3
  //   layouts, empty focus, or sensitive-window input to Hyprland's shared socket2.
  // - Binds the subscription to an owner token + wall-clock lease (OMAKEYCASTR_EXP)
  //   renewed by QML and enforced both on every keypress and via an hl.timer oneshot
  //   watchdog so a shell crash or host handoff expires the listener automatically.
  readonly property string luaEventName: "omakeycastr"
  function buildLuaRegisterExpr(ownerToken) {
    const tok = String(ownerToken || "").replace(/[^A-Za-z0-9_-]/g, "")
    const ttl = root.luaLeaseSeconds
    const ttlMs = ttl * 1000
    return (
      'if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end '
      + 'OMAKEYCASTR_OWNER = "' + tok + '" '
      + 'OMAKEYCASTR_EXP = os.time() + ' + ttl + ' '
      + 'local TOK = "' + tok + '" '
      + 'local opt = tostring(hl.get_config("input:kb_options") or ""):lower() '
      + 'local lay = tostring(hl.get_config("input:kb_layout") or ""):lower() '
      + 'local var = tostring(hl.get_config("input:kb_variant") or ""):lower() '
      + 'local lalt_txt = opt:find("lv3:lalt",1,true) or opt:find("lv5:lalt",1,true) or opt:find("lv3:alt_switch",1,true) or opt:find("lv5:alt_switch",1,true) or opt:find("compose:lalt",1,true) '
      + 'local lctl_txt = opt:find("lv3:lctrl",1,true) or opt:find("lv5:lctrl",1,true) or opt:find("lv3:ctrl",1,true) or opt:find("lv5:ctrl",1,true) or opt:find("compose:lctrl",1,true) '
      + 'local rctl_txt = opt:find("lv3:rctrl",1,true) or opt:find("lv5:rctrl",1,true) or opt:find("lv3:ctrl",1,true) or opt:find("lv5:ctrl",1,true) or opt:find("compose:rctrl",1,true) '
      + 'local lwin_txt = opt:find("lv3:lwin",1,true) or opt:find("lv5:lwin",1,true) or opt:find("lv3:win",1,true) or opt:find("lv5:win",1,true) or opt:find("compose:lwin",1,true) '
      + 'local rwin_txt = opt:find("lv3:rwin",1,true) or opt:find("lv5:rwin",1,true) or opt:find("lv3:win",1,true) or opt:find("lv5:win",1,true) or opt:find("compose:rwin",1,true) '
      + 'local intl_risk = (lay ~= "" and lay ~= "us") or var:find("intl",1,true) or var:find("altgr",1,true) or var:find("dead",1,true) or opt:find("lv3:",1,true) or opt:find("lv5:",1,true) '
      + 'local CM = {} '
      + 'if not lctl_txt then CM[29] = 1 end '
      + 'if not rctl_txt then CM[97] = 1 end '
      + 'if not lalt_txt then CM[56] = 1 end '
      + 'if not lwin_txt then CM[125] = 1 end '
      + 'if not rwin_txt then CM[126] = 1 end '
      // Right Alt (evdev 100 / xkb 108) is unconditionally excluded from CM and suppresses emission when held.
      + 'local M = {[29]=hl.is_key_down(37),[97]=hl.is_key_down(105),[56]=hl.is_key_down(64),[100]=hl.is_key_down(108),'
      + '[125]=hl.is_key_down(133),[126]=hl.is_key_down(134),[42]=hl.is_key_down(50),[54]=hl.is_key_down(62)} '
      + 'local SE = false local CE = {} '
      + 'local SH = {[42]=1,[54]=1} '
      + 'local AL = {[1]=1,[59]=1,[60]=1,[61]=1,[62]=1,[63]=1,[64]=1,[65]=1,[66]=1,[67]=1,[68]=1,[87]=1,[88]=1,'
      + '[99]=1,[113]=1,[114]=1,[115]=1,[163]=1,[164]=1,[165]=1,[166]=1,[183]=1,[184]=1,[185]=1,[186]=1,[187]=1,'
      + '[188]=1,[189]=1,[190]=1,[191]=1,[192]=1,[193]=1,[194]=1,[212]=1,[224]=1,[225]=1,[227]=1,[228]=1,[229]=1,'
      + '[230]=1,[237]=1,[238]=1,[247]=1,[248]=1,[464]=1,[465]=1,[530]=1,[531]=1,[532]=1} '
      + 'local SP = {"polkit","pinentry","1password","bitwarden","keepass","enpass","dashlane","proton-pass","proton pass",'
      + '"keyring","kwallet","askpass","gpg-agent","incognito","inprivate","private browsing","sign in","log in",'
      + '"password","passphrase","passkey","two-factor","two factor","authentication required","unlock vault","verification code"} '
      + 'local function drop_sub() if OMAKEYCASTR_OWNER == TOK then if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = nil end end '
      + 'local function alive() if OMAKEYCASTR_OWNER ~= TOK or os.time() >= (OMAKEYCASTR_EXP or 0) then drop_sub() return false end return true end '
      + 'local function ws() '
      + 'local w = hl.get_active_window() '
      + 'if not w then return false end '
      + 'local c = tostring(w.class or ""):lower() '
      + 'if c == "" then return false end '
      + 'local s = c .. " " .. tostring(w.title or ""):lower() '
      + 'for i = 1, #SP do if string.find(s, SP[i], 1, true) then return false end end '
      + 'return true end '
      + 'local function em(kc, st, t) hl.dispatch(hl.dsp.event("omakeycastr," .. kc .. "," .. st .. "," .. t)) end '
      + 'local function ctl() return (CM[29] and M[29]) or (CM[97] and M[97]) end '
      + 'local function lalt() return (CM[56] and M[56]) end '
      + 'local function sup() return (CM[125] and M[125]) or (CM[126] and M[126]) end '
      + 'local function ch() if M[100] then return false end if sup() then return true end if intl_risk and ctl() and lalt() then return false end return ctl() or lalt() end '
      + 'local function arm() if type(hl.timer) ~= "function" then return end '
      + 'OMAKEYCASTR_TMR = hl.timer(function() '
      + 'OMAKEYCASTR_TMR = nil '
      + 'if OMAKEYCASTR_OWNER ~= TOK then return end '
      + 'if os.time() >= (OMAKEYCASTR_EXP or 0) then drop_sub() else arm() end '
      + 'end, { timeout = ' + ttlMs + ', type = "oneshot" }) end '
      + 'OMAKEYCASTR_SUB = hl.on("input.keyboard.key", function(kc, t, st) '
      + 'if not alive() then return end '
      + 'local ec = kc - 8 if ec < 0 or ec >= 768 then return end '
      + 'if st ~= 0 and st ~= 1 and st ~= 2 then return end '
      + 'if ec == 100 then M[100] = (st ~= 0) return end '
      + 'if CM[ec] then '
      + 'local was = ch() M[ec] = (st ~= 0) '
      + 'if not ws() or (M[100] and not (st == 0 and CE[ec])) then '
      + 'if st == 0 and CE[ec] then em(kc, 0, t) CE[ec] = nil end '
      + 'if st == 0 and SE and not ch() then em(50, 0, t) SE = false end '
      + 'return end '
      + 'if st == 1 and not was and ch() and (M[42] or M[54]) and not SE then em(50, 1, t) SE = true end '
      + 'if st == 1 and not ch() then return end '
      + 'CE[ec] = (st ~= 0) or nil em(kc, st, t) '
      + 'if st == 0 and SE and not ch() then em(50, 0, t) SE = false end '
      + 'return end '
      + 'if SH[ec] then '
      + 'M[ec] = (st ~= 0) '
      + 'if st == 0 and SE and not (M[42] or M[54]) then em(50, 0, t) SE = false '
      + 'elseif st == 1 and ch() and ws() and not SE then em(50, 1, t) SE = true end '
      + 'return end '
      + 'if not ch() and not AL[ec] then return end '
      + 'if M[100] then return end '
      + 'if not ws() then return end '
      + 'em(kc, st, t) end) '
      + 'arm()'
    )
  }
  function buildLuaRenewExpr(ownerToken) {
    const tok = String(ownerToken || "").replace(/[^A-Za-z0-9_-]/g, "")
    return 'if OMAKEYCASTR_OWNER == "' + tok + '" and OMAKEYCASTR_SUB then OMAKEYCASTR_EXP = os.time() + ' + root.luaLeaseSeconds + ' end'
  }
  function buildLuaUnregisterExpr(ownerToken, forceAll) {
    if (forceAll) {
      return 'if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = nil'
    }
    const tok = String(ownerToken || "").replace(/[^A-Za-z0-9_-]/g, "")
    return 'if OMAKEYCASTR_OWNER == "' + tok + '" then if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = nil end'
  }
  readonly property bool wantReader: root.primarySettled && root.casting && !root.sessionLocked && !root.authCancelled && (root.useHyprlandBus || !root.helperMissing)
  readonly property bool shouldRunReader: wantReader && !root.readerCommandRestarting && !root.readerRetryCooldown
  readonly property var readerCommand: {
    if (root.useHyprlandBus) {
      const busCmd = ["python3", root.readerPath, "--hyprland-bus"]
      if (root.sessionStartPaused) busCmd.push("--start-paused")
      return busCmd
    }
    const cmd = ["python3", root.readerPath, "--control-stdin"]
    if (root.sessionAllowPkexec) cmd.push("--allow-pkexec")
    if (root.sessionStartPaused) cmd.push("--start-paused")
    if (!readerWantMouse) cmd.push("--no-mouse")
    else if (!readerWantCursor) cmd.push("--no-cursor")
    return cmd
  }
  property bool readerCommandRestarting: false
  property bool readerRetryCooldown: false
  property int readerRestartAttempts: 0

  readonly property color panelTextColor: Commons.Color.popups.text
  readonly property color panelMutedColor: Qt.darker(panelTextColor, 1.45)
  readonly property color panelAccentColor: Commons.Color.accent
  readonly property color panelUrgentColor: Commons.Color.urgent
  readonly property string panelFontFamily: root.bar && root.bar.fontFamily ? root.bar.fontFamily : Commons.Style.font.family

  Commons.Translations {
    id: strings
    directory: Qt.resolvedUrl("i18n")
  }

  function close() {
    popupOpen = false
  }

  function open() {
    popupOpen = true
  }

  function togglePopup() {
    popupOpen = !popupOpen
  }

  function currentConfig() {
    return {
      visualizer: root.visualizer,
      mouseMode: root.mouseMode,
      displayMode: root.displayMode,
      applyModifiers: root.applyModifiers,
      svelteDisplayAll: root.svelteDisplayAll,
      minimalDisplayModifiers: root.minimalDisplayModifiers,
      minimalDisplaySpecial: root.minimalDisplaySpecial,
      minimalDisplayAll: root.minimalDisplayAll,
      minimalAnchorRight: root.minimalAnchorRight,
      minimalBezelSize: root.minimalBezelSize,
      minimalFontSize: root.minimalFontSize,
      minimalBorderRadius: root.minimalBorderRadius,
      symbolStyle: root.symbolStyle,
      bezelTheme: root.bezelTheme,
      textTheme: root.textTheme,
      corner: root.corner,
      fontSize: root.fontSize,
      lineBreakDelayMs: root.lineBreakDelayMs,
      lingerMs: root.lingerMs,
      fadeMs: root.fadeMs,
      maxRows: root.maxRows,
      autoPauseSensitive: root.autoPauseSensitive,
      browserCommandOnly: root.browserCommandOnly
    }
  }

  function saveState() {
    if (root.applyingSync) return
    const payload = currentConfig()
    payload.casting = root.casting
    stateFile.setText(JSON.stringify(payload, null, 2) + "\n")
    const peers = root.peerWidgets
    for (let i = 0; i < peers.length; i++) {
      const peer = peers[i]
      if (peer && peer !== root && typeof peer.applyStateObject === "function") {
        peer.applyStateObject(payload)
      }
    }
  }

  function applyNormalizedConfig(norm) {
    root.visualizer = norm.visualizer
    root.mouseMode = norm.mouseMode
    root.displayMode = norm.displayMode
    root.applyModifiers = norm.applyModifiers
    root.svelteDisplayAll = norm.svelteDisplayAll
    root.minimalDisplayModifiers = norm.minimalDisplayModifiers
    root.minimalDisplaySpecial = norm.minimalDisplaySpecial
    root.minimalDisplayAll = norm.minimalDisplayAll
    root.minimalAnchorRight = norm.minimalAnchorRight
    root.minimalBezelSize = norm.minimalBezelSize
    root.minimalFontSize = norm.minimalFontSize
    root.minimalBorderRadius = norm.minimalBorderRadius
    root.symbolStyle = norm.symbolStyle
    root.bezelTheme = norm.bezelTheme
    root.textTheme = norm.textTheme
    root.corner = norm.corner
    root.fontSize = norm.fontSize
    root.lineBreakDelayMs = norm.lineBreakDelayMs
    root.lingerMs = norm.lingerMs
    root.fadeMs = norm.fadeMs
    root.maxRows = norm.maxRows
    root.autoPauseSensitive = norm.autoPauseSensitive
    root.browserCommandOnly = norm.browserCommandOnly
  }

  function applyStateObject(obj) {
    if (!obj || typeof obj !== "object") return
    root.applyingSync = true
    try {
      const norm = Model.normalizeConfig(obj)
      applyNormalizedConfig(norm)
      if (obj.casting !== undefined) root.casting = obj.casting === true
    } finally {
      root.applyingSync = false
    }
  }

  function applyStateText(rawText) {
    const text = String(rawText || "").trim()
    if (!text) return
    try {
      const parsed = JSON.parse(text)
      applyStateObject(parsed)
    } catch (e) {}
  }

  function resetDefaults() {
    applyNormalizedConfig(Model.normalizeConfig({}))
    saveState()
  }

  function setMinimalFontSize(v) {
    const nextFont = Math.round(Model.clamp(v, 20, 136, 58))
    const neededBezel = Math.ceil(nextFont / 0.85)
    if (neededBezel > root.minimalBezelSize) {
      root.minimalBezelSize = Math.min(160, neededBezel)
    }
    root.minimalFontSize = Math.min(nextFont, Math.floor(0.85 * root.minimalBezelSize))
  }

  function setMinimalBezelSize(v) {
    const nextBezel = Math.round(Model.clamp(v, 48, 160, 80))
    root.minimalBezelSize = nextBezel
    const maxFont = Math.floor(0.85 * nextBezel)
    if (root.minimalFontSize > maxFont) root.minimalFontSize = maxFont
  }

  function newLuaOwnerToken() {
    return Date.now().toString(36) + "_" + Math.floor(Math.random() * 1e9).toString(36)
  }

  function applyLua(luaExpr) {
    if (!root.isPrimaryHost) return
    if (hyprReplProc.running) {
      root.pendingLua = luaExpr
      return
    }
    hyprReplProc.exitSeen = false
    hyprReplProc.command = ["hyprctl", "repl", luaExpr]
    hyprReplProc.running = true
  }

  function syncLuaSub() {
    if (!root.isPrimaryHost) return
    if (root.wantLuaSub) {
      const tok = newLuaOwnerToken()
      root.luaOwnerToken = tok
      root.luaSubRegistered = true
      applyLua(buildLuaRegisterExpr(tok))
    } else if (root.luaSubRegistered || root.pendingLua !== "") {
      const oldTok = root.luaOwnerToken
      root.luaSubRegistered = false
      root.luaOwnerToken = ""
      applyLua(buildLuaUnregisterExpr(oldTok, true))
    }
  }

  function parseLuaKeyEvent(data) {
    const parts = String(data == null ? "" : data).split(",")
    if (parts.length !== 4 || parts[0] !== root.luaEventName) return null
    const kc = Number(parts[1])
    if (!isFinite(kc) || Math.floor(kc) !== kc || kc <= 8 || kc >= 0x300 + 8) return null
    const state = Number(parts[2])
    if (state !== 0 && state !== 1 && state !== 2) return null
    const code = kc - 8
    const timeMs = Number(parts[3])
    const stamp = isFinite(timeMs) && timeMs >= 0 ? timeMs : 0
    const sig = code + ":" + state
    const now = Date.now()
    const dup = sig === root.lastLuaSig && ((stamp > 0 && stamp === root.lastLuaStamp) || (now - root.lastLuaAt) < 25)
    root.lastLuaSig = sig
    root.lastLuaStamp = stamp
    root.lastLuaAt = now
    if (dup) return null
    return { code: code, state: state }
  }

  function sendReaderControl(cmd) {
    if (!readerProc.running) return
    try {
      readerProc.write(String(cmd) + "\n")
    } catch (e) {}
  }

  function setCasting(enabled) {
    const want = enabled === true
    if (want) {
      root.authCancelled = false
      root.helperMissing = false
      root.userInitiatedCasting = true
      if (root.wantsPrivateEvdev && root.helperInstalled && !root.directEvdevAvailable) {
        root.helperOptInActive = true
      }
      root.statusError = ""
    } else {
      root.userInitiatedCasting = false
      root.helperOptInActive = false
      root.terminalAuthPaused = false
      clearPills()
      root.activeMods = []
    }
    root.casting = want
    saveState()
  }

  function toggleCasting() {
    setCasting(!root.casting)
  }

  function forwardToPrimary(method) {
    const peers = root.peerWidgets
    for (let i = 0; i < peers.length; i++) {
      const peer = peers[i]
      if (peer && peer !== root && peer.isPrimaryHost && typeof peer[method] === "function") {
        peer[method]()
        return true
      }
    }
    return false
  }

  function clearPills() {
    if (!root.isPrimaryHost) {
      forwardToPrimary("clearPills")
      return
    }
    if (root.pills.length > 0) root.pills = []
    if (root.ripples.length > 0) root.ripples = []
    pruneTimer.stop()
    rippleTimer.stop()
  }

  function fireTestPill() {
    if (!root.isPrimaryHost) {
      forwardToPrimary("fireTestPill")
      return
    }
    const samples = [
      { type: "key", key: "Space", baseKey: "Space", text: "", mods: ["super"], special: true, printable: false, preview: true },
      { type: "key", key: "C", baseKey: "c", text: "", mods: ["super"], special: false, printable: false, preview: true },
      { type: "key", key: "Escape", baseKey: "Escape", text: "", mods: [], special: true, printable: false, preview: true },
      { type: "mouse", button: "left", mods: [], x: 400, y: 300, preview: true },
      { type: "key", key: "h", baseKey: "h", text: "h", mods: [], special: false, printable: true, preview: true }
    ]
    const ev = samples[root.testCycleIndex % samples.length]
    root.testCycleIndex++
    if (ev.key === "h") {
      const word = "omakeycastr"
      for (let i = 0; i < word.length; i++) {
        ingestEvent({ type: "key", key: word.charAt(i), baseKey: word.charAt(i), text: word.charAt(i), mods: [], special: false, printable: true }, true)
      }
      return
    }
    ingestEvent(ev, true)
  }

  function recheckPermissions() {
    if (checkProc.running) return
    root.statusError = ""
    root.authCancelled = false
    root.helperMissing = false
    checkProc.running = true
  }

  function copyIpcCommand() {
    if (copyIpcProc.running) return
    copyIpcProc.running = true
  }

  function monitorNameForPoint(px, py) {
    if (!isFinite(px) || !isFinite(py)) return root.focusedScreenName
    const screens = Quickshell.screens
    for (let i = 0; i < screens.length; i++) {
      const sc = screens[i]
      if (!sc || !sc.name || sc.name === "FALLBACK" || sc.width <= 0 || sc.height <= 0) continue
      const mon = Hyprland.monitorFor(sc)
      const ox = mon ? Number(mon.x || 0) : 0
      const oy = mon ? Number(mon.y || 0) : 0
      if (px >= ox && px < ox + sc.width && py >= oy && py < oy + sc.height) {
        return String(sc.name)
      }
    }
    return root.focusedScreenName
  }

  function ingestEvent(ev, isTestPreview) {
    if (!root.isPrimaryHost || !ev) return
    const now = Date.now()
    const baseCfg = currentConfig()
    const cfg = isTestPreview === true ? baseCfg : Model.applyBrowserPrivacy(baseCfg, root.browserFocused)

    const evScreen = (ev.type === "mouse" && isFinite(Number(ev.x)) && isFinite(Number(ev.y)) && isTestPreview !== true)
      ? monitorNameForPoint(Number(ev.x), Number(ev.y))
      : root.focusedScreenName
    const scopedEv = Object.assign({}, ev, { screen: evScreen })

    if (scopedEv.type === "mouse" && Model.shouldShowMouseAtPointer(cfg)) {
      const rRes = Model.pushPointerRipple(root.ripples, scopedEv, now, root.nextRippleId)
      root.nextRippleId = rRes.nextId
      if (rRes.changed) {
        root.ripples = rRes.ripples
        scheduleRipplePrune()
      }
    }

    const res = Model.pushEvent(root.pills, scopedEv, cfg, now, root.nextPillId)
    root.nextPillId = res.nextId
    if (res.changed) {
      root.pills = res.pills
      schedulePrune(now)
    }
  }

  function schedulePrune(knownNowMs) {
    if (!root.isPrimaryHost) return
    const now = knownNowMs !== undefined ? knownNowMs : Date.now()
    const res = Model.tickPills(root.pills, now)
    if (res.changed) root.pills = res.pills
    if (res.nextDelayMs > 0) {
      pruneTimer.interval = res.nextDelayMs
      pruneTimer.restart()
    } else {
      pruneTimer.stop()
    }
  }

  function scheduleRipplePrune() {
    if (!root.isPrimaryHost) return
    const res = Model.pruneRipples(root.ripples, Date.now())
    if (res.changed) root.ripples = res.ripples
    if (res.nextDelayMs > 0) {
      rippleTimer.interval = res.nextDelayMs
      rippleTimer.restart()
    } else {
      rippleTimer.stop()
    }
  }

  function handleReaderLine(line) {
    const obj = Model.parseReaderLine(line)
    if (!obj) return
    if (obj.type === "status") {
      if (obj.evdevAvailable !== undefined) root.directEvdevAvailable = obj.evdevAvailable === true
      if (obj.helperInstalled !== undefined) root.helperInstalled = obj.helperInstalled === true
      if (obj.ok === true) {
        root.readerRestartAttempts = 0
        root.authRequired = false
        root.authCancelled = false
        root.helperMissing = false
        root.statusError = ""
        root.readerMode = Model.sanitizeText(obj.mode || "", 24)
        root.deviceCount = Number(obj.devices || 0)
        root.activeLayout = Model.sanitizeText(obj.layout || "us", 24)
      } else if (obj.reason === "helper_not_installed") {
        root.helperMissing = !root.luaBusSupported
        root.authRequired = false
        root.helperOptInActive = false
        if (!root.luaBusSupported) {
          root.userInitiatedCasting = false
          root.statusError = Model.sanitizeText(obj.detail || "", 160)
          if (root.casting) root.casting = false
        }
      } else if (obj.reason === "pkexec_required") {
        root.helperMissing = false
        root.authRequired = true
        root.statusError = Model.sanitizeText(obj.detail || "", 160)
      } else if (obj.reason === "auth_cancelled") {
        root.authRequired = true
        root.authCancelled = !root.luaBusSupported
        root.helperOptInActive = false
        root.userInitiatedCasting = false
        root.statusError = Model.sanitizeText(obj.detail || "Authorization cancelled.", 160)
        if (!root.luaBusSupported && root.casting) root.casting = false
      } else {
        root.statusError = Model.sanitizeText(obj.detail || obj.reason || "Input reader error", 160)
        if (root.casting && obj.reason !== "no_devices") root.casting = false
      }
      return
    }
    if (obj.type === "pause") {
      root.terminalAuthPaused = obj.paused === true
      if (root.terminalAuthPaused && root.autoPauseSensitive) {
        clearPills()
        root.activeMods = []
      }
      return
    }
    if (!root.casting || root.effectivePaused) return
    if (obj.type === "mods") {
      if (root.visualizer === "svelte" || root.visualizer === "minimal") {
        root.activeMods = Model.normalizeMods(obj.mods)
      } else if (root.activeMods.length > 0) {
        root.activeMods = []
      }
      return
    }
    ingestEvent(obj)
  }

  onVisualizerChanged: {
    if (visualizer !== "svelte" && visualizer !== "minimal" && root.activeMods.length > 0) {
      root.activeMods = []
    }
  }

  onEffectivePausedChanged: {
    if (!root.isPrimaryHost) return
    if (effectivePaused) {
      clearPills()
      if (root.activeMods.length > 0) root.activeMods = []
      sendReaderControl("pause")
    } else if (root.wantReader) {
      sendReaderControl("resume")
    }
  }

  onBrowserPrivacyActiveChanged: {
    if (root.isPrimaryHost && browserPrivacyActive) clearPills()
  }

  onSessionLockedChanged: {
    if (sessionLocked) {
      root.userInitiatedCasting = false
      root.helperOptInActive = false
    } else {
      root.readerRestartAttempts = 0
      root.readerRetryCooldown = false
      root.readerCommandRestarting = false
    }
  }

  onWantsPrivateEvdevChanged: {
    if (root.casting && root.wantsPrivateEvdev && root.helperInstalled && !root.directEvdevAvailable && !root.authCancelled) {
      root.helperOptInActive = true
    } else if (!root.wantsPrivateEvdev && root.helperOptInActive) {
      root.helperOptInActive = false
    }
  }

  onWantLuaSubChanged: syncLuaSub()

  onIsPrimaryHostChanged: {
    if (!isPrimaryHost) {
      primarySettleTimer.stop()
      luaLeaseTimer.stop()
      if (root.luaSubRegistered && root.luaOwnerToken !== "") {
        const handoffExpr = buildLuaUnregisterExpr(root.luaOwnerToken, false)
        root.luaSubRegistered = false
        root.luaOwnerToken = ""
        hyprReplProc.exitSeen = false
        hyprReplProc.command = ["hyprctl", "repl", handoffExpr]
        hyprReplProc.running = true
      } else {
        root.luaSubRegistered = false
        root.luaOwnerToken = ""
      }
      root.primarySettled = false
      root.pills = []
      root.ripples = []
      root.activeMods = []
      pruneTimer.stop()
      rippleTimer.stop()
    } else {
      primarySettleTimer.restart()
    }
  }

  Component.onCompleted: {
    if (root.isPrimaryHost) primarySettleTimer.restart()
  }
  Component.onDestruction: {
    primarySettleTimer.stop()
    readerRestartTimer.stop()
    luaLeaseTimer.stop()
    if (root.luaSubRegistered && root.luaOwnerToken !== "") {
      const cleanupExpr = buildLuaUnregisterExpr(root.luaOwnerToken, false)
      root.luaSubRegistered = false
      root.luaOwnerToken = ""
      applyLua(cleanupExpr)
    }
    root.primarySettled = false
  }

  onWantReaderChanged: {
    if (wantReader) {
      root.sessionAllowPkexec = root.userInitiatedCasting
      root.sessionStartPaused = root.effectivePaused
      root.readerRestartAttempts = 0
      root.readerCommandRestarting = false
      root.readerRetryCooldown = false
      readerRestartTimer.stop()
    } else {
      root.sessionAllowPkexec = false
      root.sessionStartPaused = false
      root.readerCommandRestarting = false
      root.readerRetryCooldown = false
      root.terminalAuthPaused = false
      readerRestartTimer.stop()
    }
  }

  onReaderCommandChanged: {
    if (root.wantReader && readerProc.running) {
      root.sessionStartPaused = root.effectivePaused
      root.readerRestartAttempts = 0
      root.readerCommandRestarting = true
    }
  }

  FileView {
    id: stateFile
    path: root.stateFilePath
    blockLoading: true
    watchChanges: true
    printErrors: false
    onFileChanged: reload()
    onLoaded: root.applyStateText(text())
  }

  // Only runs while bezels are on screen or fading; completely idle otherwise.
  Timer {
    id: pruneTimer
    repeat: false
    running: false
    onTriggered: root.schedulePrune()
  }

  // Only runs during the 380ms lifetime of a pointer click ripple.
  Timer {
    id: rippleTimer
    repeat: false
    running: false
    onTriggered: root.scheduleRipplePrune()
  }

  Timer {
    id: copyIpcResetTimer
    interval: 1600
    repeat: false
    running: false
    onTriggered: root.copiedIpc = false
  }

  Timer {
    id: primarySettleTimer
    interval: 120
    repeat: false
    running: false
    onTriggered: {
      root.primarySettled = root.isPrimaryHost
      if (root.primarySettled && !checkProc.running) {
        checkProc.running = true
      }
      if (root.primarySettled) root.syncLuaSub()
    }
  }

  Timer {
    id: readerRestartTimer
    interval: 900
    repeat: false
    running: false
    onTriggered: root.readerRetryCooldown = false
  }

  // Renews the Hyprland Lua listener lease only while casting is active on the
  // zero-setup shortcut bus. Completely stopped when off, paused, locked, or on evdev.
  Timer {
    id: luaLeaseTimer
    interval: 3000
    repeat: true
    running: root.isPrimaryHost && root.wantLuaSub && root.luaSubRegistered && root.luaOwnerToken !== ""
    onTriggered: {
      if (root.wantLuaSub && root.luaOwnerToken !== "") {
        root.applyLua(root.buildLuaRenewExpr(root.luaOwnerToken))
      }
    }
  }

  Process {
    id: readerProc
    running: root.shouldRunReader
    command: root.readerCommand
    stdinEnabled: true
    onStarted: {
      if (root.effectivePaused) root.sendReaderControl("pause")
    }
    stdout: SplitParser {
      onRead: function(line) { root.handleReaderLine(line) }
    }
    stderr: SplitParser {
      onRead: function(line) { console.warn("omakeycastr reader:", line) }
    }
    onExited: function() {
      root.terminalAuthPaused = false
      if (root.readerCommandRestarting) {
        Qt.callLater(function() {
          if (root) root.readerCommandRestarting = false
        })
        return
      }
      if (root.wantReader && root.readerRestartAttempts < 3) {
        root.readerRestartAttempts++
        root.readerRetryCooldown = true
        readerRestartTimer.restart()
      }
    }
  }

  Process {
    id: hyprReplProc
    property bool exitSeen: false
    running: false
    command: ["hyprctl", "repl", "return 0"]
    stdout: SplitParser {
      onRead: function(line) {
        const text = String(line || "").trim()
        if (text === "" || text === "ok") return
        if (text.indexOf("not in lua") !== -1 || text.indexOf("unknown command") !== -1 || text.indexOf("nil value") !== -1) {
          root.luaBusSupported = false
          root.luaSubRegistered = false
        }
      }
    }
    onExited: function(exitCode) {
      exitSeen = true
      if (exitCode !== 0 && root.luaSubRegistered) {
        root.luaBusSupported = false
        root.luaSubRegistered = false
      }
      if (root.pendingLua !== "") {
        const nextLua = root.pendingLua
        root.pendingLua = ""
        root.applyLua(nextLua)
      }
    }
  }

  Connections {
    target: Hyprland
    enabled: root.isPrimaryHost && root.useHyprlandBus

    function onRawEvent(event) {
      if (!event) return
      if (event.name === "configreloaded") {
        if (root.wantLuaSub) {
          const tok = root.newLuaOwnerToken()
          root.luaOwnerToken = tok
          root.luaSubRegistered = true
          root.applyLua(root.buildLuaRegisterExpr(tok))
          root.sendReaderControl("reload_keymap")
        }
        return
      }
      if (!root.wantLuaSub || event.name !== "custom") return
      const parsed = root.parseLuaKeyEvent(event.data)
      if (!parsed) return
      root.sendReaderControl("key " + parsed.code + " " + parsed.state)
    }
  }

  Process {
    id: checkProc
    running: false
    command: ["python3", root.readerPath, "--check"]
    stdout: SplitParser {
      onRead: function(line) { root.handleReaderLine(line) }
    }
  }

  Process {
    id: copyIpcProc
    running: false
    command: ["wl-copy", root.ipcToggleCommand]
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.copiedIpc = true
        copyIpcResetTimer.restart()
      }
    }
  }

  Loader {
    id: overlayLoader
    active: root.isPrimaryHost && (root.casting || root.pills.length > 0 || root.ripples.length > 0 || root.activeMods.length > 0)
    sourceComponent: Component {
      Item {
        visible: false
        width: 0
        height: 0

        Variants {
          model: Quickshell.screens
          delegate: CastOverlay {
            bar: root.bar
            focusedScreenName: root.focusedScreenName
            casting: root.casting && !root.effectivePaused
            pills: root.pills
            ripples: root.ripples
            activeMods: root.activeMods
            visualizer: root.visualizer
            symbolStyle: root.symbolStyle
            bezelTheme: root.bezelTheme
            textTheme: root.textTheme
            corner: root.corner
            fontSize: root.fontSize
            fadeMs: root.fadeMs
            minimalDisplayModifiers: root.minimalDisplayModifiers
            minimalAnchorRight: root.minimalAnchorRight
            minimalBezelSize: root.minimalBezelSize
            minimalFontSize: root.minimalFontSize
            minimalBorderRadius: root.minimalBorderRadius
          }
        }
      }
    }
  }

  Loader {
    id: ipcLoader
    active: root.primarySettled
    sourceComponent: Component {
      IpcHandler {
        target: "io.github.quitefoundry.omakeycastr"

        function toggle(): void { root.toggleCasting() }
        function start(): void { root.setCasting(true) }
        function stop(): void { root.setCasting(false) }
        function open(): void { root.open() }
        function openTab(tab: string): void {
          root.activeTab = tab === "general" ? "general" : "display"
          bodyScroll.contentY = 0
          root.open()
        }
        function close(): void { root.close() }
        function clear(): void { root.clearPills() }
        function test(): void { root.fireTestPill() }
      }
    }
  }

  implicitWidth: button.implicitWidth
  implicitHeight: button.implicitHeight

  // Clean icon-only bar slot matching neighbor icon dimensions (12x12) and KeyCastr's ⌘ icon.
  BarIconButton {
    id: button
    anchors.fill: parent
    bar: root.bar
    text: root.effectivePaused && root.casting ? "󰏦" : "󰘳"
    active: root.casting && !root.effectivePaused
    dimmed: !root.casting || root.authCancelled
    tooltipText: root.authCancelled
      ? strings.t("bar.tooltip.relogin")
      : (root.authRequired && !root.casting
        ? strings.t("bar.tooltip.noperm")
        : (root.sessionLocked
          ? strings.t("bar.tooltip.locked")
          : ((!root.focusKnown || root.sensitiveFocused) && root.casting
            ? strings.t("bar.tooltip.paused")
            : (root.browserPrivacyActive && root.casting
              ? strings.t("bar.tooltip.browser")
              : (root.casting ? strings.t("bar.tooltip.on") : strings.t("bar.tooltip.off"))))))

    onPressed: function(mouseButton) {
      if (mouseButton === Qt.RightButton) {
        root.toggleCasting()
      } else if (mouseButton === Qt.MiddleButton) {
        root.fireTestPill()
      } else {
        root.togglePopup()
      }
    }
  }

  component OptionStrip: Row {
    id: strip
    property var options: []
    property string value: ""
    required property color foreground
    required property color accent
    required property string fontFamily
    signal chosen(string val)

    width: parent ? parent.width : Commons.Style.space(372)
    spacing: Commons.Style.space(6)

    Repeater {
      model: strip.options
      delegate: Button {
        id: optBtn
        required property var modelData
        required property int index
        width: Model.slotWidth(strip.width, strip.spacing, strip.options.length, optBtn.index)
        text: optBtn.modelData.label
        selected: strip.value === optBtn.modelData.value
        bordered: true
        foreground: strip.foreground
        accent: strip.accent
        fontFamily: strip.fontFamily
        fontSize: Commons.Style.font.caption
        horizontalPadding: Commons.Style.space(6)
        verticalPadding: Commons.Style.space(4)
        onClicked: strip.chosen(optBtn.modelData.value)
      }
    }
  }

  PopupCard {
    id: popup
    anchorItem: button
    bar: root.bar
    owner: root
    open: root.popupOpen
    contentWidth: popup.fittedContentWidth(Commons.Style.space(400))
    contentHeight: popup.fittedContentHeight(popupColumn.implicitHeight)

    readonly property bool anySliderDragging: fontSlider.dragging
      || rowsSlider.dragging
      || lineBreakSlider.dragging
      || lingerSlider.dragging
      || fadeSlider.dragging
      || minFontSlider.dragging
      || minBezelSlider.dragging
      || minRadiusSlider.dragging

    onOpenChanged: {
      if (open && root.isPrimaryHost && !root.casting && !checkProc.running) {
        checkProc.running = true
      }
    }

    Flickable {
      id: bodyScroll
      anchors.fill: parent
      contentWidth: width
      contentHeight: popupColumn.implicitHeight
      clip: true
      boundsBehavior: Flickable.StopAtBounds
      flickableDirection: Flickable.VerticalFlick
      interactive: contentHeight > height && !popup.anySliderDragging
      ScrollBar.vertical: ScrollBar {
        policy: bodyScroll.contentHeight > bodyScroll.height ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
      }

      Column {
        id: popupColumn
        width: bodyScroll.width
        spacing: Commons.Style.space(6)

        // Header + capture toggle
        Row {
          id: popupHeader
          width: parent.width
          spacing: Commons.Style.space(10)

          Text {
            id: headerIcon
            textFormat: Text.PlainText
            anchors.verticalCenter: parent.verticalCenter
            text: root.effectivePaused && root.casting ? "󰳌" : "󰘳"
            color: root.casting && !root.effectivePaused ? root.panelAccentColor : root.panelTextColor
            font.family: root.panelFontFamily
            font.pixelSize: Commons.Style.font.iconLarge
          }

          Column {
            width: parent.width - Commons.Style.space(10) * 2 - headerIcon.width - castSwitch.implicitWidth
            anchors.verticalCenter: parent.verticalCenter
            spacing: Commons.Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: strings.t("plugin.name")
              color: root.panelTextColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.subtitle
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width
              elide: Text.ElideRight
              text: root.sessionLocked
                ? strings.t("popup.subtitle.locked")
                : (!root.focusKnown && root.casting
                  ? strings.t("popup.subtitle.focusunknown")
                  : (root.sensitiveFocused && root.casting
                    ? strings.t("popup.subtitle.paused")
                    : (root.browserPrivacyActive && root.casting
                      ? strings.t("popup.subtitle.browser")
                      : (root.casting ? strings.t("popup.subtitle.on") : strings.t("popup.subtitle.off")))))
              color: (root.sensitiveFocused || !root.focusKnown) && root.casting ? root.panelUrgentColor : root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }
          }

          ToggleSwitch {
            id: castSwitch
            anchors.verticalCenter: parent.verticalCenter
            checked: root.casting
            foreground: root.panelTextColor
            accent: root.panelAccentColor
            onToggled: root.toggleCasting()
          }
        }

        // Optional mouse/touch helper notice / non-Lua fallback notice / cancelled notice
        BorderSurface {
          id: permBanner
          visible: root.helperMissing || root.authCancelled || (root.mouseNeedsOptionalHelper && !root.casting) || (root.mouseNeedsOptionalHelper && root.casting && !root.helperInstalled)
          width: parent.width
          radius: Commons.Style.cornerRadius
          padding: Commons.Style.space(10)
          color: Commons.Util.alpha((root.authCancelled || root.helperMissing) ? root.panelUrgentColor : root.panelAccentColor, 0.12)
          borderSpec: Commons.Border.flat(Commons.Util.alpha((root.authCancelled || root.helperMissing) ? root.panelUrgentColor : root.panelAccentColor, 0.55), Math.max(1, Commons.Style.space(1)))
          implicitHeight: permCol.implicitHeight + Commons.Style.space(20)

          Column {
            id: permCol
            width: parent.width - Commons.Style.space(20)
            anchors.centerIn: parent
            spacing: Commons.Style.space(6)

            Text {
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.helperMissing
                ? strings.t("popup.perm.helper.title")
                : (root.authCancelled
                  ? strings.t("popup.perm.cancelled.title")
                  : (root.helperInstalled ? strings.t("popup.perm.title") : strings.t("popup.perm.optional.title")))
              color: (root.authCancelled || root.helperMissing) ? root.panelUrgentColor : root.panelAccentColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.bodySmall
              font.bold: true
            }

            Text {
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: root.helperMissing
                ? strings.t("popup.perm.helper.body")
                : (root.authCancelled
                  ? strings.t("popup.perm.cancelled.body")
                  : (root.helperInstalled ? strings.t("popup.perm.body") : strings.t("popup.perm.optional.body")))
              color: root.panelTextColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            Text {
              visible: root.helperMissing || (root.mouseNeedsOptionalHelper && !root.helperInstalled)
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WrapAnywhere
              text: root.helperInstallCommand
              color: root.panelAccentColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
              font.bold: true
            }

            Row {
              spacing: Commons.Style.space(8)
              Button {
                text: checkProc.running ? strings.t("popup.perm.rechecking") : strings.t("popup.perm.recheck")
                bordered: true
                foreground: root.panelTextColor
                accent: root.panelAccentColor
                fontFamily: root.panelFontFamily
                fontSize: Commons.Style.font.caption
                onClicked: root.recheckPermissions()
              }
            }
          }
        }

        // KeyCastr Preferences-style tabs: Display vs General
        OptionStrip {
          id: tabBar
          width: parent.width
          foreground: root.panelTextColor
          accent: root.panelAccentColor
          fontFamily: root.panelFontFamily
          value: root.activeTab
          options: [
            { value: "display", label: strings.t("popup.tab.display") },
            { value: "general", label: strings.t("popup.tab.general") }
          ]
          onChosen: function(val) {
            root.activeTab = val === "general" ? "general" : "display"
            bodyScroll.contentY = 0
          }
        }

        PanelSeparator { width: parent.width }

        // TAB 1: DISPLAY (Visualizer, Mouse Events, Mode, Timing & Colors)
        Column {
          visible: root.activeTab === "display"
          width: parent.width
          spacing: Commons.Style.space(6)

          // Selected Visualizer (Default / Svelte / Minimal)
          Column {
            width: parent.width
            spacing: Commons.Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.visualizer")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            OptionStrip {
              width: parent.width
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              value: root.visualizer
              options: [
                { value: "default", label: strings.t("popup.vis.default") },
                { value: "svelte", label: strings.t("popup.vis.svelte") },
                { value: "minimal", label: strings.t("popup.vis.minimal") }
              ]
              onChosen: function(val) {
                root.visualizer = Model.normalizeVisualizer(val)
                root.saveState()
              }
            }
          }

          // Display Mouse Events (2x2 clean grid matching KeyCastr options)
          Column {
            width: parent.width
            spacing: Commons.Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.mouse")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            Grid {
              width: parent.width
              columns: 2
              columnSpacing: Commons.Style.space(6)
              rowSpacing: Commons.Style.space(5)

              Repeater {
                model: [
                  { value: "none", label: strings.t("popup.mouse.none") },
                  { value: "pointer", label: strings.t("popup.mouse.pointer") },
                  { value: "visualizer", label: strings.t("popup.mouse.visualizer") },
                  { value: "both", label: strings.t("popup.mouse.both") }
                ]
                delegate: Button {
                  id: mouseBtn
                  required property var modelData
                  required property int index
                  width: Model.slotWidth(popupColumn.width, Commons.Style.space(6), 2, mouseBtn.index % 2)
                  text: mouseBtn.modelData.label
                  selected: root.mouseMode === mouseBtn.modelData.value
                  bordered: true
                  foreground: root.panelTextColor
                  accent: root.panelAccentColor
                  fontFamily: root.panelFontFamily
                  fontSize: Commons.Style.font.caption
                  horizontalPadding: Commons.Style.space(6)
                  verticalPadding: Commons.Style.space(4)
                  onClicked: {
                    root.mouseMode = Model.normalizeMouseMode(mouseBtn.modelData.value)
                    root.saveState()
                  }
                }
              }
            }
          }

          // DEFAULT MODE CONTROLS
          Column {
            visible: root.visualizer === "default"
            width: parent.width
            spacing: Commons.Style.space(5)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.mode")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            OptionStrip {
              width: parent.width
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              value: root.displayMode
              options: [
                { value: "command", label: strings.t("popup.mode.command") },
                { value: "modified", label: strings.t("popup.mode.modified") },
                { value: "all", label: strings.t("popup.mode.all") }
              ]
              onChosen: function(val) {
                root.displayMode = Model.normalizeDisplayMode(val)
                root.saveState()
              }
            }

            Row {
              visible: root.displayMode === "all"
              width: parent.width
              spacing: Commons.Style.space(8)

              Text {
                textFormat: Text.PlainText
                width: parent.width - applyModsSwitch.implicitWidth - Commons.Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: strings.t("popup.toggle.applymods")
                color: root.panelTextColor
                font.family: root.panelFontFamily
                font.pixelSize: Commons.Style.font.caption
              }

              ToggleSwitch {
                id: applyModsSwitch
                anchors.verticalCenter: parent.verticalCenter
                trackHeight: Math.max(18, Math.round(Commons.Style.spacing.controlHeight * 0.48))
                checked: root.applyModifiers
                foreground: root.panelTextColor
                accent: root.panelAccentColor
                onToggled: {
                  root.applyModifiers = !root.applyModifiers
                  root.saveState()
                }
              }
            }
          }

          // SVELTE-SPECIFIC CONTROL
          Row {
            visible: root.visualizer === "svelte"
            width: parent.width
            spacing: Commons.Style.space(8)

            Text {
              textFormat: Text.PlainText
              width: parent.width - svelteAllSwitch.implicitWidth - Commons.Style.space(8)
              anchors.verticalCenter: parent.verticalCenter
              text: strings.t("popup.toggle.svelteall")
              color: root.panelTextColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            ToggleSwitch {
              id: svelteAllSwitch
              anchors.verticalCenter: parent.verticalCenter
              trackHeight: Math.max(18, Math.round(Commons.Style.spacing.controlHeight * 0.48))
              checked: root.svelteDisplayAll
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              onToggled: {
                root.svelteDisplayAll = !root.svelteDisplayAll
                root.saveState()
              }
            }
          }

          // DEFAULT & SVELTE SLIDERS (Font, Line Break, Linger, Fade)
          Column {
            visible: root.visualizer !== "minimal"
            width: parent.width
            spacing: Commons.Style.space(5)

            Row {
              width: parent.width
              spacing: Commons.Style.space(12)

              Column {
                width: root.visualizer === "default" ? (parent.width - Commons.Style.space(12)) / 2 : parent.width
                spacing: Commons.Style.space(2)

                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.section.fontsize").arg(Commons.I18n.formatNumber(root.fontSize))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }

                PanelSlider {
                  id: fontSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 12
                  maximum: 48
                  step: 2
                  integer: true
                  value: root.fontSize
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.fontSize = Math.round(v / 2) * 2 }
                  onReleased: function(v) {
                    root.fontSize = Math.round(v / 2) * 2
                    root.saveState()
                  }
                }
              }

              Column {
                visible: root.visualizer === "default"
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)

                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.section.linebreak").arg(Commons.I18n.formatNumber(root.lineBreakDelayMs / 1000, 1))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }

                PanelSlider {
                  id: lineBreakSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 100
                  maximum: 1500
                  step: 100
                  value: root.lineBreakDelayMs
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.lineBreakDelayMs = Math.round(v / 100) * 100 }
                  onReleased: function(v) {
                    root.lineBreakDelayMs = Math.round(v / 100) * 100
                    root.saveState()
                  }
                }
              }
            }

            Row {
              width: parent.width
              spacing: Commons.Style.space(12)

              Column {
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)

                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.section.linger").arg(Commons.I18n.formatNumber(root.lingerMs / 1000, 1))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }

                PanelSlider {
                  id: lingerSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 200
                  maximum: 5000
                  step: 100
                  value: root.lingerMs
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.lingerMs = Math.round(v / 100) * 100 }
                  onReleased: function(v) {
                    root.lingerMs = Math.round(v / 100) * 100
                    root.saveState()
                  }
                }
              }

              Column {
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)

                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.section.fade").arg(Commons.I18n.formatNumber(root.fadeMs / 1000, 2))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }

                PanelSlider {
                  id: fadeSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 0
                  maximum: 1000
                  step: 50
                  value: root.fadeMs
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.fadeMs = Math.round(v / 50) * 50 }
                  onReleased: function(v) {
                    root.fadeMs = Math.round(v / 50) * 50
                    root.saveState()
                  }
                }
              }
            }
          }

          // MINIMAL-SPECIFIC CONTROLS
          Column {
            visible: root.visualizer === "minimal"
            width: parent.width
            spacing: Commons.Style.space(5)

            Column {
              width: parent.width
              spacing: Commons.Style.space(3)

              Text {
                textFormat: Text.PlainText
                text: strings.t("popup.minimal.keys")
                color: root.panelMutedColor
                font.family: root.panelFontFamily
                font.pixelSize: Commons.Style.font.caption
              }

              Row {
                width: parent.width
                spacing: Commons.Style.space(6)

                Repeater {
                  model: [
                    { key: "mods", label: strings.t("popup.minimal.mods"), active: root.minimalDisplayModifiers },
                    { key: "special", label: strings.t("popup.minimal.special"), active: root.minimalDisplaySpecial },
                    { key: "all", label: strings.t("popup.minimal.all"), active: root.minimalDisplayAll }
                  ]
                  delegate: Button {
                    id: minKeyBtn
                    required property var modelData
                    required property int index
                    width: Model.slotWidth(popupColumn.width, Commons.Style.space(6), 3, minKeyBtn.index)
                    text: minKeyBtn.modelData.label
                    selected: minKeyBtn.modelData.active
                    bordered: true
                    foreground: root.panelTextColor
                    accent: root.panelAccentColor
                    fontFamily: root.panelFontFamily
                    fontSize: Commons.Style.font.caption
                    horizontalPadding: Commons.Style.space(4)
                    verticalPadding: Commons.Style.space(4)
                    onClicked: {
                      if (minKeyBtn.modelData.key === "mods") root.minimalDisplayModifiers = !root.minimalDisplayModifiers
                      else if (minKeyBtn.modelData.key === "special") root.minimalDisplaySpecial = !root.minimalDisplaySpecial
                      else root.minimalDisplayAll = !root.minimalDisplayAll
                      root.saveState()
                    }
                  }
                }
              }
            }

            Row {
              width: parent.width
              spacing: Commons.Style.space(12)

              Column {
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.section.fontsize").arg(Commons.I18n.formatNumber(root.minimalFontSize))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }
                PanelSlider {
                  id: minFontSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 20
                  maximum: 136
                  step: 2
                  integer: true
                  value: root.minimalFontSize
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.setMinimalFontSize(v) }
                  onReleased: function(v) {
                    root.setMinimalFontSize(v)
                    root.saveState()
                  }
                }
              }

              Column {
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.minimal.bezelsize").arg(Commons.I18n.formatNumber(root.minimalBezelSize))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }
                PanelSlider {
                  id: minBezelSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 48
                  maximum: 160
                  step: 2
                  integer: true
                  value: root.minimalBezelSize
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.setMinimalBezelSize(v) }
                  onReleased: function(v) {
                    root.setMinimalBezelSize(v)
                    root.saveState()
                  }
                }
              }
            }

            Row {
              width: parent.width
              spacing: Commons.Style.space(12)

              Column {
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.minimal.radius").arg(Commons.I18n.formatNumber(root.minimalBorderRadius))
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }
                PanelSlider {
                  id: minRadiusSlider
                  width: parent.width
                  bar: root.bar
                  minimum: 0
                  maximum: 32
                  step: 1
                  integer: true
                  value: root.minimalBorderRadius
                  fillColor: root.panelAccentColor
                  knobColor: root.panelAccentColor
                  onMoved: function(v) { root.minimalBorderRadius = Math.round(v) }
                  onReleased: function(v) {
                    root.minimalBorderRadius = Math.round(v)
                    root.saveState()
                  }
                }
              }

              Column {
                width: (parent.width - Commons.Style.space(12)) / 2
                spacing: Commons.Style.space(2)
                Text {
                  textFormat: Text.PlainText
                  text: strings.t("popup.minimal.anchor")
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }
                OptionStrip {
                  width: parent.width
                  foreground: root.panelTextColor
                  accent: root.panelAccentColor
                  fontFamily: root.panelFontFamily
                  value: root.minimalAnchorRight ? "right" : "left"
                  options: [
                    { value: "left", label: strings.t("popup.minimal.left") },
                    { value: "right", label: strings.t("popup.minimal.right") }
                  ]
                  onChosen: function(val) {
                    root.minimalAnchorRight = val === "right"
                    root.saveState()
                  }
                }
              }
            }
          }

          // Bezel Color & Text Color swatches
          Column {
            width: parent.width
            spacing: Commons.Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.bezel")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            Row {
              width: parent.width
              spacing: Commons.Style.space(5)

              Repeater {
                model: [
                  { value: "theme", label: strings.t("popup.bezel.theme"), swatch: Commons.Color.background },
                  { value: "dark", label: strings.t("popup.bezel.dark"), swatch: "#1a1c21" },
                  { value: "black", label: strings.t("popup.bezel.black"), swatch: "#000000" },
                  { value: "cyan", label: strings.t("popup.bezel.cyan"), swatch: "#1cdbe9" },
                  { value: "accent", label: strings.t("popup.bezel.accent"), swatch: Commons.Color.accent }
                ]
                delegate: BorderSurface {
                  id: bezelSwatchCard
                  required property var modelData
                  required property int index
                  readonly property bool isSelected: root.bezelTheme === modelData.value
                  radius: Commons.Style.cornerRadius
                  color: isSelected
                    ? Commons.Style.selectedFillFor(root.panelTextColor, root.panelAccentColor)
                    : (bezelSwatchMouse.containsMouse
                      ? Commons.Style.hoverFillFor(root.panelTextColor, root.panelAccentColor)
                      : Commons.Style.normalFillFor(root.panelTextColor, root.panelAccentColor))
                  borderSpec: Commons.Border.controlSpec(isSelected ? "focus" : "normal", root.panelTextColor, root.panelAccentColor)
                  width: Model.slotWidth(popupColumn.width, Commons.Style.space(5), 5, bezelSwatchCard.index)
                  implicitHeight: bezelSwatchRow.implicitHeight + Commons.Style.space(8)

                  Row {
                    id: bezelSwatchRow
                    anchors.centerIn: parent
                    spacing: Commons.Style.space(4)
                    Rectangle {
                      anchors.verticalCenter: parent.verticalCenter
                      width: Commons.Style.space(8)
                      height: Commons.Style.space(8)
                      radius: width / 2
                      color: bezelSwatchCard.modelData.swatch
                      border.width: 1
                      border.color: Commons.Util.alpha(root.panelTextColor, 0.35)
                    }
                    Text {
                      textFormat: Text.PlainText
                      anchors.verticalCenter: parent.verticalCenter
                      text: bezelSwatchCard.modelData.label
                      color: root.panelTextColor
                      font.family: root.panelFontFamily
                      font.pixelSize: Commons.Style.font.caption
                      font.bold: bezelSwatchCard.isSelected
                    }
                  }

                  MouseArea {
                    id: bezelSwatchMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                      root.bezelTheme = Model.normalizeBezelTheme(bezelSwatchCard.modelData.value)
                      root.saveState()
                    }
                  }
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Commons.Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.textcolor")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            OptionStrip {
              width: parent.width
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              value: root.textTheme
              options: [
                { value: "auto", label: strings.t("popup.text.auto") },
                { value: "white", label: strings.t("popup.text.white") },
                { value: "accent", label: strings.t("popup.text.accent") },
                { value: "dark", label: strings.t("popup.text.dark") }
              ]
              onChosen: function(val) {
                root.textTheme = Model.normalizeTextTheme(val)
                root.saveState()
              }
            }
          }
        }

        // TAB 2: GENERAL (Screen Placement, Rows, Modifier Style, Privacy & Shortcut)
        Column {
          visible: root.activeTab === "general"
          width: parent.width
          spacing: Commons.Style.space(6)

          Column {
            width: parent.width
            spacing: Commons.Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.corner")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            OptionStrip {
              width: parent.width
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              value: root.corner
              options: [
                { value: "top-left", label: strings.t("popup.corner.tl") },
                { value: "top-right", label: strings.t("popup.corner.tr") }
              ]
              onChosen: function(val) {
                root.corner = val
                root.saveState()
              }
            }

            OptionStrip {
              width: parent.width
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              value: root.corner
              options: [
                { value: "bottom-left", label: strings.t("popup.corner.bl") },
                { value: "bottom-center", label: strings.t("popup.corner.bc") },
                { value: "bottom-right", label: strings.t("popup.corner.br") }
              ]
              onChosen: function(val) {
                root.corner = val
                root.saveState()
              }
            }
          }

          Column {
            visible: root.visualizer === "default"
            width: parent.width
            spacing: Commons.Style.space(2)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.rows").arg(Commons.I18n.formatNumber(root.maxRows))
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            PanelSlider {
              id: rowsSlider
              width: parent.width
              bar: root.bar
              minimum: 1
              maximum: 8
              step: 1
              integer: true
              value: root.maxRows
              fillColor: root.panelAccentColor
              knobColor: root.panelAccentColor
              onMoved: function(v) { root.maxRows = Math.round(v) }
              onReleased: function(v) {
                root.maxRows = Math.round(v)
                root.saveState()
              }
            }
          }

          Column {
            width: parent.width
            spacing: Commons.Style.space(3)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.style")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            OptionStrip {
              width: parent.width
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              value: root.symbolStyle
              options: [
                { value: "symbols", label: strings.t("popup.style.symbols") },
                { value: "text", label: strings.t("popup.style.text") }
              ]
              onChosen: function(val) {
                root.symbolStyle = Model.normalizeSymbolStyle(val)
                root.saveState()
              }
            }
          }

          Repeater {
            model: [
              { id: "sensitive", label: strings.t("popup.toggle.privacy"), checked: root.autoPauseSensitive },
              { id: "browser", label: strings.t("popup.toggle.browsercmd"), checked: root.browserCommandOnly }
            ]
            delegate: Row {
              id: privRow
              required property var modelData
              width: popupColumn.width
              spacing: Commons.Style.space(8)

              Text {
                textFormat: Text.PlainText
                width: privRow.width - privSwitch.implicitWidth - Commons.Style.space(8)
                anchors.verticalCenter: parent.verticalCenter
                text: privRow.modelData.label
                color: root.panelTextColor
                font.family: root.panelFontFamily
                font.pixelSize: Commons.Style.font.caption
              }

              ToggleSwitch {
                id: privSwitch
                anchors.verticalCenter: parent.verticalCenter
                trackHeight: Math.max(18, Math.round(Commons.Style.spacing.controlHeight * 0.48))
                checked: privRow.modelData.checked
                foreground: root.panelTextColor
                accent: root.panelAccentColor
                onToggled: {
                  if (privRow.modelData.id === "sensitive") root.autoPauseSensitive = !root.autoPauseSensitive
                  else root.browserCommandOnly = !root.browserCommandOnly
                  root.saveState()
                }
              }
            }
          }

          Column {
            width: parent.width
            spacing: Commons.Style.space(4)

            Text {
              textFormat: Text.PlainText
              text: strings.t("popup.section.shortcut")
              color: root.panelMutedColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            Row {
              width: parent.width
              spacing: Commons.Style.space(6)

              BorderSurface {
                width: parent.width - copyIpcBtn.implicitWidth - Commons.Style.space(6)
                height: copyIpcBtn.implicitHeight
                radius: Commons.Style.cornerRadius
                color: Commons.Style.normalFillFor(root.panelTextColor, root.panelAccentColor)
                borderSpec: Commons.Border.controlSpec("normal", root.panelTextColor, root.panelAccentColor)

                Text {
                  textFormat: Text.PlainText
                  anchors.fill: parent
                  anchors.leftMargin: Commons.Style.space(8)
                  anchors.rightMargin: Commons.Style.space(8)
                  verticalAlignment: Text.AlignVCenter
                  elide: Text.ElideMiddle
                  text: root.ipcToggleCommand
                  color: root.panelMutedColor
                  font.family: root.panelFontFamily
                  font.pixelSize: Commons.Style.font.caption
                }
              }

              Button {
                id: copyIpcBtn
                text: root.copiedIpc ? strings.t("popup.shortcut.copied") : strings.t("popup.shortcut.copy")
                bordered: true
                foreground: root.panelTextColor
                accent: root.panelAccentColor
                fontFamily: root.panelFontFamily
                fontSize: Commons.Style.font.caption
                horizontalPadding: Commons.Style.space(8)
                verticalPadding: Commons.Style.space(4)
                onClicked: root.copyIpcCommand()
              }
            }
          }
        }

        PanelSeparator { width: parent.width }

        // Footer actions
        Row {
          id: popupFooter
          width: parent.width
          spacing: Commons.Style.space(6)

          Repeater {
            model: [
              { id: "test", label: strings.t("popup.action.test") },
              { id: "clear", label: strings.t("popup.action.clear") },
              { id: "reset", label: strings.t("popup.action.reset") }
            ]
            delegate: Button {
              id: footerBtn
              required property var modelData
              required property int index
              width: Model.slotWidth(popupColumn.width, Commons.Style.space(6), 3, footerBtn.index)
              text: footerBtn.modelData.label
              bordered: true
              foreground: root.panelTextColor
              accent: root.panelAccentColor
              fontFamily: root.panelFontFamily
              fontSize: Commons.Style.font.caption
              horizontalPadding: Commons.Style.space(6)
              verticalPadding: Commons.Style.space(4)
              onClicked: {
                if (footerBtn.modelData.id === "test") root.fireTestPill()
                else if (footerBtn.modelData.id === "clear") root.clearPills()
                else root.resetDefaults()
              }
            }
          }
        }

        Text {
          id: statusLine
          visible: (root.deviceCount > 0 || root.useHyprlandBus) && !root.authCancelled
          textFormat: Text.PlainText
          width: parent.width
          elide: Text.ElideRight
          text: (root.readerMode === "hyprland-bus"
            ? strings.t("popup.status.hyprbus")
            : strings.tn("popup.status.devices", root.deviceCount).arg(Commons.I18n.formatNumber(root.deviceCount)))
            + " · " + strings.t("popup.status.layout").arg(root.activeLayout)
          color: root.panelMutedColor
          font.family: root.panelFontFamily
          font.pixelSize: Commons.Style.font.caption
        }
      }
    }
  }
}
