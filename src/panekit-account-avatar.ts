import { museAvatarPresets } from "./panekit-muse-presets";
export { museAvatarPresets };
const prefix = "panekit.account.avatar.1:";
type AvatarAccount = { providerId: string; uuid: string };
export function avatarKey(a: AvatarAccount): string {
  return prefix + JSON.stringify([a.providerId, a.uuid]);
}
export function avatarDataUrl(choice: string): string {
  const preset = museAvatarPresets.find(p => "preset:" + p.id === choice);
  if (preset) return preset.url;
  return choice.length <= 220000 && /^data:image\/jpeg;base64,[A-Za-z0-9+/]+={0,2}$/.test(choice) ? choice : "";
}
export function readAvatar(a: AvatarAccount): string {
  try {
    const v = localStorage.getItem(avatarKey(a)) || "";
    return avatarDataUrl(v) ? v : "";
  } catch { return ""; }
}
export function writeAvatar(a: AvatarAccount, choice: string): void {
  if (!choice) localStorage.removeItem(avatarKey(a));
  else {
    if (!avatarDataUrl(choice)) throw new Error("Invalid avatar");
    localStorage.setItem(avatarKey(a), choice);
  }
}
// User-selected images only; crop/downsample and strip original metadata.
export async function prepareAvatar(file: File): Promise<string> {
  if (!file.type.startsWith("image/") || file.size > 16 * 1024 * 1024) throw new Error("Unsupported image");
  const url = URL.createObjectURL(file);
  try {
    const img = new Image();
    await new Promise<void>((resolve, reject) => {
      img.onload = () => resolve();
      img.onerror = () => reject(new Error("Invalid image"));
      img.src = url;
    });
    if (!img.naturalWidth || !img.naturalHeight) throw new Error("Invalid dimensions");
    const canvas = document.createElement("canvas");
    canvas.width = canvas.height = 192;
    const ctx = canvas.getContext("2d");
    if (!ctx) throw new Error("Image processing unavailable");
    ctx.fillStyle = "#fff";
    ctx.fillRect(0, 0, 192, 192);
    const side = Math.min(img.naturalWidth, img.naturalHeight);
    ctx.drawImage(img, (img.naturalWidth-side)/2, (img.naturalHeight-side)/2, side, side, 0, 0, 192, 192);
    const result = canvas.toDataURL("image/jpeg", .86);
    if (!avatarDataUrl(result)) throw new Error("Invalid image");
    return result;
  } finally { URL.revokeObjectURL(url); }
}
