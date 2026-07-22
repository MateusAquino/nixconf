import http.client
import http.server
import os
import signal
import socket
import subprocess
import threading
import time
import json


# ----------------------------------------------------------------------
# Configuration
# ----------------------------------------------------------------------

PROXY_HOST = "127.0.0.1"
PROXY_PORT = 11433

LLAMA_HOST = "127.0.0.1"
LLAMA_PORT = 11434

MODEL_ID = "@MODEL_ID@"
MODEL_NAME = "@MODEL_NAME@"
MODEL_CONTEXT = @MODEL_CONTEXT@

IDLE_TIMEOUT = @IDLE_TIMEOUT@

N_GPU_LAYERS = @N_GPU_LAYERS@
THREADS = @THREADS@
THREADS_BATCH = @THREADS_BATCH@
BATCH_SIZE = @BATCH_SIZE@
UBATCH_SIZE = @UBATCH_SIZE@
FLASH_ATTN = @FLASH_ATTN@
MODEL_TEMP = @MODEL_TEMP@
MODEL_TOP_K = @MODEL_TOP_K@
MODEL_TOP_P = @MODEL_TOP_P@

LLAMA_COMMAND = [
    "@LLAMA_SERVER@",

    "--host", LLAMA_HOST,
    "--port", str(LLAMA_PORT),

    "--model", "@MODEL_PATH@",
    "--mmproj", "@MMPROJ_PATH@",

    "--n-gpu-layers", str(N_GPU_LAYERS),

    "--threads", str(THREADS),
    "--threads-batch", str(THREADS_BATCH),

    "--ctx-size", str(MODEL_CONTEXT),
    "--batch-size", str(BATCH_SIZE),
    "--ubatch-size", str(UBATCH_SIZE),

    "--flash-attn", "on" if FLASH_ATTN else "off",

    "--temp", str(MODEL_TEMP),
    "--top-k", str(MODEL_TOP_K),
    "--top-p", str(MODEL_TOP_P),
]


# ----------------------------------------------------------------------
# Global state
# ----------------------------------------------------------------------

process = None

# Protects process creation/destruction.
process_lock = threading.Lock()

# Used so multiple simultaneous requests don't all try to start llama.
startup_condition = threading.Condition(process_lock)
starting = False

active_requests = 0

# Last time we saw any request through the proxy.
last_activity = time.monotonic()


# ----------------------------------------------------------------------
# llama-server lifecycle
# ----------------------------------------------------------------------

def get_process():
    global process

    if process is None:
        return None

    if process.poll() is not None:
        process = None
        return None

    return process


def llama_alive():
    with process_lock:
        return get_process() is not None


def wait_for_llama():
    """
    Wait until llama-server's TCP port is accepting connections.

    The actual /health endpoint is checked afterwards because the TCP
    listener can exist while the model is still loading.
    """

    deadline = time.monotonic() + 180

    while time.monotonic() < deadline:

        with process_lock:
            proc = get_process()

            if proc is None:
                raise RuntimeError(
                    "llama-server exited while starting"
                )

        # First check that the TCP listener exists.
        try:
            with socket.create_connection(
                (LLAMA_HOST, LLAMA_PORT),
                timeout=1,
            ):
                pass
        except OSError:
            time.sleep(0.25)
            continue

        # Then check llama-server's health endpoint.
        try:
            conn = http.client.HTTPConnection(
                LLAMA_HOST,
                LLAMA_PORT,
                timeout=2,
            )

            conn.request("GET", "/health")

            response = conn.getresponse()

            response.read()
            conn.close()

            if response.status == 200:
                print(
                    "llama-server is ready",
                    flush=True,
                )
                return

        except (OSError, http.client.HTTPException):
            pass

        time.sleep(0.5)

    raise RuntimeError(
        "Timed out waiting for llama-server"
    )


def start_llama():
    """
    Start llama-server exactly once.

    Other requests arriving while the model is loading wait for this
    function to finish instead of starting another llama-server.
    """

    global process
    global starting

    with startup_condition:

        if get_process() is not None:
            return

        if starting:
            # Somebody else is already starting llama.
            while starting:
                startup_condition.wait()

            if get_process() is not None:
                return

            raise RuntimeError(
                "llama-server failed during startup"
            )

        starting = True

        print(
            "Starting llama-server on demand...",
            flush=True,
        )

        try:
            process = subprocess.Popen(
                LLAMA_COMMAND,

                # Give llama its own process group so that stopping it
                # also terminates children cleanly.
                start_new_session=True,

                # Keep llama's stderr visible in journalctl.
                stdout=subprocess.DEVNULL,
                stderr=None,
            )

        except Exception:
            process = None
            starting = False
            startup_condition.notify_all()
            raise

    # IMPORTANT:
    #
    # Do not hold process_lock while llama loads its model.
    wait_for_llama()

    with startup_condition:
        starting = False
        startup_condition.notify_all()


def stop_llama():
    global process
    global starting

    with startup_condition:

        if starting:
            # Never kill a server while another thread is starting it.
            return

        proc = get_process()

        if proc is None:
            return

        print(
            "Stopping idle llama-server...",
            flush=True,
        )

        try:
            os.killpg(
                proc.pid,
                signal.SIGTERM,
            )
        except ProcessLookupError:
            pass

    # Wait outside the lock.
    try:
        proc.wait(timeout=15)

    except subprocess.TimeoutExpired:
        print(
            "llama-server did not exit after SIGTERM; "
            "sending SIGKILL",
            flush=True,
        )

        try:
            os.killpg(
                proc.pid,
                signal.SIGKILL,
            )
        except ProcessLookupError:
            pass

        proc.wait()

    with process_lock:
        if process is proc:
            process = None


# ----------------------------------------------------------------------
# Idle monitor
# ----------------------------------------------------------------------

def idle_monitor():
    global last_activity

    while True:
        time.sleep(5)

        with process_lock:
            running = get_process() is not None
            requests = active_requests
            idle_for = (
                time.monotonic() - last_activity
            )

        if (
            running
            and not starting
            and requests == 0
            and idle_for >= IDLE_TIMEOUT
        ):
            stop_llama()


# ----------------------------------------------------------------------
# HTTP proxy
# ----------------------------------------------------------------------

class Proxy(http.server.BaseHTTPRequestHandler):

    protocol_version = "HTTP/1.0"

    def handle_models(self):
        body = json.dumps({
            "object": "list",
            "data": [
                {
                    "id": MODEL_ID,
                    "object": "model",
                    "owned_by": "llama.cpp",
                    "name": MODEL_NAME,
                    "context_length": MODEL_CONTEXT,
                }
            ],
        }).encode("utf-8")

        self.send_response(200)

        self.send_header(
            "Content-Type",
            "application/json",
        )

        self.send_header(
            "Content-Length",
            str(len(body)),
        )

        self.send_header(
            "Connection",
            "close",
        )

        self.end_headers()

        self.wfile.write(body)
        self.wfile.flush()

    def proxy_request(self):

        global active_requests
        global last_activity

        active_requests += 1
        last_activity = time.monotonic()

        connection = None

        try:

            # ----------------------------------------------------------
            # Start llama if necessary.
            # ----------------------------------------------------------

            start_llama()

            last_activity = time.monotonic()


            # ----------------------------------------------------------
            # Read request body.
            # ----------------------------------------------------------

            content_length = self.headers.get(
                "Content-Length"
            )

            if content_length is not None:
                try:
                    content_length = int(content_length)
                except ValueError:
                    content_length = 0

                body = self.rfile.read(
                    content_length
                )

            else:
                body = b""


            # ----------------------------------------------------------
            # Connect to llama-server.
            # ----------------------------------------------------------

            connection = http.client.HTTPConnection(
                LLAMA_HOST,
                LLAMA_PORT,

                # Crush can legitimately spend a long time generating.
                timeout=3600,
            )


            # ----------------------------------------------------------
            # Copy headers.
            # ----------------------------------------------------------

            headers = {}

            for key, value in self.headers.items():

                lower = key.lower()

                if lower in {
                    "host",
                    "content-length",
                    "connection",
                    "transfer-encoding",
                }:
                    continue

                headers[key] = value

            headers["Host"] = (
                f"{LLAMA_HOST}:{LLAMA_PORT}"
            )


            # ----------------------------------------------------------
            # Forward request.
            # ----------------------------------------------------------

            connection.request(
                self.command,
                self.path,
                body=body,
                headers=headers,
            )

            response = connection.getresponse()


            # ----------------------------------------------------------
            # Send response headers.
            # ----------------------------------------------------------

            self.send_response(
                response.status,
                response.reason,
            )

            response_headers = response.getheaders()

            for key, value in response_headers:
                lower = key.lower()

                if lower in {
                    "connection",
                    "keep-alive",
                    "transfer-encoding",
                    "content-length",
                }:
                    continue

                self.send_header(
                    key,
                    value,
                )

            self.send_header( "Connection", "close" )
            self.close_connection = True

            self.end_headers()


            # ----------------------------------------------------------
            # Stream response.
            # ----------------------------------------------------------

            while True:

                chunk = response.read(
                    64 * 1024
                )

                if not chunk:
                    break

                self.wfile.write(chunk)
                self.wfile.flush()

                # A long streaming completion is activity.
                last_activity = time.monotonic()


            connection.close()
            connection = None

            last_activity = time.monotonic()


        except Exception as e:

            print(
                f"Proxy error for {self.command} "
                f"{self.path}: {e}",
                flush=True,
            )

            if connection is not None:
                try:
                    connection.close()
                except Exception:
                    pass

            try:
                self.send_error(
                    502,
                    "llama-server unavailable",
                )
            except Exception:
                pass

        finally:
            active_requests -= 1
            last_activity = time.monotonic()


    # --------------------------------------------------------------
    # HTTP methods used by llama.cpp / OpenAI-compatible clients.
    # --------------------------------------------------------------

    def do_GET(self):
        path = self.path.split("?", 1)[0].rstrip("/")

        if path in { "/models", "/v1/models" }:
            self.handle_models()
            return

        self.proxy_request()


    def do_POST(self):
        self.proxy_request()


    def do_PUT(self):
        self.proxy_request()


    def do_PATCH(self):
        self.proxy_request()


    def do_DELETE(self):
        self.proxy_request()


    def do_OPTIONS(self):
        self.proxy_request()


    def log_message(self, format, *args):
        print(
            f"[proxy] "
            f"{self.address_string()} "
            f"{self.command} "
            f"{self.path} "
            f"{format % args}",
            flush=True,
        )


class ThreadedServer(
    http.server.ThreadingHTTPServer
):
    daemon_threads = True


# ----------------------------------------------------------------------
# Shutdown
# ----------------------------------------------------------------------

def shutdown(signum, frame):
    print(
        "Shutting down llama on-demand proxy...",
        flush=True,
    )

    stop_llama()

    raise SystemExit(0)


signal.signal(
    signal.SIGTERM,
    shutdown,
)

signal.signal(
    signal.SIGINT,
    shutdown,
)


# ----------------------------------------------------------------------
# Start idle monitor.
# ----------------------------------------------------------------------

threading.Thread(
    target=idle_monitor,
    daemon=True,
    name="idle-monitor",
).start()


# ----------------------------------------------------------------------
# Start proxy.
# ----------------------------------------------------------------------

server = ThreadedServer(
    (
        PROXY_HOST,
        PROXY_PORT,
    ),
    Proxy,
)

print(
    "llama on-demand proxy listening on "
    f"http://{PROXY_HOST}:{PROXY_PORT}",
    flush=True,
)

server.serve_forever()
