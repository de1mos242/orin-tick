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
    initial = digits()
    tap(217,310)
    p.wait_for_timeout(1200)
    assert digits() != initial
    print('PASS start')
    tap(217,310)
    frozen = digits()
    p.wait_for_timeout(1300)
    assert digits() == frozen
    print('PASS pause')
    tap(217,310)
    p.wait_for_timeout(1150)
    assert digits() != frozen
    print('PASS resume')
    tap(132,310)
    assert digits() == initial
    print('PASS reset')
    def grid():
        return snap().crop((183,695,514,811)).tobytes()
    def first():
        return snap().getpixel((205,725))[1] > 200
    def hold(x,y):
        p.mouse.click(x*2,y*2,delay=850)
        p.wait_for_timeout(400)
    tap(175,363)
    assert first()
    minute = digits()
    p.wait_for_timeout(1300)
    assert digits() != minute
    print('PASS one-tap start and recency')
    tap(175,363)
    assert first() and digits() == initial
    p.wait_for_timeout(1250)
    assert digits() != initial
    print('PASS replacement')
    tap(132,310)
    before = grid()
    tap(246,61)
    tap(218,166)
    tap(174,328)
    short = digits()
    assert short != initial and ring()
    p.wait_for_timeout(1300)
    assert not ring() and digits() != short
    zero = digits()
    p.wait_for_timeout(1100)
    assert digits() == zero
    print('PASS finish')
    tap(217,310)
    assert ring() and digits() == short
    p.wait_for_timeout(1300)
    assert digits() == zero
    print('PASS repeat')
    noHighlight = grid()
    tap(246,61)
    tap(218,166)
    tap(174,328)
    p.wait_for_timeout(1300)
    assert grid() == noHighlight and digits() == zero and not first()
    print('PASS one-off without promotion')
    hold(175,363)
    assert not ring()
    tap(218,169)
    snap().resize((350,460)).save("/tmp/v5.png")
    tap(175,298)
    assert digits() == zero and grid() != noHighlight
    print('PASS long press and edit without start')
    hold(175,363)
    tap(175,362)
    afterDelete = grid()
    assert digits() == zero and grid() != noHighlight
    print('PASS delete')
    tap(246,61)
    tap(218,166)
    tap(175,360)
    assert grid() != afterDelete and digits() == zero and not errors, errors
    print('PASS save without starting')
    browser.close()
