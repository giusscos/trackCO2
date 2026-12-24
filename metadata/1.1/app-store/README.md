# App Store screenshots, Emi & CO2 1.1

`final/<device>/<language>/` is the set to upload: the Playful look, app screens in English, headlines and speech bubbles translated.

| Folder | App Store slot | Size | Images |
|---|---|---|---|
| `final/iphone` | iPhone 6.9" | 1320 × 2868 | 7 |
| `final/ipad` | iPad 13" | 2064 × 2752 | 5 |
| `final/iphone-duo` | iPhone Duo, unfolded | 2853 × 2007 | 5 |

Store languages: `en` for en-US, en-GB and en-CA; `es` for es-ES and es-MX; `nb` for no; `pt` for pt-PT; the others keep their code.

`looks/` and `looks.png` hold the seven looks tried in English.

## Rebuild
Run in `source/`:
- `swiftc -O snap.swift -o snap` builds the renderer (first time only)
- `python3 prep.py` cuts the cards out of `captures/iphone`
- `python3 final.py [languages] [devices]` renders the set, e.g. `python3 final.py de,it ipad`

Headlines are in `copy_playful.py`. Emi's lines come from the app's own `Localizable.strings`.

## Captures
Debug build, language en, region IE, status bar 9:41, launched with `-screenshotData` and a debug screen name.
The iPhone Duo must be unfolded, and its inner screen is captured with `simctl io … screenshot --display=3`.
