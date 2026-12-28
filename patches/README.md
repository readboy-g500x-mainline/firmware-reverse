# Patches for Readboy G500X

## 0001-input-goodix-force-1200x1920-readboy-g500x.patch

Quirk for the non-original G500X panel: force the Goodix GT9271 fallback
coordinate range to 1200x1920 instead of 4095x4095, and align the G500X DTS
touchscreen-size properties. Apply on top of the mainline msm89x7 tree:

```bash
git am patches/0001-input-goodix-force-1200x1920-readboy-g500x.patch
```
