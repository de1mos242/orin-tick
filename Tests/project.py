from pathlib import Path
import plistlib, re

project = Path('OrinTick.xcodeproj/project.pbxproj').read_text()
objects = dict(re.findall(r'^(\d{24}) = (.*)$', project, re.M))
assert set(re.findall(r'\b\d{24}\b', project)) == objects.keys()
def obj(n):
    return objects[str(n).zfill(24)]
def links(n,*refs):
    for ref in refs:
        assert str(ref).zfill(24) in obj(n)
links(1,5,20)
links(5,9,24,25)
links(25,20)
links(24,29)
links(29,23)
links(20,23,28)
links(9,10,26)
links(28,33,34)
links(26,21)
links(33,21)
links(34,22)
for n in (6,21,22):
    assert Path(re.search(r'path = ([^;]+)', obj(n))[1]).is_file()
assert 'dstSubfolderSpec = 13' in obj(24)
app = plistlib.loads(Path('Info.plist').read_bytes())
assert app['NSSupportsLiveActivities'] and app['NSAlarmKitUsageDescription']
ext = plistlib.loads(Path('Island/Info.plist').read_bytes())
assert ext['NSExtension']['NSExtensionPointIdentifier'] == 'com.apple.widgetkit-extension'
print('PASS project references, extension embedding, shared metadata and plists')
