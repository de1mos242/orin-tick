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
        p.wait_for_timeout(350)
    def ring():
        return snap().getpixel((350,496))[1] > 200
    for _ in range(40):
        p.wait_for_timeout(500)
        if snap().getpixel((350,300))[0] < 60 and ring(): break
    assert ring()
    tap(220,61)
    def selected(y):
        return snap().getpixel((215,y*2))[1]>200
    def level():
        return snap().crop((452,568,521,606)).tobytes()
    assert selected(141)
    original=level()
    for y in (172,204,235):
        tap(160,y)
        assert selected(y) and not selected(141)
    tap(217,321)
    changed=level()
    assert changed!=original
    tap(243,60)
    assert ring()
    tap(220,61)
    assert selected(235) and level()==changed
    tap(130,321)
    assert level()==original and not errors
    print('PASS selection, level and reopening settings')
    browser.close()
