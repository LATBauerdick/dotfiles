// Finicky (https://github.com/johnste/finicky) — set as the macOS default
// browser so it can route links; Safari stays the effective default.
// Only sees links opened through the system (Mail, Obsidian, Slack, …),
// never clicks inside Safari itself. Live-linked: Finicky reloads on save.
export default {
  defaultBrowser: "Safari",
  handlers: [
    {
      // hold ⌥ Option while clicking a link → Zen (bundle id, so the app name doesn't matter)
      match: () => finicky.getModifierKeys().option,
      browser: "app.zen-browser.zen",
    },
    {
      // hold shift while clicking a link → Safari (bundle id, so the app name doesn't matter)
      match: () => finicky.getModifierKeys().shift,
      browser: "com.apple.Safari",
    },
    {
      // clutter lives in Zen (the modifier keys above still win)
      match: (url) => url.host === "uvm:8080",
      browser: "app.zen-browser.zen",
    },
  ],
};
