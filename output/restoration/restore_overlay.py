"""Conservative RGB-only restoration; no resampling or alpha changes."""
from pathlib import Path
import json
import numpy as np
from PIL import Image

SOURCE = Path(r"C:\Users\Cells\Desktop\Overlay C.png")
OUT = Path(__file__).resolve().parent
original = Image.open(SOURCE).convert("RGBA")
pixels = np.array(original)
rgb = pixels[..., :3].astype(np.float64) / 255.0
alpha = pixels[..., 3].astype(np.float64) / 255.0

def blur(data, sigma):
    radius = max(1, int(np.ceil(3 * sigma)))
    weights = np.exp(-np.arange(-radius, radius + 1)**2 / (2 * sigma**2))
    weights /= weights.sum()
    result = data.copy()
    for axis in (0, 1):
        padding = [(0, 0)] * data.ndim
        padding[axis] = (radius, radius)
        padded = np.pad(result, padding, mode="edge")
        result = sum(w * np.take(padded, np.arange(data.shape[axis]) + i, axis=axis)
                     for i, w in enumerate(weights))
    return result

# Protect silhouettes and partially transparent pixels, including their RGB.
interior = alpha.copy()
for dy in range(-2, 3):
    for dx in range(-2, 3):
        interior = np.minimum(interior, np.roll(alpha, (dy, dx), (0, 1)))
mask = np.clip((interior - .98) / .02, 0, 1)
smooth = blur(rgb * alpha[..., None], .65) / np.maximum(blur(alpha, .65)[..., None], 1e-8)
residual = rgb - smooth
# Reduce only small, low-contrast artifacts; retain drawn texture and outlines.
quiet = np.exp(-(np.max(np.abs(residual), axis=2) / .025)**2)
clean = rgb - .15 * quiet[..., None] * residual

# Regularized Gaussian-PSF Wiener deconvolution, with unity DC gain.
pad = 12
work = np.pad(clean, ((pad, pad), (pad, pad), (0, 0)), mode="edge")
fy = np.fft.fftfreq(work.shape[0])[:, None]
fx = np.fft.rfftfreq(work.shape[1])[None, :]
transfer = np.exp(-2 * np.pi**2 * .45**2 * (fx*fx + fy*fy))
inverse = transfer * 1.08 / (transfer*transfer + .08)
restored = np.fft.irfft2(np.fft.rfft2(work, axes=(0, 1)) * inverse[..., None],
                          s=work.shape[:2], axes=(0, 1)).real[pad:-pad, pad:-pad]
detail = clean - blur(clean, .8)
change = .35 * (restored - clean) + .25 * detail
# Cap correction to avoid ringing and keep the original palette stable.
candidate = clean + np.clip(change, -.035, .035)
result = pixels.copy()
result[..., :3] = np.rint(np.clip(rgb + mask[..., None] * (candidate - rgb), 0, 1) * 255).astype(np.uint8)
destination = OUT / "Overlay C-restored.png"
Image.fromarray(result).save(destination)
check = np.array(Image.open(destination))
assert check.shape == pixels.shape
assert np.array_equal(check[..., 3], pixels[..., 3])
assert np.array_equal(check[mask == 0], pixels[mask == 0])
report = {"source": str(SOURCE), "output": str(destination), "dimensions": list(original.size),
          "alpha_identical": True, "protected_edge_pixels_identical": True,
          "resampling": False, "changed_rgb_pixels": int(np.any(check[..., :3] != pixels[..., :3], axis=2).sum())}
(OUT / "verification.json").write_text(json.dumps(report, indent=2))
print(json.dumps(report, indent=2))
# Enlarged comparison uses nearest-neighbor only for the review image.
box = (165, 158, 280, 345)
before = original.crop(box).resize((345, 561), Image.Resampling.NEAREST)
after = Image.open(destination).crop(box).resize((345, 561), Image.Resampling.NEAREST)
preview = Image.new("RGBA", (690, 561), (45, 45, 45, 255))
preview.alpha_composite(before, (0, 0))
preview.alpha_composite(after, (345, 0))
preview.convert("RGB").save(OUT / "comparison.png")
