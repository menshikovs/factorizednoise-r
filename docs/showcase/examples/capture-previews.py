"""Verify offline scenes and capture their 1440-by-864 PNGs with Chromium."""
import argparse
import base64
import itertools
import json
import subprocess
import tempfile
import time
import urllib.request
from pathlib import Path

import websocket


def poll(read):
    deadline = time.monotonic() + 50
    while time.monotonic() < deadline:
        result = read()
        if result:
            return result
        time.sleep(0.2)
    raise TimeoutError("Chromium or the offline scene did not become ready")


def capture(socket, root):
    ids = itertools.count(1)

    def call(method, **params):
        i = next(ids)
        socket.send(json.dumps(dict(id=i, method=method, params=params)))
        while True:
            msg = json.loads(socket.recv())
            if msg.get("method") == "Runtime.exceptionThrown":
                print(msg.get("params", {}), flush=True)
            if msg.get("id") == i:
                if "error" in msg:
                    raise RuntimeError(msg["error"])
                return msg.get("result", {})

    def evaluate(expr):
        result = call("Runtime.evaluate", expression=expr, returnByValue=True)
        if "exceptionDetails" in result:
            raise RuntimeError(result["exceptionDetails"])
        return result["result"].get("value")

    call("Page.enable")
    call("Runtime.enable")
    call("Emulation.setDeviceMetricsOverride", width=1440, height=942,
         deviceScaleFactor=1, mobile=False)
    types = {"terrain": "surface", "planet": "mesh3d", "caves": "isosurface", "clouds": "volume"}
    for slug, trace in types.items():
        path = (root / "interactive" / f"{slug}.html").resolve()
        call("Page.navigate", url=path.as_uri())
        def loaded():
            state = evaluate("({url:location.href, ready:document.querySelector('#scene')?.dataset.ready,"
                             "error:document.body?.dataset.error})")
            if state.get("error"):
                raise RuntimeError(state)
            return state.get("url", "").lower() == path.as_uri().lower() and state.get("ready") == "true"

        try:
            poll(loaded)
        except TimeoutError as e:
            raise RuntimeError(evaluate("({url:location.href, plotly:typeof Plotly, "
                                        "body:document.body?.innerText.slice(0,200)})")) from e
        assert evaluate("document.querySelector('#scene')._fullData[0].type") == trace
        assert evaluate("document.querySelectorAll('#scene canvas').length") > 0
        assert not evaluate("performance.getEntriesByType('resource').some(x => /^https?:/.test(x.name))")
        pic = call("Page.captureScreenshot", format="png", clip=dict(x=0, y=78, width=1440,
                                                                      height=864, scale=1))
        (root / "images" / f"{slug}.png").write_bytes(base64.b64decode(pic["data"]))

        # A browser drag must change the plot's live camera, independently of
        # the fact that its geometry was precomputed and embedded in the HTML.
        camera = "JSON.stringify(document.querySelector('#scene')._fullLayout.scene._scene.getCamera().eye)"
        before = evaluate(camera)
        call("Input.dispatchMouseEvent", type="mousePressed", x=720, y=470, button="left", clickCount=1)
        for i in range(1, 8):
            call("Input.dispatchMouseEvent", type="mouseMoved", x=720+18*i, y=470-9*i, buttons=1)
        call("Input.dispatchMouseEvent", type="mouseReleased", x=846, y=407, button="left", clickCount=1)
        poll(lambda: evaluate(camera) != before)
        before_zoom = evaluate(camera)
        call("Input.dispatchMouseEvent", type="mouseWheel", x=720, y=470, deltaX=0, deltaY=-140)
        poll(lambda: evaluate(camera) != before_zoom)
        print(f"{slug} ready offline, {trace}, camera drag and zoom verified")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--browser", required=True, help="Chromium-family browser executable")
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parents[1])
    args = parser.parse_args()
    with tempfile.TemporaryDirectory(prefix="fgn-preview-", dir=Path.cwd(),
                                     ignore_cleanup_errors=True) as directory:
        profile = Path(directory)
        process = subprocess.Popen(
            [args.browser, f"--user-data-dir={profile}", "--headless=new", "--disable-background-networking",
             "--remote-debugging-port=0", "--remote-allow-origins=*",
             "--enable-unsafe-swiftshader", "--use-angle=swiftshader", "about:blank"],
            stdin=subprocess.DEVNULL, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
            creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0))
        try:
            port_file = profile / "DevToolsActivePort"
            def browser_ready():
                if process.poll() is not None:
                    raise RuntimeError(f"Chromium exited before opening DevTools: {process.returncode}")
                return port_file.exists()

            poll(browser_ready)
            port = int(port_file.read_text().splitlines()[0])
            with urllib.request.urlopen(f"http://127.0.0.1:{port}/json/list", timeout=10) as response:
                pages = json.load(response)
            socket = websocket.create_connection(pages[0]["webSocketDebuggerUrl"], timeout=55)
            try:
                capture(socket, args.output)
            finally:
                socket.close()
        finally:
            process.terminate()
            process.wait(timeout=10)


if __name__ == "__main__":
    main()
