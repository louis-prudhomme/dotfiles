// Shift pressed twice opens the quick switcher. Obsidian's hotkeys cannot do it: they
// ignore modifiers pressed alone.
const { Plugin } = require("obsidian");

const COMMAND = "switcher:open";
const MAX_GAP = 400; // ms between the two releases

module.exports = class DoubleShift extends Plugin {
    onload() {
        this.watch(window);
        this.registerEvent(this.app.workspace.on("window-open", (_, win) => this.watch(win)));
    }

    watch(win) {
        let alone = false; // Shift is down, and nothing else happened since
        let lastTap = -Infinity;
        const reset = () => {
            alone = false;
            lastTap = -Infinity;
        };

        // On the window and in the capture phase, to also see the keys that Obsidian's hotkeys stop.
        const on = (type, handler) => this.registerDomEvent(win, type, handler, { capture: true });
        on("keydown", (event) => {
            if (event.key !== "Shift" || event.repeat || event.metaKey || event.ctrlKey || event.altKey) {
                reset();
            } else {
                alone = true;
            }
        });
        // Acts on the release, so that Shift, then Shift+A, still types a capital.
        on("keyup", (event) => {
            if (event.key !== "Shift" || !alone) return;
            alone = false;
            if (event.timeStamp - lastTap > MAX_GAP) {
                lastTap = event.timeStamp;
                return;
            }
            reset();
            if (!win.document.querySelector(".modal-container")) {
                this.app.commands.executeCommandById(COMMAND);
            }
        });
        on("mousedown", reset);
        on("blur", reset);
    }
};
