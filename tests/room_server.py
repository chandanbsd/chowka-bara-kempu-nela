"""Starts the room server (rooms/) on a spare port with an empty database, for
the checks that need one. Set KEMPU_NELA_SERVER to use a running one instead."""
import atexit, os, socket, subprocess, sys, tempfile, time, urllib.request

ROOMS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "rooms")


def start():
    if os.environ.get("KEMPU_NELA_SERVER"):
        return os.environ["KEMPU_NELA_SERVER"]
    built = subprocess.run(["dotnet", "publish", "-c", "Release", "-o", "bin/out", "--nologo", "-v", "q"], cwd=ROOMS, capture_output=True, text=True)
    if built.returncode:
        sys.exit("the room server does not build:\n" + built.stdout[-2000:])
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        port = s.getsockname()[1]
    address = f"http://127.0.0.1:{port}"
    server = subprocess.Popen(["dotnet", "bin/out/KempuNelaRooms.dll"], cwd=ROOMS, env={
        **os.environ, "ASPNETCORE_URLS": address, "CREATE_PER_MINUTE": "100000", "JOIN_PER_MINUTE": "100000",
        "DATABASE_PATH": os.path.join(tempfile.mkdtemp(), "rooms.db")})
    atexit.register(server.kill)
    for _ in range(100):
        try:
            urllib.request.urlopen(address + "/healthz", timeout=1)
            os.environ["KEMPU_NELA_SERVER"] = os.environ["ROOMS"] = address
            return address
        except OSError:
            time.sleep(0.1)
    sys.exit("the room server did not start")
