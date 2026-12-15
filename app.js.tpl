/* ============================================================
   ميعاد — نسخة Firebase: بيانات حقيقية وقواعد أمان على السيرفر
   ============================================================ */

const CONFIG = {
  freeLikesPerDay: 10,
  plans: {
    plus: { name: 'بلس',  price: '٩٩',  cur: 'ج.م' },
    gold: { name: 'جولد', price: '١٩٩', cur: 'ج.م' }
  },
  // ↓↓↓ الدفع: إنستاباي بس — عنوان بس، من غير أي رقم تليفون. بدّل العنوان وخلي payReady: true ↓↓↓
  payReady: true,
  pay: { instapay: 'ahmedalshazly1212@instapay' }
};

const FIREBASE_CONFIG = __FB_CONFIG__;

const INTS = ['قهوة','سفر','سينما','جيم','موسيقى','قراية','طبخ','حيوانات','تصوير','فن','ألعاب','شعر','رقص','يوجا','بحر','سهر','رياضة','تكنولوجيا','موضة','قهوة مختصة'];
const GRADS = [
  ['#ff8a3d','#ff3d7f'], ['#4dabff','#a63bff'], ['#39d98a','#0f9b6c'],
  ['#ffc857','#ff7a3d'], ['#ff3d7f','#a63bff'], ['#00c2ff','#4dabff'],
  ['#a63bff','#4dabff'], ['#ff7aa8','#ff3d7f']
];

/* المدن: الاسم، البلد، وخط الطول والعرض — للترشيح بالقرب */
const CITIES = [
  ['القاهرة', 'مصر', 30.04, 31.24],
  ['الجيزة', 'مصر', 30.01, 31.21],
  ['الإسكندرية', 'مصر', 31.20, 29.92],
  ['جدة', 'السعودية', 21.49, 39.19],
  ['الرياض', 'السعودية', 24.71, 46.68],
  ['دبي', 'الإمارات', 25.20, 55.27],
  ['الدوحة', 'قطر', 25.29, 51.53],
  ['عمّان', 'الأردن', 31.95, 35.93],
  ['بيروت', 'لبنان', 33.89, 35.50],
  ['الدار البيضاء', 'المغرب', 33.57, -7.59],
  ['تونس', 'تونس', 36.81, 10.18],
  ['بغداد', 'العراق', 33.31, 44.36]
];

firebase.initializeApp(FIREBASE_CONFIG);
const auth = firebase.auth();
const db = firebase.firestore();
const PROFILES = db.collection('profiles');
const SWIPES = db.collection('swipes');
const MATCHES = db.collection('matches');
const ORDERS = db.collection('orders');
const BLOCKS = db.collection('blocks');
const REPORTS = db.collection('reports');

let ME = null;
let PROFILE = null;
let signingUp = false;
let appReady = false;
let CACHE = {
  profiles: [], byUser: {}, swiped: new Set(), blocked: new Set(), likeCount: 0, scope: '',
  matches: [], lastMsg: {}, likesYou: [], chat: null, msgs: [], timer: null, pending: null
};

/* ---------------- errors ---------------- */
function friendly(e) {
  const m = (e && (e.code || e.message)) ? String(e.code || e.message) : '';
  if (/already-in-use/i.test(m)) return 'الإيميل ده مسجّل قبل كده — ادخل بحسابك';
  if (/weak-password/i.test(m)) return 'كلمة السر ٨ حروف على الأقل';
  if (/invalid-email/i.test(m)) return 'اتأكد من الإيميل';
  if (/wrong-password|invalid-credential|user-not-found|invalid-login/i.test(m)) return 'الإيميل أو كلمة السر غلط';
  if (/too-many-requests/i.test(m)) return 'محاولات كتير — جرّب بعد شوية';
  if (/network|unavailable|deadline|timeout|Failed to fetch/i.test(m)) return 'النت قطع — جرّب تاني';
  if (/permission-denied/i.test(m)) return 'مش مسموح بالعملية دي';
  return 'حصلت مشكلة، جرّب تاني';
}

/* ---------------- session ---------------- */
function clearSession() {
  ME = null; PROFILE = null; appReady = false;
  CACHE = { profiles: [], byUser: {}, swiped: new Set(), blocked: new Set(), likeCount: 0, scope: '', matches: [], lastMsg: {}, likesYou: [], chat: null, msgs: [], timer: null };
}
function logout() {
  stopPoll();
  clearSession();
  auth.signOut().catch(function () {});
  go('landing');
  toast('خرجت من حسابك');
}

/* ---------------- helpers ---------------- */
function val(id) { const e = document.getElementById(id); return e ? e.value : ''; }
function esc(s) { return String(s == null ? '' : s).replace(/[&<>"']/g, function (c) { return ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;', "'": '&#39;' })[c]; }); }
function toast(m) { const t = document.getElementById('toast'); t.textContent = m; t.classList.add('on'); clearTimeout(t._t); t._t = setTimeout(function () { t.classList.remove('on'); }, 2400); }
function dparse(s) { return new Date(String(s || '').replace(' ', 'T')); }
function dayStart() { const d = new Date(); d.setHours(0, 0, 0, 0); return d.getTime(); }
function timeStr(s) { const d = (typeof s === 'number') ? new Date(s) : dparse(s); if (isNaN(d)) return ''; return String(d.getHours()).padStart(2, '0') + ':' + String(d.getMinutes()).padStart(2, '0'); }
function grad(id) { let h = 0; const s = String(id == null ? '' : id); for (let i = 0; i < s.length; i++) h = (h * 31 + s.charCodeAt(i)) >>> 0; return GRADS[h % GRADS.length]; }
function isPremium() { return !!(PROFILE && PROFILE.plan && PROFILE.plan !== 'free'); }
function quotaLeft() { return isPremium() ? 9999 : Math.max(0, CONFIG.freeLikesPerDay - CACHE.likeCount); }
function cardOf(p) {
  const nm = p.name || '?';
  const id = p.uid || p.id || nm;
  return {
    id: id, uid: id, n: nm, a: p.age, c: p.city || '—', g: p.gender || '',
    bio: p.bio || '', ints: Array.isArray(p.interests) ? p.interests : [],
    photo: p.photo || '', gr: grad(id), e: (nm.trim()[0] || '🙂')
  };
}
function avatarHtml(p) {
  if (p.photo) return 'background-image:url("' + p.photo + '");background-size:cover;background-position:center';
  return 'background:linear-gradient(135deg,' + p.gr[0] + ',' + p.gr[1] + ')';
}
/* يصغّر الصورة ويحولها data URL صغيرة عشان تتحفظ في الملف */
function shrink(file) {
  return new Promise(function (res, rej) {
    const img = new Image();
    const url = URL.createObjectURL(file);
    img.onload = function () {
      try {
        const max = 320;
        let w = img.width, h = img.height;
        if (w >= h && w > max) { h = Math.round(h * max / w); w = max; }
        else if (h > w && h > max) { w = Math.round(w * max / h); h = max; }
        const c = document.createElement('canvas'); c.width = w; c.height = h;
        c.getContext('2d').drawImage(img, 0, 0, w, h);
        URL.revokeObjectURL(url);
        res(c.toDataURL('image/jpeg', 0.62));
      } catch (e) { URL.revokeObjectURL(url); rej(e); }
    };
    img.onerror = function () { URL.revokeObjectURL(url); rej(new Error('image')); };
    img.src = url;
  });
}

/* السن من تاريخ الميلاد — والموقع لـ١٨+ بس */
function ageFromDob(s) {
  if (!s) return 0;
  const d = new Date(s + 'T00:00:00');
  if (isNaN(d)) return 0;
  const t = new Date();
  let a = t.getFullYear() - d.getFullYear();
  const m = t.getMonth() - d.getMonth();
  if (m < 0 || (m === 0 && t.getDate() < d.getDate())) a--;
  return a;
}
function checkDob() {
  const n = document.getElementById('f-dob-note');
  if (!n) return;
  const v = val('f-dob');
  if (!v) { n.textContent = ''; return; }
  const a = ageFromDob(v);
  if (a < 18) { n.style.color = '#ff8aa8'; n.textContent = 'الموقع للبالغين ١٨ سنة أو أكبر — مش هتقدر تكمل.'; }
  else { n.style.color = 'var(--mut)'; n.textContent = 'السن: ' + a; }
}

/* ---------------- المدن والترشيح ---------------- */
function cityInfo(name) { for (let i = 0; i < CITIES.length; i++) { if (CITIES[i][0] === name) return CITIES[i]; } return null; }
function countryOf(name) { const c = cityInfo(name); return c ? c[1] : ''; }
function distKm(a, b) {
  const A = cityInfo(a), B = cityInfo(b);
  if (!A || !B) return 99999;
  const R = 6371;
  const dLat = (B[2] - A[2]) * Math.PI / 180, dLon = (B[3] - A[3]) * Math.PI / 180;
  const la1 = A[2] * Math.PI / 180, la2 = B[2] * Math.PI / 180;
  const h = Math.sin(dLat / 2) * Math.sin(dLat / 2) + Math.cos(la1) * Math.cos(la2) * Math.sin(dLon / 2) * Math.sin(dLon / 2);
  return Math.round(2 * R * Math.asin(Math.sqrt(h)));
}
function defaultSeek(gender) { return gender === 'ولد' ? 'women' : (gender === 'بنت' ? 'men' : 'any'); }
function seekOf(p) { return (p && p.seeking) ? p.seeking : defaultSeek(p && p.gender); }
function syncSeek() {
  const g = val('f-gender');
  const s = document.getElementById('f-seek');
  if (s) s.value = defaultSeek(g);
}
/* كل واحد يشوف الناس اللي تناسبه، والناس اللي هو يناسبهم */
function wants(me, other) {
  const mySeek = seekOf(me), theirSeek = seekOf(other);
  const og = (other && other.gender) || '', mg = (me && me.gender) || '';
  if (mySeek === 'men' && og !== 'ولد') return false;
  if (mySeek === 'women' && og !== 'بنت') return false;
  if (theirSeek === 'men' && mg !== 'ولد') return false;
  if (theirSeek === 'women' && mg !== 'بنت') return false;
  return true;
}
function genderOpts(cur) { return ['ولد', 'بنت', 'مش مهم'].map(function (g) { return '<option' + (g === cur ? ' selected' : '') + '>' + g + '</option>'; }).join(''); }
function seekOpts(cur) { return [['men', 'ولد'], ['women', 'بنت'], ['any', 'الكل']].map(function (o) { return '<option value="' + o[0] + '"' + (o[0] === cur ? ' selected' : '') + '>' + o[1] + '</option>'; }).join(''); }

/* ---------------- routing ---------------- */
const VIEWS = ['landing', 'signup', 'discover', 'likes', 'chats', 'chat', 'account'];
let current = 'landing';
function go(v) {
  current = v;
  VIEWS.forEach(function (x) { document.getElementById('v-' + x).classList.toggle('hide', x !== v); });
  const navV = (v === 'chat') ? 'chats' : v;
  document.getElementById('nav').classList.toggle('hide', ['landing', 'signup'].indexOf(v) >= 0);
  document.querySelectorAll('.nav button').forEach(function (b) { b.classList.toggle('on', b.dataset.v === navV); });
  window.scrollTo(0, 0);
  if (v !== 'chat') stopPoll();
  if (v === 'discover') { renderDeck(); loadDeck().catch(function () {}); }
  if (v === 'likes') loadLikesYou().catch(function () {});
  if (v === 'chats') loadMatches().catch(function () {});
  if (v === 'account') renderAccount();
}

/* ---------------- auth ---------------- */
let picked = [];
function renderInts() {
  const box = document.getElementById('f-int');
  if (!box) return;
  box.innerHTML = INTS.map(function (i) { return '<button type="button" class="chip ' + (picked.indexOf(i) >= 0 ? 'on' : '') + '" onclick="toggleInt(\'' + i + '\')">' + i + '</button>'; }).join('');
}
function toggleInt(i) {
  if (picked.indexOf(i) >= 0) picked = picked.filter(function (x) { return x !== i; });
  else { if (picked.length >= 5) return toast('٥ اهتمامات كفاية 🙂'); picked.push(i); }
  renderInts();
  refreshEInt();
}

async function saveSignup() {
  const n = val('f-name').trim();
  const dob = val('f-dob');
  const a = ageFromDob(dob);
  const agree = document.getElementById('f-agree');
  const c = val('f-city');
  const g = val('f-gender');
  const sk = val('f-seek') || defaultSeek(g);
  const b = val('f-bio').trim();
  const email = val('f-email').trim().toLowerCase();
  const pass = val('f-pass');
  if (n.length < 2) return toast('اكتب اسمك الأول');
  if (!dob) return toast('اكتب تاريخ ميلادك');
  if (!a || a < 18) return toast('الموقع للبالغين ١٨ سنة أو أكبر');
  if (a > 90) return toast('اتأكد من تاريخ الميلاد');
  if (!agree || !agree.checked) return toast('لازم توافق على الشروط وسياسة الخصوصية');
  if (!/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) return toast('اكتب إيميل صح');
  if (pass.length < 8) return toast('كلمة السر ٨ حروف على الأقل');
  const fileEl = document.getElementById('f-photo');
  const file = (fileEl && fileEl.files && fileEl.files[0]) ? fileEl.files[0] : null;
  if (file && file.size > 3 * 1024 * 1024) return toast('الصورة كبيرة — اختار أصغر من ٣ ميجا');

  const btn = document.getElementById('btn-signup');
  if (btn) { btn.disabled = true; btn.textContent = 'بيتم إنشاء الملف…'; }
  signingUp = true;
  try {
    const cred = await auth.createUserWithEmailAndPassword(email, pass);
    ME = cred.user;
    let photo = '';
    if (file) { try { photo = await shrink(file); } catch (e) { photo = ''; } }
    const doc = {
      uid: ME.uid, name: n, age: a, gender: g, city: c, country: countryOf(c), seeking: sk, bio: b,
      interests: picked.slice(), photo: photo, plan: 'free', active: true,
      createdAt: Date.now(), lastSeen: Date.now()
    };
    await PROFILES.doc(ME.uid).set(doc);
    PROFILE = doc;
    toast('ملفك جاهز 🎉');
    await startApp();
  } catch (e) {
    toast(friendly(e));
  } finally {
    signingUp = false;
    if (btn) { btn.disabled = false; btn.textContent = 'إنشاء الملف'; }
  }
}

function openLogin() {
  sheet('<div style="max-height:80vh;overflow:auto">' +
    '<div class="h1" style="margin-top:0;font-size:20px">ادخل لحسابك</div>' +
    '<p class="sub">نفس الإيميل وكلمة السر اللي سجلت بيهم.</p>' +
    '<div class="field"><label>الإيميل</label><input id="l-email" type="email" dir="ltr" placeholder="you@mail.com" autocomplete="email"></div>' +
    '<div class="field"><label>كلمة السر</label><input id="l-pass" type="password" dir="ltr" placeholder="••••••••" autocomplete="current-password" onkeydown="if(event.key===\'Enter\')doLogin()"></div>' +
    '<button class="btn" id="btn-login" onclick="doLogin()">دخول</button>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
}

async function doLogin() {
  const email = val('l-email').trim().toLowerCase();
  const pass = val('l-pass');
  if (!email || !pass) return toast('اكتب الإيميل وكلمة السر');
  const btn = document.getElementById('btn-login');
  if (btn) { btn.disabled = true; btn.textContent = 'بيتم الدخول…'; }
  try {
    const cred = await auth.signInWithEmailAndPassword(email, pass);
    ME = cred.user;
    const ok = await loadProfile();
    if (!ok) { closeSheet(); toast('الحساب ده مالوش ملف — كمّل بياناتك'); go('signup'); return; }
    closeSheet();
    toast('أهلًا بيك تاني 👋');
    await startApp();
  } catch (e) {
    toast(e && /wrong-password|invalid-credential|user-not-found/.test(String(e.code || '')) ? 'الإيميل أو كلمة السر غلط' : friendly(e));
  } finally {
    if (btn) { btn.disabled = false; btn.textContent = 'دخول'; }
  }
}

async function loadProfile() {
  const snap = await PROFILES.doc(ME.uid).get();
  PROFILE = snap.exists ? snap.data() : null;
  if (PROFILE) PROFILE.uid = PROFILE.uid || ME.uid;
  return !!PROFILE;
}

async function startApp() {
  appReady = true;
  go('discover');
  try { await loadBlocks(); } catch (e) {}
  try { await loadDeck(); } catch (e) { toast(friendly(e)); }
  loadOrder().then(function () { if (current === 'account') renderAccount(); }).catch(function () {});
  loadMatches().catch(function () {});
  loadLikesYou().catch(function () {});
}

/* ---------------- deck ---------------- */
async function loadDeck() {
  const sw = await SWIPES.where('by', '==', ME.uid).get();
  CACHE.swiped = new Set();
  let likes = 0;
  const start = dayStart();
  sw.forEach(function (d) {
    const s = d.data();
    CACHE.swiped.add(s.target);
    if (s.dir === 'like' && (s.createdAt || 0) >= start) likes++;
  });
  CACHE.likeCount = likes;

  const me = PROFILE || {};
  const myCity = me.city || '';
  const myCountry = me.country || countryOf(myCity);
  const seen = {};
  const buckets = { city: [], country: [], world: [] };

  function take(p) {
    p.uid = p.uid || p.id;
    if (!p.uid || p.uid === ME.uid) return;
    if (p.active === false) return;
    if (CACHE.blocked.has(p.uid)) return;
    if (seen[p.uid]) return;
    if (!wants(me, p)) return;
    seen[p.uid] = 1;
    if (myCity && p.city === myCity) buckets.city.push(p);
    else if (myCountry && ((p.country || countryOf(p.city)) === myCountry)) buckets.country.push(p);
    else buckets.world.push(p);
  }

  if (myCity) {
    const r1 = await PROFILES.where('city', '==', myCity).limit(40).get();
    r1.forEach(function (d) { const p = d.data(); p.uid = p.uid || d.id; take(p); });
  }
  if (buckets.city.length < 12) {
    const r2 = await PROFILES.limit(40).get();
    r2.forEach(function (d) { const p = d.data(); p.uid = p.uid || d.id; take(p); });
  }

  buckets.city.sort(function (x, y) { return (y.createdAt || 0) - (x.createdAt || 0); });
  buckets.country.sort(function (x, y) { return distKm(myCity, x.city) - distKm(myCity, y.city); });
  buckets.world.sort(function (x, y) { return distKm(myCity, x.city) - distKm(myCity, y.city); });

  CACHE.profiles = buckets.city.concat(buckets.country, buckets.world);
  if (buckets.city.length) CACHE.scope = 'ناس في ' + myCity + ' الأول';
  else if (buckets.country.length) CACHE.scope = 'مفيش حد في ' + myCity + ' لسه — أقرب الناس ليك في ' + myCountry;
  else if (buckets.world.length) CACHE.scope = 'مفيش حد قريب منك لسه — دي ملفات من مدن تانية';
  else CACHE.scope = '';
  renderDeck();
}

function deckList() {
  return CACHE.profiles.filter(function (p) { return !CACHE.swiped.has(p.uid); }).map(cardOf);
}

function renderDeck() {
  const d = document.getElementById('deck');
  const list = deckList();
  const q = document.getElementById('quota-line');
  if (q) q.textContent = isPremium() ? 'إعجابات غير محدودة ⚡' : 'متبقّي ' + quotaLeft() + ' إعجاب النهاردة';
  const sc = document.getElementById('deck-scope');
  if (sc) sc.textContent = list.length ? (CACHE.scope || '') : '';

  if (!list.length) {
    d.innerHTML = '<div class="empty"><div class="e">💫</div><b>مفيش ملفات جديدة دلوقتي</b>' +
      '<div style="margin-top:8px;font-size:11px;line-height:1.8">الموقع بقى بمستخدمين حقيقيين — كل ما حد يسجّل هيظهر هنا.' +
      ' ابعت الرابط لأصحابك وابدأوا.</div>' +
      '<button class="btn" style="margin-top:16px" onclick="shareSite()">شارك الموقع 📤</button>' +
      '<button class="btn ghost" style="margin-top:9px" onclick="loadDeck().then(renderDeck)">تحديث الترشيحات</button></div>';
    return;
  }
  const top = list[0], next = list[1], third = list[2];
  d.innerHTML =
    (third ? cardHtml(third, 'scale(.9) translateY(14px)', '0.28') : '') +
    (next ? cardHtml(next, 'scale(.95) translateY(7px)', '0.5') : '') +
    cardHtml(top, '', '1', true);
  bindSwipe(d.querySelector('.swipe.is-top'));
}

function cardHtml(p, tf, op, top) {
  return '<div class="swipe ' + (top ? 'is-top' : '') + '" data-id="' + p.id + '" style="transform:' + (tf || 'none') + ';opacity:' + (op || 1) + '">' +
    '<div class="ph" style="' + avatarHtml(p) + '">' + (p.photo ? '' : p.e) +
      (top ? '<button class="mini" onpointerdown="event.stopPropagation()" onclick="event.stopPropagation();cardMenu(\'' + p.id + '\')">⚐</button>' : '') +
      '<div class="stamp like" id="st-l-' + p.id + '">إعجاب</div>' +
      '<div class="stamp nope" id="st-n-' + p.id + '">تخطي</div>' +
      '<div class="who">' +
        '<div class="nm">' + esc(p.n) + ' <small>' + p.a + '</small></div>' +
        '<div class="meta">📍 ' + esc(p.c) + (p.g ? ' · ' + esc(p.g) : '') + '</div>' +
        '<div class="bio">' + esc(p.bio) + '</div>' +
        '<div class="itc">' + p.ints.slice(0, 4).map(function (i) { return '<span>' + esc(i) + '</span>'; }).join('') + '</div>' +
      '</div>' +
    '</div>' +
  '</div>';
}

function bindSwipe(el) {
  if (!el) return;
  let sx = 0, sy = 0, dx = 0, dragging = false;
  const id = el.dataset.id;
  const like = document.getElementById('st-l-' + id), nope = document.getElementById('st-n-' + id);
  const down = function (e) { dragging = true; const t = e.touches ? e.touches[0] : e; sx = t.clientX; sy = t.clientY; el.style.transition = 'none'; };
  const move = function (e) {
    if (!dragging) return;
    const t = e.touches ? e.touches[0] : e; dx = t.clientX - sx; const dy = t.clientY - sy;
    el.style.transform = 'translate(' + dx + 'px,' + dy + 'px) rotate(' + dx / 18 + 'deg)';
    if (like) like.style.opacity = dx > 28 ? Math.min(1, (dx - 28) / 70) : 0;
    if (nope) nope.style.opacity = dx < -28 ? Math.min(1, (-dx - 28) / 70) : 0;
    if (e.cancelable && Math.abs(dx) > 8) e.preventDefault();
  };
  const up = function () {
    if (!dragging) return; dragging = false;
    el.style.transition = 'transform .28s ease, opacity .28s ease';
    if (dx > 95) return fly(el, 'yes');
    if (dx < -95) return fly(el, 'no');
    el.style.transform = 'none'; dx = 0;
    if (like) like.style.opacity = 0;
    if (nope) nope.style.opacity = 0;
  };
  el.addEventListener('pointerdown', down);
  el.addEventListener('pointermove', move);
  el.addEventListener('pointerup', up);
  el.addEventListener('pointercancel', up);
  el.addEventListener('pointerleave', up);
}

function swipeBtn(kind) {
  const el = document.querySelector('.swipe.is-top');
  if (!el) return;
  if (kind === 'yes' && quotaLeft() <= 0) return paywall();
  el.style.transition = 'transform .3s ease, opacity .3s ease';
  fly(el, kind);
}

function fly(el, kind) {
  const dir = kind === 'yes' ? 1 : -1;
  el.style.transform = 'translate(' + (dir * 460) + 'px,40px) rotate(' + (dir * 22) + 'deg)';
  el.style.opacity = '0.15';
  const id = el.dataset.id;
  setTimeout(function () { resolve(id, kind); }, 200);
}

async function resolve(id, kind) {
  const p = CACHE.profiles.find(function (x) { return x.uid === id; });
  if (!p) return;
  if (CACHE.swiped.has(p.uid)) { renderDeck(); return; }
  if (kind === 'yes' && quotaLeft() <= 0) return paywall();
  CACHE.swiped.add(p.uid);
  if (kind === 'yes') CACHE.likeCount++;
  renderDeck();
  try {
    await SWIPES.doc(ME.uid + '_' + p.uid).set({ by: ME.uid, target: p.uid, dir: kind === 'yes' ? 'like' : 'pass', createdAt: Date.now() });
    if (kind === 'yes') {
      const back = await SWIPES.doc(p.uid + '_' + ME.uid).get();
      if (back.exists && back.data().dir === 'like') {
        const a = ME.uid < p.uid ? ME.uid : p.uid;
        const b = ME.uid < p.uid ? p.uid : ME.uid;
        const mid = a + '_' + b;
        await MATCHES.doc(mid).set({ a: a, b: b, users: [a, b], createdAt: Date.now() });
        matchPop(cardOf(p), mid);
        loadMatches().catch(function () {});
      }
    }
  } catch (e) {
    toast(friendly(e));
  }
}

function matchPop(p, matchId) {
  const me = PROFILE ? cardOf(PROFILE) : { n: 'أنت', photo: '', gr: ['#ff3d7f', '#a63bff'], e: '🙂' };
  sheet('<div class="matchpop">' +
    '<div class="hh">توافق! 🎉</div>' +
    '<div style="color:var(--mut);font-size:13px">' + esc(me.n) + ' و ' + esc(p.n) + ' عجبكم بعض</div>' +
    '<div class="duo">' +
      '<div class="av" style="' + avatarHtml(me) + '">' + (me.photo ? '' : me.e) + '</div>' +
      '<div class="av" style="' + avatarHtml(p) + '">' + (p.photo ? '' : p.e) + '</div>' +
    '</div>' +
    '<button class="btn" onclick="closeSheet();openChat(\'' + matchId + '\')">ابعت رسالة دلوقتي</button>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="closeSheet();renderDeck()">كمّل سحب</button>' +
  '</div>');
}

/* ---------------- likes you ---------------- */
async function loadAllProfiles(uids) {
  CACHE.byUser = {};
  const uniq = Array.from(new Set(uids || []));
  const docs = await Promise.all(uniq.map(function (u) { return PROFILES.doc(u).get(); }));
  docs.forEach(function (d) {
    if (d.exists) { const p = d.data(); p.uid = p.uid || d.id; CACHE.byUser[p.uid] = p; }
  });
}

async function loadLikesYou() {
  const snap = await SWIPES.where('target', '==', ME.uid).get();
  const uids = [];
  snap.forEach(function (d) { const s = d.data(); if (s.dir === 'like') uids.push(s.by); });
  await loadAllProfiles(uids);
  const matched = new Set(CACHE.matches.map(function (m) { return m.other; }));
  CACHE.likesYou = uids.map(function (u) { return CACHE.byUser[u]; }).filter(Boolean).filter(function (p) { return !matched.has(p.uid) && !CACHE.blocked.has(p.uid); }).map(cardOf);
  renderLikes();
}

function renderLikes() {
  const box = document.getElementById('likes-list');
  const sub = document.getElementById('likes-sub');
  const unlocked = isPremium();
  const list = CACHE.likesYou;
  sub.textContent = unlocked
    ? 'دول أشخاص عجبوا بملفك — اضغط على أي حد وابدأ.'
    : (list.length ? list.length + ' شخص عجبوا بملفك. افتح الإعجابات ببلس عشان تشوفهم وتكلّمهم.' : 'لما حد يعجب بملفك هيظهر هنا.');
  if (!list.length) {
    box.innerHTML = '<div class="empty"><div class="e">💗</div>لسه مفيش إعجابات جديدة<br><span style="font-size:11px">كمّل سحب، الفرص بتيجي مع الوقت</span></div>';
    return;
  }
  box.innerHTML = list.map(function (p) {
    return '<div class="pitem locked">' +
      '<div class="av" style="' + avatarHtml(p) + '">' + (p.photo ? '' : p.e) + '</div>' +
      '<div class="t ' + (unlocked ? '' : 'blurred') + '">' +
        '<b>' + esc(p.n) + ' · ' + p.a + '</b>' +
        '<span>📍 ' + esc(p.c) + ' — ' + esc((p.bio || '').slice(0, 34)) + '…</span>' +
      '</div>' +
      (unlocked
        ? '<button class="act yes" style="width:44px;height:44px;font-size:17px" onclick="likeBack(\'' + p.id + '\')">♥</button>'
        : '<span style="color:var(--gold);font-size:18px">🔒</span>') +
      (unlocked ? '' : '<div class="lockmsg" onclick="openPlans()"><div><b>مقفول 🔒</b><span>افتحه ببلس وشوف مين عجب بيك</span></div></div>') +
    '</div>';
  }).join('');
}

async function likeBack(uid) {
  const p = CACHE.likesYou.find(function (x) { return x.uid === uid; });
  if (!p) return;
  try {
    await SWIPES.doc(ME.uid + '_' + uid).set({ by: ME.uid, target: uid, dir: 'like', createdAt: Date.now() });
    const a = ME.uid < uid ? ME.uid : uid;
    const b = ME.uid < uid ? uid : ME.uid;
    const mid = a + '_' + b;
    await MATCHES.doc(mid).set({ a: a, b: b, users: [a, b], createdAt: Date.now() });
    toast('تم ✅');
    await loadMatches();
    openChat(mid);
  } catch (e) { toast(friendly(e)); }
}

/* ---------------- matches + chat ---------------- */
async function loadMatches() {
  const snap = await MATCHES.where('users', 'array-contains', ME.uid).limit(50).get();
  const rows = [];
  snap.forEach(function (d) { const m = d.data(); m.id = d.id; rows.push(m); });
  rows.sort(function (x, y) { return (y.createdAt || 0) - (x.createdAt || 0); });
  await loadAllProfiles(rows.map(function (m) { return m.a === ME.uid ? m.b : m.a; }));
  CACHE.matches = rows.map(function (m) {
    const other = m.a === ME.uid ? m.b : m.a;
    return { id: m.id, other: other, created: m.createdAt, p: CACHE.byUser[other] || null };
  }).filter(function (m) { return m.p && !CACHE.blocked.has(m.other); });

  CACHE.lastMsg = {};
  await Promise.all(CACHE.matches.map(async function (m) {
    try {
      const q = await MATCHES.doc(m.id).collection('items').orderBy('createdAt', 'desc').limit(1).get();
      q.forEach(function (d) { CACHE.lastMsg[m.id] = d.data(); });
    } catch (e) {}
  }));
  renderChats();
}

function renderChats() {
  const box = document.getElementById('chats-list');
  if (!CACHE.matches.length) {
    box.innerHTML = '<div class="empty"><div class="e">💬</div>مفيش محادثات لسه<br><span style="font-size:11px">أول توافق بيفتح الشات لوحده</span></div>';
    return;
  }
  box.innerHTML = CACHE.matches.map(function (m) {
    const p = cardOf(m.p);
    const last = CACHE.lastMsg[m.id];
    const mine = last && last.sender === ME.uid;
    return '<div class="pitem" onclick="openChat(\'' + m.id + '\')">' +
      '<div class="av" style="' + avatarHtml(p) + '">' + (p.photo ? '' : p.e) + '</div>' +
      '<div class="t"><b>' + esc(p.n) + '</b><span>' + (last ? (mine ? 'أنت: ' : '') + esc(last.text) : 'ابدأ الكلام…') + '</span></div>' +
      '<span style="color:var(--mut);font-size:11px">' + (last ? timeStr(last.createdAt) : '') + '</span>' +
    '</div>';
  }).join('');
}

let chatId = null;
async function openChat(matchId) {
  let m = CACHE.matches.find(function (x) { return x.id === matchId; });
  if (!m) { await loadMatches(); m = CACHE.matches.find(function (x) { return x.id === matchId; }); }
  if (!m) return toast('التوافق مش موجود');
  if (CACHE.blocked.has(m.other)) return toast('الشخص ده محجوب — افتح «الأشخاص المحجوبين» من حسابي');
  CACHE.chat = m; chatId = matchId;
  const p = cardOf(m.p);
  const av = document.getElementById('chat-av');
  av.style.cssText = 'width:42px;height:42px;font-size:19px;' + avatarHtml(p);
  av.textContent = p.photo ? '' : p.e;
  document.getElementById('chat-name').textContent = p.n;
  document.getElementById('chat-meta').textContent = p.c + (p.a ? ' · ' + p.a : '');
  go('chat');
  await loadMsgs();
  startPoll();
}

async function loadMsgs() {
  if (!CACHE.chat) return;
  const r = await MATCHES.doc(CACHE.chat.id).collection('items').orderBy('createdAt', 'asc').limit(100).get();
  CACHE.msgs = [];
  r.forEach(function (d) { CACHE.msgs.push(d.data()); });
  renderMsgs();
}

function renderMsgs() {
  const box = document.getElementById('msgs');
  box.innerHTML = CACHE.msgs.map(function (m, i) {
    const mine = m.sender === ME.uid;
    return '<div class="msg ' + (mine ? 'me' : 'you') + '"' + (mine ? '' : ' onclick="msgMenu(' + i + ')"') + '>' + esc(m.text) + '</div>';
  }).join('');
  box.scrollTop = box.scrollHeight;
}

async function sendMsg() {
  const inp = document.getElementById('say');
  const txt = inp.value.trim();
  if (!txt || !CACHE.chat) return;
  inp.value = '';
  try {
    await MATCHES.doc(CACHE.chat.id).collection('items').add({ sender: ME.uid, text: txt.slice(0, 500), createdAt: Date.now() });
    await loadMsgs();
  } catch (e) { toast(friendly(e)); }
}

function startPoll() {
  stopPoll();
  CACHE.timer = setInterval(function () {
    if (current === 'chat' && CACHE.chat) loadMsgs().catch(function () {});
    else if (current === 'chats') loadMatches().catch(function () {});
  }, 4000);
}
function stopPoll() { if (CACHE.timer) { clearInterval(CACHE.timer); CACHE.timer = null; } }

/* ---------------- account ---------------- */
function renderAccount() {
  if (!PROFILE) { go('signup'); return; }
  const p = cardOf(PROFILE);
  const av = document.getElementById('me-av');
  av.style.cssText = 'width:54px;height:54px;border-radius:16px;font-size:24px;' + avatarHtml(p);
  av.textContent = p.photo ? '' : p.e;
  document.getElementById('me-name').textContent = p.n + ', ' + (p.a || '');
  document.getElementById('me-meta').textContent = '📍 ' + p.c + ' · ' + (p.ints.join(' · ') || 'بدون اهتمامات');
  const pend = CACHE.pending;
  document.getElementById('me-plan').textContent = isPremium()
    ? (PROFILE.plan === 'جولد' ? 'جولد 👑' : 'بلس ⚡')
    : (pend ? ((pend.plan === 'جولد' ? 'جولد' : 'بلس') + ' — في انتظار التفعيل ⏳') : 'مجاني');
  document.getElementById('me-plan').style.color = (isPremium() || pend) ? 'var(--gold)' : 'var(--mut)';
  document.getElementById('me-quota').textContent = isPremium() ? 'غير محدود' : quotaLeft() + ' / ' + CONFIG.freeLikesPerDay;
  document.getElementById('me-matches').textContent = CACHE.matches.length;
}

function openEdit() {
  const u = PROFILE || {};
  picked = Array.isArray(u.interests) ? u.interests.slice(0, 5) : [];
  sheet('<div style="max-height:78vh;overflow:auto">' +
    '<div class="h1" style="margin-top:0;font-size:19px">تعديل الملف</div>' +
    '<div class="field"><label>الاسم</label><input id="e-name" value="' + esc(u.name || '') + '" maxlength="24"></div>' +
    '<div class="row">' +
      '<div class="field" style="flex:1"><label>السن</label><input id="e-age" type="number" value="' + (u.age || '') + '"></div>' +
      '<div class="field" style="flex:1"><label>المدينة</label><input id="e-city" value="' + esc(u.city || '') + '"></div>' +
    '</div>' +
    '<div class="row">' +
      '<div class="field" style="flex:1"><label>أنا</label><select id="e-gender">' + genderOpts(u.gender) + '</select></div>' +
      '<div class="field" style="flex:1"><label>بيدور على</label><select id="e-seek">' + seekOpts(seekOf(u)) + '</select></div>' +
    '</div>' +
    '<div class="field"><label>نبذة</label><input id="e-bio" value="' + esc(u.bio || '') + '" maxlength="90"></div>' +
    '<div class="field"><label>اهتمامات</label><div class="chips" id="e-int"></div></div>' +
    '<div class="field"><label>صورة جديدة (اختياري)</label><input id="e-photo" type="file" accept="image/*" style="padding:11px;font-size:12.5px"></div>' +
    '<button class="btn" id="btn-edit" onclick="saveEdit()">حفظ</button>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
  refreshEInt();
}
function refreshEInt() {
  const box = document.getElementById('e-int'); if (!box) return;
  box.innerHTML = INTS.map(function (i) { return '<button type="button" class="chip ' + (picked.indexOf(i) >= 0 ? 'on' : '') + '" onclick="toggleInt2(\'' + i + '\')">' + i + '</button>'; }).join('');
}
function toggleInt2(i) {
  if (picked.indexOf(i) >= 0) picked = picked.filter(function (x) { return x !== i; });
  else { if (picked.length >= 5) return toast('٥ اهتمامات كفاية 🙂'); picked.push(i); }
  refreshEInt();
}

async function saveEdit() {
  const n = document.getElementById('e-name').value.trim();
  const a = parseInt(document.getElementById('e-age').value, 10);
  const c = document.getElementById('e-city').value.trim() || '—';
  const b = document.getElementById('e-bio').value.trim();
  const g = document.getElementById('e-gender').value;
  const sk = document.getElementById('e-seek').value;
  if (n.length < 2) return toast('اكتب اسمك');
  if (!a || a < 18) return toast('لازم ١٨+');
  const fileEl = document.getElementById('e-photo');
  const file = (fileEl && fileEl.files && fileEl.files[0]) ? fileEl.files[0] : null;
  if (file && file.size > 3 * 1024 * 1024) return toast('الصورة كبيرة — اختار أصغر من ٣ ميجا');
  const btn = document.getElementById('btn-edit');
  if (btn) { btn.disabled = true; btn.textContent = 'بيتحفظ…'; }
  try {
    const upd = { name: n, age: a, city: c, country: countryOf(c), gender: g, seeking: sk, bio: b, interests: picked.slice(), lastSeen: Date.now() };
    if (file) { try { upd.photo = await shrink(file); } catch (e) {} }
    await PROFILES.doc(ME.uid).update(upd);
    PROFILE = Object.assign({}, PROFILE, upd);
    closeSheet(); renderAccount(); toast('اتحفظ ✅');
  } catch (e) { toast(friendly(e)); }
  finally { if (btn) { btn.disabled = false; btn.textContent = 'حفظ'; } }
}

/* ---------------- الأمان: بلاغ + حجب ---------------- */
const REASONS = ['محتوى غير لائق', 'تحرش أو إساءة', 'حساب مزيف', 'يبدو تحت ١٨ سنة', 'سبب تاني'];
let REP = null;

function cardMenu(uid) {
  const p = CACHE.profiles.find(function (x) { return x.uid === uid; }) || CACHE.byUser[uid] || {};
  sheet('<div>' +
    '<div class="h1" style="margin-top:0;font-size:18px">' + esc(p.name || 'الملف') + '</div>' +
    '<p class="sub">مش مرتاح لحاجة؟ البلاغ بيوصل لصاحب الموقع بس.</p>' +
    '<button class="rep" onclick="reportProfile(\'' + uid + '\')"><span class="ic2">🚩</span> بلّغ عن الملف</button>' +
    '<button class="rep" onclick="blockUser(\'' + uid + '\')"><span class="ic2">🚫</span> احجب الشخص ده</button>' +
    '<button class="btn ghost" style="margin-top:6px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
}

function reasonSheet(title) {
  sheet('<div>' +
    '<div class="h1" style="margin-top:0;font-size:18px">' + esc(title) + '</div>' +
    '<p class="sub">اختار السبب:</p>' +
    REASONS.map(function (r) {
      return '<button class="rep" onclick="sendReport(\'' + r + '\')"><span class="ic2">•</span> ' + r + '</button>';
    }).join('') +
    '<button class="btn ghost" style="margin-top:6px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
}

function reportProfile(uid) {
  const p = CACHE.profiles.find(function (x) { return x.uid === uid; }) || CACHE.byUser[uid] || {};
  REP = { kind: 'profile', target: uid, matchId: '', text: '' };
  reasonSheet('بلّغ عن ' + (p.name || 'الملف'));
}

function reportMessage(i) {
  const m = CACHE.msgs[i];
  if (!m || !CACHE.chat) return;
  REP = { kind: 'message', target: CACHE.chat.other, matchId: CACHE.chat.id, text: m.text || '' };
  reasonSheet('بلّغ عن الرسالة');
}

async function sendReport(reason) {
  const r = REP;
  REP = null;
  closeSheet();
  if (!r || !ME) return;
  const doc = { by: ME.uid, target: r.target, kind: r.kind, reason: String(reason || '').slice(0, 200), createdAt: Date.now() };
  if (r.kind === 'message') { doc.matchId = r.matchId || ''; doc.text = String(r.text || '').slice(0, 500); }
  try {
    await REPORTS.add(doc);
    toast('اتبلّغ ✅ شكرًا — هنراجعه');
  } catch (e) { toast(friendly(e)); }
}

async function loadBlocks() {
  CACHE.blocked = new Set();
  try {
    const s = await BLOCKS.where('by', '==', ME.uid).get();
    s.forEach(function (d) { CACHE.blocked.add(d.data().target); });
  } catch (e) {}
}

async function blockUser(uid, name) {
  if (!uid || uid === ME.uid) return;
  const p = CACHE.byUser[uid] || {};
  const nm = name || p.name || '';
  if (!confirm('تحجب ' + (nm || 'الشخص ده') + '؟ مش هيظهرلك تاني ومش هيقدر يبعتلك رسايل.')) return;
  try {
    await BLOCKS.doc(ME.uid + '_' + uid).set({ by: ME.uid, target: uid, createdAt: Date.now() });
    CACHE.blocked.add(uid);
    closeSheet();
    toast('اتحجب ✅ — تقدر تلغي الحجب من «حسابي»');
    if (current === 'chat') go('chats');
    loadDeck().catch(function () {});
    loadMatches().catch(function () {});
    loadLikesYou().catch(function () {});
  } catch (e) { toast(friendly(e)); }
}

async function unblockUser(uid) {
  try {
    await BLOCKS.doc(ME.uid + '_' + uid).delete();
    CACHE.blocked.delete(uid);
    toast('اتفك الحجب');
    loadDeck().catch(function () {});
    loadMatches().catch(function () {});
    loadLikesYou().catch(function () {});
    openBlocked();
  } catch (e) { toast(friendly(e)); }
}

async function openBlocked() {
  const ids = Array.from(CACHE.blocked);
  if (!ids.length) {
    sheet('<div><div class="h1" style="margin-top:0;font-size:18px">المحجوبين</div>' +
      '<p class="sub">مفيش حد محجوب دلوقتي. لما تحجب حد، هيتشال من الترشيحات والمحادثات ومش هيقدر يبعتلك رسايل.</p>' +
      '<button class="btn ghost" onclick="closeSheet()">تمام</button></div>');
    return;
  }
  const docs = await Promise.all(ids.map(function (u) { return PROFILES.doc(u).get().catch(function () { return null; }); }));
  const rows = docs.map(function (d, i) {
    const p = (d && d.exists) ? d.data() : { name: 'حساب محذوف' };
    p.uid = ids[i];
    const c = cardOf(p);
    return '<div class="pitem"><div class="av" style="' + avatarHtml(c) + '">' + (c.photo ? '' : c.e) + '</div>' +
      '<div class="t"><b>' + esc(c.n) + '</b><span>' + esc(c.c) + '</span></div>' +
      '<button class="badge" onclick="unblockUser(\'' + ids[i] + '\')">إلغاء الحجب</button></div>';
  }).join('');
  sheet('<div><div class="h1" style="margin-top:0;font-size:18px">المحجوبين</div>' + rows +
    '<button class="btn ghost" style="margin-top:10px" onclick="closeSheet()">تمام</button></div>');
}

function chatMenu() {
  if (!CACHE.chat) return;
  const other = CACHE.chat.other;
  const p = CACHE.byUser[other] || {};
  const blocked = CACHE.blocked.has(other);
  sheet('<div>' +
    '<div class="h1" style="margin-top:0;font-size:18px">' + esc(p.name || 'المحادثة') + '</div>' +
    '<p class="sub">البلاغات بتروح لصاحب الموقع بس — الطرف التاني مش بيشوفها.</p>' +
    '<button class="rep" onclick="reportProfile(\'' + other + '\')"><span class="ic2">🚩</span> بلّغ عن الشخص ده</button>' +
    (blocked
      ? '<button class="rep" onclick="closeSheet();unblockUser(\'' + other + '\')"><span class="ic2">♻️</span> إلغاء الحجب</button>'
      : '<button class="rep" onclick="blockUser(\'' + other + '\')"><span class="ic2">🚫</span> احجب الشخص ده</button>') +
    '<button class="btn ghost" style="margin-top:6px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
}

function msgMenu(i) {
  const m = CACHE.msgs[i];
  if (!m || !CACHE.chat) return;
  const other = CACHE.chat.other;
  sheet('<div>' +
    '<div class="h1" style="margin-top:0;font-size:18px">الرسالة</div>' +
    '<div class="sub" style="background:var(--card2);border:1px solid var(--line);border-radius:14px;padding:11px 13px;color:var(--txt);margin-bottom:14px">' + esc(m.text) + '</div>' +
    '<button class="rep" onclick="reportMessage(' + i + ')"><span class="ic2">🚩</span> بلّغ عن الرسالة دي</button>' +
    '<button class="rep" onclick="blockUser(\'' + other + '\')"><span class="ic2">🚫</span> احجب الشخص ده</button>' +
    '<button class="btn ghost" style="margin-top:6px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
}

/* ---------------- حذف الحساب بالكامل ---------------- */
function deleteAccount() {
  sheet('<div>' +
    '<div class="h1" style="margin-top:0;font-size:19px">حذف حسابك</div>' +
    '<p class="sub">ده بيمسح نهائي: ملفك وصورتك، اللايكات والتخطيات اللي عملتها، التوافقات، الرسايل اللي بينك وبين الناس، الحجب اللي عملته، والبلاغات اللي بعتها — وكمان حساب الدخول نفسه، فمش هتقدر تدخل بالإيميل ده تاني.</p>' +
    '<div class="field"><label>كلمة السر (للتأكيد)</label><input id="d-pass" type="password" dir="ltr" autocomplete="current-password"></div>' +
    '<button class="btn" style="background:linear-gradient(135deg,#ff3d7f,#ff7a3d)" id="btn-del" onclick="doDeleteAccount()">امسح حسابي خالص</button>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="closeSheet()">إلغاء</button>' +
  '</div>');
}

async function doDeleteAccount() {
  const pass = val('d-pass');
  if (!pass) return toast('اكتب كلمة السر');
  const user = auth.currentUser;
  if (!user) return toast('مش مسجل دخول');
  const btn = document.getElementById('btn-del');
  if (btn) { btn.disabled = true; btn.textContent = 'بيتمسح…'; }
  try {
    await user.reauthenticateWithCredential(firebase.auth.EmailAuthProvider.credential(user.email, pass));
  } catch (e) {
    toast('كلمة السر غلط');
    if (btn) { btn.disabled = false; btn.textContent = 'امسح حسابي خالص'; }
    return;
  }
  const uid = user.uid;
  const fails = [];

  try {
    const a = await SWIPES.where('by', '==', uid).get();
    const b = await SWIPES.where('target', '==', uid).get();
    const refs = [];
    a.forEach(function (d) { refs.push(d.ref); });
    b.forEach(function (d) { if (refs.indexOf(d.ref) < 0) refs.push(d.ref); });
    for (let i = 0; i < refs.length; i += 400) {
      const bat = db.batch();
      refs.slice(i, i + 400).forEach(function (r) { bat.delete(r); });
      await bat.commit();
    }
  } catch (e) { fails.push('لايكات'); }

  try {
    const ms = await MATCHES.where('users', 'array-contains', uid).get();
    const refs = [];
    ms.forEach(function (d) { refs.push(d.ref); });
    for (let i = 0; i < refs.length; i++) {
      const items = await refs[i].collection('items').get();
      const ir = [];
      items.forEach(function (x) { ir.push(x.ref); });
      for (let j = 0; j < ir.length; j += 400) {
        const bat2 = db.batch();
        ir.slice(j, j + 400).forEach(function (r) { bat2.delete(r); });
        await bat2.commit();
      }
      await refs[i].delete();
    }
  } catch (e) { fails.push('توافقات ورسايل'); }

  try {
    const bl = await BLOCKS.where('by', '==', uid).get();
    if (bl.size) {
      const bat3 = db.batch();
      bl.forEach(function (d) { bat3.delete(d.ref); });
      await bat3.commit();
    }
  } catch (e) { fails.push('حجب'); }

  try {
    const rp = await REPORTS.where('by', '==', uid).get();
    if (rp.size) {
      const bat4 = db.batch();
      rp.forEach(function (d) { bat4.delete(d.ref); });
      await bat4.commit();
    }
  } catch (e) { fails.push('بلاغات'); }

  try { await PROFILES.doc(uid).delete(); } catch (e) { fails.push('الملف'); }

  try {
    await user.delete();
  } catch (e) {
    closeSheet();
    toast('اتمسح كل حاجة ما عدا حساب الدخول — سجل خروج وادخل تاني وجرب الحذف تاني');
    logout();
    return;
  }

  closeSheet();
  clearSession();
  stopPoll();
  go('landing');
  if (fails.length) toast('اتمسح الحساب، بس فاضل: ' + fails.join('، '));
  else toast('اتمسح حسابك بالكامل ✅');
}

function shareSite() {
  const url = location.origin;
  if (navigator.share) { navigator.share({ title: 'ميعاد', text: 'تعالى نتعرف 😉', url: url }).catch(function () {}); return; }
  if (navigator.clipboard) { navigator.clipboard.writeText(url).then(function () { toast('اتنسخ الرابط ✅'); }).catch(function () { toast(url); }); return; }
  toast(url);
}

/* ---------------- الدفع: كود المستخدم + نسخ العنوان ---------------- */
function myCode() { return (ME && ME.uid) ? ME.uid.slice(0, 6).toUpperCase() : '—'; }
function copyAddr() {
  const a = CONFIG.pay.instapay;
  if (navigator.clipboard) {
    navigator.clipboard.writeText(a).then(function () { toast('اتنسخ ✅'); }).catch(function () { toast(a); });
    return;
  }
  toast(a);
}

/* ---------------- sheets ---------------- */
function sheet(html) {
  document.getElementById('sheet-root').innerHTML = '<div class="sheet" onclick="if(event.target===this)closeSheet()"><div class="in">' + html + '</div></div>';
}
function closeSheet() { document.getElementById('sheet-root').innerHTML = ''; }

function paywall() {
  sheet('<div style="text-align:center">' +
    '<div style="font-size:40px">💗</div>' +
    '<div class="h1" style="margin:10px 0 6px">خلصت إعجاباتك النهاردة</div>' +
    '<p class="sub">' + CONFIG.freeLikesPerDay + ' إعجاب في اليوم على الخطة المجانية. ببلس: إعجابات غير محدودة + تشوف كل اللي عجبوا بيك.</p>' +
    '<button class="btn gold" onclick="openPlans()">افتح بلس ⚡</button>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="closeSheet()">أرجع بكرة</button>' +
  '</div>');
}

function payBlock(showPay) {
  if (!CONFIG.payReady) {
    return '<div class="card" style="margin-top:14px;border-style:dashed">' +
      '<div style="font-size:13.5px;font-weight:800;margin-bottom:6px">الدفع لسه مش متفعّل</div>' +
      '<div class="note" style="margin:0">الدفع بيتظبط دلوقتي. الاشتراك هيفتح أول ما يشتغل.</div>' +
    '</div>';
  }
  if (!showPay) {
    return '<button class="btn ghost" style="margin-top:2px" onclick="openPlans(true)">عرض طرق الدفع</button>';
  }
  return instapayBlock();
}

function instapayBlock() {
  return '<div style="margin-top:16px">' +
    '<div style="font-size:13.5px;font-weight:800;margin-bottom:9px">الدفع</div>' +
    '<div style="display:flex;align-items:center;gap:8px;justify-content:space-between;background:var(--card);border:1px solid var(--line);border-radius:14px;padding:12px 13px">' +
      '<span style="font-size:12.5px;color:var(--mut)">إنستاباي</span>' +
      '<b dir="ltr" style="font-size:12.5px;letter-spacing:.2px;word-break:break-all;text-align:right">' + esc(CONFIG.pay.instapay) + '</b>' +
    '</div>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="copyAddr()">انسخ العنوان</button>' +
    '<div class="note">حوّل المبلغ على العنوان ده من تطبيق بنكك، وبعدها اضغط «حوّلت» — التفعيل بيتم يدويًا في أقرب وقت.</div>' +
  '</div>';
}

function openPlans(showPay) {
  const u = PROFILE || {};
  sheet('<div style="max-height:82vh;overflow:auto">' +
    '<div style="display:flex;justify-content:space-between;align-items:center">' +
      '<div class="h1" style="margin:0;font-size:20px">خطط ميعاد</div>' +
      '<button onclick="closeSheet()" style="font-size:20px;color:var(--mut)">✕</button>' +
    '</div>' +
    '<p class="sub" style="margin:8px 0 16px">المجاني شغال كويس. المدفوع للمزيد وللوصول الأسرع.</p>' +

    '<div class="plan">' +
      '<h3>مجاني</h3>' +
      '<div class="price">٠ <small>/ دايمًا</small></div>' +
      '<ul><li>' + CONFIG.freeLikesPerDay + ' إعجاب في اليوم</li><li>توافق ومحادثات غير محدودة</li><li>ملف شخصي كامل</li></ul>' +
      '<button class="btn ghost" onclick="closeSheet()">' + (isPremium() ? 'أنت مشترك' : 'خطتك الحالية') + '</button>' +
    '</div>' +

    '<div class="plan hot">' +
      '<div class="tag">الأكثر طلبًا</div>' +
      '<h3>بلس ⚡</h3>' +
      '<div class="price">' + CONFIG.plans.plus.price + ' ' + CONFIG.plans.plus.cur + ' <small>/ شهر</small></div>' +
      '<ul><li>إعجابات غير محدودة</li><li>تشوف كل اللي عجب بيك</li><li>ظهور أعلى في الترشيحات</li><li>علامة القراءة</li></ul>' +
      '<button class="btn" onclick="requestPlan(\'بلس\')">اشترك ببلس</button>' +
    '</div>' +

    '<div class="plan">' +
      '<h3>جولد 👑</h3>' +
      '<div class="price">' + CONFIG.plans.gold.price + ' ' + CONFIG.plans.gold.cur + ' <small>/ شهر</small></div>' +
      '<ul><li>كل مزايا بلس</li><li>٣ سوبر لايك يوميًا</li><li>تقدر ترجع إعجاب بالغلط</li><li>دعم أسرع</li></ul>' +
      '<button class="btn ghost" onclick="requestPlan(\'جولد\')">اشترك بجولد</button>' +
    '</div>' +
    (CACHE.pending ? '<div class="card" style="margin-top:12px;border-style:dashed">' +
      '<div style="font-size:13px;font-weight:800">طلبك في انتظار التفعيل ⏳</div>' +
      '<div class="note" style="margin:6px 0 0">كودك <b style="color:var(--gold)">' + myCode() + '</b> — هنفعّله أول ما التحويل يوصل.</div>' +
    '</div>' : '') +
    payBlock(showPay) +
  '</div>');
}

function requestPlan(name) {
  if (!CONFIG.payReady) return toast('الدفع لسه مش متفعّل — قريب');
  if (CACHE.pending) return toast('طلبك مستني التفعيل — كودك ' + myCode());
  const amount = name === 'جولد' ? 199 : 99;
  const money = name === 'جولد' ? CONFIG.plans.gold.price : CONFIG.plans.plus.price;
  sheet('<div style="max-height:82vh;overflow:auto">' +
    '<div style="display:flex;justify-content:space-between;align-items:center">' +
      '<div class="h1" style="margin:0;font-size:19px">اشتراك ' + esc(name) + '</div>' +
      '<button onclick="closeSheet()" style="font-size:20px;color:var(--mut)">✕</button>' +
    '</div>' +
    '<div class="price" style="margin:6px 0 16px">' + money + ' ' + CONFIG.plans.plus.cur + ' <small>/ شهر</small></div>' +
    '<div class="card" style="border-style:dashed">' +
      '<div style="font-size:13px;font-weight:800;margin-bottom:9px">١ · ابعت ' + money + ' ج.م على إنستاباي</div>' +
      '<div style="display:flex;align-items:center;gap:8px;justify-content:space-between;background:var(--card2);border:1px solid var(--line);border-radius:14px;padding:12px 13px">' +
        '<span style="font-size:12.5px;color:var(--mut)">العنوان</span>' +
        '<b dir="ltr" style="font-size:12.5px;word-break:break-all;text-align:right">' + esc(CONFIG.pay.instapay) + '</b>' +
      '</div>' +
      '<button class="btn ghost" style="margin-top:9px" onclick="copyAddr()">انسخ العنوان</button>' +
      '<div class="note" style="margin:14px 0 0">٢ · لو تطبيق بنكك فيه خانة ملاحظات، اكتب كودك: <b style="color:var(--gold)">' + myCode() + '</b></div>' +
    '</div>' +
    '<button class="btn gold" style="margin-top:14px" id="btn-paid" onclick="markPaid(\'' + name + '\',' + amount + ')">حوّلت المبلغ ✓</button>' +
    '<button class="btn ghost" style="margin-top:9px" onclick="closeSheet()">بعدين</button>' +
  '</div>');
}

async function markPaid(name, amount) {
  const btn = document.getElementById('btn-paid');
  if (btn) { btn.disabled = true; btn.textContent = 'بيتسجل…'; }
  const ord = {
    user: ME.uid, plan: name, amount: amount, status: 'pending', code: myCode(),
    name: (PROFILE && PROFILE.name) || '', contact: (ME.email || ''),
    address: (PROFILE && PROFILE.city) || '', createdAt: Date.now()
  };
  try {
    await ORDERS.add(ord);
  } catch (e) {
    toast(friendly(e));
    if (btn) { btn.disabled = false; btn.textContent = 'حوّلت المبلغ ✓'; }
    return;
  }
  CACHE.pending = ord;
  renderAccount();
  sheet('<div style="text-align:center">' +
    '<div style="font-size:38px">📩</div>' +
    '<div class="h1" style="margin:10px 0 6px">طلبك اتسجّل</div>' +
    '<p class="sub">كودك <b style="color:var(--gold)">' + myCode() + '</b>. هنفعّل اشتراكك أول ما التحويل يوصل — مش محتاج تعمل حاجة تاني.</p>' +
    '<button class="btn" onclick="closeSheet()">تمام</button>' +
  '</div>');
}

async function loadOrder() {
  CACHE.pending = null;
  try {
    const snap = await ORDERS.where('user', '==', ME.uid).get();
    let best = null;
    snap.forEach(function (d) {
      const o = d.data();
      if (o.status !== 'pending') return;
      if (!best || (o.createdAt || 0) > (best.createdAt || 0)) best = o;
    });
    CACHE.pending = best;
  } catch (e) {}
}

/* ---------------- boot ---------------- */
(function boot() {
  renderInts();
  const dobEl = document.getElementById('f-dob');
  if (dobEl) {
    const t18 = new Date(); t18.setFullYear(t18.getFullYear() - 18);
    dobEl.max = t18.toISOString().slice(0, 10);
    const t90 = new Date(); t90.setFullYear(t90.getFullYear() - 90);
    dobEl.min = t90.toISOString().slice(0, 10);
  }
  const photoEl = document.getElementById('f-photo');
  if (photoEl) photoEl.addEventListener('change', function (e) {
    const f = e.target.files && e.target.files[0];
    if (f && f.size > 3 * 1024 * 1024) toast('الصورة كبيرة — اختار أصغر من ٣ ميجا');
  });

  auth.onAuthStateChanged(async function (u) {
    if (signingUp) return;
    if (!u) { ME = null; PROFILE = null; appReady = false; go('landing'); return; }
    if (appReady && ME && ME.uid === u.uid) return;
    ME = u;
    try {
      const ok = await loadProfile();
      if (!ok) { go('signup'); return; }
      await startApp();
    } catch (e) { go('landing'); }
  });
})();

