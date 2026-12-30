"""Run against the SwiftUI runner on port 3621 with Playwright, Chromium and Pillow."""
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
    def digits():
        return snap().crop((230,325,470,393)).tobytes()
    def tap(x,y):
        p.mouse.click(x*2,y*2)
        p.wait_for_timeout(1200)
    def ring():
        return snap().getpixel((350,495))[2] > 230
    for _ in range(40):
        p.wait_for_timeout(500)
        if snap().getpixel((350,300))[0] < 100 and ring(): break
    assert ring()
    tap(220,61)
    def selected(y):
        return snap().getpixel((215,y*2))[2]>230
    def level():
        return snap().crop((452,478,521,516)).tobytes()
    assert selected(132)
    original=level()
    for y in (161,191,220):
        tap(160,y)
        assert selected(y) and not selected(132)
    tap(217,274)
    changed=level()
    assert changed!=original
    tap(248,60)
    assert ring()
    tap(220,61)
    assert selected(220) and level()==changed
    tap(130,274)
    assert level()==original and not errors
    print('PASS selection, level and reopening settings')


    # Each palette should survive closing both panels and have a distinct sky color.
    tap(167,89)
    colors = set()
    for i in range(10):
        tap(135+82*(i%2),96+40*(i//2))
        tap(247,60)
        tap(247,60)
        colors.add(snap().getpixel((350,100)))
        tap(220,61)
        tap(167,89)
    assert len(colors) == 10 and not errors, (colors, errors)
    print('PASS ten distinct palettes')
    browser.close()
