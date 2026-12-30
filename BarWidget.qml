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

  property bool casting: true
  property bool popupOpen: false
  property var pills: []
  property var ripples: []
  property var activeMods: []
  property int nextPillId: 1
  property int nextRippleId: 1
  property bool authRequired: false
  property bool authCancelled: false
  property bool helperAuthCancelled: false
  property bool helperMissing: false
  property bool helperInstalled: false
  property bool directEvdevAvailable: false
  property bool luaBusSupported: true
  property bool luaSubRegistered: false
  property bool helperOptInActive: false
  property bool userInitiatedCasting: false
  property bool userClickedRecheck: false
  property bool pendingActivateHelperOnCheck: false
  property bool awaitingPkexecPrompt: false
  property bool highlightAllKeys: false
  property bool sessionAllowPkexec: false
  property int busRecoverAttempts: 0
  property bool sessionStartPaused: false
  property string readerMode: ""
  property string pendingLua: ""
  property string luaOwnerToken: ""
  property double luaActiveGen: 0
  property double luaGenCounter: 0
  property var socket2Policy: null
  property string socket2PolicyJson: ""
  property string socket2PolicySig: ""
  property string socket2Fifo: ""
  property string socket2Hs: ""
  property var socket2DeviceLayouts: ({})
  property string pendingPolicyNonce: ""
  property string pendingPolicyOwner: ""
  property double pendingPolicyGen: 0
  property int policyNonceCounter: 0
  property bool socket2PolicyUnsafe: false
  property string socket2PolicyReason: ""
  readonly property bool socket2PolicySafe: !!(root.socket2Policy && root.socket2Policy.safe === true && root.socket2PolicySig !== "" && root.socket2Fifo !== "" && root.socket2Hs !== "")
  readonly property int luaLeaseSeconds: 8
  property string statusError: ""
  property int deviceCount: 0
  property string activeLayout: "us"
  property bool copiedIpc: false
  property bool copiedHelper: false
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
  property string symbolStyle: Model.normalizeSymbolStyle(setting("symbolStyle", "text"))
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

  property string ipcActiveAddress: ""
  property string ipcActiveClass: ""
  property string ipcActiveTitle: ""
  property bool ipcFocusSeeded: false
  readonly property var hyprToplevel: Hyprland.activeToplevel
  readonly property var hyprIpcObj: hyprToplevel && hyprToplevel.lastIpcObject ? hyprToplevel.lastIpcObject : null
  readonly property var activeToplevel: ToplevelManager.activeToplevel
  readonly property string activeAppId: root.ipcFocusSeeded
    ? root.ipcActiveClass
    : (hyprIpcObj && String(hyprIpcObj.class || "").trim().length > 0
      ? String(hyprIpcObj.class || "")
      : (activeToplevel ? String(activeToplevel.appId || "") : ""))
  readonly property string activeTitle: root.ipcFocusSeeded
    ? root.ipcActiveTitle
    : (hyprIpcObj && String(hyprIpcObj.title || "").length > 0
      ? String(hyprIpcObj.title || "")
      : (hyprToplevel && String(hyprToplevel.title || "").length > 0
        ? String(hyprToplevel.title || "")
        : (activeToplevel ? String(activeToplevel.title || "") : "")))
  readonly property bool sessionStateKnown: !!root.bar && typeof root.bar.sessionLocked === "boolean"
  readonly property bool sessionLocked: !sessionStateKnown || root.bar.sessionLocked === true
  readonly property var focusedWorkspaceObj: Hyprland.focusedWorkspace
  readonly property bool focusKnown: activeAppId.trim().length > 0
  readonly property bool emptyWorkspaceConfirmed: !root.focusKnown
    && (root.ipcFocusSeeded ? root.ipcActiveClass.trim().length === 0 : (!hyprToplevel && !activeToplevel))
    && focusedWorkspaceObj !== null
    && focusedWorkspaceObj.toplevels !== null
    && focusedWorkspaceObj.toplevels !== undefined
    && focusedWorkspaceObj.toplevels.values !== undefined
    && focusedWorkspaceObj.toplevels.values.length === 0
  property bool focusUnknownPaused: false
  readonly property bool focusSafeForShortcuts: root.focusKnown || root.emptyWorkspaceConfirmed
  readonly property bool sensitiveFocused: root.autoPauseSensitive && (Model.isSensitiveWindow(activeAppId, activeTitle) || root.terminalAuthPaused)
  readonly property bool browserFocused: Model.isBrowserWindow(activeAppId)
  readonly property bool browserPrivacyActive: root.browserCommandOnly && root.browserFocused
  readonly property bool effectivePaused: root.sessionLocked || root.sensitiveFocused || root.focusUnknownPaused

  readonly property string readerPath: decodeURIComponent(
    String(Qt.resolvedUrl("keycastr-reader.py")).replace(/^file:\/\//, ""))
  readonly property string helperSourcePath: decodeURIComponent(
    String(Qt.resolvedUrl("keycastr-evdev-helper.py")).replace(/^file:\/\//, ""))
  readonly property string helperInstallCommand: "sudo install -D -o root -g root -m 0755 \"" + helperSourcePath + "\" /usr/lib/omakeycastr/keycastr-evdev-helper.py && omarchy-shell io.github.quitefoundry.omakeycastr setupAllKeys"
  readonly property string xdgRuntimeDir: String(Quickshell.env("XDG_RUNTIME_DIR") || "").replace(/\/+$/, "")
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
  readonly property bool wantLuaSub: root.primarySettled && root.casting && !root.effectivePaused && root.useHyprlandBus && !root.authCancelled && root.socket2PolicySafe && readerProc.running
  readonly property bool mouseNeedsOptionalHelper: (root.wantsPrivateEvdev || root.socket2PolicyUnsafe) && root.useHyprlandBus && !root.directEvdevAvailable
  readonly property bool highlightRecheckTarget: root.highlightAllKeys
    && ((root.visualizer === "svelte" && root.svelteDisplayAll)
      || (root.visualizer === "minimal" && root.minimalDisplayAll)
      || root.helperAuthCancelled)
  // Effective-XKB in-compositor filter + private unlinked FIFO + generation-fenced lease:
  // - Keycodes are NEVER broadcast to Hyprland's shared socket2 IPC (no hl.dsp.event).
  // - keycastr-reader.py creates a 0600 FIFO inside a 0700 directory in $XDG_RUNTIME_DIR
  //   with a 128-bit handshake token; Lua opens it "r+" (never blocks on open), writes the
  //   handshake, and the reader immediately unlinks the path so it behaves as a private
  //   anonymous pipe held solely by Hyprland and the reader.
  // - Compiled libxkbcommon tables (ctrl, lalt, super, shift, bare, blocked_hold,
  //   block_ctrl_alt) and sensitive-window filtering still run inside Lua as defense in
  //   depth, and global kb_file / unknown active mappings fail closed.
  // - Registration, renewal, and cleanup are fenced by monotonic
  //   (OMAKEYCASTR_OWNER, OMAKEYCASTR_GEN), OMAKEYCASTR_REVOKED tombstones,
  //   client-side expiry, reader-exit revocation, and fresh policy-ack renewals.
  function isValidPrivateFifo(fifoPath, hs) {
    const p = String(fifoPath || "")
    const h = String(hs || "")
    if (!root.xdgRuntimeDir || !/^[0-9a-f]{32}$/.test(h)) return false
    if (p.indexOf("..") !== -1 || p.indexOf(root.xdgRuntimeDir + "/omakeycastr-") !== 0) return false
    const tail = p.slice(root.xdgRuntimeDir.length + 1)
    return /^omakeycastr-[A-Za-z0-9_-]+\/k$/.test(tail)
  }
  function luaIntSetLiteral(arr) {
    if (!Array.isArray(arr)) return "{}"
    const parts = []
    for (let i = 0; i < arr.length; i++) {
      const n = Number(arr[i])
      if (isFinite(n) && Math.floor(n) === n && n > 8 && n < 0x300 + 8) {
        parts.push("[" + n + "]=1")
      }
    }
    return "{" + parts.join(",") + "}"
  }
  function luaKeyDownInitLiteral(arr) {
    if (!Array.isArray(arr)) return "{}"
    const parts = []
    for (let i = 0; i < arr.length; i++) {
      const n = Number(arr[i])
      if (isFinite(n) && Math.floor(n) === n && n > 8 && n < 0x300 + 8) {
        parts.push("[" + n + "]=hl.is_key_down(" + n + ")")
      }
    }
    return "{" + parts.join(",") + "}"
  }
  function luaRevokeSnippet(tokExpr) {
    return (
      'OMAKEYCASTR_REVOKED = OMAKEYCASTR_REVOKED or {} '
      + 'OMAKEYCASTR_REVOKED_Q = OMAKEYCASTR_REVOKED_Q or {} '
      + 'if ' + tokExpr + ' ~= "" and not OMAKEYCASTR_REVOKED[' + tokExpr + '] then '
      + 'OMAKEYCASTR_REVOKED[' + tokExpr + '] = true '
      + 'table.insert(OMAKEYCASTR_REVOKED_Q, ' + tokExpr + ') '
      + 'if #OMAKEYCASTR_REVOKED_Q > 32 then '
      + 'local old = table.remove(OMAKEYCASTR_REVOKED_Q, 1) '
      + 'if old then OMAKEYCASTR_REVOKED[old] = nil end end end '
    )
  }
  function buildLuaRegisterExpr(ownerToken, gen, policy) {
    if (!policy || policy.safe !== true) return ""
    const fifoPath = String(policy.fifo || "")
    const hs = String(policy.hs || "")
    if (!isValidPrivateFifo(fifoPath, hs)) return ""
    const tok = String(ownerToken || "").replace(/[^A-Za-z0-9_-]/g, "")
    const g = Math.floor(Number(gen) || 0)
    const ttl = root.luaLeaseSeconds
    const ttlMs = ttl * 1000
    const clientExp = Math.floor(Date.now() / 1000) + ttl
    const ctrlSet = luaIntSetLiteral(policy.ctrl)
    const laltSet = luaIntSetLiteral(policy.lalt)
    const superSet = luaIntSetLiteral(policy.super)
    const shiftSet = luaIntSetLiteral(policy.shift)
    const bareSet = luaIntSetLiteral(policy.bare)
    const blockedArr = Array.isArray(policy.blocked_hold) ? policy.blocked_hold : []
    const blockedSet = luaIntSetLiteral(blockedArr)
    const blockedInit = luaKeyDownInitLiteral(blockedArr)
    const allCmd = []
      .concat(Array.isArray(policy.ctrl) ? policy.ctrl : [])
      .concat(Array.isArray(policy.lalt) ? policy.lalt : [])
      .concat(Array.isArray(policy.super) ? policy.super : [])
    const allMods = allCmd.concat(Array.isArray(policy.shift) ? policy.shift : [])
    const modInit = luaKeyDownInitLiteral(allMods)
    const cmdSet = luaIntSetLiteral(allCmd)
    const blockCA = policy.block_ctrl_alt === true ? "true" : "false"
    return (
      'local TOK = "' + tok + '" local GEN = ' + g + ' local CEXP = ' + clientExp + ' '
      + 'local FIFO = "' + fifoPath + '" local HS = "' + hs + '" '
      + 'OMAKEYCASTR_REVOKED = OMAKEYCASTR_REVOKED or {} '
      + 'if OMAKEYCASTR_REVOKED[TOK] then return end '
      + 'if GEN <= (OMAKEYCASTR_GEN or 0) then return end '
      + 'if CEXP <= os.time() then return end '
      + 'if OMAKEYCASTR_OWNER and OMAKEYCASTR_OWNER ~= TOK then '
      + luaRevokeSnippet("OMAKEYCASTR_OWNER")
      + 'end '
      + 'if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end '
      + 'if OMAKEYCASTR_F then pcall(function() OMAKEYCASTR_F:close() end) OMAKEYCASTR_F = nil end '
      + 'OMAKEYCASTR_ACK = nil '
      + 'local F = io.open(FIFO, "r+") '
      + 'if not F then OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = 0 return end '
      + 'F:setvbuf("no") '
      + 'local HLINE = "R," .. TOK .. "," .. tostring(GEN) .. "," .. HS .. "\\n" '
      + 'if #HLINE > 128 then pcall(function() F:close() end) OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = 0 return end '
      + 'local okh = F:write(HLINE) '
      + 'if not okh then pcall(function() F:close() end) OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = 0 return end '
      + 'OMAKEYCASTR_F = F '
      + 'OMAKEYCASTR_OWNER = TOK '
      + 'OMAKEYCASTR_GEN = GEN '
      + 'OMAKEYCASTR_EXP = math.min(CEXP, os.time() + ' + ttl + ') '
      + 'local MAX_EVENTS = 128 local MAX_BYTES = 3072 '
      + 'local HS_LEN = #HLINE local HS_ACKED = false '
      + 'local SENT_SEQ = 0 local ACKED_SEQ = 0 local INFLIGHT_BYTES = HS_LEN local SENT_LEN = {} '
      + 'local CTL = ' + ctrlSet + ' local LA = ' + laltSet + ' local SUP = ' + superSet + ' '
      + 'local CM = ' + cmdSet + ' local SH = ' + shiftSet + ' local AL = ' + bareSet + ' '
      + 'local BSET = ' + blockedSet + ' local BH = ' + blockedInit + ' local BLOCK_CA = ' + blockCA + ' '
      + 'local M = ' + modInit + ' local SE = false local CE = {} '
      + 'local SP = {"polkit","pinentry","1password","bitwarden","keepass","enpass","dashlane","proton-pass","proton pass",'
      + '"keyring","kwallet","askpass","gpg-agent","incognito","inprivate","private browsing","sign in","log in",'
      + '"password","passphrase","passkey","two-factor","two factor","authentication required","unlock vault","verification code"} '
      + 'local function revoke_tok(tk) ' + luaRevokeSnippet("tk") + 'end '
      + 'local function drop_sub() if OMAKEYCASTR_OWNER == TOK and OMAKEYCASTR_GEN == GEN then '
      + 'revoke_tok(TOK) if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end '
      + 'if OMAKEYCASTR_F then pcall(function() OMAKEYCASTR_F:close() end) OMAKEYCASTR_F = nil end '
      + 'OMAKEYCASTR_ACK = nil OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = 0 end end '
      + 'OMAKEYCASTR_ACK = function(atk, agen, aseq, ah) '
      + 'if OMAKEYCASTR_REVOKED[TOK] or OMAKEYCASTR_OWNER ~= TOK or OMAKEYCASTR_GEN ~= GEN or OMAKEYCASTR_F ~= F then return false end '
      + 'if atk ~= TOK or agen ~= GEN or os.time() >= (OMAKEYCASTR_EXP or 0) then return false end '
      + 'if ah and not HS_ACKED then HS_ACKED = true INFLIGHT_BYTES = INFLIGHT_BYTES - HS_LEN if INFLIGHT_BYTES < 0 then INFLIGHT_BYTES = 0 end end '
      + 'if type(aseq) == "number" and aseq == math.floor(aseq) and aseq > ACKED_SEQ and aseq <= SENT_SEQ then '
      + 'for i = ACKED_SEQ + 1, aseq do local ln = SENT_LEN[i] if ln then INFLIGHT_BYTES = INFLIGHT_BYTES - ln SENT_LEN[i] = nil end end '
      + 'ACKED_SEQ = aseq if INFLIGHT_BYTES < 0 then INFLIGHT_BYTES = 0 end end '
      + 'return true end '
      + 'local function alive() '
      + 'if OMAKEYCASTR_REVOKED[TOK] or OMAKEYCASTR_OWNER ~= TOK or OMAKEYCASTR_GEN ~= GEN or OMAKEYCASTR_F ~= F or os.time() >= (OMAKEYCASTR_EXP or 0) then '
      + 'drop_sub() return false end return true end '
      + 'local function any_bh() for _, down in pairs(BH) do if down then return true end end return false end '
      + 'local function has_map(tb) for k, _ in pairs(tb) do if M[k] then return true end end return false end '
      + 'local function ch() if any_bh() then return false end if has_map(SUP) then return true end '
      + 'local c, a = has_map(CTL), has_map(LA) if BLOCK_CA and c and a then return false end return c or a end '
      + 'local function any_sh() for k, _ in pairs(SH) do if M[k] then return true end end return false end '
      + 'local function ws() '
      + 'local w = hl.get_active_window() '
      + 'if not w then '
      + 'local wk = hl.get_active_workspace() '
      + 'if wk and type(wk.windows) == "number" and wk.windows == 0 then return true end '
      + 'return false end '
      + 'local c = tostring(w.class or ""):lower() '
      + 'if c == "" then return false end '
      + 'local s = c .. " " .. tostring(w.title or ""):lower() '
      + 'for i = 1, #SP do if string.find(s, SP[i], 1, true) then return false end end '
      + 'return true end '
      + 'local function em(kc, st, t) '
      + 'if not F or OMAKEYCASTR_F ~= F then drop_sub() return end '
      + 'local nseq = SENT_SEQ + 1 '
      + 'local msg = tostring(nseq) .. "," .. tostring(kc) .. "," .. tostring(st) .. "," .. tostring(t) .. "\\n" '
      + 'if #msg > 48 or (SENT_SEQ - ACKED_SEQ) >= MAX_EVENTS or (INFLIGHT_BYTES + #msg) > MAX_BYTES then drop_sub() return end '
      + 'SENT_SEQ = nseq SENT_LEN[nseq] = #msg INFLIGHT_BYTES = INFLIGHT_BYTES + #msg '
      + 'local okw = F:write(msg) '
      + 'if not okw then drop_sub() end end '
      + 'local function arm() if type(hl.timer) ~= "function" then return end '
      + 'OMAKEYCASTR_TMR = hl.timer(function() '
      + 'OMAKEYCASTR_TMR = nil '
      + 'if OMAKEYCASTR_OWNER ~= TOK or OMAKEYCASTR_GEN ~= GEN then return end '
      + 'if os.time() >= (OMAKEYCASTR_EXP or 0) or OMAKEYCASTR_REVOKED[TOK] then drop_sub() else arm() end '
      + 'end, { timeout = ' + ttlMs + ', type = "oneshot" }) end '
      + 'OMAKEYCASTR_SUB = hl.on("input.keyboard.key", function(kc, t, st) '
      + 'if not alive() then return end '
      + 'if kc <= 8 or kc >= 776 then return end '
      + 'if st ~= 0 and st ~= 1 and st ~= 2 then return end '
      + 'if BSET[kc] then '
      + 'BH[kc] = (st ~= 0) '
      + 'if st == 1 then for k, _ in pairs(CE) do em(k, 0, t) CE[k] = nil end '
      + 'if SE then em(50, 0, t) SE = false end end '
      + 'return end '
      + 'if CM[kc] then '
      + 'local was = ch() M[kc] = (st ~= 0) '
      + 'if not ws() or any_bh() then '
      + 'if st == 0 and CE[kc] then em(kc, 0, t) CE[kc] = nil end '
      + 'if st == 0 and SE and not ch() then em(50, 0, t) SE = false end '
      + 'return end '
      + 'if st == 1 and not was and ch() and any_sh() and not SE then em(50, 1, t) SE = true end '
      + 'if st == 1 and not ch() then return end '
      + 'if st == 0 and not CE[kc] then return end '
      + 'CE[kc] = (st ~= 0) or nil em(kc, st, t) '
      + 'if st == 0 and SE and not ch() then em(50, 0, t) SE = false end '
      + 'return end '
      + 'if SH[kc] then '
      + 'M[kc] = (st ~= 0) '
      + 'if st == 0 and SE and not any_sh() then em(50, 0, t) SE = false '
      + 'elseif st == 1 and ch() and ws() and not SE then em(50, 1, t) SE = true end '
      + 'return end '
      + 'if any_bh() then return end '
      + 'if not ch() and not AL[kc] then return end '
      + 'if not ws() then return end '
      + 'em(kc, st, t) end) '
      + 'arm()'
    )
  }
  function buildLuaRenewExpr(ownerToken, gen) {
    const tok = String(ownerToken || "").replace(/[^A-Za-z0-9_-]/g, "")
    const g = Math.floor(Number(gen) || 0)
    const clientExp = Math.floor(Date.now() / 1000) + root.luaLeaseSeconds
    return (
      'local TOK = "' + tok + '" local GEN = ' + g + ' local CEXP = ' + clientExp + ' '
      + 'OMAKEYCASTR_REVOKED = OMAKEYCASTR_REVOKED or {} '
      + 'if OMAKEYCASTR_SUB and OMAKEYCASTR_F and not OMAKEYCASTR_REVOKED[TOK] and OMAKEYCASTR_OWNER == TOK and OMAKEYCASTR_GEN == GEN '
      + 'and os.time() < (OMAKEYCASTR_EXP or 0) and CEXP > os.time() then '
      + 'OMAKEYCASTR_EXP = math.min(CEXP, os.time() + ' + root.luaLeaseSeconds + ') '
      + 'elseif OMAKEYCASTR_OWNER == TOK and OMAKEYCASTR_GEN == GEN and os.time() >= (OMAKEYCASTR_EXP or 0) then '
      + luaRevokeSnippet("TOK")
      + 'if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end '
      + 'if OMAKEYCASTR_F then pcall(function() OMAKEYCASTR_F:close() end) OMAKEYCASTR_F = nil end '
      + 'OMAKEYCASTR_ACK = nil OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = 0 end'
    )
  }
  function buildLuaUnregisterExpr(ownerToken, gen) {
    const tok = String(ownerToken || "").replace(/[^A-Za-z0-9_-]/g, "")
    const g = Math.floor(Number(gen) || 0)
    return (
      'local TOK = "' + tok + '" local GEN = ' + g + ' '
      + luaRevokeSnippet("TOK")
      + 'if GEN > (OMAKEYCASTR_GEN or 0) then OMAKEYCASTR_GEN = GEN end '
      + 'if OMAKEYCASTR_OWNER == TOK or (OMAKEYCASTR_SUB and os.time() >= (OMAKEYCASTR_EXP or 0)) then '
      + 'if OMAKEYCASTR_SUB then OMAKEYCASTR_SUB:remove() OMAKEYCASTR_SUB = nil end '
      + 'if OMAKEYCASTR_F then pcall(function() OMAKEYCASTR_F:close() end) OMAKEYCASTR_F = nil end '
      + 'OMAKEYCASTR_ACK = nil OMAKEYCASTR_OWNER = nil OMAKEYCASTR_EXP = 0 end'
    )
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
    } catch (e) {
      console.warn("omakeycastr state parse error:", e)
    }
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

  function clearSocket2Policy() {
    root.socket2Policy = null
    root.socket2PolicyJson = ""
    root.socket2PolicySig = ""
    root.socket2Fifo = ""
    root.socket2Hs = ""
    root.socket2DeviceLayouts = ({})
    root.pendingPolicyNonce = ""
    root.pendingPolicyOwner = ""
    root.pendingPolicyGen = 0
  }

  function nextPolicyNonce() {
    root.policyNonceCounter++
    return Date.now().toString(36) + "_" + root.policyNonceCounter.toString(36) + "_" + Math.floor(Math.random() * 1e6).toString(36)
  }

  function newLuaOwnerToken() {
    return Date.now().toString(36) + "_" + Math.floor(Math.random() * 1e9).toString(36)
  }

  function nextLuaGen() {
    const g = Math.max(Date.now() * 1000, root.luaGenCounter + 1)
    root.luaGenCounter = g
    return g
  }

  function applyLua(luaExpr, isRenew) {
    if (!luaExpr) return
    if (hyprReplProc.running) {
      // Never queue stale renewals; stops/unregisters clear any pending register.
      if (isRenew === true) return
      root.pendingLua = luaExpr
      return
    }
    hyprReplProc.exitSeen = false
    hyprReplProc.command = ["hyprctl", "repl", luaExpr]
    hyprReplProc.running = true
  }

  function revokeLuaSub() {
    if (!root.luaSubRegistered && root.luaOwnerToken === "" && root.pendingLua === "") return
    const oldTok = root.luaOwnerToken
    const stopGen = nextLuaGen()
    root.pendingLua = ""
    root.luaSubRegistered = false
    root.luaOwnerToken = ""
    root.luaActiveGen = 0
    if (oldTok !== "") {
      applyLua(buildLuaUnregisterExpr(oldTok, stopGen), false)
    }
  }

  function registerLuaSubWithPolicy() {
    if (!root.isPrimaryHost || !root.wantLuaSub || !root.socket2PolicySafe) return
    const tok = newLuaOwnerToken()
    const gen = nextLuaGen()
    const expr = buildLuaRegisterExpr(tok, gen, root.socket2Policy)
    if (!expr) return
    root.pendingLua = ""
    root.pendingPolicyNonce = ""
    root.pendingPolicyOwner = ""
    root.pendingPolicyGen = 0
    root.luaOwnerToken = tok
    root.luaActiveGen = gen
    root.luaSubRegistered = true
    applyLua(expr, false)
  }

  function syncLuaSub() {
    if (!root.isPrimaryHost) return
    if (root.wantLuaSub) {
      registerLuaSubWithPolicy()
    } else {
      revokeLuaSub()
    }
  }

  function sendReaderControl(cmd) {
    if (!readerProc.running) return
    try {
      readerProc.write(String(cmd) + "\n")
    } catch (e) {}
  }

  function openAllKeysSetup() {
    root.activeTab = "display"
    bodyScroll.contentY = 0
    root.open()
    if (!root.directEvdevAvailable && !checkProc.running) {
      checkProc.running = true
    }
    root.highlightAllKeys = !(root.useEvdevBackend && root.wantsPrivateEvdev)
  }

  function activateHelperByUser() {
    root.pendingActivateHelperOnCheck = false
    root.highlightAllKeys = false
    root.authCancelled = false
    root.helperAuthCancelled = false
    root.helperMissing = false
    root.statusError = ""
    root.readerRestartAttempts = 0
    root.readerRetryCooldown = false
    readerRestartTimer.stop()
    root.userInitiatedCasting = true
    root.awaitingPkexecPrompt = true
    root.sessionAllowPkexec = true
    root.helperOptInActive = true
    if (!root.casting) root.setCasting(true)
  }

  function requestPrivateCaptureByUser() {
    if (!root.casting || root.directEvdevAvailable) return
    if (root.helperInstalled) {
      root.activateHelperByUser()
      return
    }
    // helperInstalled may be stale if the user just ran `sudo install` in a terminal.
    root.statusError = ""
    root.authCancelled = false
    root.helperAuthCancelled = false
    root.helperMissing = false
    root.readerRestartAttempts = 0
    root.readerRetryCooldown = false
    readerRestartTimer.stop()
    root.pendingActivateHelperOnCheck = true
    if (!checkProc.running) checkProc.running = true
  }

  function scheduleBusRecovery() {
    if (!root.isPrimaryHost || !root.wantReader || !root.useHyprlandBus || root.effectivePaused || root.socket2PolicyUnsafe) return
    if (root.busRecoverAttempts >= 3 || busRecoverTimer.running) return
    root.busRecoverAttempts++
    busRecoverTimer.restart()
  }

  function setCasting(enabled) {
    const want = enabled === true
    if (want) {
      root.authCancelled = false
      root.helperAuthCancelled = false
      root.helperMissing = false
      root.pendingActivateHelperOnCheck = false
      root.busRecoverAttempts = 0
      busRecoverTimer.stop()
      root.readerRestartAttempts = 0
      root.readerRetryCooldown = false
      readerRestartTimer.stop()
      root.userInitiatedCasting = true
      if (root.wantsPrivateEvdev && !root.directEvdevAvailable) {
        if (root.helperInstalled) {
          root.awaitingPkexecPrompt = true
          root.sessionAllowPkexec = true
          root.helperOptInActive = true
        } else {
          // helperInstalled may be stale if the user just ran `sudo install` in a terminal.
          root.pendingActivateHelperOnCheck = true
          if (!checkProc.running) checkProc.running = true
        }
      }
      root.statusError = ""
    } else {
      root.userInitiatedCasting = false
      root.pendingActivateHelperOnCheck = false
      root.awaitingPkexecPrompt = false
      root.highlightAllKeys = false
      root.busRecoverAttempts = 0
      busRecoverTimer.stop()
      root.sessionAllowPkexec = false
      root.helperOptInActive = false
      root.helperAuthCancelled = false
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
    focusClearTimer.stop()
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
    root.statusError = ""
    root.highlightAllKeys = false
    root.authCancelled = false
    root.helperAuthCancelled = false
    root.helperMissing = false
    root.socket2PolicyReason = ""
    root.readerRestartAttempts = 0
    root.readerRetryCooldown = false
    readerRestartTimer.stop()
    root.userClickedRecheck = true
    if (!checkProc.running) checkProc.running = true
  }

  function copyIpcCommand() {
    if (copyIpcProc.running) return
    copyIpcProc.running = true
  }

  function copyHelperCommand() {
    if (copyHelperProc.running) return
    copyHelperProc.running = true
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
    let cfg = isTestPreview === true ? baseCfg : Model.applyBrowserPrivacy(baseCfg, root.browserFocused)
    if (isTestPreview !== true && root.emptyWorkspaceConfirmed) {
      cfg = Object.assign({}, cfg, { displayMode: "command", svelteDisplayAll: false, minimalDisplayAll: false })
    }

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

  function handleReaderLine(line, fromCheck) {
    const isCheck = fromCheck === true
    const obj = Model.parseReaderLine(line)
    if (!obj) return
    if (obj.type === "status") {
      const wasUserRecheck = isCheck && (root.userClickedRecheck || root.pendingActivateHelperOnCheck)
      if (isCheck) {
        root.userClickedRecheck = false
        root.pendingActivateHelperOnCheck = false
      }
      if (obj.evdevAvailable !== undefined && obj.mode !== "hyprland-bus") {
        root.directEvdevAvailable = obj.evdevAvailable === true
      }
      if (obj.helperInstalled !== undefined) root.helperInstalled = obj.helperInstalled === true
      if (obj.ok === true) {
        root.authRequired = false
        root.authCancelled = false
        root.helperMissing = false
        root.statusError = ""
        if (!isCheck) {
          root.readerRestartAttempts = 0
          root.readerMode = Model.sanitizeText(obj.mode || "", 24)
          root.deviceCount = Number(obj.devices || 0)
          if (obj.mode !== "hyprland-bus") {
            root.helperAuthCancelled = false
            root.awaitingPkexecPrompt = false
          }
        }
        root.activeLayout = Model.sanitizeText(obj.layout || "us", 24)
      } else if (obj.reason === "helper_not_installed") {
        root.helperMissing = !root.luaBusSupported
        root.authRequired = false
        root.helperAuthCancelled = false
        root.awaitingPkexecPrompt = false
        root.sessionAllowPkexec = false
        root.helperOptInActive = false
        if (!root.luaBusSupported) {
          root.userInitiatedCasting = false
          root.statusError = Model.sanitizeText(obj.detail || "", 160)
          if (root.casting) root.casting = false
        }
      } else if (obj.reason === "pkexec_required") {
        if (!isCheck && root.readerCommandRestarting) return
        root.helperMissing = false
        root.authRequired = true
        root.statusError = Model.sanitizeText(obj.detail || "", 160)
        if (isCheck) {
          if (wasUserRecheck && root.wantsPrivateEvdev && !root.directEvdevAvailable && !root.authCancelled) {
            root.activateHelperByUser()
          }
        } else {
          // Never crash-loop readerProc if pkexec wasn't explicitly authorized for this spawn.
          root.awaitingPkexecPrompt = false
          root.sessionAllowPkexec = false
          root.helperOptInActive = false
        }
      } else if (obj.reason === "auth_cancelled") {
        if (!isCheck && root.readerCommandRestarting) return
        root.authRequired = true
        root.authCancelled = !root.luaBusSupported
        root.helperAuthCancelled = root.luaBusSupported
        root.awaitingPkexecPrompt = false
        root.sessionAllowPkexec = false
        root.helperOptInActive = false
        root.userInitiatedCasting = false
        root.statusError = Model.sanitizeText(obj.detail || "Authorization cancelled.", 160)
        if (!root.luaBusSupported && root.casting) root.casting = false
      } else if (obj.reason === "helper_exited") {
        if (!isCheck && root.readerCommandRestarting) return
        root.awaitingPkexecPrompt = false
        root.sessionAllowPkexec = false
        root.helperOptInActive = false
        root.userInitiatedCasting = false
        root.statusError = Model.sanitizeText(obj.detail || "Capture helper exited unexpectedly.", 160)
        if (!root.luaBusSupported && root.casting) root.casting = false
      } else {
        root.statusError = Model.sanitizeText(obj.detail || obj.reason || "Input reader error", 160)
        if (root.useHyprlandBus) {
          root.revokeLuaSub()
          root.clearSocket2Policy()
        }
        if (root.casting && obj.reason !== "no_devices") root.casting = false
      }
      return
    }
    if (obj.type === "socket2_policy") {
      root.pendingPolicyNonce = ""
      root.pendingPolicyOwner = ""
      root.pendingPolicyGen = 0
      const nextSig = typeof obj.sig === "string" ? obj.sig : ""
      const nextFifo = typeof obj.fifo === "string" ? obj.fifo : ""
      const nextHs = typeof obj.hs === "string" ? obj.hs : ""
      if (obj.safe === true && nextSig !== "" && root.isValidPrivateFifo(nextFifo, nextHs)) {
        const comparable = Object.assign({}, obj)
        delete comparable.nonce
        const nextJson = JSON.stringify(comparable)
        const changed = nextSig !== root.socket2PolicySig || nextFifo !== root.socket2Fifo || nextHs !== root.socket2Hs || nextJson !== root.socket2PolicyJson
        const wasRegistered = root.luaSubRegistered
        root.socket2PolicyJson = nextJson
        root.socket2PolicySig = nextSig
        root.socket2Fifo = nextFifo
        root.socket2Hs = nextHs
        root.socket2DeviceLayouts = (obj.deviceLayouts && typeof obj.deviceLayouts === "object") ? obj.deviceLayouts : ({})
        root.socket2PolicyUnsafe = false
        root.socket2PolicyReason = ""
        root.busRecoverAttempts = 0
        busRecoverTimer.stop()
        root.socket2Policy = obj
        if (root.isPrimaryHost && root.wantLuaSub && (wasRegistered ? changed : !root.luaSubRegistered)) {
          registerLuaSubWithPolicy()
        }
      } else {
        root.revokeLuaSub()
        root.clearSocket2Policy()
        if (obj.reason === "private_transport_closed" || obj.reason === "private_transport_error" || obj.reason === "transport_handshake_timeout") {
          root.scheduleBusRecovery()
        } else {
          root.socket2PolicyUnsafe = true
          root.socket2PolicyReason = Model.sanitizeText(obj.reason || "", 48)
        }
      }
      return
    }
    if (obj.type === "socket2_policy_ack") {
      if (obj.safe !== true) {
        root.revokeLuaSub()
        root.clearSocket2Policy()
        root.socket2PolicyUnsafe = true
        return
      }
      const ackNonce = typeof obj.nonce === "string" ? obj.nonce : ""
      if (root.pendingPolicyNonce === "" || ackNonce !== root.pendingPolicyNonce) return
      const ackSig = typeof obj.sig === "string" ? obj.sig : ""
      const expectedOwner = root.pendingPolicyOwner
      const expectedGen = root.pendingPolicyGen
      root.pendingPolicyNonce = ""
      root.pendingPolicyOwner = ""
      root.pendingPolicyGen = 0
      if (!root.socket2PolicySafe || root.socket2PolicySig === "" || ackSig !== root.socket2PolicySig) {
        root.revokeLuaSub()
        root.clearSocket2Policy()
        root.socket2PolicyUnsafe = true
        return
      }
      if (root.isPrimaryHost && root.wantLuaSub && root.luaSubRegistered
          && root.luaOwnerToken !== "" && root.luaOwnerToken === expectedOwner
          && root.luaActiveGen > 0 && root.luaActiveGen === expectedGen) {
        root.applyLua(root.buildLuaRenewExpr(root.luaOwnerToken, root.luaActiveGen), true)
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
      if (root.activeMods.length > 0) root.activeMods = []
      if (root.sessionLocked || root.sensitiveFocused) {
        clearPills()
      } else if (root.pills.length > 0 || root.ripples.length > 0) {
        // Capture pauses immediately (fail closed), but keep already-visible
        // historical bezels for 350ms so brief window-spawn focus handoffs
        // (e.g. Super + Enter opening a terminal) don't wipe them mid-linger.
        focusClearTimer.restart()
      }
      root.revokeLuaSub()
      root.clearSocket2Policy()
      sendReaderControl("pause")
    } else {
      focusClearTimer.stop()
      if (root.wantReader) {
        sendReaderControl("resume")
        if (root.useHyprlandBus) sendReaderControl("reload_keymap")
      }
    }
  }

  onFocusSafeForShortcutsChanged: {
    if (focusSafeForShortcuts) {
      focusPauseTimer.stop()
      root.focusUnknownPaused = false
    } else if (root.sessionLocked || root.sensitiveFocused || !root.casting) {
      focusPauseTimer.stop()
      root.focusUnknownPaused = true
    } else {
      // Absorb single-packet IPC ordering gaps (openwindow/closewindow vs
      // activewindow) without tearing down the FIFO or dropping the first shortcut.
      focusPauseTimer.restart()
    }
  }

  onSensitiveFocusedChanged: {
    if (root.isPrimaryHost && sensitiveFocused) clearPills()
  }

  onBrowserPrivacyActiveChanged: {
    if (root.isPrimaryHost && browserPrivacyActive) clearPills()
  }

  onSessionLockedChanged: {
    if (sessionLocked) {
      clearPills()
      root.userInitiatedCasting = false
      root.pendingActivateHelperOnCheck = false
      root.awaitingPkexecPrompt = false
      root.highlightAllKeys = false
      root.helperAuthCancelled = false
      root.busRecoverAttempts = 0
      busRecoverTimer.stop()
      root.sessionAllowPkexec = false
      root.helperOptInActive = false
    } else {
      root.busRecoverAttempts = 0
      busRecoverTimer.stop()
      root.readerRestartAttempts = 0
      root.readerRetryCooldown = false
      root.readerCommandRestarting = false
    }
  }

  onWantsPrivateEvdevChanged: {
    if (root.primarySettled && root.isPrimaryHost && root.wantsPrivateEvdev && !root.directEvdevAvailable && !checkProc.running) {
      checkProc.running = true
    }
    if (!root.wantsPrivateEvdev) {
      root.pendingActivateHelperOnCheck = false
      root.awaitingPkexecPrompt = false
      root.helperAuthCancelled = false
      if (root.helperOptInActive || root.sessionAllowPkexec) {
        root.sessionAllowPkexec = false
        root.helperOptInActive = false
      }
    }
  }

  onUseEvdevBackendChanged: {
    if (useEvdevBackend && root.wantsPrivateEvdev) root.highlightAllKeys = false
  }

  onWantLuaSubChanged: syncLuaSub()

  onIsPrimaryHostChanged: {
    if (!isPrimaryHost) {
      primarySettleTimer.stop()
      luaLeaseTimer.stop()
      revokeLuaSub()
      root.clearSocket2Policy()
      root.primarySettled = false
      root.pills = []
      root.ripples = []
      root.activeMods = []
      pruneTimer.stop()
      rippleTimer.stop()
      focusClearTimer.stop()
      focusPauseTimer.stop()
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
    busRecoverTimer.stop()
    luaLeaseTimer.stop()
    focusClearTimer.stop()
    focusPauseTimer.stop()
    revokeLuaSub()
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
      root.revokeLuaSub()
      root.clearSocket2Policy()
      root.sessionAllowPkexec = false
      root.sessionStartPaused = false
      root.readerCommandRestarting = false
      root.readerRetryCooldown = false
      root.terminalAuthPaused = false
      readerRestartTimer.stop()
    }
  }

  onReaderCommandChanged: {
    if (!root.wantReader) return
    root.readerRestartAttempts = 0
    root.readerRetryCooldown = false
    readerRestartTimer.stop()
    if (readerProc.running) {
      root.revokeLuaSub()
      root.clearSocket2Policy()
      root.sessionStartPaused = root.effectivePaused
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

  // Brief settle timer so async openwindow/closewindow vs activewindow packet
  // ordering never flaps effectivePaused and tears down the listener mid-launch.
  Timer {
    id: focusPauseTimer
    interval: 80
    repeat: false
    running: false
    onTriggered: {
      if (!root.focusSafeForShortcuts) root.focusUnknownPaused = true
    }
  }

  // Clears already-visible bezels if focus remains unknown past a brief
  // window-launch/focus-handoff gap. Capture itself still pauses at 0ms.
  Timer {
    id: focusClearTimer
    interval: 350
    repeat: false
    running: false
    onTriggered: {
      if (!root.focusSafeForShortcuts || root.sessionLocked || root.sensitiveFocused) {
        root.clearPills()
      }
    }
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
    id: copyHelperResetTimer
    interval: 1600
    repeat: false
    running: false
    onTriggered: root.copiedHelper = false
  }

  Timer {
    id: primarySettleTimer
    interval: 120
    repeat: false
    running: false
    onTriggered: {
      root.primarySettled = root.isPrimaryHost
      root.focusUnknownPaused = !root.focusSafeForShortcuts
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

  // Bounded recovery if the private FIFO transport drops or a lease ack times out
  // under heavy window-launch load. Never retries unsafe keyboard policies.
  Timer {
    id: busRecoverTimer
    interval: 900
    repeat: false
    running: false
    onTriggered: {
      if (root.isPrimaryHost && root.wantReader && root.useHyprlandBus && !root.effectivePaused && !root.socket2PolicyUnsafe && !root.socket2PolicySafe) {
        root.sendReaderControl("reload_keymap")
      }
    }
  }

  // Verifies attached keyboards via the reader before renewing the Hyprland Lua
  // listener lease. Never renews from cached policy; if a prior check_policy
  // went unanswered or the policy changed/failed, revokes or re-registers.
  Timer {
    id: luaLeaseTimer
    interval: 3000
    repeat: true
    running: root.isPrimaryHost && root.wantLuaSub && root.luaSubRegistered && root.luaOwnerToken !== ""
    onTriggered: {
      if (!root.wantLuaSub || root.luaOwnerToken === "" || root.luaActiveGen <= 0 || root.socket2PolicySig === "") return
      if (root.pendingPolicyNonce !== "") {
        root.revokeLuaSub()
        root.clearSocket2Policy()
        root.scheduleBusRecovery()
        return
      }
      const nonce = root.nextPolicyNonce()
      root.pendingPolicyNonce = nonce
      root.pendingPolicyOwner = root.luaOwnerToken
      root.pendingPolicyGen = root.luaActiveGen
      root.sendReaderControl("check_policy " + nonce)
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
      onRead: function(line) { root.handleReaderLine(line, false) }
    }
    stderr: SplitParser {
      onRead: function(line) { console.warn("omakeycastr reader:", line) }
    }
    onExited: function() {
      root.terminalAuthPaused = false
      root.revokeLuaSub()
      root.clearSocket2Policy()
      if (root.readerCommandRestarting) {
        Qt.callLater(function() {
          if (root) root.readerCommandRestarting = false
        })
        return
      }
      root.awaitingPkexecPrompt = false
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
        root.luaOwnerToken = ""
        root.luaActiveGen = 0
      }
      if (root.pendingLua !== "") {
        const nextLua = root.pendingLua
        root.pendingLua = ""
        root.applyLua(nextLua, false)
      }
    }
  }

  Connections {
    target: Hyprland
    enabled: root.isPrimaryHost

    function onRawEvent(event) {
      if (!event) return
      if (event.name === "activewindow") {
        const raw = String(event.data || "")
        const comma = raw.indexOf(",")
        const cls = comma === -1 ? raw : raw.slice(0, comma)
        const ttl = comma === -1 ? "" : raw.slice(comma + 1)
        const changed = cls !== root.ipcActiveClass || ttl !== root.ipcActiveTitle
        root.ipcActiveClass = cls
        root.ipcActiveTitle = ttl
        root.ipcFocusSeeded = true
        if (changed && root.terminalAuthPaused) root.sendReaderControl("check_auth")
        return
      }
      if (event.name === "windowtitlev2") {
        const raw = String(event.data || "")
        const comma = raw.indexOf(",")
        const addr = comma === -1 ? "" : raw.slice(0, comma).replace(/^0x/, "")
        const curAddr = root.ipcActiveAddress !== ""
          ? root.ipcActiveAddress
          : (root.hyprIpcObj ? String(root.hyprIpcObj.address || "").replace(/^0x/, "") : "")
        if (comma !== -1 && curAddr !== "" && curAddr === addr) {
          root.ipcActiveTitle = raw.slice(comma + 1)
        }
        return
      }
      if (event.name === "activewindowv2") {
        const addr = String(event.data || "").trim().replace(/^0x/, "")
        root.ipcActiveAddress = addr
        if (addr === "") {
          root.ipcActiveClass = ""
          root.ipcActiveTitle = ""
          root.ipcFocusSeeded = true
          if (root.terminalAuthPaused) root.sendReaderControl("check_auth")
        }
        return
      }
      if (root.useHyprlandBus && event.name === "activelayout") {
        // fcitx5 re-announces the same active layout on every window open/close;
        // only revoke immediately when the layout actually changes or the device is new.
        const raw = String(event.data || "")
        const comma = raw.indexOf(",")
        const dev = comma === -1 ? "" : raw.slice(0, comma).trim()
        const lay = comma === -1 ? "" : raw.slice(comma + 1).trim()
        const known = dev !== "" && root.socket2DeviceLayouts && root.socket2DeviceLayouts[dev]
        if (root.luaSubRegistered && known && known.toLowerCase() === lay.toLowerCase()) {
          if (root.wantLuaSub && root.pendingPolicyNonce === "" && root.luaOwnerToken !== "" && root.luaActiveGen > 0) {
            const nonce = root.nextPolicyNonce()
            root.pendingPolicyNonce = nonce
            root.pendingPolicyOwner = root.luaOwnerToken
            root.pendingPolicyGen = root.luaActiveGen
            root.sendReaderControl("check_policy " + nonce)
          }
          return
        }
        root.revokeLuaSub()
        root.clearSocket2Policy()
        if (root.wantReader && !root.effectivePaused) {
          root.sendReaderControl("reload_keymap")
        }
        return
      }
      if (root.useHyprlandBus && event.name === "configreloaded") {
        root.revokeLuaSub()
        root.clearSocket2Policy()
        if (root.wantReader && !root.effectivePaused) {
          root.sendReaderControl("reload_keymap")
        }
      }
    }
  }

  Timer {
    id: checkWatchdogTimer
    interval: 2500
    repeat: false
    running: checkProc.running
    onTriggered: {
      if (checkProc.running) {
        checkProc.running = false
        root.userClickedRecheck = false
        root.pendingActivateHelperOnCheck = false
      }
    }
  }

  Process {
    id: checkProc
    running: false
    command: ["python3", root.readerPath, "--check"]
    stdout: SplitParser {
      onRead: function(line) { root.handleReaderLine(line, true) }
    }
    onExited: function(exitCode) {
      if (exitCode !== 0) {
        root.userClickedRecheck = false
        root.pendingActivateHelperOnCheck = false
      }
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

  Process {
    id: copyHelperProc
    running: false
    command: ["wl-copy", root.helperInstallCommand]
    onExited: function(exitCode) {
      if (exitCode === 0) {
        root.copiedHelper = true
        copyHelperResetTimer.restart()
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
        function setupAllKeys(): void { root.openAllKeysSetup() }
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
          : ((!root.focusSafeForShortcuts || root.sensitiveFocused) && root.casting
            ? strings.t("bar.tooltip.paused")
            : (root.mouseNeedsOptionalHelper && root.casting
              ? strings.t("bar.tooltip.needsauth")
              : (root.emptyWorkspaceConfirmed && root.casting
                ? strings.t("bar.tooltip.emptyws")
                : (root.browserPrivacyActive && root.casting
                  ? strings.t("bar.tooltip.browser")
                  : (root.casting ? strings.t("bar.tooltip.on") : strings.t("bar.tooltip.off"))))))))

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
    property string highlightValue: ""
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

        Rectangle {
          id: optHighlight
          readonly property bool pulsing: strip.highlightValue !== "" && strip.highlightValue === optBtn.modelData.value
          visible: pulsing
          anchors.fill: parent
          anchors.margins: -Math.max(1, Commons.Style.space(2))
          radius: Commons.Style.cornerRadius
          color: "transparent"
          border.width: Math.max(2, Commons.Style.space(2))
          border.color: strip.accent
          SequentialAnimation on opacity {
            running: optHighlight.pulsing && root.popupOpen
            loops: Animation.Infinite
            NumberAnimation { from: 1.0; to: 0.35; duration: 550; easing.type: Easing.InOutSine }
            NumberAnimation { from: 0.35; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
          }
        }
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
      if (!open) {
        root.highlightAllKeys = false
      } else if (root.isPrimaryHost && !checkProc.running && (!root.casting || (!root.directEvdevAvailable && root.wantsPrivateEvdev && !root.helperInstalled))) {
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
                : (!root.focusSafeForShortcuts && root.casting
                  ? strings.t("popup.subtitle.focusunknown")
                  : (root.sensitiveFocused && root.casting
                    ? strings.t("popup.subtitle.paused")
                    : (root.mouseNeedsOptionalHelper && root.casting
                      ? strings.t("popup.subtitle.needsauth")
                      : (root.emptyWorkspaceConfirmed && root.casting
                        ? strings.t("popup.subtitle.emptyws")
                        : (root.browserPrivacyActive && root.casting
                          ? strings.t("popup.subtitle.browser")
                          : (root.casting ? strings.t("popup.subtitle.on") : strings.t("popup.subtitle.off")))))))
              color: (root.sensitiveFocused || !root.focusSafeForShortcuts) && root.casting ? root.panelUrgentColor : root.panelMutedColor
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
          visible: root.helperMissing || root.authCancelled || root.helperAuthCancelled || root.mouseNeedsOptionalHelper
          width: parent.width
          radius: Commons.Style.cornerRadius
          padding: Commons.Style.space(10)
          color: Commons.Util.alpha((root.authCancelled || root.helperAuthCancelled || root.helperMissing) ? root.panelUrgentColor : root.panelAccentColor, 0.12)
          borderSpec: Commons.Border.flat(Commons.Util.alpha((root.authCancelled || root.helperAuthCancelled || root.helperMissing) ? root.panelUrgentColor : root.panelAccentColor, 0.55), Math.max(1, Commons.Style.space(1)))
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
                : ((root.authCancelled || root.helperAuthCancelled)
                  ? strings.t("popup.perm.cancelled.title")
                  : (root.helperInstalled ? strings.t("popup.perm.title") : strings.t("popup.perm.optional.title")))
              color: (root.authCancelled || root.helperAuthCancelled || root.helperMissing) ? root.panelUrgentColor : root.panelAccentColor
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
                  : (root.helperAuthCancelled
                    ? strings.t("popup.perm.helpercancelled.body")
                    : (root.helperInstalled ? strings.t("popup.perm.body") : strings.t("popup.perm.optional.body"))))
              color: root.panelTextColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
            }

            Text {
              visible: root.socket2PolicyUnsafe && root.socket2PolicyReason !== ""
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WrapAnywhere
              text: strings.t("popup.perm.reason").arg(root.socket2PolicyReason)
              color: root.panelMutedColor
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
                id: recheckBtn
                text: checkProc.running
                  ? strings.t("popup.perm.rechecking")
                  : (root.awaitingPkexecPrompt
                    ? strings.t("popup.perm.authorizing")
                    : strings.t("popup.perm.recheck"))
                bordered: true
                foreground: root.panelTextColor
                accent: root.panelAccentColor
                fontFamily: root.panelFontFamily
                fontSize: Commons.Style.font.caption
                onClicked: root.recheckPermissions()

                Rectangle {
                  visible: root.highlightRecheckTarget
                  anchors.fill: parent
                  anchors.margins: -Math.max(1, Commons.Style.space(2))
                  radius: Commons.Style.cornerRadius
                  color: "transparent"
                  border.width: Math.max(2, Commons.Style.space(2))
                  border.color: root.panelAccentColor
                  SequentialAnimation on opacity {
                    running: root.highlightRecheckTarget && root.popupOpen
                    loops: Animation.Infinite
                    NumberAnimation { from: 1.0; to: 0.35; duration: 550; easing.type: Easing.InOutSine }
                    NumberAnimation { from: 0.35; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                  }
                }
              }

              Button {
                id: copyHelperBtn
                visible: root.helperMissing || (root.mouseNeedsOptionalHelper && !root.helperInstalled)
                text: root.copiedHelper ? strings.t("popup.perm.copied") : strings.t("popup.perm.copy")
                bordered: true
                foreground: root.panelTextColor
                accent: root.panelAccentColor
                fontFamily: root.panelFontFamily
                fontSize: Commons.Style.font.caption
                onClicked: root.copyHelperCommand()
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
            const nextTab = val === "general" ? "general" : "display"
            if (nextTab !== "display") root.highlightAllKeys = false
            root.activeTab = nextTab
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
                    const nextMouse = Model.normalizeMouseMode(mouseBtn.modelData.value)
                    root.mouseMode = nextMouse
                    root.saveState()
                    if (nextMouse !== "none") root.requestPrivateCaptureByUser()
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
              highlightValue: root.highlightAllKeys && !root.highlightRecheckTarget ? "all" : ""
              options: [
                { value: "command", label: strings.t("popup.mode.command") },
                { value: "modified", label: strings.t("popup.mode.modified") },
                { value: "all", label: strings.t("popup.mode.all") }
              ]
              onChosen: function(val) {
                const nextMode = Model.normalizeDisplayMode(val)
                root.displayMode = nextMode
                root.saveState()
                if (nextMode === "all") {
                  root.highlightAllKeys = false
                  root.requestPrivateCaptureByUser()
                }
              }
            }

            Text {
              visible: root.highlightAllKeys && !root.highlightRecheckTarget && root.visualizer === "default"
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: strings.t("popup.perm.highlighthint")
              color: root.panelAccentColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
              font.bold: true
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
          Column {
            visible: root.visualizer === "svelte"
            width: parent.width
            spacing: Commons.Style.space(3)

            Item {
              width: parent.width
              implicitHeight: Math.max(svelteAllText.implicitHeight, svelteAllSwitch.implicitHeight)

              Row {
                anchors.fill: parent
                spacing: Commons.Style.space(8)

                Text {
                  id: svelteAllText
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
                    const nextAll = !root.svelteDisplayAll
                    root.svelteDisplayAll = nextAll
                    root.saveState()
                    if (nextAll) {
                      root.highlightAllKeys = false
                      root.requestPrivateCaptureByUser()
                    }
                  }
                }
              }

              Rectangle {
                visible: root.highlightAllKeys && !root.highlightRecheckTarget && root.visualizer === "svelte"
                anchors.fill: parent
                anchors.margins: -Math.max(2, Commons.Style.space(3))
                radius: Commons.Style.cornerRadius
                color: "transparent"
                border.width: Math.max(2, Commons.Style.space(2))
                border.color: root.panelAccentColor
                SequentialAnimation on opacity {
                  running: root.highlightAllKeys && !root.highlightRecheckTarget && root.visualizer === "svelte" && root.popupOpen
                  loops: Animation.Infinite
                  NumberAnimation { from: 1.0; to: 0.35; duration: 550; easing.type: Easing.InOutSine }
                  NumberAnimation { from: 0.35; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                }
              }
            }

            Text {
              visible: root.highlightAllKeys && !root.highlightRecheckTarget && root.visualizer === "svelte"
              textFormat: Text.PlainText
              width: parent.width
              wrapMode: Text.WordWrap
              text: strings.t("popup.perm.highlighthint")
              color: root.panelAccentColor
              font.family: root.panelFontFamily
              font.pixelSize: Commons.Style.font.caption
              font.bold: true
            }
          }

          // KEY STYLE (Hyprland Bindings vs Symbols — applies to Default, Svelte & Minimal across all display modes)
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
                { value: "text", label: strings.t("popup.style.text") },
                { value: "symbols", label: strings.t("popup.style.symbols") }
              ]
              onChosen: function(val) {
                root.symbolStyle = Model.normalizeSymbolStyle(val)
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
                      else {
                        const nextAll = !root.minimalDisplayAll
                        root.minimalDisplayAll = nextAll
                        root.saveState()
                        if (nextAll) {
                          root.highlightAllKeys = false
                          root.requestPrivateCaptureByUser()
                        }
                        return
                      }
                      root.saveState()
                    }

                    Rectangle {
                      id: minHighlight
                      readonly property bool pulsing: minKeyBtn.modelData.key === "all" && root.highlightAllKeys && !root.highlightRecheckTarget && root.visualizer === "minimal"
                      visible: pulsing
                      anchors.fill: parent
                      anchors.margins: -Math.max(1, Commons.Style.space(2))
                      radius: Commons.Style.cornerRadius
                      color: "transparent"
                      border.width: Math.max(2, Commons.Style.space(2))
                      border.color: root.panelAccentColor
                      SequentialAnimation on opacity {
                        running: minHighlight.pulsing && root.popupOpen
                        loops: Animation.Infinite
                        NumberAnimation { from: 1.0; to: 0.35; duration: 550; easing.type: Easing.InOutSine }
                        NumberAnimation { from: 0.35; to: 1.0; duration: 550; easing.type: Easing.InOutSine }
                      }
                    }
                  }
                }
              }

              Text {
                visible: root.highlightAllKeys && !root.highlightRecheckTarget && root.visualizer === "minimal"
                textFormat: Text.PlainText
                width: parent.width
                wrapMode: Text.WordWrap
                text: strings.t("popup.perm.highlighthint")
                color: root.panelAccentColor
                font.family: root.panelFontFamily
                font.pixelSize: Commons.Style.font.caption
                font.bold: true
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
