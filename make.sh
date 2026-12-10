#!/bin/bash
# 운영 배포용 dist/ROOT.war 를 만든다. 운영 톰캣에는 환경변수가 없으므로 .env 의 접속 정보를 context.xml 에 넣는다.
# → dist/ROOT.war 에는 비밀번호가 들어 있다. git 에 올리지 말고(.gitignore, 공개 저장소), 전달 경로에 주의할 것.
source "$(dirname "$0")/common.sh"
build "$@"
mkdir -p dist
rm -f dist/ROOT.war.tmp
python3 - <<'PY' || { rm -f dist/ROOT.war.tmp; exit 1; }
import zipfile, os
from xml.sax.saxutils import escape
env = {}
for l in open('.env', encoding='utf-8'):
    l = l.rstrip('\n')
    if '=' in l and not l.startswith('#'):
        k, v = l.split('=', 1); env[k] = v
need = ['XMLWS_DB_URL', 'XMLWS_DB_USER', 'XMLWS_DB_PASSWORD']
bad = [k for k in need if not env.get(k) or 'change-me' in env[k]]
if bad: raise SystemExit('ERROR: .env 에 값이 없다: ' + ', '.join(bad))
keys = need + ['XMLWS_ALLOW_NETS']
for k in keys: env.setdefault(k, '')

src, dst, tmp = 'target/xmlws-dev.war', 'dist/ROOT.war', 'dist/ROOT.war.tmp'
with zipfile.ZipFile(src) as zin, zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED) as zout:
    for item in zin.infolist():
        data = zin.read(item.filename)
        if item.filename == 'META-INF/context.xml':
            s = data.decode('utf-8')
            for k in keys:
                s = s.replace('${' + k + '}', escape(env[k], {'"': '&quot;'}))
            if '${XMLWS_' in s: raise SystemExit('ERROR: context.xml 에 치환되지 않은 값이 남았다')
            data = s.encode('utf-8')
        zout.writestr(item, data)
os.replace(tmp, dst)
print('  dist/ROOT.war 생성 (접속 정보 포함)')
PY
echo
echo "  운영에 올릴 파일: $(pwd)/dist/ROOT.war   (운영 webapps\\ROOT.war, 기본 ROOT 폴더는 먼저 지울 것)"
echo "  크기: $(stat -c %s dist/ROOT.war) 바이트"
echo "  (target/xmlws-dev.war 는 개발용이다. 접속 정보가 없어 운영에서는 DB 가 전부 실패한다.)"
