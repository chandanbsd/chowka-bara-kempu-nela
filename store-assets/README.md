# Store pictures, films and words

One folder per platform. Everything here is made from the game itself:

```bash
python3 tools/store_assets.py            # make everything again, then check it
python3 tools/store_assets.py ios macos  # only some folders
python3 tools/store_assets.py check      # only check sizes, formats and lengths
```

| Folder | Holds |
|---|---|
| `ios` | Screenshots for the large (6.9") and medium (6.3") iPhone, app preview, icon, words |
| `ipados` | Screenshots for the 13" iPad, app preview, icon |
| `macos` | Screenshots, app preview, icon |
| `android` | Phone, 7" and 10" tablet screenshots (eight, the most Google takes; the others have ten), feature graphic, icon, words in English and Kannada. `emulator` holds captures from the Android emulator |
| `windows` | Plain screenshots, super hero art, poster, box art, tile, trailer |
| `linux` | Plain screenshots, icon, banner |
| `social` | The pictures on the front page of the repository, and GitHub's link preview |

`listing.md` in each folder has the name, description, keywords and answers for
that store. `captures` holds the same pictures without words on them.

## How the pictures were taken

`tools/store_pictures.gd` runs the real game at the exact size each store asks
for, sets the table at a good moment and takes the picture. Phones and tablets
are drawn with the graphics the game uses on phones. They were taken on a Mac,
not on the devices.

The films (`tools/film.sh`) are the real game with its own sound. The clip on the
front page is seconds 4 to 17 of the Mac film.

## The rules they follow

Read on 24 December 2026:

- [Apple, screenshots](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/):
  1 to 10 each, no see-through parts; medium iPhone and 13" iPad are required.
  From April 2027 Apple also wants iPhone Duo pictures; those are not made yet.
- [Apple, previews](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications/):
  15 to 30 seconds, H.264 High, 30 frames a second, stereo AAC, up to 500 MB.
- [Google Play](https://support.google.com/googleplay/android-developer/answer/9866151):
  4 or more at 1080 pixels or larger, words on no more than a fifth of the picture.
- [Microsoft Store](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/screenshots-and-images):
  PNG, no marketing text on screenshots, no title in the hero art.
- [Flathub](https://docs.flathub.org/docs/for-app-authors/metainfo-guidelines/quality-guidelines):
  plain pictures of the game, no added text.
