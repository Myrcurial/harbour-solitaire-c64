# C64 Solitaire for Sailfish OS

Klondike (draw one) with an 8-bit home computer look, made for the Commodore Callback 8020.

| C64 blue | Monochrome | Win (test render) |
| --- | --- | --- |
| ![C64 blue](docs/c64-blue.png) | ![Monochrome](docs/monochrome.png) | ![Win](docs/win.png) |

## Install on the phone

Download the `.noarch.rpm` from [Releases](https://github.com/Myrcurial/harbour-solitaire-c64/releases).

1. Settings -> Untrusted software -> allow.
2. Copy the `.noarch.rpm` to the phone and open it.

## Keys

| Key | Does |
| --- | --- |
| D-pad, or 5 / 7 / 8 / 9 | move the cursor |
| OK or 0 | auto mode: send the card to the obvious place. Manual mode: pick up, then drop |
| * | switch auto / manual |
| 1 | undo (puts a carried card back first) |
| 2, then 2 again | new game |
| 3 | C64 blue or green monochrome (red suits are hollow) |
| # | sound on or off |

### Touch

Touch works too, tested on the Callback 8020. Tapping a card, pile or empty
column is the same as moving the cursor there and pressing OK, in both auto and
manual mode. Tap the stock to draw.

## Develop

- `./build.sh` builds the RPM into `dist/`
- `./tests/run.sh` checks the rules and the keys (node and Qt 5)
- `node tools/make-assets.js` regenerates sounds, suit images and icons

## License

[MIT](LICENSE). The bundled Press Start 2P font is under the SIL Open Font License, see [qml/fonts/OFL.txt](qml/fonts/OFL.txt).
