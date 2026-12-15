"""App Store Connect 등록정보를 store/appstore/ 파일로 관리한다. (원더 PC 공통 도구, 원본: ~/.claude/skills/appstore-connect/appstore.py)

  python tools/appstore.py check              # 글자 수·주소·스크린샷 크기 검사 (키 없이, 아무 데서나)
  python tools/appstore.py pull               # App Store Connect 의 지금 값을 파일로 받기
  python tools/appstore.py push               # 파일 내용을 App Store Connect 에 올리기 (글자 + 스크린샷)
  python tools/appstore.py push --no-screenshots
  python tools/appstore.py push --attach-build   # 이 버전의 처리 끝난 최신 빌드를 붙이기
  python tools/appstore.py push --attach-build --submit   # 붙이고 심사 제출까지 (되돌리려면 ASC 에서 제출 취소)
  --root <프로젝트 폴더>  (기본: 이 파일의 위 폴더) · --version 1.2.3 (버전 직접 지정)

앱 설정은 store/appstore/app.json: {"bundle_id": "...", "locales": {"ko": "ko"}}
버전은 --version, app.json 의 "version", pubspec.yaml 의 version(+ 앞), Godot export_presets.cfg 의 short_version 순으로 찾는다.

키(App Store Connect API, 권한 App Manager 이상)는 환경 변수로 받는다. 저장소에 키를 두지 않는다.
  APP_STORE_CONNECT_ISSUER_ID, APP_STORE_CONNECT_KEY_IDENTIFIER,
  APP_STORE_CONNECT_PRIVATE_KEY (p8 내용) 또는 APP_STORE_CONNECT_PRIVATE_KEY_PATH (p8 파일 경로)
PC 에서는 %USERPROFILE%/keystores/appstore/asc.env (KEY=VALUE 줄)가 있으면 그것을 읽는다.
필요 패키지: pip install pyjwt cryptography requests pillow
"""
import argparse
import hashlib
import json
import os
import re
import sys
import time
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
STORE = ROOT / 'store' / 'appstore'
BUNDLE_ID = None
VERSION = None
API = 'https://api.appstoreconnect.apple.com/v1'
LOCALE_DIRS = {'ko': 'ko'}  # 폴더 이름 → ASC locale


def configure(root, version):
    global ROOT, STORE, BUNDLE_ID, VERSION, LOCALE_DIRS
    if root:
        ROOT = Path(root).resolve()
        STORE = ROOT / 'store' / 'appstore'
    cfg = json.loads((STORE / 'app.json').read_text(encoding='utf-8')) if (STORE / 'app.json').exists() else {}
    BUNDLE_ID = cfg.get('bundle_id')
    LOCALE_DIRS = cfg.get('locales') or LOCALE_DIRS
    VERSION = version or cfg.get('version')
    if not BUNDLE_ID:
        sys.exit(f'{STORE / "app.json"} 에 bundle_id 가 없다')

# 앱 정보(appInfoLocalizations) 칸과 버전(appStoreVersionLocalizations) 칸
INFO_FIELDS = {'name': 'name', 'subtitle': 'subtitle', 'privacy_url': 'privacyPolicyUrl'}
VERSION_FIELDS = {
    'description': 'description', 'keywords': 'keywords', 'promotional_text': 'promotionalText',
    'support_url': 'supportUrl', 'marketing_url': 'marketingUrl', 'release_notes': 'whatsNew',
}
LIMITS = {'name': 30, 'subtitle': 30, 'keywords': 100, 'promotional_text': 170,
          'description': 4000, 'release_notes': 4000}
REVIEW_FIELDS = {'first_name': 'contactFirstName', 'last_name': 'contactLastName',
                 'phone_number': 'contactPhone', 'email_address': 'contactEmail',
                 'notes': 'notes', 'demo_user': 'demoAccountName', 'demo_password': 'demoAccountPassword'}
SHOT_TYPES = {'iphone67': ('APP_IPHONE_67', {(1290, 2796), (1320, 2868)}),
              'ipad129': ('APP_IPAD_PRO_3GEN_129', {(2048, 2732), (2064, 2752)})}
# 가로 전용 앱(게임)은 가로 크기(가로·세로를 바꾼 것)도 받는다
for _k, (_d, _s) in SHOT_TYPES.items():
    _s |= {(h, w) for (w, h) in _s}


# ---------- 파일 ----------

def read(p):
    p = Path(p)
    return p.read_text(encoding='utf-8').strip() if p.exists() else None


def write(p, text):
    p = Path(p)
    p.parent.mkdir(parents=True, exist_ok=True)
    p.write_text((text or '').strip() + '\n' if text else '', encoding='utf-8')


def app_version():
    if VERSION:
        return VERSION
    pub = ROOT / 'pubspec.yaml'
    if pub.exists():
        m = re.search(r'^version:\s*([0-9.]+)', pub.read_text(encoding='utf-8'), re.M)
        if m:
            return m.group(1)
    for cfg in (ROOT / 'export_presets.cfg', ROOT / 'godot' / 'export_presets.cfg'):
        if cfg.exists():
            m = re.search(r'application/short_version="([0-9.]+)"', cfg.read_text(encoding='utf-8'))
            if m:
                return m.group(1)
    sys.exit('버전을 못 찾았다. --version 1.0.0 으로 준다.')


# ---------- 검사 ----------

def check():
    from PIL import Image
    errs, warns = [], []
    for d in LOCALE_DIRS:
        md = STORE / 'metadata' / d
        for key, lim in LIMITS.items():
            v = read(md / f'{key}.txt')
            if v and len(v) > lim:
                errs.append(f'{d}/{key}: {len(v)}자 (최대 {lim})')
        for key in ('name', 'description', 'keywords', 'support_url', 'privacy_url'):
            if not read(md / f'{key}.txt'):
                errs.append(f'{d}/{key}: 비어 있음')
        kw = read(md / 'keywords.txt') or ''
        if ', ' in kw:
            warns.append(f'{d}/keywords: 쉼표 뒤 공백도 글자 수에 들어간다')
        for key in ('support_url', 'marketing_url', 'privacy_url'):
            v = read(md / f'{key}.txt')
            if v and not v.startswith('https://'):
                errs.append(f'{d}/{key}: https 주소가 아님')
        for folder, (_, sizes) in SHOT_TYPES.items():
            shots = sorted((STORE / 'screenshots' / d / folder).glob('*.png'))
            if not shots:
                errs.append(f'스크린샷 {d}/{folder}: 없음')
            if len(shots) > 10:
                errs.append(f'스크린샷 {d}/{folder}: {len(shots)}장 (최대 10)')
            for s in shots:
                with Image.open(s) as im:
                    if im.size not in sizes:
                        errs.append(f'스크린샷 {s.name}: {im.size} (허용 {sorted(sizes)})')
                    if im.mode == 'RGBA':
                        warns.append(f'스크린샷 {s.name}: 투명 채널이 있다(거절될 수 있음)')
    rv = STORE / 'review_information'
    for key in ('first_name', 'last_name', 'phone_number', 'email_address'):
        if not read(rv / f'{key}.txt'):
            warns.append(f'심사 연락처 {key}: 비어 있음 (심사 제출 전에 채워야 함)')
    for w in warns:
        print('주의:', w)
    for e in errs:
        print('오류:', e)
    print(f'검사 끝: 오류 {len(errs)}, 주의 {len(warns)} (버전 {app_version()})')
    return not errs


# ---------- API ----------

def load_env_file():
    f = Path(os.path.expanduser('~')) / 'keystores' / 'appstore' / 'asc.env'
    if f.exists():
        for line in f.read_text(encoding='utf-8').splitlines():
            if '=' in line and not line.lstrip().startswith('#'):
                k, v = line.split('=', 1)
                os.environ.setdefault(k.strip(), v.strip())


class ASC:
    def __init__(self):
        import requests
        load_env_file()
        self.http = requests.Session()
        self.iss = os.environ.get('APP_STORE_CONNECT_ISSUER_ID')
        self.kid = os.environ.get('APP_STORE_CONNECT_KEY_IDENTIFIER')
        key = os.environ.get('APP_STORE_CONNECT_PRIVATE_KEY')
        path = os.environ.get('APP_STORE_CONNECT_PRIVATE_KEY_PATH')
        if not key and path:
            key = Path(path).read_text()
        if not (self.iss and self.kid and key):
            sys.exit('API 키 환경 변수가 없다 (APP_STORE_CONNECT_ISSUER_ID / _KEY_IDENTIFIER / _PRIVATE_KEY)')
        self.key = key.replace('\\n', '\n')
        self.tok, self.exp = None, 0

    def token(self):
        import jwt
        if time.time() > self.exp - 60:
            self.exp = int(time.time()) + 15 * 60
            self.tok = jwt.encode({'iss': self.iss, 'exp': self.exp, 'aud': 'appstoreconnect-v1'},
                                  self.key, algorithm='ES256', headers={'kid': self.kid, 'typ': 'JWT'})
        return self.tok

    def req(self, method, path, body=None, params=None, ok404=False):
        url = path if path.startswith('http') else API + path
        r = self.http.request(method, url, json=body, params=params,
                              headers={'Authorization': 'Bearer ' + self.token()})
        if ok404 and r.status_code == 404:
            return None
        if r.status_code >= 400:
            try:
                msg = '; '.join(f"{e.get('title')}: {e.get('detail')}" for e in r.json().get('errors', []))
            except ValueError:
                msg = r.text[:500]
            raise RuntimeError(f'{method} {path} → {r.status_code} {msg}')
        return r.json() if r.content else None

    def get(self, path, **params):
        return self.req('GET', path, params=params or None)

    def patch(self, type_, id_, attrs=None, rels=None):
        data = {'type': type_, 'id': id_}
        if attrs:
            data['attributes'] = attrs
        if rels:
            data['relationships'] = rels
        return self.req('PATCH', f'/{type_}/{id_}', {'data': data})

    def create(self, type_, attrs, rels):
        return self.req('POST', f'/{type_}', {'data': {'type': type_, 'attributes': attrs, 'relationships': rels}})['data']


def rel(type_, id_):
    return {'data': {'type': type_, 'id': id_}}


def find_app(asc):
    apps = asc.get('/apps', **{'filter[bundleId]': BUNDLE_ID})['data']
    if not apps:
        sys.exit(f'App Store Connect 에 {BUNDLE_ID} 앱이 없다. 먼저 ASC 에서 앱을 만든다(API 로는 못 만든다).')
    return apps[0]


def editable_app_info(asc, app_id):
    infos = asc.get(f'/apps/{app_id}/appInfos')['data']
    done = {'READY_FOR_DISTRIBUTION', 'REPLACED_WITH_NEW_INFO', 'READY_FOR_SALE'}
    for i in infos:
        if (i['attributes'].get('appStoreState') or i['attributes'].get('state')) not in done:
            return i
    return infos[0]


def editable_version(asc, app_id, version, create=True):
    vs = asc.get(f'/apps/{app_id}/appStoreVersions', **{'filter[platform]': 'IOS', 'limit': 20})['data']
    for v in vs:
        if v['attributes']['versionString'] == version:
            return v
    if not create:
        return None
    editable = {'PREPARE_FOR_SUBMISSION', 'DEVELOPER_REJECTED', 'REJECTED', 'METADATA_REJECTED'}
    for v in vs:  # 아직 제출 안 한 다른 버전이 있으면 번호만 바꾼다(ASC 는 편집 중 버전을 하나만 둔다)
        if (v['attributes'].get('appStoreState') or v['attributes'].get('appVersionState')) in editable:
            print(f"편집 중 버전 {v['attributes']['versionString']} → {version} 로 바꿈")
            return asc.patch('appStoreVersions', v['id'], {'versionString': version})['data']
    print(f'새 버전 {version} 만듦')
    return asc.create('appStoreVersions', {'platform': 'IOS', 'versionString': version}, {'app': rel('apps', app_id)})


def locs_by_locale(asc, path):
    return {x['attributes']['locale']: x for x in asc.get(path, limit=50)['data']}


def text_attrs(md, fields, first_version):
    attrs = {}
    for fname, api in fields.items():
        v = read(md / f'{fname}.txt')
        if fname == 'release_notes' and first_version:
            continue  # 첫 출시 버전에는 "새로운 기능"을 넣을 수 없다
        if v is not None and v != '':
            attrs[api] = v
    return attrs


# ---------- push ----------

def push(args):
    if not check():
        sys.exit('검사 오류부터 고친다.')
    asc = ASC()
    version = app_version()
    app = find_app(asc)
    app_id = app['id']
    print(f"앱: {app['attributes']['name']} ({app_id}), 버전 {version}")

    # 1. 앱 정보: 이름·부제·개인정보 주소, 카테고리, 연령 등급
    info = editable_app_info(asc, app_id)
    info_locs = locs_by_locale(asc, f"/appInfos/{info['id']}/appInfoLocalizations")
    for d, locale in LOCALE_DIRS.items():
        attrs = text_attrs(STORE / 'metadata' / d, INFO_FIELDS, False)
        if locale in info_locs:
            asc.patch('appInfoLocalizations', info_locs[locale]['id'], attrs)
        else:
            asc.create('appInfoLocalizations', {'locale': locale, **attrs}, {'appInfo': rel('appInfos', info['id'])})
        print(f'앱 정보 {locale}: {", ".join(attrs)}')
    rels = {}
    for key, relname in (('primary_category', 'primaryCategory'), ('secondary_category', 'secondaryCategory'),
                         ('primary_subcategory_one', 'primarySubcategoryOne'), ('primary_subcategory_two', 'primarySubcategoryTwo')):
        v = read(STORE / 'metadata' / f'{key}.txt')
        if v:
            rels[relname] = rel('appCategories', v)
    if rels:
        asc.patch('appInfos', info['id'], rels=rels)
        print('카테고리:', ', '.join(r['data']['id'] for r in rels.values()))
    age = STORE / 'age_rating.json'
    if age.exists():
        attrs = {k: v for k, v in json.loads(age.read_text(encoding='utf-8')).items() if not k.startswith('_')}
        decl = asc.get(f"/appInfos/{info['id']}/ageRatingDeclaration")['data']
        asc.patch('ageRatingDeclarations', decl['id'], attrs)
        print('연령 등급 설문: 올림')

    # 2. 버전: 설명·키워드·홍보 문구·주소·새로운 기능, 저작권
    ver = editable_version(asc, app_id, version)
    vid = ver['id']
    first = len(asc.get(f'/apps/{app_id}/appStoreVersions', **{'filter[platform]': 'IOS'})['data']) <= 1
    cr = read(STORE / 'metadata' / 'copyright.txt')
    if cr:
        asc.patch('appStoreVersions', vid, {'copyright': cr})
    ver_locs = locs_by_locale(asc, f'/appStoreVersions/{vid}/appStoreVersionLocalizations')
    for d, locale in LOCALE_DIRS.items():
        attrs = text_attrs(STORE / 'metadata' / d, VERSION_FIELDS, first)
        if locale in ver_locs:
            asc.patch('appStoreVersionLocalizations', ver_locs[locale]['id'], attrs)
        else:
            ver_locs[locale] = asc.create('appStoreVersionLocalizations', {'locale': locale, **attrs},
                                          {'appStoreVersion': rel('appStoreVersions', vid)})
        print(f'버전 {version} {locale}: {", ".join(attrs)}')

    # 3. 심사 정보
    rv = STORE / 'review_information'
    attrs = {api: read(rv / f'{f}.txt') for f, api in REVIEW_FIELDS.items() if read(rv / f'{f}.txt')}
    attrs['demoAccountRequired'] = (read(rv / 'demo_required.txt') or 'false').lower() == 'true'
    detail = asc.req('GET', f'/appStoreVersions/{vid}/appStoreReviewDetail', ok404=True)
    if not all(attrs.get(k) for k in ('contactFirstName', 'contactLastName', 'contactPhone')):
        print('심사 정보: 연락처(이름·성·전화 +82...)가 비어 건너뜀')
    elif detail and detail.get('data'):
        asc.patch('appStoreReviewDetails', detail['data']['id'], attrs)
        print('심사 정보: 올림')
    else:
        asc.create('appStoreReviewDetails', attrs, {'appStoreVersion': rel('appStoreVersions', vid)})
        print('심사 정보: 올림')

    # 4. 스크린샷 (폴더 내용으로 통째로 바꾼다)
    if not args.no_screenshots:
        for d, locale in LOCALE_DIRS.items():
            upload_screenshots(asc, ver_locs[locale]['id'], STORE / 'screenshots' / d)

    # 5. 빌드 붙이기·심사 제출 (선택)
    if args.attach_build:
        attach_build(asc, app_id, vid, version)
    if args.submit:
        submit(asc, app_id, vid)
    print('끝.')


def upload_screenshots(asc, loc_id, folder):
    sets = {s['attributes']['screenshotDisplayType']: s
            for s in asc.get(f'/appStoreVersionLocalizations/{loc_id}/appScreenshotSets')['data']}
    for sub, (display, _) in SHOT_TYPES.items():
        files = sorted((folder / sub).glob('*.png'))
        if not files:
            continue
        s = sets.get(display) or asc.create('appScreenshotSets', {'screenshotDisplayType': display},
                                             {'appStoreVersionLocalization': rel('appStoreVersionLocalizations', loc_id)})
        for old in asc.get(f"/appScreenshotSets/{s['id']}/appScreenshots")['data']:
            asc.req('DELETE', f"/appScreenshots/{old['id']}")
        for f in files:
            data = f.read_bytes()
            shot = asc.create('appScreenshots', {'fileName': f.name, 'fileSize': len(data)},
                              {'appScreenshotSet': rel('appScreenshotSets', s['id'])})
            for op in shot['attributes']['uploadOperations']:
                part = data[op['offset']:op['offset'] + op['length']]
                h = {x['name']: x['value'] for x in op.get('requestHeaders', [])}
                r = asc.http.request(op['method'], op['url'], data=part, headers=h)
                r.raise_for_status()
            asc.patch('appScreenshots', shot['id'],
                      {'uploaded': True, 'sourceFileChecksum': hashlib.md5(data).hexdigest()})
        print(f'스크린샷 {display}: {len(files)}장')


def attach_build(asc, app_id, vid, version):
    builds = asc.get('/builds', **{'filter[app]': app_id, 'filter[preReleaseVersion.version]': version,
                                   'filter[processingState]': 'VALID', 'sort': '-uploadedDate', 'limit': 1})['data']
    if not builds:
        sys.exit(f'버전 {version} 의 처리 끝난 빌드가 아직 없다 (업로드 뒤 10~30분 걸림).')
    b = builds[0]
    asc.req('PATCH', f'/appStoreVersions/{vid}/relationships/build', {'data': {'type': 'builds', 'id': b['id']}})
    print(f"빌드 붙임: {version} ({b['attributes']['version']})")


def submit(asc, app_id, vid):
    sub = asc.create('reviewSubmissions', {'platform': 'IOS'}, {'app': rel('apps', app_id)})
    asc.create('reviewSubmissionItems', {}, {'reviewSubmission': rel('reviewSubmissions', sub['id']),
                                             'appStoreVersion': rel('appStoreVersions', vid)})
    asc.patch('reviewSubmissions', sub['id'], {'submitted': True})
    print('심사 제출함.')


# ---------- pull ----------

def pull(args):
    asc = ASC()
    app = find_app(asc)
    info = editable_app_info(asc, app['id'])
    for locale, loc in locs_by_locale(asc, f"/appInfos/{info['id']}/appInfoLocalizations").items():
        d = next((k for k, v in LOCALE_DIRS.items() if v == locale), locale)
        for f, api in INFO_FIELDS.items():
            write(STORE / 'metadata' / d / f'{f}.txt', loc['attributes'].get(api))
    ver = editable_version(asc, app['id'], app_version(), create=False)
    if not ver:
        vs = asc.get(f"/apps/{app['id']}/appStoreVersions", **{'filter[platform]': 'IOS', 'limit': 1})['data']
        ver = vs[0] if vs else None
    if ver:
        for locale, loc in locs_by_locale(asc, f"/appStoreVersions/{ver['id']}/appStoreVersionLocalizations").items():
            d = next((k for k, v in LOCALE_DIRS.items() if v == locale), locale)
            for f, api in VERSION_FIELDS.items():
                write(STORE / 'metadata' / d / f'{f}.txt', loc['attributes'].get(api))
        print(f"버전 {ver['attributes']['versionString']} 글을 받음")
    print('받기 끝. git diff 로 바뀐 곳을 본다.')


def main():
    p = argparse.ArgumentParser()
    p.add_argument('cmd', choices=['check', 'push', 'pull'])
    p.add_argument('--no-screenshots', action='store_true')
    p.add_argument('--attach-build', action='store_true')
    p.add_argument('--submit', action='store_true')
    p.add_argument('--root')
    p.add_argument('--version')
    a = p.parse_args()
    configure(a.root, a.version)
    if hasattr(sys.stdout, 'reconfigure'):
        sys.stdout.reconfigure(encoding='utf-8')
    if a.cmd == 'check':
        sys.exit(0 if check() else 1)
    (push if a.cmd == 'push' else pull)(a)


if __name__ == '__main__':
    main()
