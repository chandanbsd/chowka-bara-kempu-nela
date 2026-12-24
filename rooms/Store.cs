using System.Text.Json;
using Microsoft.Data.Sqlite;

namespace KempuNela;

/// <summary>All rooms in one SQLite file. Writes are safely on disk before anyone is told.</summary>
sealed class Store : IDisposable
{
    private readonly SqliteConnection _db;
    private readonly Lock _one = new();

    public Store(string path)
    {
        _db = new SqliteConnection(new SqliteConnectionStringBuilder { DataSource = path, Pooling = false }.ToString());
        _db.Open();
        Run("""
            PRAGMA journal_mode = WAL;
            PRAGMA synchronous = FULL;
            CREATE TABLE IF NOT EXISTS rooms (code TEXT PRIMARY KEY, state TEXT NOT NULL, expires INTEGER NOT NULL) WITHOUT ROWID;
            CREATE INDEX IF NOT EXISTS rooms_expires ON rooms (expires);
            CREATE TABLE IF NOT EXISTS log (code TEXT NOT NULL, n INTEGER NOT NULL, entry TEXT NOT NULL, PRIMARY KEY (code, n)) WITHOUT ROWID;
            """);
    }

    private static long Now => DateTimeOffset.UtcNow.ToUnixTimeSeconds();

    public void Check() { lock (_one) Read("SELECT COUNT(*) FROM rooms WHERE code = ''", r => r.GetInt32(0)); }

    public (Table Table, int Length)? Load(string code)
    {
        lock (_one)
        {
            var state = Read("SELECT state FROM rooms WHERE code = $a AND expires > $b", r => r.GetString(0), code, Now);
            if (state.Count == 0) return null;
            var length = Read("SELECT COUNT(*) FROM log WHERE code = $a", r => r.GetInt32(0), code)[0];
            return (JsonSerializer.Deserialize<Table>(state[0])!, length);
        }
    }

    public void Save(string code, Table table, TimeSpan keep, bool clearLog = false)
    {
        lock (_one)
        {
            using var together = _db.BeginTransaction();
            if (clearLog) Run("DELETE FROM log WHERE code = $a", code);
            Run("INSERT INTO rooms VALUES ($a, $b, $c) ON CONFLICT (code) DO UPDATE SET state = excluded.state, expires = excluded.expires",
                code, JsonSerializer.Serialize(table), Now + (long)keep.TotalSeconds);
            together.Commit();
        }
    }

    public void Append(string code, int n, string entry, TimeSpan keep)
    {
        lock (_one)
        {
            using var together = _db.BeginTransaction();
            Run("INSERT INTO log VALUES ($a, $b, $c)", code, n, entry);
            // Being a little early or late matters little over three weeks.
            if (n % 20 == 0) Run("UPDATE rooms SET expires = $b WHERE code = $a", code, Now + (long)keep.TotalSeconds);
            together.Commit();
        }
    }

    public List<string> Entries(string code)
    {
        lock (_one) return Read("SELECT entry FROM log WHERE code = $a ORDER BY n", r => r.GetString(0), code);
    }

    public List<string> Expired()
    {
        lock (_one) return Read("SELECT code FROM rooms WHERE expires <= $a", r => r.GetString(0), Now);
    }

    public bool IsExpired(string code)
    {
        lock (_one) return Read("SELECT 1 FROM rooms WHERE code = $a AND expires <= $b", r => 1, code, Now).Count > 0;
    }

    public void Delete(string code)
    {
        lock (_one)
        {
            using var together = _db.BeginTransaction();
            Run("DELETE FROM log WHERE code = $a", code);
            Run("DELETE FROM rooms WHERE code = $a", code);
            together.Commit();
        }
    }

    private SqliteCommand Command(string sql, object[] values)
    {
        var command = _db.CreateCommand();
        command.CommandText = sql;
        for (var i = 0; i < values.Length; i++) command.Parameters.AddWithValue("$" + (char)('a' + i), values[i]);
        return command;
    }

    private void Run(string sql, params object[] values)
    {
        using var command = Command(sql, values);
        command.ExecuteNonQuery();
    }

    private List<T> Read<T>(string sql, Func<SqliteDataReader, T> read, params object[] values)
    {
        using var command = Command(sql, values);
        using var rows = command.ExecuteReader();
        var all = new List<T>();
        while (rows.Read()) all.Add(read(rows));
        return all;
    }

    public void Dispose() => _db.Dispose();
}
