# Kempu Nela room server (C#)

For running rooms on your own machine. It speaks the same messages as the
Cloudflare version in `../server`, so the game works with either.

Each room is a small actor: one queue, one job at a time (`Room.cs`).
Everything is kept in one SQLite file.

    dotnet publish -c Release -o bin/out
    ASPNETCORE_URLS=http://127.0.0.1:8787 dotnet bin/out/KempuNelaRooms.dll

| Setting | Usual | Meaning |
|---|---|---|
| `DATABASE_PATH` | `rooms.db` | Where games are kept |
| `BEHIND_PROXY` | `false` | Trust the last `X-Forwarded-For` address. Only set behind your own web server |
| `CREATE_PER_MINUTE`, `JOIN_PER_MINUTE` | 30, 300 | Limits per caller |
| `MAX_CONNECTIONS` | 4000 | Players connected at once |
| `DOTNET_GCHeapHardLimit` | none | Memory limit in hex bytes, e.g. `0x12C00000` for 300 MB |

Tests, after publishing: `node test/restart.mjs`, `node test/load.mjs 1000`,
and `ROOMS=http://127.0.0.1:8787 node ../server/test/rooms.mjs`.
