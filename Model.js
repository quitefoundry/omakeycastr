// Pure state, formatting, and fade-lifecycle model for OmaKeyCastr (io.github.quitefoundry.omakeycastr).

var MOD_ORDER = ["ctrl", "alt", "shift", "super"]
var SVELTE_MOD_ORDER = ["shift", "ctrl", "alt", "super"]

var MOD_SYMBOLS = {
  ctrl: "⌃",
  alt: "⌥",
  shift: "⇧",
  super: "⌘"
}

var MOD_TEXT = {
  super: "Super",
  ctrl: "Ctrl",
  alt: "Alt",
  shift: "Shift"
}

// Generalized key symbols with KeyCastr modifier/navigation glyphs and clear PC keycap labels.
var KEY_SYMBOLS = {
  Return: "↩",
  BackSpace: "⌫",
  Tab: "⇥",
  Escape: "Esc",
  Space: "󱁐",
  Delete: "⌦",
  Insert: "Ins",
  Home: "Home",
  End: "End",
  PageUp: "PgUp",
  PageDown: "PgDn",
  Up: "↑",
  Down: "↓",
  Left: "←",
  Right: "→",
  CapsLock: "⇪",
  NumLock: "Num",
  ScrollLock: "ScrLk",
  Pause: "Pause",
  Menu: "Menu",
  Print: "PrtSc",
  Ctrl: "⌃",
  Alt: "⌥",
  Shift: "⇧",
  Super: "⌘",
  AltGr: "AltGr",
  Fn: "Fn",
  FnLock: "FnLk"
}

var KEY_TEXT = {
  Return: "Enter",
  BackSpace: "Backspace",
  Tab: "Tab",
  Escape: "Esc",
  Space: "Space",
  Delete: "Del",
  Insert: "Ins",
  Home: "Home",
  End: "End",
  PageUp: "PgUp",
  PageDown: "PgDn",
  Up: "Up",
  Down: "Down",
  Left: "Left",
  Right: "Right",
  CapsLock: "Caps",
  NumLock: "Num",
  ScrollLock: "ScrLk",
  Pause: "Pause",
  Menu: "Menu",
  Print: "PrtSc",
  Ctrl: "Ctrl",
  Alt: "Alt",
  Shift: "Shift",
  Super: "Super",
  AltGr: "AltGr",
  Fn: "Fn",
  FnLock: "FnLock"
}

var SENSITIVE_PATTERNS = [
  "polkit",
  "pinentry",
  "1password",
  "bitwarden",
  "keepass",
  "enpass",
  "dashlane",
  "proton-pass",
  "proton pass",
  "gnome-keyring",
  "kwallet",
  "ssh-askpass",
  "gcr-prompter",
  "gpg-agent",
  "incognito",
  "inprivate",
  "private browsing",
  "sign in",
  "log in",
  "passkey",
  "two-factor",
  "two factor",
  "authentication required",
  "unlock keyring",
  "unlock vault",
  "enter password",
  "enter passphrase",
  "create account",
  "reset password",
  "change password",
  "forgot password",
  "verify your identity",
  "verification code"
]

var BROWSER_APP_IDS = [
  "google-chrome",
  "chromium",
  "chrome-",
  "brave-browser",
  "com.brave.",
  "firefox",
  "librewolf",
  "vivaldi",
  "microsoft-edge",
  "msedge",
  "epiphany",
  "falkon",
  "thorium",
  "floorp",
  "waterfox",
  "tor browser",
  "torbrowser",
  "mullvad",
  "qutebrowser",
  "helium",
  "midori",
  "ladybird"
]

var BROWSER_AUTH_TITLE_RE = /(?:^|[\s\-|:/(])(sign[\s-]?in|log[\s-]?in|login|password|passcode|2fa|two[\s-]factor|one[\s-]?time|otp|passkey|authorize)(?:$|[\s\-|:)/!?])/i

function sanitizeText(value, maxLen) {
  var limit = maxLen && maxLen > 0 ? maxLen : 120
  var s = String(value === undefined || value === null ? "" : value)
  s = s.replace(/[\x00-\x08\x0b\x0c\x0e-\x1f\x7f]/g, "")
  if (s.length > limit) s = s.slice(0, limit)
  return s
}

function clamp(value, min, max, fallback) {
  var n = Number(value)
  if (!isFinite(n)) return fallback
  return Math.max(min, Math.min(max, n))
}

function normalizeVisualizer(value) {
  var v = String(value || "")
  if (v === "svelte" || v === "minimal") return v
  return "default"
}

function normalizeMouseMode(value) {
  var v = String(value || "")
  if (v === "none" || v === "pointer" || v === "visualizer" || v === "both") return v
  return "none"
}

function normalizeDisplayMode(value) {
  var v = String(value || "")
  if (v === "command" || v === "modified" || v === "all") return v
  return "command"
}

function normalizeSymbolStyle(value) {
  return String(value || "") === "symbols" ? "symbols" : "text"
}

function normalizeBezelTheme(value) {
  var v = String(value || "")
  if (v === "theme" || v === "dark" || v === "black" || v === "cyan" || v === "accent") return v
  return "theme"
}

function normalizeTextTheme(value) {
  var v = String(value || "")
  if (v === "auto" || v === "white" || v === "accent" || v === "dark") return v
  return "auto"
}

function normalizeCorner(value) {
  var c = String(value || "")
  if (c === "bottom-left" || c === "bottom-right" || c === "top-left" || c === "top-right" || c === "bottom-center") {
    return c
  }
  return "bottom-left"
}

function normalizeConfig(raw) {
  var src = raw && typeof raw === "object" ? raw : {}
  // Backwards compatibility with older 'mode' / 'showMouseClicks' keys.
  var modeRaw = src.displayMode !== undefined ? src.displayMode
    : (src.mode === "shortcuts" ? "command" : src.mode)
  var mouseRaw = src.mouseMode !== undefined ? src.mouseMode
    : (src.showMouseClicks === true ? "pointer" : "none")
  var minimalBezel = Math.round(clamp(src.minimalBezelSize, 48, 160, 80))
  var minimalFontMax = Math.floor(0.85 * minimalBezel)
  var minimalFont = Math.round(clamp(src.minimalFontSize, 20, Math.max(20, minimalFontMax), Math.min(58, minimalFontMax)))
  return {
    visualizer: normalizeVisualizer(src.visualizer),
    mouseMode: normalizeMouseMode(mouseRaw),
    displayMode: normalizeDisplayMode(modeRaw),
    applyModifiers: src.applyModifiers !== false,
    svelteDisplayAll: src.svelteDisplayAll === true,
    minimalDisplayModifiers: src.minimalDisplayModifiers !== false,
    minimalDisplaySpecial: src.minimalDisplaySpecial !== false,
    minimalDisplayAll: src.minimalDisplayAll === true,
    minimalAnchorRight: src.minimalAnchorRight === true,
    minimalBezelSize: minimalBezel,
    minimalFontSize: minimalFont,
    minimalBorderRadius: Math.round(clamp(src.minimalBorderRadius, 0, 32, 10)),
    symbolStyle: normalizeSymbolStyle(src.symbolStyle !== undefined ? src.symbolStyle : "text"),
    bezelTheme: normalizeBezelTheme(src.bezelTheme),
    textTheme: normalizeTextTheme(src.textTheme),
    corner: normalizeCorner(src.corner),
    fontSize: Math.round(clamp(src.fontSize, 12, 48, 22)),
    lineBreakDelayMs: Math.round(clamp(src.lineBreakDelayMs, 100, 1500, 500)),
    lingerMs: Math.round(clamp(src.lingerMs, 200, 5000, 2000)),
    fadeMs: Math.round(clamp(src.fadeMs, 0, 1000, 200)),
    maxRows: Math.round(clamp(src.maxRows, 1, 8, 5)),
    autoPauseSensitive: src.autoPauseSensitive !== false,
    browserCommandOnly: src.browserCommandOnly !== false
  }
}

function isBrowserWindow(appId) {
  var id = sanitizeText(appId, 128).toLowerCase().trim()
  if (!id) return false
  if (
    id === "zen" || id.indexOf("zen-") === 0 || id.indexOf("zen_browser") !== -1 || id.indexOf("app.zen_browser") !== -1
    || id === "brave" || id === "opera" || id.indexOf("opera-") === 0 || id.indexOf("com.opera") !== -1
    || id === "surf" || id.indexOf("suckless.surf") !== -1
    || id === "arc" || id.indexOf("arc-") === 0
  ) {
    return true
  }
  for (var i = 0; i < BROWSER_APP_IDS.length; i++) {
    if (id.indexOf(BROWSER_APP_IDS[i]) !== -1) return true
  }
  return false
}

function isSensitiveWindow(appId, title) {
  var id = sanitizeText(appId, 128).toLowerCase()
  var ttl = sanitizeText(title, 256).toLowerCase()
  var haystack = (id + " " + ttl).trim()
  if (!haystack) return false
  for (var i = 0; i < SENSITIVE_PATTERNS.length; i++) {
    if (haystack.indexOf(SENSITIVE_PATTERNS[i]) !== -1) return true
  }
  if (isBrowserWindow(id) && BROWSER_AUTH_TITLE_RE.test(ttl)) return true
  return false
}

function applyBrowserPrivacy(rawConfig, browserFocused) {
  var cfg = normalizeConfig(rawConfig)
  if (!cfg.browserCommandOnly || !browserFocused) return cfg
  cfg.displayMode = "command"
  cfg.svelteDisplayAll = false
  cfg.minimalDisplayAll = false
  return cfg
}

function normalizeMods(mods) {
  var src = Array.isArray(mods) ? mods : []
  var out = []
  for (var i = 0; i < MOD_ORDER.length; i++) {
    if (src.indexOf(MOD_ORDER[i]) !== -1) out.push(MOD_ORDER[i])
  }
  return out
}

function hasNonShiftMod(mods) {
  for (var i = 0; i < mods.length; i++) {
    if (mods[i] !== "shift") return true
  }
  return false
}

function formatModPrefix(mods, symbolStyle, separateKey) {
  var useSymbols = normalizeSymbolStyle(symbolStyle) === "symbols"
  var parts = []
  for (var i = 0; i < mods.length; i++) {
    var m = mods[i]
    parts.push(useSymbols ? (MOD_SYMBOLS[m] || m) : (MOD_TEXT[m] || m))
  }
  if (parts.length === 0) return ""
  if (!useSymbols) return parts.join(" + ") + " + "
  return parts.join("") + (separateKey ? " " : "")
}

function formatKeyLabel(keyName, symbolStyle, upperSingleAlpha) {
  var clean = sanitizeText(keyName, 32)
  var useSymbols = normalizeSymbolStyle(symbolStyle) === "symbols"
  if (useSymbols && KEY_SYMBOLS[clean] !== undefined) return KEY_SYMBOLS[clean]
  if (!useSymbols && KEY_TEXT[clean] !== undefined) return KEY_TEXT[clean]
  if (upperSingleAlpha && clean.length === 1 && /^[a-z]$/.test(clean)) return clean.toUpperCase()
  return clean
}

function isFunctionKey(keyName) {
  return /^F([1-9]|1[0-9]|2[0-4])$/.test(String(keyName || ""))
}

var COMMAND_TRIGGER_KEYS = {
  Escape: true,
  Print: true,
  Fn: true,
  FnLock: true,
  "Vol+": true,
  "Vol-": true,
  Mute: true,
  MicMute: true,
  Play: true,
  Pause: true,
  Next: true,
  Prev: true,
  Stop: true,
  "Bright+": true,
  "Bright-": true,
  BrightCycle: true,
  AutoBright: true,
  Display: true,
  DisplayOff: true,
  Camera: true,
  RotateLock: true,
  "Kbd+": true,
  "Kbd-": true,
  KbdLight: true,
  Touchpad: true,
  Calc: true,
  Search: true,
  Lock: true,
  Sleep: true,
  WiFi: true,
  BT: true,
  Airplane: true
}

function isCommandTrigger(keyName) {
  return isFunctionKey(keyName) || COMMAND_TRIGGER_KEYS[String(keyName || "")] === true
}

function shouldShowMouseInVisualizer(config) {
  var m = normalizeMouseMode(config.mouseMode)
  return m === "visualizer" || m === "both"
}

function shouldShowMouseAtPointer(config) {
  var m = normalizeMouseMode(config.mouseMode)
  return m === "pointer" || m === "both"
}

function effectiveDisplayMode(config) {
  if (config.visualizer === "svelte") {
    return config.svelteDisplayAll ? "all" : "command"
  }
  return normalizeDisplayMode(config.displayMode)
}

function shouldDisplayEvent(event, config) {
  if (!event || typeof event !== "object") return false
  if (event.type === "mouse") return shouldShowMouseInVisualizer(config)
  if (event.type !== "key") return false

  var mods = normalizeMods(event.mods)
  var keyName = sanitizeText(event.key, 32)
  if (!keyName) return false

  if (config.visualizer === "svelte" && event.soloMod === true) {
    return false
  }

  if (config.visualizer === "minimal") {
    if (event.repeat === true || event.soloMod === true) return false
    var isSpec = event.special === true || isFunctionKey(keyName)
    if (isSpec && !config.minimalDisplaySpecial) return false
    if (!isSpec && !hasNonShiftMod(mods) && !config.minimalDisplayAll) return false
    if (mods.length > 0 && !config.minimalDisplayModifiers) return false
    return true
  }

  var mode = effectiveDisplayMode(config)
  if (mode === "command") {
    if (hasNonShiftMod(mods)) return true
    if (isCommandTrigger(keyName)) return true
    return false
  }
  if (mode === "modified") {
    if (mods.length > 0) return true
    if (event.special === true || isFunctionKey(keyName)) return true
    return false
  }
  return true
}

function formatMouseButton(button, symbolStyle) {
  var b = String(button || "left").toLowerCase()
  var useSymbols = normalizeSymbolStyle(symbolStyle) === "symbols"
  if (b === "touch") return useSymbols ? "󰟸 Tap" : "Tap"
  var glyph = useSymbols ? "󰍽 " : ""
  if (b === "left") return glyph + "Click"
  if (b === "right") return glyph + "Right"
  if (b === "middle") return glyph + "Middle"
  if (b === "back") return glyph + "Back"
  if (b === "forward") return glyph + "Forward"
  return glyph + sanitizeText(b, 20)
}

function formatMinimalMouseGlyph(button) {
  return String(button || "").toLowerCase() === "touch" ? "󰟸" : "󰍽"
}

function isTypingCharEvent(event, mods, config) {
  if (!event || event.type !== "key") return false
  if (config.visualizer === "minimal") return false
  if (effectiveDisplayMode(config) !== "all") return false
  if (hasNonShiftMod(mods)) return false
  if (!config.applyModifiers && mods.indexOf("shift") !== -1) return false
  if (event.special === true) return false
  if (event.printable !== true) return false
  var txt = sanitizeText(event.text, 8)
  return txt.length > 0
}

function clonePill(pill) {
  return {
    id: pill.id,
    signature: pill.signature,
    text: pill.text,
    mods: Array.isArray(pill.mods) ? pill.mods.slice() : [],
    screen: String(pill.screen || ""),
    preview: pill.preview === true,
    count: pill.count,
    isChord: pill.isChord,
    isMouse: pill.isMouse,
    isTypingBuffer: pill.isTypingBuffer,
    rawBuffer: pill.rawBuffer,
    fading: pill.fading,
    createdAt: pill.createdAt,
    updatedAt: pill.updatedAt,
    fadeAt: pill.fadeAt,
    removeAt: pill.removeAt
  }
}

function trimPills(pills, maxRows, nextId, ts, fadeMs, targetScreen) {
  var cap = Math.max(1, Math.min(8, Number(maxRows) || 5))
  var fadeNum = Number(fadeMs)
  var fadeDur = Math.max(40, isFinite(fadeNum) ? fadeNum : 200)
  var now = Number(ts) || Date.now()
  var scopedScreen = sanitizeText(targetScreen, 64)
  var activeCount = 0
  for (var i = 0; i < pills.length; i++) {
    var pCheck = pills[i]
    if (!pCheck || pCheck.fading) continue
    if (scopedScreen && String(pCheck.screen || "") !== scopedScreen) continue
    activeCount++
  }
  var excess = activeCount - cap
  var out = []
  for (var j = 0; j < pills.length; j++) {
    var p = pills[j]
    if (!p) continue
    var sameScope = !scopedScreen || String(p.screen || "") === scopedScreen
    if (excess > 0 && sameScope && !p.fading) {
      var fadingCopy = clonePill(p)
      fadingCopy.fading = true
      fadingCopy.fadeAt = now
      fadingCopy.removeAt = Math.min(p.removeAt, now + fadeDur + 60)
      out.push(fadingCopy)
      excess--
    } else {
      out.push(p)
    }
  }
  var hardCap = scopedScreen ? Math.max(16, cap * 3 + 8) : (cap === 1 ? 1 : cap + 8)
  if (out.length > hardCap) out = out.slice(out.length - hardCap)
  return { pills: out, nextId: nextId, changed: true }
}

function pushEvent(currentPills, event, rawConfig, nowMs, nextIdSeed) {
  var config = normalizeConfig(rawConfig)
  var pills = Array.isArray(currentPills) ? currentPills.slice() : []
  var nextId = Number(nextIdSeed) || 1
  var ts = Number(nowMs) || Date.now()
  var effectiveCap = (config.visualizer === "svelte" || config.visualizer === "minimal") ? 1 : config.maxRows

  if (!shouldDisplayEvent(event, config)) {
    return { pills: pills, nextId: nextId, changed: false }
  }

  var mods = normalizeMods(event.mods)
  var targetScreen = sanitizeText(event.screen, 64)
  var fadeAt = ts + (config.visualizer === "minimal" ? Math.min(config.lingerMs, 900) : config.lingerMs)
  var removeAt = fadeAt + config.fadeMs + 60
  var last = pills.length > 0 ? pills[pills.length - 1] : null

  if (event.type === "mouse") {
    var isMin = config.visualizer === "minimal"
    var mouseLabel = isMin ? formatMinimalMouseGlyph(event.button) : formatMouseButton(event.button, config.symbolStyle)
    var mouseText = isMin ? mouseLabel : (formatModPrefix(mods, config.symbolStyle, true) + mouseLabel)
    var mouseSig = "mouse:" + mods.join("+") + ":" + String(event.button || "left")
    if (!isMin && last && !last.fading && !last.isTypingBuffer
        && String(last.screen || "") === targetScreen
        && last.signature === mouseSig && (ts - last.updatedAt) <= 750) {
      var updatedMouse = clonePill(last)
      updatedMouse.count = last.count + 1
      updatedMouse.updatedAt = ts
      updatedMouse.fadeAt = fadeAt
      updatedMouse.removeAt = removeAt
      pills[pills.length - 1] = updatedMouse
      return { pills: pills, nextId: nextId, changed: true }
    }
    pills.push({
      id: nextId++,
      signature: mouseSig,
      text: mouseText,
      mods: mods,
      screen: targetScreen,
      preview: event.preview === true,
      button: String(event.button || "left"),
      count: 1,
      isChord: mods.length > 0,
      isMouse: true,
      isTypingBuffer: false,
      rawBuffer: "",
      fading: false,
      createdAt: ts,
      updatedAt: ts,
      fadeAt: fadeAt,
      removeAt: removeAt
    })
    return trimPills(pills, effectiveCap, nextId, ts, config.fadeMs, targetScreen)
  }

  // Typing stream in All Keys mode
  if (isTypingCharEvent(event, mods, config)) {
    var ch = sanitizeText(event.text, 8)
    var isSvelte = config.visualizer === "svelte"
    var maxBufLen = isSvelte ? 10 : 26
    var canAppendTyping = last
      && !last.fading
      && last.isTypingBuffer
      && String(last.screen || "") === targetScreen
      && (ts - last.updatedAt) <= config.lineBreakDelayMs
      && (isSvelte || last.rawBuffer.length < maxBufLen)
      && !(ch === " " && last.rawBuffer.slice(-1) === " ")

    if (canAppendTyping && !(event.repeat === true && last.rawBuffer.length === 1 && last.rawBuffer === ch)) {
      var appended = clonePill(last)
      var nextBuf = last.rawBuffer + ch
      appended.rawBuffer = isSvelte && nextBuf.length > maxBufLen ? nextBuf.slice(-maxBufLen) : nextBuf
      appended.text = appended.rawBuffer
      appended.updatedAt = ts
      appended.fadeAt = fadeAt
      appended.removeAt = removeAt
      pills[pills.length - 1] = appended
      return { pills: pills, nextId: nextId, changed: true }
    }

    var charSig = "char:" + ch
    if (last && !last.fading && !last.isTypingBuffer
        && String(last.screen || "") === targetScreen
        && last.signature === charSig && (ts - last.updatedAt) <= config.lineBreakDelayMs) {
      var repeatedChar = clonePill(last)
      repeatedChar.count = last.count + 1
      repeatedChar.updatedAt = ts
      repeatedChar.fadeAt = fadeAt
      repeatedChar.removeAt = removeAt
      pills[pills.length - 1] = repeatedChar
      return { pills: pills, nextId: nextId, changed: true }
    }

    pills.push({
      id: nextId++,
      signature: charSig,
      text: ch,
      mods: [],
      screen: targetScreen,
      preview: event.preview === true,
      count: 1,
      isChord: false,
      isMouse: false,
      isTypingBuffer: event.repeat !== true,
      rawBuffer: ch,
      fading: false,
      createdAt: ts,
      updatedAt: ts,
      fadeAt: fadeAt,
      removeAt: removeAt
    })
    return trimPills(pills, effectiveCap, nextId, ts, config.fadeMs, targetScreen)
  }

  // Shortcuts, special keys, or Shift+key when Apply Modifiers is off
  var rawKeyName = (!config.applyModifiers && !hasNonShiftMod(mods) && mods.indexOf("shift") !== -1 && event.baseKey)
    ? sanitizeText(event.baseKey, 32)
    : sanitizeText(event.key, 32)
  var label = formatKeyLabel(rawKeyName, config.symbolStyle, hasNonShiftMod(mods) || config.visualizer === "minimal")
  // In Minimal visualizer, held modifiers render in separate keycap slots (like KeyCastr MinimalVisualizer.m).
  var fullText = config.visualizer === "minimal"
    ? label
    : (formatModPrefix(mods, config.symbolStyle, false) + label)
  var sig = "key:" + mods.join("+") + ":" + rawKeyName
  // Single keys render in primary text color; multi-key chords highlight in accent color.
  var isChord = hasNonShiftMod(mods) || (mods.length > 0 && event.special === true)

  if (config.visualizer !== "minimal" && last && !last.fading && !last.isTypingBuffer
      && String(last.screen || "") === targetScreen
      && last.signature === sig && (ts - last.updatedAt) <= Math.max(900, config.lingerMs)) {
    var updated = clonePill(last)
    updated.count = last.count + 1
    updated.updatedAt = ts
    updated.fadeAt = fadeAt
    updated.removeAt = removeAt
    pills[pills.length - 1] = updated
    return { pills: pills, nextId: nextId, changed: true }
  }

  pills.push({
    id: nextId++,
    signature: sig,
    text: fullText,
    mods: mods,
    screen: targetScreen,
    preview: event.preview === true,
    count: 1,
    isChord: isChord,
    isMouse: false,
    isTypingBuffer: false,
    rawBuffer: "",
    fading: false,
    createdAt: ts,
    updatedAt: ts,
    fadeAt: fadeAt,
    removeAt: removeAt
  })
  return trimPills(pills, effectiveCap, nextId, ts, config.fadeMs, targetScreen)
}

function tickPills(currentPills, nowMs) {
  var pills = Array.isArray(currentPills) ? currentPills : []
  var ts = Number(nowMs) || Date.now()
  var kept = []
  var changed = false
  var earliestWake = 0

  for (var i = 0; i < pills.length; i++) {
    var p = pills[i]
    if (!p || ts >= p.removeAt) {
      changed = true
      continue
    }
    var item = p
    if (!p.fading && ts >= p.fadeAt) {
      item = clonePill(p)
      item.fading = true
      changed = true
    }
    kept.push(item)
    var nextEventAt = item.fading ? item.removeAt : item.fadeAt
    if (earliestWake === 0 || nextEventAt < earliestWake) earliestWake = nextEventAt
  }

  return {
    pills: kept,
    changed: changed,
    nextDelayMs: kept.length > 0 ? Math.min(6000, Math.max(25, earliestWake - ts)) : 0
  }
}

function pushPointerRipple(currentRipples, event, nowMs, nextIdSeed) {
  var ripples = Array.isArray(currentRipples) ? currentRipples.slice() : []
  var nextId = Number(nextIdSeed) || 1
  var ts = Number(nowMs) || Date.now()
  if (!event || event.type !== "mouse") return { ripples: ripples, nextId: nextId, changed: false }
  var x = Number(event.x)
  var y = Number(event.y)
  if (!isFinite(x) || !isFinite(y)) return { ripples: ripples, nextId: nextId, changed: false }

  ripples.push({
    id: nextId++,
    x: Math.round(x),
    y: Math.round(y),
    screen: sanitizeText(event.screen, 64),
    button: String(event.button || "left"),
    removeAt: ts + 480
  })
  if (ripples.length > 6) ripples = ripples.slice(ripples.length - 6)
  return { ripples: ripples, nextId: nextId, changed: true }
}

function pruneRipples(currentRipples, nowMs) {
  var ripples = Array.isArray(currentRipples) ? currentRipples : []
  var ts = Number(nowMs) || Date.now()
  var kept = []
  var earliest = 0
  for (var i = 0; i < ripples.length; i++) {
    var r = ripples[i]
    if (!r || ts >= r.removeAt) continue
    kept.push(r)
    if (earliest === 0 || r.removeAt < earliest) earliest = r.removeAt
  }
  return {
    ripples: kept,
    changed: kept.length !== ripples.length,
    nextDelayMs: kept.length > 0 ? Math.min(600, Math.max(25, earliest - ts)) : 0
  }
}

function svelteModifierSlots(symbolStyle) {
  var useSymbols = normalizeSymbolStyle(symbolStyle) === "symbols"
  var out = []
  for (var i = 0; i < SVELTE_MOD_ORDER.length; i++) {
    var id = SVELTE_MOD_ORDER[i]
    out.push({
      id: id,
      label: useSymbols ? MOD_SYMBOLS[id] : MOD_TEXT[id]
    })
  }
  return out
}

function parseReaderLine(line) {
  var raw = String(line || "").trim()
  if (!raw) return null
  try {
    var obj = JSON.parse(raw)
    if (!obj || typeof obj !== "object") return null
    return obj
  } catch (e) {
    return null
  }
}

function slotWidth(totalWidth, gap, count, index) {
  var n = Math.max(1, Math.floor(Number(count) || 1))
  var i = Math.max(0, Math.floor(Number(index) || 0)) % n
  var avail = Math.max(0, Math.floor(Number(totalWidth) || 0) - Math.max(0, Math.floor(Number(gap) || 0)) * (n - 1))
  var base = Math.floor(avail / n)
  var rem = avail - base * n
  return base + (i < rem ? 1 : 0)
}
