import { View, div } from "gpui-kit";
import { h_flex, v_flex, Slider, SliderState, SliderTrack, SliderIndicator, SliderThumb } from "gpui-base";
import { appHome, checking, exec, readTextFile, writeTextFile, theme } from "herdr";

const MIN_OPACITY = 25;
const DEFAULT_OPACITY = 75;

function opacityFrom(text) {
  const value = Number(text?.trim() || DEFAULT_OPACITY);
  return Number.isFinite(value) ? Math.max(MIN_OPACITY, Math.min(100, value)) : DEFAULT_OPACITY;
}

export default class TerminalOpacity extends View {
  init(_props, cx) {
    this.path = `${appHome()}/data/z-likes-window-opacity.txt`;
    this.slider = SliderState.new({ min: MIN_OPACITY, max: 100, step: 1, value: DEFAULT_OPACITY });
    this.slider.on("change", (_value, cx) => cx.notify());
    this.slider.on("release", (value, cx) => {
      if (typeof value !== "number" || !this.ready || checking()) return;
      this.pending = value;
      if (!this.saving) cx.spawn((cx) => this.save(cx));
    });
    if (checking()) {
      this.ready = true;
      return;
    }
    cx.spawn(async (cx) => {
      try {
        this.slider.set_value(opacityFrom(await readTextFile(this.path)));
        this.ready = true;
      } catch (error) {
        this.error = String(error);
      }
      cx.notify();
    });
  }

  async save(cx) {
    this.saving = true;
    this.error = null;
    try {
      while (this.pending !== undefined) {
        const value = this.pending;
        this.pending = undefined;
        const text = await readTextFile(this.path);
        if (value !== opacityFrom(text)) await writeTextFile(this.path, `${value}\n`, text);
        const result = await exec("hyprctl", ["reload", "config-only"], { timeout: 5000 });
        if (result.code !== 0) throw new Error(result.stderr.trim() || result.stdout.trim() || "Could not reload Hyprland");
        const validation = await exec("hyprctl", ["-j", "configerrors"], { timeout: 5000 });
        const errors = JSON.parse(validation.stdout).filter((error) => error.trim());
        if (errors.length) throw new Error(errors.join("; "));
      }
    } catch (error) {
      this.error = `Could not save: ${error}`;
      this.pending = undefined;
    } finally {
      this.saving = false;
      cx.notify();
    }
  }

  render() {
    const t = theme();
    const card = v_flex().w_full().p(16).gap(8).text_color(t.foreground);
    if (!this.ready) return card.child(this.error ?? "Loading window opacity…");
    const slider = Slider.new(this.slider).w_full().child(
      SliderTrack.new(this.slider).flex().items_center().h(26).w_full().child(
        SliderIndicator.new(this.slider).relative().w_full().h(6).rounded(3).bg(t.border)
          .range_style((fill) => fill.rounded(3).bg(t.accent))
          .child(SliderThumb.new(this.slider).id("opacity-thumb").size(16).rounded(8).bg(t.accent).ml(-8)),
      ),
    );
    return card
      .child(h_flex().justify_between().font_semibold().child("Window opacity").child(`${this.slider.value()}%`))
      .child(slider)
      .child(div().text_size(12).text_color(this.error ? t.blocked : t.muted)
        .child(this.error ?? "Focused opacity. Drops 4 points when unfocused."));
  }
}
