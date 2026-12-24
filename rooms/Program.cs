using System.Net;
using System.Text.Json;
using System.Text.RegularExpressions;
using System.Threading.RateLimiting;
using KempuNela;

var builder = WebApplication.CreateSlimBuilder(args);
// No request logs: we do not want to know who plays.
builder.Logging.SetMinimumLevel(LogLevel.Warning);
builder.WebHost.ConfigureKestrel(k => k.Limits.MaxRequestBodySize = 8192);
builder.Services.Configure<HostOptions>(o => o.ShutdownTimeout = TimeSpan.FromSeconds(8));

var settings = builder.Configuration;
using var store = new Store(settings["DATABASE_PATH"] ?? "rooms.db");
var rooms = new Rooms(store);
var most = settings.GetValue("MAX_CONNECTIONS", 4000);
// Only behind our own web server, which adds the caller's address itself.
var proxied = settings.GetValue("BEHIND_PROXY", false);
using var creating = PerCaller(settings.GetValue("CREATE_PER_MINUTE", 30));
using var joining = PerCaller(settings.GetValue("JOIN_PER_MINUTE", 300));
var open = 0;

var app = builder.Build();
app.UseWebSockets();
app.MapGet("/", () => "Kempu Nela rooms");
app.MapGet("/healthz", () => { store.Check(); return "ok"; });

app.MapPost("/rooms", async (HttpContext http) =>
{
    if (!creating.AttemptAcquire(Caller(http)).IsAcquired) return Problem(429, "busy");
    using var reader = new StreamReader(http.Request.Body);
    var body = await reader.ReadToEndAsync();
    if (body.Length > 2000) return Problem(413, "bad_request");
    JsonDocument wanted;
    try { wanted = JsonDocument.Parse(body); }
    catch (JsonException) { return Problem(400, "bad_request"); }
    using (wanted)
    {
        if (Table.Read(wanted.RootElement) is not { } table) return Problem(400, "bad_request");
        for (var attempt = 0; attempt < 5; attempt++)
        {
            var code = Secrets.NewCode();
            var room = rooms.Enter(code);
            try
            {
                if (await room.Create(table) is { } token)
                    return Results.Json(new { code, seat = table.Owner, token });
            }
            finally { rooms.Leave(room); }
        }
    }
    return Problem(503, "busy");
});

app.Map("/rooms/{code}/ws", async (HttpContext http, string code) =>
{
    code = code.ToUpperInvariant();
    if (!CodeShape().IsMatch(code)) { await Problem(404, "no_room").ExecuteAsync(http); return; }
    if (!http.WebSockets.IsWebSocketRequest) { await Problem(426, "bad_request").ExecuteAsync(http); return; }
    if (!joining.AttemptAcquire(Caller(http)).IsAcquired) { await Problem(429, "busy").ExecuteAsync(http); return; }
    if (Interlocked.Increment(ref open) > most)
    {
        Interlocked.Decrement(ref open);
        await Problem(503, "busy").ExecuteAsync(http);
        return;
    }
    try
    {
        using var socket = await http.WebSockets.AcceptWebSocketAsync();
        var room = rooms.Enter(code);
        try { await new Connection(socket, room).Run(app.Lifetime.ApplicationStopping); }
        finally { rooms.Leave(room); }
    }
    finally { Interlocked.Decrement(ref open); }
});
app.MapFallback(() => Problem(404, "not_found"));

using var sweeping = new PeriodicTimer(TimeSpan.FromMinutes(10));
_ = Task.Run(async () =>
{
    do
    {
        try { await rooms.Sweep(); }
        catch (Exception e) { app.Logger.LogError(e, "sweep failed"); }
    } while (await sweeping.WaitForNextTickAsync());
});
await app.RunAsync();

static IResult Problem(int status, string error) => Results.Json(new { error }, statusCode: status);

// Used only to slow down floods. It is never stored.
IPAddress Caller(HttpContext http)
{
    var address = http.Connection.RemoteIpAddress ?? IPAddress.None;
    if (proxied && IPAddress.TryParse(http.Request.Headers["X-Forwarded-For"].ToString().Split(',')[^1].Trim(), out var told)) address = told;
    if (address.IsIPv4MappedToIPv6) address = address.MapToIPv4();
    if (address.AddressFamily != System.Net.Sockets.AddressFamily.InterNetworkV6) return address;
    // One home usually has a whole /64 to itself.
    var bytes = address.GetAddressBytes();
    Array.Clear(bytes, 8, 8);
    return new IPAddress(bytes);
}

static PartitionedRateLimiter<IPAddress> PerCaller(int limit) =>
    PartitionedRateLimiter.Create<IPAddress, IPAddress>(who => RateLimitPartition.GetFixedWindowLimiter(who,
        _ => new FixedWindowRateLimiterOptions { PermitLimit = limit, Window = TimeSpan.FromMinutes(1) }));

partial class Program
{
    [GeneratedRegex("^[BCDFGHJKMNPQRTVWXYZ2346789]{6}\\z")]
    private static partial Regex CodeShape();
}
