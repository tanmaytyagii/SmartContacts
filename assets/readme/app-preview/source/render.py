"""Export local HTML concepts with Chrome, websocket-client, Pillow and cwebp on macOS.

Run python3 assets/readme/app-preview/source/render.py from the repo root.
Pass asset basenames to render a subset. Open index.html to review the designs.
Full-size PNG originals stay in the ignored .build directory.
"""
import base64
from contextlib import contextmanager
import io
import json
from pathlib import Path
import subprocess
import sys
import tempfile
import time
import urllib.request

from PIL import Image
import websocket

SOURCE = Path(__file__).resolve().parent
CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome'
SCREENS = ['onboarding', 'contacts-home', 'fuzzy-search', 'phonetic-search',
           'multilingual-search', 'contact-details', 'privacy-settings']
PANELS = ['hero-showcase', 'light-dark-comparison', 'hindi-english']


@contextmanager
def renderer():
    """Use a temporary profile so the export never connects to an existing session."""
    with tempfile.TemporaryDirectory() as profile:
        process = subprocess.Popen([CHROME, '--headless', '--no-first-run',
            '--disable-gpu', '--disable-background-networking', '--disable-sync',
            '--disable-component-update', '--disable-extensions', '--remote-debugging-port=0',
            '--remote-allow-origins=http://localhost', '--user-data-dir=' + profile,
            'about:blank'], stderr=subprocess.DEVNULL)
        try:
            endpoint = Path(profile) / 'DevToolsActivePort'
            for _ in range(120):
                if endpoint.exists():
                    port = int(endpoint.read_text().splitlines()[0])
                    with urllib.request.urlopen(f'http://127.0.0.1:{port}/json/list') as response:
                        page = next(p for p in json.load(response) if p['type'] == 'page')
                    break
                time.sleep(.1)
            else:
                raise RuntimeError('Chrome failed to start')
            ws = websocket.create_connection(page['webSocketDebuggerUrl'],
                                             origin='http://localhost', timeout=20)
            seq = 0

            def call(method, **params):
                nonlocal seq
                seq += 1
                ws.send(json.dumps(dict(id=seq, method=method, params=params)))
                while True:
                    msg = json.loads(ws.recv())
                    if msg.get('id') == seq:
                        if 'error' in msg:
                            raise RuntimeError(msg['error'])
                        return msg['result']

            def evaluate(expression):
                reply = call('Runtime.evaluate', expression=expression,
                             awaitPromise=True, returnByValue=True)
                if 'exceptionDetails' in reply:
                    raise RuntimeError(reply['exceptionDetails'])
                return reply['result']['value']

            call('Page.enable')
            call('Emulation.setDefaultBackgroundColorOverride', color=dict(r=0,g=0,b=0,a=0))
            yield call, evaluate
            call('Browser.close')
            ws.close()
            process.wait(timeout=10)
        finally:
            if process.poll() is None:
                process.terminate()
                process.wait(timeout=10)


def capture(call, evaluate, scene, scale):
    url = (SOURCE / 'index.html').as_uri() + '?scene=' + scene
    call('Page.navigate', url=url)
    for _ in range(100):
        if evaluate("location.href === " + json.dumps(url) + " && document.readyState === 'complete'"):
            break
        time.sleep(.02)
    else:
        raise RuntimeError('Could not load ' + url)
    width, height = evaluate('''(async () => {
        await Promise.all(Array.from(document.images, image => image.decode()))
        await document.fonts.ready
        const art = document.querySelector('main')
        return [art.offsetWidth,art.offsetHeight]
    })()''')
    call('Emulation.setDeviceMetricsOverride', width=width, height=height,
         deviceScaleFactor=scale, mobile=False)
    return base64.b64decode(call('Page.captureScreenshot', format='png')['data'])


def walkthrough(call, evaluate, path):
    # The last tap expands the three additional candidates in their ranked order.
    sequence = [(i, '&open=1' if i < 3 else '', 200) for i in range(1,10)]
    sequence += [(10, '', 1250), (10, '&tap', 230), (10, '&open=.32', 70),
                 (10, '&open=.74', 70), (10, '&open=1', 3200)]
    frames = [Image.open(io.BytesIO(capture(call, evaluate,
              f'walkthrough&letters={n}{state}', 1))).convert('RGBA') for n, state, _ in sequence]
    # A shared palette keeps stationary pixels stable and lets the GIF encoder
    # store small deltas around the changing text.
    palette = frames[-1].convert('RGB').quantize(colors=255)
    indexed = []
    for frame in frames:
        image = frame.convert('RGB').quantize(palette=palette, dither=Image.Dither.NONE)
        image.paste(255, mask=frame.getchannel('A').point(lambda a: 255 if a < 128 else 0))
        indexed.append(image)
    indexed[0].save(path, save_all=True, append_images=indexed[1:], loop=0, transparency=255,
                    duration=[ms for _, _, ms in sequence], optimize=True, disposal=1)


if __name__ == '__main__':
    originals = SOURCE.parents[3] / '.build' / 'app-preview' / 'png'
    originals.mkdir(parents=True, exist_ok=True)
    with renderer() as chrome:
        for name in sys.argv[1:] or SCREENS + PANELS + ['app-walkthrough']:
            if name == 'app-walkthrough':
                path = SOURCE.parent / (name + '.gif')
                walkthrough(*chrome, path)
            elif name in SCREENS + PANELS:
                png = originals / (name + '.png')
                png.write_bytes(capture(*chrome, name, 2 if name in SCREENS else 1.25))
                path = SOURCE.parent / (name + '.webp')
                subprocess.run(['cwebp', '-quiet', '-sharp_yuv', '-q', '95', '-m', '6',
                                png, '-o', path], check=True)
            else:
                raise ValueError(name)
            print(path.name, path.stat().st_size, flush=True)
