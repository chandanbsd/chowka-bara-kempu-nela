using System.Text.Json;

namespace KempuNela;

sealed class Seat
{
    /// <summary>0 person, 1 to 3 computer levels, 4 nobody.</summary>
    public int Kind { get; set; }
    /// <summary>Fingerprint of the secret held by the device in this seat.</summary>
    public string? Key { get; set; }
    /// <summary>A computer is playing for a person who is away.</summary>
    public bool StandIn { get; set; }
}

/// <summary>What is remembered about a room, besides its throws and moves.</summary>
sealed class Table
{
    public const int Person = 0, Steady = 2, Nobody = 4;

    public Dictionary<string, object> Rules { get; set; } = [];
    public Seat[] Seats { get; set; } = [];
    public int Owner { get; set; }
    public bool Started { get; set; }
    /// <summary>Seats that have asked for another game in this room.</summary>
    public SortedSet<int> Again { get; set; } = [];
    public int Shells { get; set; }

    public bool IsComputer(int seat) => Seats[seat].StandIn || Seats[seat].Kind is > Person and < Nobody;

    public bool MaybeStart()
    {
        if (Started || Seats.Any(s => s.Kind == Person && s.Key is null)) return false;
        return Started = true;
    }

    /// <summary>Reads a request for a new room, or returns null if it makes no sense.</summary>
    public static Table? Read(JsonElement wanted)
    {
        if (wanted.ValueKind != JsonValueKind.Object || !wanted.TryGetProperty("seats", out var seats)) return null;
        if (seats.ValueKind != JsonValueKind.Array || seats.GetArrayLength() != 4) return null;
        var kinds = seats.EnumerateArray().Select(k => k.Whole(0, 4)).ToArray();
        if (kinds.Contains(null) || !kinds.Contains(Person) || kinds.Count(k => k != Nobody) < 2) return null;
        wanted.TryGetProperty("rules", out var given);
        var size = given.Property("board_size").Whole(7, 7) ?? 5;
        var rules = new Dictionary<string, object> { ["board_size"] = size };
        foreach (var (name, usual) in new[] { ("entry_needs_bonus", false), ("kadi_required", true), ("pairs", false), ("three_bonus_forfeit", true), ("exact_finish", true) })
            rules[name] = given.Property(name).ValueKind switch { JsonValueKind.True => true, JsonValueKind.False => false, _ => usual };
        return new Table
        {
            Rules = rules,
            Shells = size - 1,
            Seats = [.. kinds.Select(k => new Seat { Kind = k!.Value })],
            Owner = Array.IndexOf(kinds, Person),
        };
    }
}

static class JsonReading
{
    public static JsonElement Property(this JsonElement from, string name) =>
        from.ValueKind == JsonValueKind.Object && from.TryGetProperty(name, out var value) ? value : default;

    public static string? Text(this JsonElement value) => value.ValueKind == JsonValueKind.String ? value.GetString() : null;

    public static int? Whole(this JsonElement value, int low, int high) =>
        value.ValueKind == JsonValueKind.Number && value.TryGetDouble(out var d) && d == Math.Floor(d) && d >= low && d <= high ? (int)d : null;
}
