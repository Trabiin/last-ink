#!/usr/bin/env python3
"""Tone pass for hand-coloured woodcut portraits (docs/PORTRAITS.md, "Coloured woodcut style").

Raw OpenAI woodcuts come out with flat, pale beige skin and heavy hatching. This pass, run on the raw
1024x1536 image before tools/cut_portraits.py:
  - lifts the black ink off a copy (inpaint) to get the colour layer underneath;
  - finds skin (warm light beige areas, big blobs only, never thick outlines such as hair) and repaints it
    on a warm tan ramp, shaded by the local hatching density so faces get volume, keeping the paper grain;
  - blends the thin hatching SOFT of the way into the colour (bold outlines stay black);
  - turns thin ink lines on skin warm brown.
Ojon approved soft 0.8 (v2, 2026-11-30). Writes OUT and OUT-mask.png (the skin mask, to check).

    python3 tools/woodcut_tone.py RAW.png OUT.png [SOFT=0.8]
"""
import sys, numpy as np, cv2
from PIL import Image
src, out = sys.argv[1], sys.argv[2]
soft = float(sys.argv[3]) if len(sys.argv) > 3 else 0.8
im = np.asarray(Image.open(src).convert("RGB")).astype(np.float32) / 255
hsv = cv2.cvtColor(im, cv2.COLOR_RGB2HSV)  # H 0-360
H, S, V = hsv[..., 0], hsv[..., 1], hsv[..., 2]
lum = im @ np.array([0.299, 0.587, 0.114], np.float32)
# ink = dark pixels; colour layer = image with ink removed (inpaint)
ink = (lum < 0.28).astype(np.uint8)
ink_d = cv2.dilate(ink, np.ones((3, 3), np.uint8))
col = cv2.inpaint((im * 255).astype(np.uint8), ink_d, 5, cv2.INPAINT_TELEA).astype(np.float32) / 255
# thick lines (outlines) survive an opening; thin hatching does not
thick = cv2.morphologyEx(ink, cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
thick = cv2.dilate(thick, np.ones((3, 3), np.uint8))
# skin: warm light beige in the colour layer
chsv = cv2.cvtColor(col, cv2.COLOR_RGB2HSV)
cH, cS, cV = chsv[..., 0], chsv[..., 1], chsv[..., 2]
skin = ((cH > 15) & (cH < 48) & (cS > 0.13) & (cS < 0.5) & (cV > 0.62)).astype(np.uint8)
skin = cv2.morphologyEx(skin, cv2.MORPH_OPEN, np.ones((7, 7), np.uint8))
n, lab, stats, _ = cv2.connectedComponentsWithStats(skin)
keep = np.zeros_like(skin)
for i in range(1, n):
    if stats[i, cv2.CC_STAT_AREA] > 3000:
        keep[lab == i] = 1
skin = cv2.morphologyEx(keep, cv2.MORPH_CLOSE, np.ones((9, 9), np.uint8)) & (thick == 0).astype(np.uint8) | (keep & 0)
skin_f = cv2.GaussianBlur(skin.astype(np.float32), (0, 0), 3)
# shading from local ink density (hatching = shadow), so the skin gets volume instead of one flat beige
dens = cv2.GaussianBlur(1 - lum, (0, 0), 14)
dens = (dens - dens[skin > 0].min()) / max(1e-3, np.ptp(dens[skin > 0])) if skin.any() else dens
ramp = np.array([[0.90, 0.74, 0.60], [0.78, 0.58, 0.45], [0.60, 0.41, 0.32], [0.38, 0.25, 0.21]], np.float32)
t = np.clip(dens, 0, 1) * (len(ramp) - 1)
i0 = np.floor(t).astype(int).clip(0, len(ramp) - 2); f = (t - i0)[..., None]
tone = ramp[i0] * (1 - f) + ramp[i0 + 1] * f
# cheek / lip warmth: a little red where the colour layer is mid-light
tone = tone * (1 - 0.06) + np.array([0.75, 0.35, 0.3], np.float32) * 0.06
grain = (col.mean(2) / np.maximum(cv2.GaussianBlur(col.mean(2), (0, 0), 4), 1e-3))[..., None]
tone = tone * np.clip(grain, 0.85, 1.15)
col2 = col * (1 - skin_f[..., None]) + tone * skin_f[..., None]
# soften hatching: thin ink is blended toward the colour (darkened a little); outlines stay
dark_col = col2 * 0.55
thin = ink_d.astype(np.float32) * (1 - thick)
inkmix = np.where(thick[..., None] > 0, im, im * (1 - soft) + dark_col * soft)
res = np.where(ink_d[..., None] > 0, inkmix, col2)
# skin ink lines go warm brown instead of black
res = np.where((skin_f[..., None] > 0.5) & (ink_d[..., None] > 0) & (thick[..., None] == 0), res * 0.6 + np.array([0.25, 0.13, 0.1]) * 0.4, res)
Image.fromarray((res.clip(0, 1) * 255).astype(np.uint8)).save(out)
Image.fromarray(skin * 255).save(out.replace(".png", "-mask.png"))
