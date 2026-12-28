# Patches for Readboy G500X

## 0001-input-goodix-force-1200x1920-readboy-g500x.patch

Quirk for the non-original G500X panel: the Goodix GT9271 reports raw
coordinates in 1920x1200 landscape orientation, while the mainline DRM panel
is 1200x1920 portrait. When the controller reports an invalid config, the
driver falls back to 4095x4095 and makes the touch area shrink. This patch
forces the fallback input range to logical 1200x1920 and swaps X/Y.

Apply on top of the mainline msm89x7 tree:

```bash
git apply patches/0001-input-goodix-force-1200x1920-readboy-g500x.patch
```
