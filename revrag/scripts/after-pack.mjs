import fs from "node:fs";
import path from "node:path";

export default async function afterPack(context) {
  if (context.electronPlatformName !== "win32") return;
  const dir = context.appOutDir;
  const drop = [
    "dxcompiler.dll",
    "vk_swiftshader.dll",
    "vulkan-1.dll",
    "LICENSES.chromium.html",
  ];
  for (const name of drop) {
    const p = path.join(dir, name);
    if (fs.existsSync(p)) fs.rmSync(p, { force: true });
  }
}
