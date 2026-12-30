"""Run against the SwiftUI runner on port 3621 with Playwright, Chromium and Pillow."""
import base64
from io import BytesIO
from PIL import Image
from playwright.sync_api import sync_playwright

with sync_playwright() as w:
    browser = w.chromium.launch(executable_path='/usr/bin/chromium')
    p = browser.new_page(viewport={'width':700,'height':920})
    errors = []
    p.on('pageerror', lambda e: errors.append(str(e)))
    p.goto('http://127.0.0.1:3621')
    def snap():
        return Image.open(BytesIO(p.screenshot())).convert('RGB')
    def tap(x,y):
        p.mouse.click(x*2,y*2)
        p.wait_for_timeout(350)
    def ring():
        return snap().getpixel((350,495))[2] > 230
    for _ in range(40):
        p.wait_for_timeout(500)
        if snap().getpixel((350,300))[0] < 100 and ring(): break
    assert ring()
    session = p.context.new_cdp_session(p)
    frames = []
    def capture(event):
        session.send('Page.screencastFrameAck', {'sessionId':event['sessionId']})
        im = Image.open(BytesIO(base64.b64decode(event['data'])))
        d=im.crop((245,327,455,388)).tobytes()
        r=im.crop((194,200,350,312)).tobytes()
        frames.append((d,r))
    session.on("Page.screencastFrame", capture)
    session.send("Page.startScreencast", {"format":"png"})
    tap(122,323)
    p.wait_for_timeout(4000)
    session.send("Page.stopScreencast")
    assert any(d==d2 and r!=r2 for (d,r),(d2,r2) in zip(frames,frames[1:]))
    print('PASS fractional progress')
    tap(198,392)
    def arc():
        return snap().crop((194,200,350,312)).tobytes()
    frozen = arc()
    p.wait_for_timeout(1200)
    assert frozen == arc()
    tap(198,392)
    p.wait_for_timeout(600)
    assert frozen != arc() and not errors, errors
    print('PASS ring pause and resume')
    browser.close()
