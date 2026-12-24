using System.Text.Json;
using System.Text.Json.Nodes;
using System.Text.RegularExpressions;
using System.Threading.Channels;

namespace KempuNela;

/// <summary>
/// One room is one game. The room throws the shells and keeps the list of what
/// was done, in order. It does not know the rules: every device works through
/// the same list with the same rules, and skips anything not allowed. So a
/// throw cannot be faked, and nobody's device is in charge.
///
/// A room is a small actor. Everything that touches its state waits in one
/// queue and runs one at a time, so nothing below needs a lock.
/// </summary>
sealed partial class Room
{
    private const int Phrases = 6, LongestGame = 6000;
    private static readonly TimeSpan Keep = TimeSpan.FromDays(21), KeepEmpty = TimeSpan.FromDays(1);

    private readonly Store _store;
    private readonly Channel<Action> _queue = Channel.CreateUnbounded<Action>(new() { SingleReader = true });
    private readonly List<Connection> _here = [];
    private Table? _table;
    private int _length;

    public string Code { get; }

    public Room(string code, Store store)
    {
        Code = code;
        _store = store;
        _queue.Writer.TryWrite(() => { if (store.Load(code) is { } saved) (_table, _length) = saved; });
        _ = Task.Run(async () => { await foreach (var job in _queue.Reader.ReadAllAsync()) try { job(); } catch { /* reported to whoever asked */ } });
    }

    public void Retire() => _queue.Writer.TryComplete();

    /// <summary>Runs something in turn. Callers wait, so a device has at most one message queued.</summary>
    private Task<T> InTurn<T>(Func<T> job)
    {
        var done = new TaskCompletionSource<T>(TaskCreationOptions.RunContinuationsAsynchronously);
        _queue.Writer.TryWrite(() =>
        {
            try { done.SetResult(job()); }
            catch (Exception e) { done.SetException(e); }
        });
        return done.Task;
    }

    private Task InTurn(Action job) => InTurn(() => { job(); return true; });

    /// <summary>Returns the maker's secret, or null if the code is in use.</summary>
    public Task<string?> Create(Table table) => InTurn(() =>
    {
        if (_table is not null) return null;
        var token = Secrets.NewToken();
        table.Seats[table.Owner].Key = Secrets.Fingerprint(token);
        table.MaybeStart();
        // Clears anything left by an expired room that had the same code.
        _store.Save(Code, table, KeepEmpty, clearLog: true);
        (_table, _length) = (table, 0);
        return token;
    });

    public Task Gone(Connection from) => InTurn(() =>
    {
        _here.Remove(from);
        if (from.Seat < 0) return;
        from.Seat = -1;
        TellSeats();
    });

    public Task WipeIfExpired() => InTurn(() => { if (_store.IsExpired(Code)) Wipe(); });

    public Task Hear(Connection from, JsonElement message) => InTurn(() =>
    {
        if (from.IsClosing) return;
        var kind = message.Property("t").Text();
        if (_table is null) from.Refuse("no_room");
        else if (kind == "join") Join(from, message);
        else if (from.Seat < 0) from.Refuse("bad_request");
        else switch (kind)
        {
            case "start": Start(from.Seat); break;
            case "throw" or "move": Act(from.Seat, message, kind); break;
            case "say":
                if (message.Property("phrase").Whole(0, Phrases - 1) is { } phrase) Tell(new { t = "said", seat = from.Seat, phrase });
                break;
            case "stand_in": StandIn(message); break;
            case "again": PlayAgain(from.Seat); break;
            case "leave": Leave(from); break;
        }
    });

    private void Join(Connection from, JsonElement message)
    {
        // The device makes its own secret, so asking twice after a lost reply
        // gives the same seat, not a second one.
        if (message.Property("token").Text() is not { } token || !TokenShape().IsMatch(token)) { from.Refuse("bad_request"); return; }
        var key = Secrets.Fingerprint(token);
        var seat = Array.FindIndex(_table!.Seats, s => s.Key == key);
        if (seat >= 0)
        {
            // The same seat opened twice: the newer one wins.
            foreach (var other in _here.Where(c => c != from && c.Seat == seat))
            {
                other.Seat = -1;
                other.Close(4001, "elsewhere");
            }
        }
        else
        {
            if (message.Property("returning").ValueKind == JsonValueKind.True) { from.Refuse("not_yours"); return; }
            if (_table.Started) { from.Refuse("started"); return; }
            seat = Array.FindIndex(_table.Seats, s => s.Kind == Table.Person && s.Key is null);
            if (seat < 0) { from.Refuse("full"); return; }
            _table.Seats[seat].Key = key;
        }
        _table.Seats[seat].StandIn = false;
        from.Seat = seat;
        if (!_here.Contains(from)) _here.Add(from);
        var startedNow = _table.MaybeStart();
        Save();
        var welcome = Seating("welcome");
        welcome["code"] = Code;
        welcome["seat"] = seat;
        welcome["owner"] = _table.Owner;
        welcome["rules"] = JsonSerializer.SerializeToNode(_table.Rules);
        welcome["started"] = _table.Started && !startedNow;
        welcome["log"] = new JsonArray([.. (startedNow ? [] : _store.Entries(Code)).Select(e => JsonNode.Parse(e))]);
        from.Send(JsonSerializer.SerializeToUtf8Bytes(welcome));
        TellSeats();
        if (startedNow) TellStart();
    }

    private void Start(int seat)
    {
        if (_table!.Started || seat != _table.Owner) return;
        foreach (var s in _table.Seats) if (s.Kind == Table.Person && s.Key is null) s.Kind = Table.Steady;
        _table.MaybeStart();
        Save();
        TellSeats();
        TellStart();
    }

    /// <summary>Adds a throw or a move, if the sender has seen everything before it.</summary>
    private void Act(int from, JsonElement message, string kind)
    {
        if (!_table!.Started || message.Property("seat").Whole(0, 3) is not { } seat) return;
        if (seat != from && !(_table.IsComputer(seat) && from == Driver())) return;
        // Two devices can answer at once, or one can answer twice after a
        // dropped connection. Only the first is kept.
        if (_length >= LongestGame || message.Property("n").Whole(_length, _length) is null) return;
        string entry;
        if (kind == "throw")
            entry = JsonSerializer.Serialize(new { n = _length, t = kind, seat, value = Secrets.ThrowShells(_table.Shells) });
        else if (message.Property("piece").Whole(0, 5) is { } piece && message.Property("value").Whole(1, 12) is { } value)
            entry = JsonSerializer.Serialize(new { n = _length, t = kind, seat, piece, value, pair = message.Property("pair").ValueKind == JsonValueKind.True });
        else return;
        _store.Append(Code, _length, entry, Keep);
        _length++;
        Tell(System.Text.Encoding.UTF8.GetBytes($$"""{"t":"act","entry":{{entry}}}"""));
    }

    /// <summary>Lets a computer play for someone who has gone, until they return.</summary>
    private void StandIn(JsonElement message)
    {
        if (!_table!.Started || message.Property("seat").Whole(0, 3) is not { } seat) return;
        if (_table.Seats[seat].Kind != Table.Person || _here.Any(c => c.Seat == seat)) return;
        _table.Seats[seat].StandIn = true;
        Save();
        TellSeats();
    }

    /// <summary>
    /// A fresh game in the same room, once every person in it has asked. Asking
    /// a second time means going on without those who have left.
    /// </summary>
    private void PlayAgain(int seat)
    {
        if (!_table!.Started || _length == 0) return;
        var insists = !_table.Again.Add(seat);
        var missing = Enumerable.Range(0, 4).Where(i => _table.Seats[i] is { Kind: Table.Person, StandIn: false } && !_table.Again.Contains(i)).ToList();
        if (insists && !missing.Any(i => _here.Any(c => c.Seat == i)))
        {
            foreach (var i in missing) _table.Seats[i].StandIn = true;
            missing.Clear();
        }
        var everyone = missing.Count == 0;
        if (everyone) _table.Again.Clear();
        _store.Save(Code, _table, Keep, clearLog: everyone);
        if (everyone) _length = 0;
        TellSeats();
        if (everyone) TellStart();
    }

    /// <summary>Before the game starts, leaving frees the seat for someone else.</summary>
    private void Leave(Connection from)
    {
        if (!_table!.Started)
        {
            if (from.Seat == _table.Owner) { Wipe(); return; }
            _table.Seats[from.Seat].Key = null;
            Save();
        }
        from.Seat = -1;
        from.Close(1000, "bye");
        TellSeats();
    }

    private void Wipe()
    {
        _store.Delete(Code);
        (_table, _length) = (null, 0);
        foreach (var c in _here)
        {
            c.Seat = -1;
            c.Close(4004, "no_room");
        }
        _here.Clear();
    }

    private void Save() => _store.Save(Code, _table!, _table!.Started ? Keep : KeepEmpty);

    /// <summary>The one device that plays the computer seats.</summary>
    private int Driver() => _here.Where(c => c.Seat >= 0).Select(c => c.Seat).DefaultIfEmpty(9).Min();

    private JsonObject Seating(string kind) => new()
    {
        ["t"] = kind,
        ["seats"] = JsonSerializer.SerializeToNode(_table!.Seats.Select((s, i) =>
            new { kind = s.Kind, taken = s.Key is not null, here = _here.Any(c => c.Seat == i), stand_in = s.StandIn })),
        ["driver"] = Driver(),
        ["again"] = JsonSerializer.SerializeToNode(_table.Again),
    };

    private void TellSeats() { if (_table is not null) Tell(JsonSerializer.SerializeToUtf8Bytes(Seating("seats"))); }
    private void TellStart() => Tell(new { t = "start" });
    private void Tell(object message) => Tell(JsonSerializer.SerializeToUtf8Bytes(message));
    private void Tell(byte[] message) { foreach (var c in _here) if (c.Seat >= 0) c.Send(message); }

    [GeneratedRegex("^[0-9a-f]{40}\\z")]
    private static partial Regex TokenShape();
}
