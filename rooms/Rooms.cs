namespace KempuNela;

/// <summary>
/// The rooms in use right now. A room is in memory while someone is using it
/// and is read back from the store the next time, so quiet rooms cost nothing.
/// </summary>
sealed class Rooms(Store store)
{
    private readonly Lock _one = new();
    private readonly Dictionary<string, (Room Room, int Users)> _open = [];

    /// <summary>There is only ever one Room for a code. Pair each call with Leave.</summary>
    public Room Enter(string code)
    {
        lock (_one)
        {
            var (room, users) = _open.GetValueOrDefault(code, (null!, 0));
            room ??= new Room(code, store);
            _open[code] = (room, users + 1);
            return room;
        }
    }

    public void Leave(Room room)
    {
        lock (_one)
        {
            var users = _open[room.Code].Users - 1;
            if (users > 0) { _open[room.Code] = (room, users); return; }
            _open.Remove(room.Code);
        }
        room.Retire();
    }

    /// <summary>Wipes rooms nobody has touched for a while.</summary>
    public async Task Sweep()
    {
        foreach (var code in store.Expired())
        {
            var room = Enter(code);
            try { await room.WipeIfExpired(); }
            finally { Leave(room); }
        }
    }
}
