# Art

Sources and scripts for the addon icon and the CurseForge logo. Not included in the release zip.

| File | What it is |
|---|---|
| `source/ability_stealth.jpg` | Blizzard's Stealth icon (56×56), the starting point |
| `tint_icon.py` | Violet tint + action-bar slots → `Media/Icon.tga` (64×64) and a preview |
| `make_logo.py` | Same design at 448×448 (8× pixel scale) for the CurseForge logo |
| `minimap_preview.py` | Comparison sheet of icons as they look on the minimap button |
| `StealthOnlyBar_Logo_448.png` | The current CurseForge logo |

Requirements: `pip install cairocffi pillow`

Rebuild the in-game icon (the current one is "option A": bigger slots along the bottom):

```
python art/tint_icon.py art/source/ability_stealth.jpg icon.png Media/Icon.tga icon_preview.png 66 10 3 bottom
```

Rebuild the logo:

```
python art/make_logo.py art/source/ability_stealth.jpg art/StealthOnlyBar_Logo_448.png unused unused 66 10 3 bottom
```

The trailing arguments are slot size, gap, slot count and position (`bottom`, or a top Y value),
measured on a 256-px design.
