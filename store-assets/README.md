# Store pictures, films and words

One folder per platform. Everything here is made from the game itself:

```bash
python3 tools/store_assets.py            # make everything again, then check it
python3 tools/store_assets.py ios macos  # only some folders
python3 tools/store_assets.py check      # only check sizes, formats and lengths
```

| Folder | Holds |
|---|---|
| `ios` | Screenshots for the large (6.9") and medium (6.3") iPhone, app preview, header, search results picture, icon, words for all of the App Store. `kannada` holds the same screenshots in Kannada, here and in the next two |
| `ipados` | Screenshots for the 13" iPad, app preview, icon |
| `macos` | Screenshots, app preview, icon |
| `android` | Phone, 7" and 10" tablet screenshots (eight, the most Google takes; the others have ten), feature graphic, icon, words in English and Kannada. `emulator` holds captures from the Android emulator |
| `windows` | Plain screenshots, super hero art, poster, box art, tile, trailer |
| `linux` | Plain screenshots, icon, banner |
| `social` | The pictures on the front page of the repository, and GitHub's link preview |

`listing.md` in each folder has the name, description, keywords and answers for
that store. `captures` holds the same pictures without words on them.

## How the pictures were taken

`tools/app_store_pictures.gd` makes the App Store's screenshots, and
`tools/store_pictures.gd` all the others. Both run the real game at the exact size
each store asks for, set the table at a good moment and take the picture. Phones
and tablets are drawn with the graphics the game uses on phones. They were taken
on a Mac, not on the devices.

The App Store's fill the whole picture. The hero, the four places and the kadi are
seen from low down, close to where the camera is behind the title; in play it looks
from higher up. The others are the screens as they are, moved to make room for the
words.

The films (`tools/film.sh`) are the real game with its own sound and camera. The
clip on the front page is from an earlier one.

## The rules they follow

Read on 24 December 2026:

- [Apple, screenshots](https://developer.apple.com/help/app-store-connect/reference/app-information/screenshot-specifications/):
  1 to 10 each, no see-through parts; medium iPhone and 13" iPad are required.
  From April 2027 Apple also wants iPhone Duo pictures of apps built with its newest
  tools; those are not made yet.
- [Apple, languages](https://developer.apple.com/help/app-store-connect/reference/app-information/app-store-localizations/):
  Kannada is one of them.
- [Apple, previews](https://developer.apple.com/help/app-store-connect/reference/app-information/app-preview-specifications/):
  15 to 30 seconds, H.264 High, 30 frames a second, stereo AAC, up to 500 MB.
- [Apple, header and search results](https://developer.apple.com/help/app-store-connect/reference/app-information/creative-assets-specifications/)
  (read on 26 December 2026): 3840×1646 PNG, and up to 3840×2560; what matters
  stays in the middle. [Apple's advice](https://developer.apple.com/app-store/asset-best-practices/):
  one clear idea, and any words in every language of the app.
- [Google Play](https://support.google.com/googleplay/android-developer/answer/9866151):
  4 or more at 1080 pixels or larger, words on no more than a fifth of the picture.
- [Microsoft Store](https://learn.microsoft.com/en-us/windows/apps/publish/publish-your-app/msix/screenshots-and-images):
  PNG, no marketing text on screenshots, no title in the hero art.
- [Flathub](https://docs.flathub.org/docs/for-app-authors/metainfo-guidelines/quality-guidelines):
  plain pictures of the game, no added text.
