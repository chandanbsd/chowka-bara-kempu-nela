using System.Net.WebSockets;
using System.Text.Json;
using System.Threading.Channels;

namespace KempuNela;

/// <summary>One device's line to a room.</summary>
sealed class Connection(WebSocket socket, Room room)
{
    private const int LongestMessage = 500, MessagesPer10Seconds = 80;
    // Devices say "ping" every 15 seconds, so a minute of silence means gone.
    private static readonly TimeSpan Silence = TimeSpan.FromSeconds(60), Goodbye = TimeSpan.FromSeconds(3);
    private static readonly byte[] Pong = "pong"u8.ToArray();

    private readonly Channel<byte[]> _out = Channel.CreateBounded<byte[]>(200);
    private readonly CancellationTokenSource _end = new();
    private (int Code, string Reason) _why = (1000, "bye");
    private int _closing;

    /// <summary>Changed only by the room, in its turn. -1 is not seated.</summary>
    public int Seat { get; set; } = -1;
    public bool IsClosing => Volatile.Read(ref _closing) != 0;

    /// <summary>Never waits: a device too slow to keep up is cut off, and can rejoin.</summary>
    public void Send(byte[] message)
    {
        if (!IsClosing && !_out.Writer.TryWrite(message)) _end.Cancel();
    }

    public void Refuse(string error)
    {
        Send(JsonSerializer.SerializeToUtf8Bytes(new { t = "error", error }));
        Close(4000, error);
    }

    /// <summary>Sends what is waiting, says goodbye, and hangs up soon after.</summary>
    public void Close(int code, string reason)
    {
        if (Interlocked.Exchange(ref _closing, 1) != 0) return;
        _why = (code, reason);
        _out.Writer.TryComplete();
        _end.CancelAfter(Goodbye);
    }

    public async Task Run(CancellationToken stopping)
    {
        using var stop = stopping.Register(() => Close(1001, "restarting"));
        var writing = Write();
        try { await Read(); }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException) { }
        finally
        {
            try { await room.Gone(this); }
            finally
            {
                Close(1000, "bye");
                await writing;
                _end.Dispose();
            }
        }
    }

    private async Task Read()
    {
        var buffer = new byte[2048];
        var (since, count) = (Environment.TickCount64, 0);
        while (true)
        {
            using var quiet = CancellationTokenSource.CreateLinkedTokenSource(_end.Token);
            quiet.CancelAfter(Silence);
            var length = 0;
            ValueWebSocketReceiveResult got;
            do
            {
                got = await socket.ReceiveAsync(buffer.AsMemory(length), quiet.Token);
                length += got.Count;
            } while (!got.EndOfMessage && length < buffer.Length);
            if (got.MessageType == WebSocketMessageType.Close) return;
            // Already refused: read on only to let the goodbye through.
            if (IsClosing) continue;

            if (Environment.TickCount64 - since > 10_000) (since, count) = (Environment.TickCount64, 0);
            if (++count > MessagesPer10Seconds) { Refuse("busy"); continue; }
            if (got.MessageType != WebSocketMessageType.Text || length > LongestMessage) { Refuse("bad_request"); continue; }
            if (buffer.AsSpan(0, length).SequenceEqual("ping"u8)) { Send(Pong); continue; }
            JsonDocument message;
            try { message = JsonDocument.Parse(buffer.AsMemory(0, length)); }
            catch (JsonException) { Refuse("bad_request"); continue; }
            using (message)
            {
                if (message.RootElement.ValueKind != JsonValueKind.Object) Refuse("bad_request");
                else await room.Hear(this, message.RootElement);
            }
        }
    }

    private async Task Write()
    {
        try
        {
            await foreach (var message in _out.Reader.ReadAllAsync(_end.Token))
                await socket.SendAsync(message, WebSocketMessageType.Text, true, _end.Token);
            await socket.CloseOutputAsync((WebSocketCloseStatus)_why.Code, _why.Reason, _end.Token);
        }
        catch (Exception e) when (e is OperationCanceledException or WebSocketException)
        {
            socket.Abort();
        }
    }
}
