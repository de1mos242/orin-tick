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
    def tap(x,y,delay=1000):
        p.mouse.click(x*2,y*2)
        p.wait_for_timeout(delay)
    def ring():
        return snap().getpixel((350,495))[2] > 230
    for _ in range(40):
        p.wait_for_timeout(500)
        if snap().getpixel((350,300))[0] < 100 and ring(): break
    assert ring()
    p.wait_for_timeout(1500)
    initial = digits()
    tap(198,392,600)
    p.wait_for_timeout(2000)
    assert digits() != initial
    print('PASS start')
    tap(198,392,600)
    frozen = digits()
    p.wait_for_timeout(1300)
    assert digits() == frozen
    print('PASS pause')
    tap(198,392,600)
    p.wait_for_timeout(2000)
    assert digits() != frozen
    print('PASS resume')
    tap(106,392)
    assert digits() == initial
    print('PASS reset')
    def grid():
        return snap().crop((200,615,500,714)).tobytes()
    def first():
        return snap().getpixel((221,646))[2] > 230
    def hold(x,y):
        p.mouse.click(x*2,y*2,delay=850)
        p.wait_for_timeout(1200)
    tap(175,323,250)
    assert first()
    minute = digits()
    p.wait_for_timeout(1300)
    assert digits() != minute
    print('PASS one-tap start and recency')
    tap(175,323,250)
    # Capture the selected preset and digits on the same frame.
    replacement = snap()
    assert replacement.getpixel((221,646))[2] > 230
    assert replacement.crop((230,325,470,393)).tobytes() == initial
    p.wait_for_timeout(2000)
    assert digits() != initial
    print('PASS replacement')
    tap(106,392)
    tap(246,61)
    for _ in range(3):
        tap(218,166)
    tap(174,334,250)
    started = snap()
    short = started.crop((230,325,470,393)).tobytes()
    assert short != initial and started.getpixel((350,220))[2] > 230
    p.wait_for_timeout(3300)
    assert not ring() and digits() != short
    zero = digits()
    p.wait_for_timeout(1100)
    assert digits() == zero
    print('PASS finish')
    tap(175,180,300)
    assert ring() and digits() != zero
    ready = digits()
    print('PASS dial stop')
    tap(198,392,600)
    repeated = snap()
    assert repeated.getpixel((350,220))[2] > 230
    assert repeated.crop((230,325,470,393)).tobytes() != zero
    p.wait_for_timeout(3300)
    assert digits() == zero
    tap(106,392,600)
    assert digits() != zero
    p.wait_for_timeout(3300)
    assert digits() == zero
    print('PASS repeat')
    tap(198,392,300)
    assert ring() and digits() == ready
    p.wait_for_timeout(1200)
    assert digits() == ready
    print('PASS primary stop')
    noHighlight = grid()
    tap(246,61)
    for _ in range(3):
        tap(218,166)
    tap(174,334,250)
    p.wait_for_timeout(3300)
    assert grid() == noHighlight and digits() == zero and not first()
    print('PASS one-off without promotion')
    hold(175,323)
    assert not ring()
    tap(218,169)
    tap(175,310)
    assert digits() == zero and grid() != noHighlight
    print('PASS long press and edit without start')
    hold(175,323)
    tap(175,367)
    afterDelete = grid()
    assert digits() == zero and grid() != noHighlight
    print('PASS delete')
    tap(246,61)
    tap(218,166)
    tap(175,360)
    assert grid() != afterDelete and digits() == zero and not errors, errors
    print('PASS save without starting')
    browser.close()
