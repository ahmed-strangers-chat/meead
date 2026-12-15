import json, io

SRC = '/downloads/meead-source-2026-12-15-41d3765d.html'
TPL = '/downloads/meead/app.js.tpl'
OUT = '/downloads/meead/index.html'
CFG = '/downloads/meead/fbconfig.json'

src = io.open(SRC, encoding='utf-8').read()
tpl = io.open(TPL, encoding='utf-8').read()
cfg = json.load(io.open(CFG, encoding='utf-8'))

head, sep, _tail = src.partition('<script>')
assert sep, 'no script tag'


def must_replace(text, old, new, label):
    if old not in text:
        raise SystemExit('MISSING: ' + label)
    print('ok:', label)
    return text.replace(old, new)


# 1) the false "100% real users" stat
head = must_replace(
    head,
    '<div class="stat"><b>\u0645\u0633\u062a\u062e\u062f\u0645\u064a\u0646</b><span>\u062d\u0642\u064a\u0642\u064a\u064a\u0646 \u0661\u0660\u0660\u066a</span></div>',
    '<div class="stat"><b>\u0661\u0668+</b><span>\u0644\u0644\u0643\u0628\u0627\u0631 \u0628\u0633</span></div>',
    'stat row'
)

# 2) gender + "looking for" at signup
head = must_replace(
    head,
    '    <div class="field"><label>\u0623\u0646\u0627</label>\n'
    '      <select id="f-gender"><option>\u0648\u0644\u062f</option><option>\u0628\u0646\u062a</option><option>\u0645\u0634 \u0645\u0647\u0645</option></select>\n'
    '    </div>',
    '    <div class="row">\n'
    '      <div class="field" style="flex:1"><label>\u0623\u0646\u0627</label>\n'
    '        <select id="f-gender" onchange="syncSeek()"><option>\u0648\u0644\u062f</option><option>\u0628\u0646\u062a</option><option>\u0645\u0634 \u0645\u0647\u0645</option></select>\n'
    '      </div>\n'
    '      <div class="field" style="flex:1"><label>\u0628\u064a\u062f\u0648\u0631 \u0639\u0644\u0649</label>\n'
    '        <select id="f-seek"><option value="women">\u0628\u0646\u062a</option><option value="men">\u0648\u0644\u062f</option><option value="any">\u0627\u0644\u0643\u0644</option></select>\n'
    '      </div>\n'
    '    </div>',
    'gender + seeking fields'
)

# 3) the line that says what the deck is showing
head = must_replace(
    head,
    '<div class="sub" style="margin:2px 0 0" id="quota-line">\u2014</div>',
    '<div class="sub" style="margin:2px 0 0" id="quota-line">\u2014</div>\n'
    '        <div class="sub" style="margin:6px 0 0;font-size:11.5px;opacity:.9" id="deck-scope"></div>',
    'deck scope line'
)

# 4) تثبيت التطبيق على الموبايل (manifest + service worker) — من غير ما يتغير التصميم
head = must_replace(
    head,
    '<link rel="icon" href="data:image/svg+xml,',
    '<link rel="manifest" href="manifest.webmanifest">\n'
    '<link rel="apple-touch-icon" href="apple-touch-icon.png">\n'
    '<meta name="apple-mobile-web-app-capable" content="yes">\n'
    '<meta name="mobile-web-app-capable" content="yes">\n'
    '<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">\n'
    '<meta name="apple-mobile-web-app-title" content="ميعاد">\n'
    '<link rel="icon" href="data:image/svg+xml,',
    'manifest + apple tags'
)

SW_REG = """
<script>
if ('serviceWorker' in navigator) {
  window.addEventListener('load', function () {
    navigator.serviceWorker.register('sw.js', { scope: './' }).catch(function () {});
  });
}
</script>
"""

js = tpl.replace('__FB_CONFIG__', json.dumps(cfg, ensure_ascii=False, indent=2))
assert '__FB_CONFIG__' not in js

SDK = ('<script src="https://www.gstatic.com/firebasejs/10.12.5/firebase-app-compat.js"></script>\n'
       '<script src="https://www.gstatic.com/firebasejs/10.12.5/firebase-auth-compat.js"></script>\n'
       '<script src="https://www.gstatic.com/firebasejs/10.12.5/firebase-firestore-compat.js"></script>\n')
out = head + SDK + '<script>\n' + js + '\n</script>\n' + SW_REG + '</body>\n</html>\n'
io.open(OUT, 'w', encoding='utf-8').write(out)
print('wrote', OUT, len(out), 'bytes')

for bad in ['01000000000', 'name@instapay', '201000000000', '\u0661\u0660\u0660\u066a', 'VODAFONE_NUMBER_HERE', 'WHATSAPP_NUMBER_HERE']:
    print(('STILL PRESENT: ' if bad in out else 'gone: ') + bad)
for need in ['INSTAPAY_ADDRESS_HERE', 'payReady', 'deck-scope', 'f-seek', 'e-seek', 'myCode', 'markPaid', 'loadOrder']:
    print(('has: ' if need in out else 'MISSING: ') + need)

# admin page (same site, same config)
adm = io.open('/downloads/meead/admin.tpl.html', encoding='utf-8').read()
adm = adm.replace('__FB_CONFIG__', json.dumps(cfg, ensure_ascii=False, indent=2))
assert '__FB_CONFIG__' not in adm
io.open('/downloads/meead/admin.html', 'w', encoding='utf-8').write(adm)
print('wrote admin.html', len(adm), 'bytes')
for need in ['ADMIN_EMAIL', 'ahmed12126060@gmail.com', 'INSTAPAY', 'activate(']:
    print(('admin has: ' if need in adm else 'admin MISSING: ') + need)
