import { contextBridge, ipcRenderer } from "electron";

type Listener = (event: any) => void;

// Every window gets the theme here, so renderer scripts need no theme code.
// The values are built and validated in the main process (core/theme.ts).
function applyTheme(theme: { vars: Record<string, string>; cursorStyle: string }): void {
  const root = document.documentElement;
  for (const [name, value] of Object.entries(theme.vars)) root.style.setProperty(name, value);
  root.dataset.cursorStyle = theme.cursorStyle;
}

window.addEventListener("DOMContentLoaded", () => {
  void ipcRenderer.invoke("revrag:theme").then(applyTheme);
});
ipcRenderer.on("revrag:theme-changed", (_evt, theme) => applyTheme(theme));

contextBridge.exposeInMainWorld("revrag", {
  info: () => ipcRenderer.invoke("revrag:info"),
  start: (payload: { task: string; virtual?: boolean } | string) => ipcRenderer.invoke("revrag:start", payload),
  stop: () => ipcRenderer.invoke("revrag:stop"),
  voiceToggle: () => ipcRenderer.invoke("revrag:voice-toggle"),
  quit: () => ipcRenderer.invoke("revrag:quit"),
  audioChunk: (chunk: ArrayBuffer) => ipcRenderer.send("revrag:audio-chunk", chunk),
  audioError: (message: string) => ipcRenderer.send("revrag:audio-error", message),
  resize: (width: number, height: number) => ipcRenderer.send("revrag:resize", { width, height }),
  barInteractive: (on: boolean) => ipcRenderer.send("revrag:bar-interactive", on),
  history: () => ipcRenderer.invoke("revrag:history"),
  openSettings: () => ipcRenderer.invoke("revrag:settings-open"),
  onboarding: () => ipcRenderer.invoke("revrag:onboarding"),
  onboardingChecks: () => ipcRenderer.invoke("revrag:onboarding-checks"),
  openOnboarding: (section?: string) => ipcRenderer.invoke("revrag:onboarding-open", section),
  keyReveal: (field: string) => ipcRenderer.invoke("revrag:key-reveal", field),
  keyClear: (field: string) => ipcRenderer.invoke("revrag:key-clear", field),
  closeOnboarding: () => ipcRenderer.send("revrag:onboarding-close"),
  settings: () => ipcRenderer.invoke("revrag:settings"),
  theme: () => ipcRenderer.invoke("revrag:theme"),
  saveTheme: (patch: Record<string, unknown>) => ipcRenderer.invoke("revrag:theme-save", patch),
  saveSettings: (patch: Record<string, unknown>) => ipcRenderer.invoke("revrag:save-settings", patch),
  enableChromeAccessibility: () => ipcRenderer.invoke("revrag:chrome-enable-accessibility"),
  installDependency: (id: string) => ipcRenderer.invoke("revrag:install-dependency", id),
  copyText: (text: string) => ipcRenderer.invoke("revrag:clipboard-write", text),
  clearHistory: () => ipcRenderer.invoke("revrag:clear-history"),
  closeSettings: () => ipcRenderer.send("revrag:settings-close"),
  confirmRespond: (id: number, approved: boolean) => ipcRenderer.send("revrag:confirm-response", id, approved),
  key: (key: string) => ipcRenderer.send("revrag:key", key),
  onEvent: (cb: Listener) => {
    const listener = (_evt: unknown, event: any) => cb(event);
    ipcRenderer.on("revrag:event", listener);
    return () => ipcRenderer.removeListener("revrag:event", listener);
  },
});

contextBridge.exposeInMainWorld("revragOverlay", {
  key: (key: string) => ipcRenderer.send("revrag:key", key),
  onOverlay: (cb: Listener) => {
    const listener = (_evt: unknown, event: any) => cb(event);
    ipcRenderer.on("revrag:overlay", listener);
    return () => ipcRenderer.removeListener("revrag:overlay", listener);
  },
});
