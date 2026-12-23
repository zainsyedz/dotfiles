import { View, div } from "gpui-kit";
import { v_flex, h_flex } from "gpui-base";
import { checking, focused, spaces, panes, hc, run, theme, props, nextCommand, openOverlay, closeOverlay, appHome, setShared, setWindowTitle, notify, settings } from "herdr";

const DIRECTIONS = { h: "left", j: "down", k: "up", l: "right" };
const PREFIX_HELP_DELAY_MS = 2000;

export default class MigratedKeys extends View {
  init(_props, cx) {
    this.handle = cx.focus_handle();
    if (props()?.prefix) {
      this.handle.focus();
      cx.timer.after(PREFIX_HELP_DELAY_MS, (cx) => {
        this.showPrefixHelp = true;
        cx.notify();
      });
      return;
    }
    if (props()?.popup || checking()) return;
    setWindowTitle("Herdr · z-likes");
    // Tab is GPUI's focus-traversal key, so a key-down handler never sees it.
    // Bind it in the prefix overlay's own context and handle it as an action instead.
    cx.bind_keys([
      { keystroke: "tab", action: "migrated-keys.tab", context: "MigratedPrefix" },
      { keystroke: "shift-tab", action: "migrated-keys.shift-tab", context: "MigratedPrefix" },
    ]);
    setShared("agents.sort", "priority");
    cx.spawn(async (cx) => {
      for (;;) {
        const command = await nextCommand();
        const f = focused();
        const space = spaces().find(s => s.id === f?.space);
        if (command === "prefix") {
          const viewport = globalThis.window.viewport_size();
          const zoom = settings().zoom ?? 1;
          const width = Math.min(440, Math.max(2, (viewport.width - 32) / zoom));
          // A frameless popup holds the keyboard immediately without dimming the app.
          // Herdr snaps it above the bottom edge once the help card is drawn.
          openOverlay({
            mod: "migrated-keys", kind: "popup", frame: "none", width,
            at: { x: (viewport.width - width * zoom) / 2, y: viewport.height },
            props: { prefix: true, context: f, machine: space?.machine },
          });
        } else if (command === "opacity") {
          const { width } = globalThis.window.viewport_size();
          const zoom = settings().zoom ?? 1;
          openOverlay({ mod: "z-likes-opacity", kind: "popup", width: 320, at: { x: width - 336 * zoom, y: 54 * zoom } });
        } else if (command.startsWith("popup-")) {
          try { await this.popup(command.slice(6), f, space?.machine, cx); }
          catch (error) { notify({ title: "Popup failed", body: String(error), level: "error" }); }
        } else if (command === "send-prefix" && f?.terminal) {
          await hc(["keys", f.terminal, "ctrl+s"]);
        } else if (command.startsWith("nav-")) {
          const key = command.slice(4);
          try {
            if (f?.terminal) {
              // Remote terminals are addressed as machine/terminal in herdr-core,
              // and the app may already hand us the qualified form.
              const target = f.terminal.includes("/")
                ? f.terminal
                : space?.machine ? `${space.machine}/${f.terminal}` : f.terminal;
              const result = await hc(["get", target, "--json"]);
              if (result.code !== 0) throw new Error(result.stderr);
              const name = JSON.parse(result.stdout).foreground?.name?.toLowerCase() ?? "";
              if (/^g?(view|l?n?vim?x?)(diff)?$/.test(name)) {
                // Send through the app's own terminal input path: spawning hc or
              // using its in-process call waits for the terminal to take the
              // key, which deadlocks while vim is handing off back to the app.
              run("terminal.send_key", { keys: `ctrl-${key}`, terminal: target });
                continue;
              }
            }
            // Don't move some other pane if focus changed during the request.
            if (focused()?.pane === f?.pane && f?.pane) {
              if (panes().find(p => p.pane === f.pane)?.zoomed) run("pane.zoom", { pane: f.pane });
              run("pane.go", { direction: DIRECTIONS[key] });
            }
          } catch (error) { notify({ title: "Pane navigation failed", body: String(error), level: "error" }); }
        }
        cx.notify();
      }
    });
  }

  async popup(which, context, machine, cx) {
    const argv = which === "lazygit" ? ["lazygit"] : ["bash", `${appHome()}/scripts/${which}`];
    const args = ["run", "--bg", "--json", "--no-parent", "--outlive-parent", "--no-notify", "--rm", "--cwd", context?.cwd || "/home/zain"];
    // Space pickers query the local app, which knows about all connected machines.
    // Git follows the active machine.
    if (which === "lazygit" && machine) args.push("--on", machine);
    if (which !== "lazygit" && machine) {
      args[args.indexOf("--cwd") + 1] = "/home/zain";
    }
    const result = await hc([...args, "--", ...argv]);
    if (result.code !== 0) throw new Error(result.stderr);
    const terminal = JSON.parse(result.stdout).address;
    if (!terminal) throw new Error("Core did not return a terminal address");
    const sizes = { "switch-workspace": [0.45, 0.5], "switch-agent": [0.45, 0.5], "new-workspace": [0.2, 0.1], lazygit: [0.95, 0.95] };
    const [width, height] = sizes[which];
    const overlay = openOverlay({ kind: "dialog", width, height, layout: {
      id: "popup-root", type: "column", children: [
        { id: "popup-header", type: "block", size: { px: 26 }, content: { mod: "migrated-keys", props: { popup: true, terminal, title: which } } },
        { id: "popup-terminal", type: "block", content: { terminal } }
      ]
    } });

    // A cancelled fzf (Esc) ends the popup's terminal without choosing
    // anything; without this the overlay would stay open with a dead pane.
    if (cx) {
      cx.spawn(async (cx) => {
        for (;;) {
          const result = await hc(["get", terminal, "--json"]);
          let state = null;
          try { state = JSON.parse(result.stdout).state; } catch (_) {}
          if (result.code !== 0 || (state && state !== "live")) {
            closeOverlay(overlay);
            return;
          }
          await cx.sleep(1000);
        }
      });
    }
  }

  key(e, cx) {
    cx.stop_propagation();
    closeOverlay(props().overlay);
    const context = props().context;
    const stroke = (e.keystroke || "").toLowerCase();
    const raw = (e.key || "").toLowerCase();
    const typed = (e.key_char || "").toLowerCase();
    // Tab arrives as "tab"; keystroke is the exact spelling to match.
    const key = stroke === "tab" || raw === "tab" ? "tab" : (typed || raw);
    const shift = Boolean(e.modifiers?.shift) || stroke.startsWith("shift-");

    if (stroke === "ctrl-s") {
      run("migrated-keys.send-prefix");
      return;
    }
    if (stroke === "ctrl-n") {
      run("migrated-keys.popup-new-workspace");
      return;
    }

    if (key === "tab") {
      run(shift ? "migrated-keys.popup-switch-agent" : "migrated-keys.popup-switch-workspace");
    } else if (key === "l") run("migrated-keys.popup-lazygit");
    else if (key === "[") run("mod.open", { name: "copy-mode" });
    else if (key === "w") run("mod.open", { name: "picker" });
    else if (key === "s") run("app.settings");
    else if (key === "o") run("migrated-keys.opacity");
    else if (key === "c") run("tab.new");
    else if (key === "n") run("tab.next");
    else if (key === "p") run("tab.prev");
    else if (/^[1-9]$/.test(key)) run("tab.select", { index: Number(key) });
    else if (key === "z") run("pane.zoom", { pane: context?.pane });
    else if (key === "x") run("pane.close", { pane: context?.pane });
    else if (key === "b") run("layout.toggle", { id: "sidebar" });
    else if (key === "?") run("app.help");
    else if (key === "q" && shift) run("overlay.close");
    else if (key === "q") run("window.minimize");
    else if (["v", "%"].includes(key)) run("pane.split", { pane: context?.pane, direction: "right" });
    else if (["-", "minus", "\""].includes(key)) run("pane.split", { pane: context?.pane, direction: "down" });
    else if (DIRECTIONS[key]) run("pane.go", { direction: DIRECTIONS[key] });
  }

  async close() {
    // Only this mod's popup header owns a terminal; never end the user's pane.
    if (props()?.popup && props()?.terminal) await hc(["kill", props().terminal]);
    else if (!props()?.prefix && !checking()) setWindowTitle(null);
  }

  render() {
    const t = theme();
    if (props()?.popup) return h_flex().size_full().px(8).items_center().bg(t.chrome).text_color(t.foreground).text_size(12)
      .child(div().flex_1().child(props().title))
      .child(div().id("close-popup").px(8).cursor_pointer().child("×").on_click(() => closeOverlay(props().overlay)));
    if (!props()?.prefix) return div();
    const prefix = v_flex().id("prefix").track_focus(this.handle).key_context("MigratedPrefix")
      .on_action("migrated-keys.tab", (_event, cx) => {
        cx.stop_propagation();
        closeOverlay(props().overlay);
        run("migrated-keys.popup-switch-workspace");
      })
      .on_action("migrated-keys.shift-tab", (_event, cx) => {
        cx.stop_propagation();
        closeOverlay(props().overlay);
        run("migrated-keys.popup-switch-agent");
      })
      .on_key_down((e, cx) => this.key(e, cx));
    if (!this.showPrefixHelp) return prefix.h(1);
    return prefix.p(16).gap(8).bg(t.popover).border(1).border_color(t.border).rounded(8).text_color(t.foreground).text_size(13)
      .child(div().font_semibold().child("Ctrl+S — next key"))
      .child("c  new tab     n / p  next / prev tab     1-9  tab")
      .child("s  settings     w  space picker     l  lazygit")
      .child("Tab  spaces     Shift+Tab  agents     [  copy mode")
      .child("v / %  split right     - / \"  split down     z  zoom     x  close pane")
      .child("b  sidebar     o  opacity     ?  help     q  minimize")
      .child("Shift+Q  close popup")
      .child(div().text_color(t.dim).child("h / j / k  focus pane · Ctrl+N named space · Esc cancels · Ctrl+S passes through"));
  }
}
