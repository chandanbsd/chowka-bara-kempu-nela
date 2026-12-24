<p align="center">
  <img src="store-assets/social/readme-hero-1600x700.jpg" alt="Cowrie shells tumbling over a chalk board on a red floor. Chowka Bara, Kempu Nela.">
</p>

<p align="center">
  <b>The cowrie-shell game of Karnataka, on the red floor where it belongs.</b><br>
  Mac · Windows · Linux · Android · iPhone and iPad<br><br>
  <a href="https://github.com/chandanbsd/chowka-bara-kempu-nela/releases"><b>Download</b></a> ·
  <a href="#how-to-play">How to play</a> ·
  <a href="PRIVACY.md">Privacy</a> ·
  <a href="https://github.com/chandanbsd/chowka-bara-kempu-nela/issues">Help</a>
</p>

---

**Chowka Bara** (ಚೌಕಾಬಾರ) is a race game that families in Karnataka have played
for generations. You need a floor, a piece of chalk, a few cowrie shells, and
whatever small things are at hand: tamarind seeds, bits of broken bangle,
buttons, pebbles.

***Kempu nela*** (ಕೆಂಪು ನೆಲ) means *red floor*: the polished red-oxide kind that
keeps old houses cool in the afternoon. This game puts you back on it, with the
sun coming through the window bars.

<p align="center">
  <img src="store-assets/social/play.webp" width="800" alt="The shells are shaken and thrown, four mouths land up, and a piece sends another home.">
</p>

## Ways to play

- **Alone**, against the computer at three strengths.
- **Together**, passing one device around.
- **On the same Wi-Fi**, with no internet. One device runs the game.
- **Online**, with friends anywhere, using a six-letter code.

Two to four players, people and computers in any mix. In English and Kannada.
**No accounts, no ads, no tracking.**

<p align="center">
  <img src="store-assets/ios/captures/01-board.jpg" width="24%" alt="Choosing where to move">
  <img src="store-assets/ios/captures/04-big.jpg" width="24%" alt="The 7×7 board, drawn in the sand">
  <img src="store-assets/ios/captures/07-friends.jpg" width="24%" alt="Waiting for friends with a six-letter code">
  <img src="store-assets/ios/captures/09-kannada.jpg" width="24%" alt="The title in Kannada, at Hampi">
</p>

## Places to play

Each is drawn from a different corner of Karnataka, and you can move between them
at any time, even in the middle of a game. Friends each see the place they chose.

| | |
|---|---|
| <img src="docs/places/hampi.jpg" alt="A board cut into a granite floor between temple pillars, with boulder hills and a gopura at sunset."> | <img src="docs/places/mysuru.jpg" alt="A board inlaid in rosewood, tinted by stained glass, in a palace hall with turquoise arches."> |
| **Hampi.** Cut into a temple's stone floor, at sunset. People really did carve game boards there. | **Mysuru.** Rosewood inlay in the palace, under stained glass, with Mysore pak to hand. |
| <img src="docs/places/karavali.jpg" alt="A board drawn in beach sand under the shadows of coconut palms, with the sea behind."> | <img src="docs/places/bidar.jpg" alt="A black Bidri board inlaid with silver, lit by a lamp and by moonlight through a stone screen."> |
| **Karavali.** Drawn in the sand, in the shade of coconut palms. | **Bidar.** Bidri silver by lamplight, on a moonlit night. |

And **Kempu Nela**, the red floor at home, where it all starts.

## How to play

New to it? Choose **How to play**, then **Learn by playing**: a short game that
shows you each rule as it comes up.

Hold the shells (or the space bar) to shake them, and let go to throw. Then
choose a piece.

1. **Throw.** Walk as many squares as there are mouths facing up. All four up is
   **chowka**, 4. None up is **bara**, 8. Both give you another throw.
2. **Go around.** Your four pieces start on your home square and go around the
   outer ring, anticlockwise.
3. **Send them home.** Land on another player's piece to send it back. That is a
   **kadi**. It gives you another throw, and opens the inner ring to you.
4. **Stay safe.** Pieces on the squares marked with a cross cannot be taken.
5. **Come in.** Go around the inner ring, clockwise, to the centre. Whoever first
   brings all four pieces there wins. The last step needs an exact throw.

There is also a bigger **7×7 board**, with six shells, six pieces each and three
rings, walked one way and then the other. All six up is 6 and none up is bara, 12.
Both give another throw. Leave a whole afternoon for it.

Every house plays a little differently, so these are switches:

| House rule | Usually |
|---|---|
| Capture once before going inside | Yes |
| Exact throw to reach the centre | Yes |
| Three bonus throws in a row are lost | Yes |
| Chowka or bara needed to bring a piece in | No |
| Two on a square make a pair (*gatti*) | No |

Did your house play it another way?
[Tell us](https://github.com/chandanbsd/chowka-bara-kempu-nela/issues).

## Get it

Everything is on the
[Releases page](https://github.com/chandanbsd/chowka-bara-kempu-nela/releases),
which also says how to open it the first time. The game is not in the app stores
yet.

---

# For developers

Made with [Godot 4.8](https://godotengine.org) and GDScript. Every mesh is
sculpted from formulas, every texture is painted by a shader, every sound is
synthesised, and the shells fall by their own small physics. The online room
server is C#.

## Run it

```bash
godot --path .
```

## Where things are

| Folder | What is in it |
|---|---|
| `src/rules` | The whole game as plain logic: route, house rules, turns, computer players |
| `src/world` | Room, board, pieces, shells and the physics of a throw |
| `src/net` | The line to a room, and a room that runs on a player's own device |
| `src/ui` | Menus, on-screen prompts, English and Kannada text (`words.gd`) |
| `src/game.gd` | Turns, input and camera |
| `shaders` | Floor, chalk, shells, glass, brass and so on |
| `rooms` | The online room server, in C# |
| `server` | The same server for Cloudflare Workers, not in use |
| `tools` | Make the meshes, sounds, icons, store pictures and films |
| `store-assets` | Pictures, films and words for each store |
| `docs` | [How to make a release](docs/RELEASING.md) |

## How playing together works

Every room is one numbered list of throws and moves. Each device works through
the same list with the same rules and skips anything that is not allowed, so all
boards agree and nobody's device is in charge.

- **Online**, the room server throws the shells and keeps the list. No device can
  choose its own throw. A room is wiped 21 days after its last use.
- **On the same Wi-Fi**, the host's game does the same job. The six-letter code
  *is* the host's address on the local network, so there is nothing to search for.

To run the online server on your own computer:

```bash
cd rooms && ASPNETCORE_URLS=http://127.0.0.1:8787 dotnet run -c Release
```

then start the game with `KEMPU_NELA_SERVER=http://127.0.0.1:8787`. More in
[rooms/README.md](rooms/README.md).

## Checks

```bash
python3 tests/all.py             # rules, shells, offline games, Wi-Fi, rooms
python3 tests/online_check.py    # whole games between copies, with dropped lines
```

Both start their own room server and need .NET 10 and Node. GitHub runs them on
every push. Some more open a window and save pictures: see the top of
`tests/play_through.gd` and `tests/menu_shots.gd`.

## Credits

By chandanbsd. Fonts: Tiro Kannada and Baloo Tamma 2, under the SIL Open Font
License (see `assets/fonts`). Made with Godot Engine, under the MIT license.
Everything else was made for this game.

No licence has been chosen for the game's own code and art yet, so all rights are
reserved for now. You are welcome to read it.
