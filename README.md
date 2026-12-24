# Chowka Bara: Kempu Nela (ಕೆಂಪು ನೆಲ)

The cowrie-shell game of Karnataka, played on a red-oxide floor
(*kempu nela* is Kannada for "red floor"). By chandanbsd.
Made with Godot 4.8 and GDScript.

## Run it

    ~/Applications/Godot.app/Contents/MacOS/Godot --path .

Hold the shells (or the space bar) to shake them and let go to throw, then
choose a piece. Escape opens the menu.

## Where things are

| Folder | What is in it |
|---|---|
| `src/rules` | The whole game as plain logic: route, house rules, turns, computer players |
| `src/world` | Room, board, pieces, shells and the physics of a throw |
| `src/net` | The line to an online room: joining, reconnecting, catching up |
| `src/ui` | Menus, on-screen prompts, English and Kannada text (`words.gd`) |
| `src/game.gd` | Turns, input and camera |
| `shaders` | Floor, chalk, shells, glass, brass and so on |
| `tools` | `bake.gd` makes the meshes and textures, `make_sounds.py` makes the sounds |

## Playing online

One player makes a room and passes on its six-letter code. There are no
accounts. The room server (`server/`, for Cloudflare Workers) throws the shells
and keeps the list of throws and moves. Every device checks that list against
the rules, so a throw cannot be faked and nobody's device has to stay on.

The server stores, per room: the house rules, which seats are taken, a
fingerprint of each seat's secret, and the throws and moves. No names, no
internet addresses, no logs. A room is wiped 21 days after its last move, or
after a day if the game never started. Offline games never leave the device.

To run rooms on this computer only:

    cd server && npm install && npm run dev

To put them on the internet, with your own Cloudflare account:

    cd server && npx wrangler login && npm run deploy

then set `online/server` in `project.godot` to the address it prints.

## Checks

With the room server running on this computer:

    python3 tests/all.py             # rules, shells, offline games, rooms
    python3 tests/online_check.py    # whole online games between copies

These open a window, click through the game and save pictures:

    G=~/Applications/Godot.app/Contents/MacOS/Godot
    $G --path . --script tests/play_through.gd -- /some/folder 3
    $G --path . --script tests/online_shots.gd -- /some/folder

## Credits

Fonts: Tiro Kannada and Baloo Tamma 2, both under the SIL Open Font License
(see `assets/fonts`). Everything else was made for this game.
