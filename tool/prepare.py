import json, re, glob, shutil, subprocess, urllib.request, os
os.makedirs('assets', exist_ok=True)
def get(u): return urllib.request.urlopen(u, timeout=120).read()
def dump(n, d): json.dump(d, open('assets/'+n, 'w', encoding='utf-8'), ensure_ascii=False, separators=(',', ':'))
def clone(r, d): subprocess.run(['git', 'clone', '--depth=1', 'https://github.com/'+r, d], check=True)

clone('thetruetruth/quran-data-kfgqpc', '/tmp/q')
def num(v): return int(re.search(r'\d+', str(v)).group())
def pick(m, *k): return next(m[x] for x in k if x in m)
for r in ('hafs', 'warsh'):
    rows = json.load(open(sorted(glob.glob(f'/tmp/q/{r}/data/*.json'))[-1], encoding='utf-8-sig'))
    assert len(rows) > 6200, 'incomplete Quran data'
    dump(r+'.json', [[num(pick(m,'sura_no','sora')), pick(m,'sura_name_ar','sora_name_ar'), num(m['aya_no']),
        num(m['page']), num(pick(m,'jozz','juz')), m['aya_text'], m.get('aya_text_emlaey','')] for m in rows])
    shutil.copy(sorted(glob.glob(f'/tmp/q/{r}/font/*.ttf'))[-1], f'assets/{r}.ttf')

open('assets/amiri.ttf','wb').write(get('https://raw.githubusercontent.com/google/fonts/main/ofl/amiri/Amiri-Regular.ttf'))

taf = {}
for s in range(1, 115):
    for a in json.loads(get(f'https://cdn.jsdelivr.net/gh/spa5k/tafsir_api@main/tafsir/ar-tafsir-muyassar/{s}.json'))['ayahs']:
        taf[f"{s}:{a['ayah']}"] = a['text']
dump('tafsir.json', taf)

def cat(g):
    g = g.lower()
    if 'maudu' in g or 'mawdu' in g or 'fabricat' in g: return 'موضوع'
    if re.search(r'very (weak|da)|(daif|da\'if) jiddan', g): return 'ضعيف جداً'
    if re.search(r'da.?if|weak|munkar|shadh', g): return 'ضعيف'
    if 'hasan' in g and not g.startswith('sahih'): return 'حسن'
    if 'sahih' in g: return 'صحيح'
    return ''
H = 'https://raw.githubusercontent.com/fawazahmed0/hadith-api/1/editions/'
for b in ('bukhari','muslim','abudawud','tirmidhi','nasai','ibnmajah','malik','nawawi'):
    ar = json.loads(get(f'{H}ara-{b}.min.json'))['hadiths']
    en = {h['hadithnumber']: h.get('grades', []) for h in json.loads(get(f'{H}eng-{b}.min.json'))['hadiths']}
    out = []
    for h in ar:
        if not h['text'].strip(): continue
        g = h.get('grades') or en.get(h['hadithnumber'], [])
        cs = {cat(x['grade']) for x in g} - {''}
        if b in ('bukhari','muslim'): c, info = 'صحيح', 'من أحاديث الصحيحين'
        else:
            bad = cs & {'ضعيف','ضعيف جداً','موضوع'}
            c = 'غير مصنف' if not cs else 'مختلف فيه' if bad and cs - bad else sorted(cs)[-1] if len(cs) > 1 else cs.pop()
            info = '\n'.join(f"{x['name']}: {x['grade']}" for x in g) or 'لا يوجد حكم في المصدر'
        out.append([h['hadithnumber'], h['text'], c, info])
    dump(f'h_{b}.json', out)

clone('osamayy/azkar-db', '/tmp/z')
dump('azkar.json', json.load(open('/tmp/z/azkar.json', encoding='utf-8-sig'))['rows'])

p = 'android/app/src/main/AndroidManifest.xml'
m = open(p).read()
perms = ''.join(f'<uses-permission android:name="android.permission.{x}"/>\n    ' for x in ('INTERNET','WAKE_LOCK','FOREGROUND_SERVICE','FOREGROUND_SERVICE_MEDIA_PLAYBACK'))
m = m.replace('<application', perms+'<application', 1)
m = m.replace('android:name=".MainActivity"', 'android:name="com.ryanheise.audioservice.AudioServiceActivity"')
m = re.sub(r'android:label="[^"]*"', 'android:label="نور الإسلام"', m)
m = m.replace('</application>', '''<service android:name="com.ryanheise.audioservice.AudioService" android:foregroundServiceType="mediaPlayback" android:exported="true">
      <intent-filter><action android:name="android.media.browse.MediaBrowserService"/></intent-filter></service>
    <receiver android:name="com.ryanheise.audioservice.MediaButtonReceiver" android:exported="true">
      <intent-filter><action android:name="android.intent.action.MEDIA_BUTTON"/></intent-filter></receiver>
  </application>''')
open(p,'w').write(m)
for f in glob.glob('android/app/build.gradle*'):
    s = open(f).read(); open(f,'w').write(re.sub(r'minSdk(Version)?( *=? *)flutter\.minSdkVersion', r'minSdk\2 28', s))

# ---- v2 ----
from concurrent.futures import ThreadPoolExecutor
clone('AhmedBaset/hadith-json', '/tmp/h')
for n, f in (('ahmed', 'ahmed'), ('riyad', 'riyad_assalihin')):
    d = json.load(open(glob.glob(f'/tmp/h/db/by_book/**/{f}.json', recursive=True)[0], encoding='utf-8'))
    out = [[h['idInBook'], h['arabic'], 'غير مصنف', 'لا يوجد حكم في المصدر'] for h in d['hadiths'] if h.get('arabic')]
    print(n, len(out)); dump(f'h_{n}.json', out)

E = 'https://hadeethenc.com/api/v1/'
def api(path):
    for i in range(3):
        try:
            return json.loads(urllib.request.urlopen(urllib.request.Request(E+path, headers={'User-Agent': 'Mozilla/5.0'}), timeout=60).read())
        except Exception as e: err = e
    raise err
ids = set()
for c in api('categories/roots/?language=ar'):
    p = last = 1
    while p <= last:
        r = api(f"hadeeths/list/?language=ar&category_id={c['id']}&page={p}&per_page=500")
        ids |= {x['id'] for x in r['data']}
        last = int(r['meta']['last_page']); p += 1
def one(i):
    h = api(f'hadeeths/one/?language=ar&id={i}')
    words = '\n'.join(f"{w['word']}: {w['meaning']}" for w in h.get('words_meanings') or [])
    return [h['hadeeth'], h.get('attribution') or '', h.get('grade') or '', h.get('explanation') or '', words,
            '\n'.join('• '+x for x in h.get('hints') or []), h.get('reference') or '']
with ThreadPoolExecutor(8) as ex: dump('sharh.json', list(ex.map(one, ids)))

clone('zonetecde/mushaf-layout', '/tmp/m')
basmala = re.sub(r'\s+\S+$', '', json.load(open('assets/hafs.json', encoding='utf-8'))[0][5])
pages = []
for n in range(1, 605):
    lines = []
    for l in json.load(open(f'/tmp/m/mushaf/page-{n:03}.json', encoding='utf-8'))['lines']:
        if l.get('words'):
            segs = []
            for w in l['words']:
                k = ':'.join(w['location'].split(':')[:2])
                if segs and segs[-1][0] == k: segs[-1][1] += ' ' + w['word']
                else: segs.append([k, w['word']])
            lines.append(segs)
        else:
            lines.append(basmala if 'basm' in l['type'] else l.get('text', ''))
    pages.append(lines)
dump('lines.json', pages)

refs = json.loads(get('https://api.alquran.cloud/v1/meta'))['data']['hizbQuarters']['references']
assert len(refs) == 240
dump('quarters.json', [[r['surah'], r['ayah']] for r in refs])
