import json, re, sys, io, os

SRC = '/downloads/meead-source-2026-12-15-41d3765d.html'
TPL = '/downloads/meead/app.js.tpl'
OUT = '/downloads/meead/index.html'
CFG = '/downloads/meead/fbconfig.json'

src = io.open(SRC, encoding='utf-8').read()
tpl = io.open(TPL, encoding='utf-8').read()
cfg = json.load(io.open(CFG, encoding='utf-8'))

head, sep, _tail = src.partition('<script>')
assert sep, 'no script tag'

# --- copy fix 1: the false "100% real users" stat ---
old_stat = '<div class="stat"><b>\u0645\u0633\u062a\u062e\u062f\u0645\u064a\u0646</b><span>\u062d\u0642\u064a\u0642\u064a\u064a\u0646 \u0661\u0660\u0660\u066a</span></div>'
new_stat = '<div class="stat"><b>\u0661\u0668+</b><span>\u0644\u0644\u0643\u0628\u0627\u0631 \u0628\u0633</span></div>'
if old_stat in head:
    head = head.replace(old_stat, new_stat)
    print('stat fixed')
else:
    print('WARNING: stat string not found')

js = tpl.replace('__FB_CONFIG__', json.dumps(cfg, ensure_ascii=False, indent=2))

# sanity: no leftover placeholder
assert '__FB_CONFIG__' not in js

SDK = ('<script src="https://www.gstatic.com/firebasejs/10.12.5/firebase-app-compat.js"></script>\n'
       '<script src="https://www.gstatic.com/firebasejs/10.12.5/firebase-auth-compat.js"></script>\n'
       '<script src="https://www.gstatic.com/firebasejs/10.12.5/firebase-firestore-compat.js"></script>\n')
out = head + SDK + '<script>\n' + js + '\n</script>\n</body>\n</html>\n'
io.open(OUT, 'w', encoding='utf-8').write(out)
print('wrote', OUT, len(out), 'bytes')

for bad in ['01000000000', 'name@instapay', '201000000000', '\u0661\u0660\u0660\u066a']:
    print(('STILL PRESENT: ' if bad in out else 'gone: ') + bad)
