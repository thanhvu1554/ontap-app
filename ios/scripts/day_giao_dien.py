"""Đẩy hình, tiếng, bố cục lên box, app mở lại là thấy, không cần build.
Dùng: python day_giao_dien.py [--thu] [--tu-build N]     (thư mục nguồn: ~/Documents/Ontap/giaodien)"""
import hashlib, json, os, re, subprocess, sys
D = os.path.expanduser('~/Documents/Ontap/giaodien'); BOX = 'mytv'; DICH = 'Ontap/hethong/giaodien'
tep = {}
for t in sorted(os.listdir(D)):
    if t == 'danh_sach.json': continue
    if not re.fullmatch(r'[A-Za-z0-9_]{1,60}\.(png|wav|m4a|json)', t): print('bỏ qua', t); continue
    b = open(f'{D}/{t}', 'rb').read()
    if t.endswith('.json'): json.loads(b)
    tep[t] = hashlib.sha256(b).hexdigest()
o = {'tep': tep}
if '--tu-build' in sys.argv: o['tuBuild'] = int(sys.argv[sys.argv.index('--tu-build') + 1])
with open(f'{D}/danh_sach.json', 'w', encoding='utf-8', newline='\n') as f: json.dump(o, f, indent=1, sort_keys=True)
print(len(tep), 'tệp')
if '--thu' not in sys.argv:
    chay = lambda *a: subprocess.run(a, check=True, cwd=D)
    chay('ssh', BOX, f'mkdir -p {DICH}')
    if tep: chay('scp', '-q', *tep, f'{BOX}:{DICH}/')
    # danh sách lên sau cùng và đổi tên một phát, app không bao giờ thấy bản dở
    chay('scp', '-q', 'danh_sach.json', f'{BOX}:{DICH}/.moi')
    chay('ssh', BOX, f'mv {DICH}/.moi {DICH}/danh_sach.json; curl -s -o /dev/null -w "%{{http_code}}\\n" localhost:8080/giaodien/danh_sach.json')
