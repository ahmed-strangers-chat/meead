import json, time, urllib.request, sys

K = 'AIzaSyCWhfg2yN3YwVN6kzx2IfLjRp79neOHzyc'
IDP = 'https://identitytoolkit.googleapis.com/v1/accounts'
FS = 'https://firestore.googleapis.com/v1/projects/meead-e5672/databases/(default)/documents'
PW = 'TestMe2026!'
NOW = int(time.time() * 1000)

PEOPLE = [
    ('m1', 'm1-test@example.com', 'محمود', 27, 'ولد', 'women', 'القاهرة'),
    ('m2', 'm2-test@example.com', 'كريم', 29, 'ولد', 'women', 'القاهرة'),
    ('f1', 'f1-test@example.com', 'سلمى', 26, 'بنت', 'men', 'القاهرة'),
    ('f2', 'f2-test@example.com', 'نور', 24, 'بنت', 'men', 'الإسكندرية'),
]
COUNTRY = {'القاهرة': 'مصر', 'الإسكندرية': 'مصر'}


def post(url, body, token=None):
    req = urllib.request.Request(url, data=json.dumps(body).encode('utf-8'),
                                 headers={'Content-Type': 'application/json'})
    if token:
        req.add_header('Authorization', 'Bearer ' + token)
    try:
        with urllib.request.urlopen(req, timeout=25) as r:
            return json.loads(r.read().decode('utf-8'))
    except urllib.error.HTTPError as e:
        return {'error': e.read().decode('utf-8'), 'status': e.code}


out = {}
for key, email, name, age, gender, seeking, city in PEOPLE:
    a = post(IDP + ':signUp?key=' + K, {'email': email, 'password': PW, 'returnSecureToken': True})
    if 'idToken' not in a:
        print('SIGNUP FAIL', key, a)
        continue
    uid, tok = a['localId'], a['idToken']
    doc = {'fields': {
        'uid': {'stringValue': uid},
        'name': {'stringValue': name},
        'age': {'integerValue': str(age)},
        'gender': {'stringValue': gender},
        'seeking': {'stringValue': seeking},
        'city': {'stringValue': city},
        'country': {'stringValue': COUNTRY.get(city, '')},
        'bio': {'stringValue': 'تجربة سريعة' },
        'interests': {'arrayValue': {'values': [{'stringValue': 'قهوة'}, {'stringValue': 'سفر'}]}},
        'photo': {'stringValue': ''},
        'plan': {'stringValue': 'free'},
        'active': {'booleanValue': True},
        'createdAt': {'integerValue': str(NOW)},
        'lastSeen': {'integerValue': str(NOW)},
    }}
    w = post(FS + '/profiles?documentId=' + uid, doc, tok)
    ok = 'name' in w
    print('created', key, name, city, gender, '->', 'profile ok' if ok else w)
    out[key] = {'uid': uid, 'email': email, 'name': name, 'city': city}

json.dump(out, open('/tmp/test_accounts.json', 'w'), ensure_ascii=False, indent=1)
print(json.dumps(out, ensure_ascii=False))
