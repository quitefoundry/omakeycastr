import assert from "node:assert/strict";
import fs from "node:fs";
import path from "node:path";
import vm from "node:vm";
import { execFileSync } from "node:child_process";

const pluginDir = path.resolve(import.meta.dirname, "..");
const modelCode = fs.readFileSync(path.join(pluginDir, "Model.js"), "utf8");
const Model = {};
vm.runInNewContext(modelCode, Model);

// 1. Symbol vs text chord formatting (and no missing JetBrainsMono glyphs)
{
  const cfgSymbols = Model.normalizeConfig({ displayMode: "all", symbolStyle: "symbols" });
  const cfgText = Model.normalizeConfig({ displayMode: "all", symbolStyle: "text" });

  const r1 = Model.pushEvent([], { type: "key", key: "c", mods: ["super"], special: false, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(r1.pills.length, 1);
  assert.equal(r1.pills[0].text, "⌘C");
  assert.equal(r1.pills[0].isChord, true);

  const rSpace = Model.pushEvent([], { type: "key", key: "Space", mods: ["super"], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rSpace.pills[0].text, "⌘󱁐");

  // Direct Python classify_key smoke test (catches regressions like unbound buffers / NoSymbol)
  const readerPy = path.join(pluginDir, "keycastr-reader.py");
  const pyRes = execFileSync("python3", [
    "-B",
    "-c",
    `import importlib.util, ctypes
spec = importlib.util.spec_from_file_location("kr", ${JSON.stringify(readerPy)})
kr = importlib.util.module_from_spec(spec); spec.loader.exec_module(kr)
evdev, xkb = kr.load_libs()
ctx, km, st, bst, _ = kr.build_xkb_state(xkb)
print(kr.classify_key(evdev, xkb, st, bst, 30, [])["key"])
print(kr.classify_key(evdev, xkb, st, bst, 57, ["super"])["key"])
print(kr.classify_key(evdev, xkb, st, bst, 72, [])["key"])
print(kr.classify_key(evdev, xkb, st, bst, 464, [])["key"])
print(kr.classify_key(evdev, xkb, st, bst, 247, [])["key"])
assert kr.classify_key(evdev, xkb, st, bst, 0, []) is None
assert kr.classify_key(evdev, xkb, st, bst, 143, []) is None
assert kr.SYSTEM_HELPER_PATH == "/usr/lib/omakeycastr/keycastr-evdev-helper.py"
assert kr.verify_system_helper(${JSON.stringify(path.join(pluginDir, "keycastr-evdev-helper.py"))}) is False
assert kr.verify_system_binary("/usr/bin/python3") is True
assert kr.verify_system_binary("/usr/bin/pkexec") is True
assert kr._is_root_immutable_chain("/tmp/nonexistent_helper.py") is False
`,
  ], { encoding: "utf8" }).trim().split("\n");
  assert.equal(pyRes[0], "a");
  assert.equal(pyRes[1], "Space");
  assert.equal(pyRes[2], "Up");
  assert.equal(pyRes[3], "Fn");
  assert.equal(pyRes[4], "Airplane");

  // Unprivileged --hyprland-bus mode smoke test (no /dev/input/event* fds, chord + pause drop + clean stop)
  const busOut = execFileSync("python3", [
    "-B",
    "-c",
    `import json, os, select, subprocess, time
p = subprocess.Popen(["python3", "-B", ${JSON.stringify(readerPy)}, "--hyprland-bus"], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
try:
    def read_lines(t=0.35):
        out, buf, t0 = [], "", time.monotonic()
        fd = p.stdout.fileno()
        while time.monotonic() - t0 < t:
            r, _, _ = select.select([fd], [], [], 0.05)
            if not r: continue
            c = os.read(fd, 4096).decode("utf-8", errors="replace")
            if not c: break
            buf += c
            while "\\n" in buf:
                line, buf = buf.split("\\n", 1)
                if line.strip(): out.append(json.loads(line))
        return out
    init = read_lines(0.4)
    assert init and init[0]["mode"] == "hyprland-bus" and init[0]["ok"] is True
    for cmd in ("key 125 1\\n", "key 46 1\\n", "key 46 0\\n", "key 125 0\\n"):
        p.stdin.write(cmd); p.stdin.flush()
    evs = [e for e in read_lines(0.3) if e.get("type") == "key" and e.get("key") in ("C", "c")]
    assert evs and evs[0]["mods"] == ["super"]
    p.stdin.write("pause\\n"); p.stdin.write("key 30 1\\n"); p.stdin.write("key 30 0\\n"); p.stdin.flush()
    assert not [e for e in read_lines(0.2) if e.get("type") == "key"]
    p.stdin.write("stop\\n"); p.stdin.flush()
    assert p.wait(timeout=1.5) == 0
    print("HYPRBUS_OK")
finally:
    if p.poll() is None: p.kill()
`,
  ], { encoding: "utf8" }).trim();
  assert.equal(busOut, "HYPRBUS_OK");

  const rPrt = Model.pushEvent([], { type: "key", key: "Print", mods: ["super"], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rPrt.pills[0].text, "⌘PrtSc");

  const rMulti = Model.pushEvent([], { type: "key", key: "p", mods: ["ctrl", "shift"], special: false, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rMulti.pills[0].text, "⌃⇧P");

  const rAllMods = Model.pushEvent([], { type: "key", key: "k", mods: ["super", "ctrl", "alt"], special: false, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rAllMods.pills[0].text, "⌃⌥⌘K");

  const r2 = Model.pushEvent([], { type: "key", key: "Return", mods: ["super"], special: true, printable: false }, cfgText, 1000, 1);
  assert.equal(r2.pills[0].text, "Super + Enter");

  const r3 = Model.pushEvent([], { type: "key", key: "Return", mods: [], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(r3.pills[0].text, "↩");
  assert.equal(r3.pills[0].isChord, false);

  const rEsc = Model.pushEvent([], { type: "key", key: "Escape", mods: [], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rEsc.pills[0].text, "Esc");
  assert.equal(rEsc.pills[0].isChord, false);

  const rCmdEsc = Model.pushEvent([], { type: "key", key: "Escape", mods: ["super"], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rCmdEsc.pills[0].text, "⌘Esc");
  assert.equal(rCmdEsc.pills[0].isChord, true);

  const rSoloCtrl = Model.pushEvent([], { type: "key", key: "Ctrl", mods: [], special: true, printable: false, soloMod: true }, cfgSymbols, 1000, 1);
  assert.equal(rSoloCtrl.pills[0].text, "⌃");
  const rSoloText = Model.pushEvent([], { type: "key", key: "Shift", mods: [], special: true, printable: false, soloMod: true }, cfgText, 1000, 1);
  assert.equal(rSoloText.pills[0].text, "Shift");

  const rF5 = Model.pushEvent([], { type: "key", key: "F5", mods: [], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rF5.pills[0].isChord, false);

  const rArrow = Model.pushEvent([], { type: "key", key: "Up", mods: ["alt"], special: true, printable: false }, cfgSymbols, 1000, 1);
  assert.equal(rArrow.pills[0].text, "⌥↑");

  const touchCfg = Model.normalizeConfig({ displayMode: "all", mouseMode: "both", symbolStyle: "symbols" });
  const rTouch = Model.pushEvent([], { type: "mouse", button: "touch", mods: [], x: 100, y: 120 }, touchCfg, 1000, 1);
  assert.equal(rTouch.pills[0].text, "󰟸 Tap");
  const rLeftMouse = Model.pushEvent([], { type: "mouse", button: "left", mods: ["super"], x: 100, y: 120 }, touchCfg, 2000, 2);
  assert.equal(rLeftMouse.pills[0].text, "⌘ 󰍽 Click");
}

// 2. Apply Modifiers toggle in All Keys mode
{
  const cfgApply = Model.normalizeConfig({ displayMode: "all", applyModifiers: true, symbolStyle: "symbols" });
  const cfgRaw = Model.normalizeConfig({ displayMode: "all", applyModifiers: false, symbolStyle: "symbols" });

  const rApply = Model.pushEvent([], { type: "key", key: "A", baseKey: "a", text: "A", mods: ["shift"], special: false, printable: true }, cfgApply, 1000, 1);
  assert.equal(rApply.pills[0].text, "A");

  const rRaw = Model.pushEvent([], { type: "key", key: "A", baseKey: "a", text: "A", mods: ["shift"], special: false, printable: true }, cfgRaw, 1000, 1);
  assert.equal(rRaw.pills[0].text, "⇧a");
}

// 3. Three display modes: command, modified, all
{
  const cmdCfg = Model.normalizeConfig({ displayMode: "command", mouseMode: "none" });
  assert.equal(Model.pushEvent([], { type: "key", key: "a", text: "a", mods: [], printable: true }, cmdCfg, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "A", text: "A", mods: ["shift"], printable: true }, cmdCfg, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "Return", mods: [], special: true }, cmdCfg, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "c", mods: ["ctrl"] }, cmdCfg, 1000, 1).changed, true);
  assert.equal(Model.pushEvent([], { type: "key", key: "Escape", mods: [], special: true }, cmdCfg, 1000, 1).changed, true);
  assert.equal(Model.pushEvent([], { type: "key", key: "F1", mods: [], special: true }, cmdCfg, 1000, 1).pills[0].isChord, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "F4", mods: [], special: true }, cmdCfg, 1000, 1).pills[0].isChord, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "p", baseKey: "p", mods: ["super"] }, cmdCfg, 1000, 1).pills[0].isChord, true);
  assert.equal(Model.pushEvent([], { type: "key", key: "Camera", mods: [], special: true }, cmdCfg, 1000, 1).changed, true);
  assert.equal(Model.pushEvent([], { type: "key", key: "Display", mods: [], special: true }, cmdCfg, 1000, 1).changed, true);

  const modCfg = Model.normalizeConfig({ displayMode: "modified" });
  assert.equal(Model.pushEvent([], { type: "key", key: "a", text: "a", mods: [], printable: true }, modCfg, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "A", text: "A", mods: ["shift"], printable: true }, modCfg, 1000, 1).changed, true);
  assert.equal(Model.pushEvent([], { type: "key", key: "Return", mods: [], special: true }, modCfg, 1000, 1).changed, true);
}

// 4. Typing buffer lineBreakDelayMs & repeat badge
{
  const cfg = Model.normalizeConfig({ displayMode: "all", lineBreakDelayMs: 500, lingerMs: 1000, fadeMs: 400, maxRows: 4 });
  let pills = [];
  let nextId = 1;
  let t = 1000;
  for (const ch of "hi") {
    const res = Model.pushEvent(pills, { type: "key", key: ch, baseKey: ch, text: ch, mods: [], special: false, printable: true }, cfg, t, nextId);
    pills = res.pills;
    nextId = res.nextId;
    t += 50;
  }
  assert.equal(pills.length, 1);
  assert.equal(pills[0].text, "hi");

  // After lineBreakDelayMs pause, starts a fresh bezel line
  t += 600;
  const rNext = Model.pushEvent(pills, { type: "key", key: "!", baseKey: "1", text: "!", mods: ["shift"], special: false, printable: true }, cfg, t, nextId);
  assert.equal(rNext.pills.length, 2);
  assert.equal(rNext.pills[1].text, "!");
}

// 5. Two-phase smooth linger -> fading -> remove lifecycle
{
  const cfg = Model.normalizeConfig({ displayMode: "all", lingerMs: 1000, fadeMs: 400, maxRows: 3 });
  const r = Model.pushEvent([], { type: "key", key: "Escape", mods: [], special: true }, cfg, 1000, 1);
  assert.equal(r.pills[0].fading, false);

  const t1 = Model.tickPills(r.pills, 1500);
  assert.equal(t1.pills.length, 1);
  assert.equal(t1.pills[0].fading, false);
  assert.equal(t1.nextDelayMs, 500);

  const t2 = Model.tickPills(t1.pills, 2000);
  assert.equal(t2.pills.length, 1);
  assert.equal(t2.pills[0].fading, true);
  assert.equal(t2.nextDelayMs, 460);

  const t3 = Model.tickPills(t2.pills, 2460);
  assert.equal(t3.pills.length, 0);
  assert.equal(t3.nextDelayMs, 0);

  // Overflowing maxRows fades excess pills smoothly using fadeMs (no NaN removeAt)
  const capCfg = Model.normalizeConfig({ displayMode: "all", lingerMs: 1000, fadeMs: 200, maxRows: 2 });
  let capPills = [];
  let capNextId = 1;
  for (let i = 1; i <= 4; i++) {
    const res = Model.pushEvent(capPills, { type: "key", key: `F${i}`, mods: [], special: true }, capCfg, 1000 + i * 50, capNextId);
    capPills = res.pills;
    capNextId = res.nextId;
  }
  const activeCount = capPills.filter((p) => !p.fading).length;
  assert.equal(activeCount, 2);
  const fadingPill = capPills.find((p) => p.fading);
  assert.equal(Number.isFinite(fadingPill.removeAt), true);
  assert.equal(fadingPill.removeAt <= 1000 + 200 + 260, true);
}

// 6. Svelte & Minimal visualizers + pointer ripples
{
  const svelteCmd = Model.normalizeConfig({ visualizer: "svelte", svelteDisplayAll: false, mouseMode: "both" });
  assert.equal(Model.pushEvent([], { type: "key", key: "a", text: "a", mods: [], printable: true }, svelteCmd, 1000, 1).changed, false);
  let res = Model.pushEvent([], { type: "key", key: "c", mods: ["super"] }, svelteCmd, 1000, 1);
  res = Model.pushEvent(res.pills, { type: "key", key: "v", mods: ["super"] }, svelteCmd, 1100, res.nextId);
  assert.equal(res.pills.length, 1);
  assert.equal(res.pills[0].text, "Super + V");
  const svelteSym = Model.normalizeConfig({ visualizer: "svelte", svelteDisplayAll: false, symbolStyle: "symbols" });
  assert.equal(Model.pushEvent([], { type: "key", key: "v", mods: ["super"] }, svelteSym, 1000, 1).pills[0].text, "⌘V");
  assert.equal(Model.pushEvent([], { type: "key", key: "Shift", mods: [], special: true, soloMod: true }, svelteCmd, 1000, 1).changed, false);

  const svelteDefault = Model.normalizeConfig({ visualizer: "svelte" });
  assert.equal(svelteDefault.svelteDisplayAll, false);

  const minCfg = Model.normalizeConfig({ visualizer: "minimal", minimalBezelSize: 60, minimalFontSize: 90, minimalDisplayAll: false });
  assert.equal(minCfg.minimalFontSize <= Math.floor(0.85 * 60), true);
  const minDefaults = Model.normalizeConfig({ visualizer: "minimal" });
  assert.equal(minDefaults.minimalBezelSize, 80);
  assert.equal(minDefaults.minimalFontSize, 58);
  assert.equal(minDefaults.minimalDisplayAll, false);
  assert.equal(minDefaults.displayMode, "command");
  assert.equal(Model.pushEvent([], { type: "key", key: "a", mods: [], special: false, printable: true }, minCfg, 1000, 1).changed, false);
  const minSpec = Model.pushEvent([], { type: "key", key: "Space", mods: ["super"], special: true }, minCfg, 1000, 1);
  assert.equal(minSpec.pills[0].text, "Space");
  const minSymCfg = Model.normalizeConfig({ visualizer: "minimal", minimalBezelSize: 60, minimalFontSize: 90, minimalDisplayAll: false, symbolStyle: "symbols" });
  assert.equal(Model.pushEvent([], { type: "key", key: "Space", mods: ["super"], special: true }, minSymCfg, 1000, 1).pills[0].text, "󱁐");
  assert.equal(Model.pushEvent(minSpec.pills, { type: "key", key: "Space", mods: ["super"], special: true, repeat: true }, minCfg, 1050, 2).changed, false);

  const svelteAll = Model.normalizeConfig({ visualizer: "svelte", svelteDisplayAll: true });
  let sRes = { pills: [], nextId: 1 };
  const word = "omakeycastr";
  for (let i = 0; i < word.length; i++) {
    sRes = Model.pushEvent(sRes.pills, { type: "key", key: word[i], baseKey: word[i], text: word[i], mods: [], printable: true }, svelteAll, 1000 + i * 20, sRes.nextId);
  }
  assert.equal(sRes.pills.length, 1);
  assert.equal(sRes.pills[0].text, "makeycastr");

  const slots = Model.svelteModifierSlots("symbols");
  assert.deepEqual(Array.from(slots, (s) => s.label), ["⇧", "⌃", "⌥", "⌘"]);

  const rip = Model.pushPointerRipple([], { type: "mouse", button: "left", x: 100, y: 200 }, 1000, 1);
  assert.equal(rip.ripples.length, 1);
  assert.equal(rip.ripples[0].x, 100);
  const rip2 = Model.pushPointerRipple(rip.ripples, { type: "mouse", button: "right", x: 120, y: 220 }, 1120, rip.nextId);
  assert.equal(rip2.ripples.length, 2);
  assert.equal(Model.pruneRipples(rip2.ripples, 100).nextDelayMs <= 600, true);
  assert.equal(Model.pruneRipples(rip.ripples, 1500).ripples.length, 0);
  assert.equal(Model.tickPills([{ id: 1, text: "a", fadeAt: 100000, removeAt: 100500, fading: false }], 1000).nextDelayMs <= 6000, true);

  // Repeated identical shortcuts pressed within lingerMs coalesce into ×N (e.g. Super + Enter ×10)
  const repCfg = Model.normalizeConfig({ displayMode: "command", lingerMs: 2000, fadeMs: 200, maxRows: 5 });
  let repPills = [];
  let repNextId = 1;
  let repT = 1000;
  for (let i = 0; i < 10; i++) {
    repPills = Model.tickPills(repPills, repT).pills;
    const rr = Model.pushEvent(repPills, { type: "key", key: "Return", mods: ["super"], special: true }, repCfg, repT, repNextId);
    repPills = rr.pills;
    repNextId = rr.nextId;
    repT += 1100;
  }
  assert.equal(repPills.length, 1);
  assert.equal(repPills[0].text, "Super + Enter");
  assert.equal(repPills[0].count, 10);

  // While the previous bezel is still visibly fading, pressing again revives and increments it
  const faded = Model.tickPills(repPills, repT + 1000).pills;
  assert.equal(faded.length, 1);
  assert.equal(faded[0].fading, true);
  const revived = Model.pushEvent(faded, { type: "key", key: "Return", mods: ["super"], special: true }, repCfg, repT + 1000, repNextId);
  assert.equal(revived.pills.length, 1);
  assert.equal(revived.pills[0].fading, false);
  assert.equal(revived.pills[0].count, 11);

  // Once fully removed after removeAt, the next press starts fresh at ×1
  const gone = Model.tickPills(revived.pills, revived.pills[0].removeAt).pills;
  assert.equal(gone.length, 0);
  const fresh = Model.pushEvent(gone, { type: "key", key: "Return", mods: ["super"], special: true }, repCfg, revived.pills[0].removeAt, revived.nextId);
  assert.equal(fresh.pills.length, 1);
  assert.equal(fresh.pills[0].count, 1);
}

// 7. Sensitive window detection, browser privacy guard & markup sanitization
{
  assert.equal(Model.isSensitiveWindow("org.gnome.polkit-gnome-authentication-agent-1", "Authenticate"), true);
  assert.equal(Model.isSensitiveWindow("1password", "1Password"), true);
  assert.equal(Model.isSensitiveWindow("google-chrome", "New Incognito Tab - Google Chrome"), true);
  assert.equal(Model.isSensitiveWindow("chromium", "Sign in - Google Accounts - Chromium"), true);
  assert.equal(Model.isSensitiveWindow("firefox", "GitHub Login — Mozilla Firefox"), true);
  assert.equal(Model.isSensitiveWindow("brave-browser", "Two-Factor Authentication"), true);
  assert.equal(Model.isSensitiveWindow("foot", "nvim README.md"), false);
  assert.equal(Model.isSensitiveWindow("foot", "nvim login.ts"), false);
  assert.equal(Model.isSensitiveWindow("google-chrome", "Omarchy Documentation - Google Chrome"), false);

  assert.equal(Model.isBrowserWindow("google-chrome"), true);
  assert.equal(Model.isBrowserWindow("chrome-accounts.google.com__-Default"), true);
  assert.equal(Model.isBrowserWindow("chromium-mail.google.com__-Default"), true);
  assert.equal(Model.isBrowserWindow("org.mozilla.firefox"), true);
  assert.equal(Model.isBrowserWindow("app.zen_browser.zen"), true);
  assert.equal(Model.isBrowserWindow("Brave-browser"), true);
  assert.equal(Model.isBrowserWindow("foot"), false);
  assert.equal(Model.isBrowserWindow("zenity"), false);
  assert.equal(Model.isBrowserWindow("surface"), false);

  const defCfg = Model.normalizeConfig({});
  assert.equal(defCfg.browserCommandOnly, true);
  assert.equal(defCfg.mouseMode, "none");
  assert.equal(defCfg.displayMode, "command");
  assert.equal(defCfg.symbolStyle, "text");
  assert.equal(defCfg.svelteDisplayAll, false);
  assert.equal(defCfg.minimalDisplayAll, false);
  const rDefText = Model.pushEvent([], { type: "key", key: "k", mods: ["super"] }, defCfg, 1000, 1);
  assert.equal(rDefText.pills[0].text, "Super + K");
  const svelteTextSlots = Model.svelteModifierSlots("text");
  assert.deepEqual(Array.from(svelteTextSlots, (s) => s.label), ["Shift", "Ctrl", "Alt", "Super"]);
  const minTextCfg = Model.normalizeConfig({ visualizer: "minimal", symbolStyle: "text" });
  const rMinText = Model.pushEvent([], { type: "key", key: "Return", mods: ["super"], special: true }, minTextCfg, 1000, 1);
  assert.equal(rMinText.pills[0].text, "Enter");

  const rawAll = Model.normalizeConfig({
    visualizer: "default",
    displayMode: "all",
    svelteDisplayAll: true,
    minimalDisplayAll: true
  });
  const browserDef = Model.applyBrowserPrivacy(rawAll, true);
  assert.equal(browserDef.displayMode, "command");
  assert.equal(browserDef.svelteDisplayAll, false);
  assert.equal(browserDef.minimalDisplayAll, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "s", baseKey: "s", text: "s", mods: [], printable: true }, browserDef, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "BackSpace", mods: [], special: true }, browserDef, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "t", baseKey: "t", mods: ["super"] }, browserDef, 1000, 1).changed, true);

  const browserOff = Model.applyBrowserPrivacy(Object.assign({}, rawAll, { browserCommandOnly: false }), true);
  assert.equal(browserOff.displayMode, "all");
  assert.equal(Model.pushEvent([], { type: "key", key: "a", baseKey: "a", text: "a", mods: [], printable: true }, browserOff, 1000, 1).changed, true);

  const browserMin = Object.assign({}, browserDef, { visualizer: "minimal" });
  assert.equal(Model.pushEvent([], { type: "key", key: "a", baseKey: "a", text: "a", mods: [], printable: true }, browserMin, 1000, 1).changed, false);
  assert.equal(Model.pushEvent([], { type: "key", key: "l", baseKey: "l", mods: ["ctrl"] }, browserMin, 1000, 1).changed, true);

  assert.equal(Model.sanitizeText('<img src="https://example.invalid/x">\x00', 120), '<img src="https://example.invalid/x">');
  assert.equal(Model.slotWidth(374, 6, 3, 0) + Model.slotWidth(374, 6, 3, 1) + Model.slotWidth(374, 6, 3, 2) + 12, 374);
  assert.equal(Model.slotWidth(374, 5, 5, 0) + Model.slotWidth(374, 5, 5, 1) + Model.slotWidth(374, 5, 5, 2) + Model.slotWidth(374, 5, 5, 3) + Model.slotWidth(374, 5, 5, 4) + 20, 374);

  // Per-screen isolation: typing or clicking across monitors never merges or cuts lingering bezels on the previous monitor
  let mm = [];
  let r1 = Model.pushEvent(mm, { type: "key", key: "h", text: "h", mods: [], screen: "eDP-1", printable: true }, rawAll, 1000, 1);
  r1 = Model.pushEvent(r1.pills, { type: "key", key: "i", text: "i", mods: [], screen: "HDMI-A-1", printable: true }, rawAll, 1050, r1.nextId);
  assert.equal(r1.pills.length, 2);
  assert.equal(r1.pills[0].text, "h");
  assert.equal(r1.pills[0].screen, "eDP-1");
  assert.equal(r1.pills[1].text, "i");
  assert.equal(r1.pills[1].screen, "HDMI-A-1");
  const mmCap = Model.normalizeConfig({ visualizer: "default", displayMode: "command", maxRows: 1 });
  let s1 = Model.pushEvent([], { type: "key", key: "a", mods: ["super"], screen: "eDP-1" }, mmCap, 1000, 1);
  s1 = Model.pushEvent(s1.pills, { type: "key", key: "b", mods: ["super"], screen: "HDMI-A-1" }, mmCap, 1100, s1.nextId);
  assert.equal(s1.pills[0].fading, false);
  const rp = Model.pushPointerRipple([], { type: "mouse", button: "left", x: 1800, y: 200, screen: "eDP-1" }, 1000, 1);
  assert.equal(rp.ripples[0].screen, "eDP-1");
}

// 8. Python reader --check & terminal PTY ECHO/ICANON auth detection
{
  const out = execFileSync("python3", ["-B", path.join(pluginDir, "keycastr-reader.py"), "--check"], { encoding: "utf8" });
  const parsed = JSON.parse(out.trim());
  assert.equal(parsed.type, "status");
  assert.equal(typeof parsed.ok, "boolean");

  const outNoMouse = execFileSync("python3", ["-B", path.join(pluginDir, "keycastr-reader.py"), "--check", "--no-mouse"], { encoding: "utf8" });
  const parsedNoMouse = JSON.parse(outNoMouse.trim());
  assert.equal(parsedNoMouse.type, "status");
  if (parsed.ok && parsedNoMouse.ok) {
    assert.equal(parsedNoMouse.devices < parsed.devices, true);
  }

  const ptyCheckScript = `
import importlib.util, os, pty, fcntl, termios, getpass, time
spec = importlib.util.spec_from_file_location("kcr", "${path.join(pluginDir, "keycastr-reader.py")}")
kcr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(kcr)

master, slave = pty.openpty()
pid = os.fork()
if pid == 0:
    os.setsid()
    fcntl.ioctl(slave, termios.TIOCSCTTY, 0)
    os.dup2(slave, 0); os.dup2(slave, 1); os.dup2(slave, 2)
    os.close(master); os.close(slave)
    getpass.getpass("")
    os._exit(0)
os.close(slave)
time.sleep(0.12)
info = kcr.read_proc_stat(pid)
assert info is not None
_comm, _ppid, pgrp, tty_nr, tpgid = info
uid = os.getuid()
assert kcr.is_auth_proc_waiting("sudo", pgrp, tpgid, tty_nr, uid) is True
assert kcr.is_auth_proc_waiting("ssh", pgrp, tpgid, tty_nr, uid) is True
assert kcr.is_auth_proc_waiting("bash", pgrp, tpgid, tty_nr, uid) is False
assert kcr.is_auth_proc_waiting("sudo", pgrp, tpgid + 1, tty_nr, uid) is False
# Switch PTY to raw mode (ECHO=0, ICANON=0): ssh should unpause, sudo still pauses
slave_path = f"/dev/pts/{os.minor(tty_nr)}"
fd = os.open(slave_path, os.O_RDONLY | os.O_NONBLOCK)
attrs = termios.tcgetattr(fd)
attrs[3] &= ~termios.ICANON
termios.tcsetattr(fd, termios.TCSANOW, attrs)
os.close(fd)
assert kcr.is_auth_proc_waiting("ssh", pgrp, tpgid, tty_nr, uid) is False
assert kcr.is_auth_proc_waiting("sudo", pgrp, tpgid, tty_nr, uid) is True
os.write(master, b"x\\n")
os.waitpid(pid, 0)
os.close(master)

# Suspend/clock helper and dead-FD pruning sanity checks
assert kcr.boottime_offset() is None or isinstance(kcr.boottime_offset(), float)
r_fd, w_fd = os.pipe()
os.close(w_fd)
os.close(r_fd)
dead_devices = {"/dev/input/fake": {"fd": r_fd, "path": "/dev/input/fake"}}
dead_probed = {"/dev/input/fake"}
dead_mods = {"super": {(r_fd, 125)}, "ctrl": set(), "alt": set(), "shift": set()}
assert kcr.prune_dead_fds(dead_devices, dead_probed, dead_mods) is True
assert len(dead_devices) == 0 and len(dead_probed) == 0 and len(dead_mods["super"]) == 0
`;
  execFileSync("python3", ["-B", "-c", ptyCheckScript], { encoding: "utf8" });

  // Regression: terminal_auth pause -> host "pause\n" MUST NOT deadlock after sudo exits
  const readerPyPath = path.join(pluginDir, "keycastr-reader.py");
  const deadlockRes = execFileSync("python3", [
    "-B",
    "-c",
    `import json, os, select, subprocess, sys, time
wrapper = r'''
import importlib.util, sys, time
path = sys.argv[1]
spec = importlib.util.spec_from_file_location("kr", path)
kr = importlib.util.module_from_spec(spec)
spec.loader.exec_module(kr)
t0 = time.monotonic()
kr.detect_terminal_auth = lambda _s, _u: (time.monotonic() - t0) < 0.25
sys.argv = [path, "--hyprland-bus"]
kr.main()
'''
p = subprocess.Popen(["python3", "-B", "-c", wrapper, ${JSON.stringify(readerPyPath)}], stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
try:
    fd = p.stdout.fileno()
    t0 = time.monotonic()
    time.sleep(0.05)
    p.stdin.write("key 36 1\\nkey 36 0\\n"); p.stdin.flush()
    saw_pause = saw_resume = sent_host_pause = False
    buf = ""
    while time.monotonic() - t0 < 1.2:
        r, _, _ = select.select([fd], [], [], 0.05)
        if not r: continue
        buf += os.read(fd, 4096).decode(errors="replace")
        while "\\n" in buf:
            line, buf = buf.split("\\n", 1)
            if not line.strip(): continue
            obj = json.loads(line)
            if obj.get("type") == "pause":
                if obj.get("paused") is True:
                    saw_pause = True
                    if not sent_host_pause:
                        sent_host_pause = True
                        p.stdin.write("pause\\n"); p.stdin.flush()
                elif obj.get("paused") is False:
                    saw_resume = True
        if saw_pause and saw_resume: break
    p.stdin.write("stop\\n"); p.stdin.flush()
    p.wait(timeout=1.5)
    assert saw_pause and saw_resume, (saw_pause, saw_resume)
    print("SUDO_NO_DEADLOCK_OK")
finally:
    if p.poll() is None: p.kill()
`,
  ], { encoding: "utf8" }).trim();
  assert.equal(deadlockRes, "SUDO_NO_DEADLOCK_OK");

  // Regression: setuid root sudo (st_uid==0) on user-owned pts MUST be detected and unpause on exit
  const setuidSudoRes = execFileSync("python3", [
    "-B",
    "-c",
    `import fcntl, importlib.util, os, pty, time
spec = importlib.util.spec_from_file_location("kr", ${JSON.stringify(readerPyPath)})
kr = importlib.util.module_from_spec(spec); spec.loader.exec_module(kr)
master, slave = pty.openpty()
pid = os.fork()
if pid == 0:
    os.setsid()
    fcntl.ioctl(slave, 0x540E, 0)
    os.dup2(slave, 0); os.dup2(slave, 1); os.dup2(slave, 2)
    os.close(master); os.close(slave)
    os.execvp("sudo", ["sudo", "-k", "-p", "", "true"])
os.close(slave)
try:
    time.sleep(0.25)
    kr.query_active_window_pid = lambda _s: os.getpid()
    assert kr.detect_terminal_auth("/fake", os.getuid()) is True, "setuid sudo not detected!"
finally:
    try: os.kill(pid, 9)
    except OSError: pass
    os.waitpid(pid, 0)
    os.close(master)
time.sleep(0.1)
assert kr.detect_terminal_auth("/fake", os.getuid()) is False, "sudo exit did not clear auth!"
print("SETUID_SUDO_OK")
`,
  ], { encoding: "utf8" }).trim();
  assert.equal(setuidSudoRes, "SETUID_SUDO_OK");
}

console.log("All OmaKeyCastr tests passed.");
