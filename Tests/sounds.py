from project import links, obj
import wave, struct
from pathlib import Path
links(5,40)
for tone in range(4):
    peak = 0
    for level in range(5,101,5):
        name = f'orin-{tone}-{level}.wav'
        ref, = [i for i in range(100,180) if f'"{name}"' in obj(i)]
        links(40,ref+100)
        links(ref+100,ref)
        with wave.open(str(Path('Sounds')/name),'rb') as sound:
            assert sound.getparams()[:4] == (1,2,24000,72000)
            data = struct.unpack('<72000h',sound.readframes(72000))
            value = max(map(abs,data))
            assert peak < value < 32767 and abs(value - 32767*.84*level/100)<1
            assert data[0] == data[-1] == 0
            peak = value
print('PASS all 80 WAV resources, levels and format')
