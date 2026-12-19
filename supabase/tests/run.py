"""Runs the pgTAP files without Docker, on a hosted project: python supabase/tests/run.py <project-ref> [file ...]
Needs SUPABASE_ACCESS_TOKEN. Every file ends in an exception that carries the results, so nothing is ever kept."""
import concurrent.futures, glob, json, os, re, sys, urllib.error, urllib.request

ref, files = sys.argv[1], sys.argv[2:] or sorted(glob.glob(os.path.join(os.path.dirname(__file__), 'database', '*.sql')))
TAP = r'^select ((?:throws|lives)_ok|is_empty|isnt_empty|is|isnt|ok|results_eq|results_ne|has_\w+|hasnt_\w+|col_\w+|policies_are|matches|pass|fail)\('


def run(path):
    sql = open(path, encoding='utf-8').read()
    plan = int(re.search(r'^select plan\((\d+)\);', sql, re.M).group(1))
    sql = re.sub(r'^(select plan\(\d+\);)', r'\1\ncreate temp table _tap (n serial, r text); grant all on _tap, _tap_n_seq to public;', sql, flags=re.M)
    sql, asserts = re.subn(TAP, r'insert into _tap (r) select \1(', sql, flags=re.M)
    sql = re.sub(r'^select \* from finish\(\);\s*^rollback;', '''reset role;
do $tap$ begin raise exception 'TAP%', (select json_agg(r order by n) from _tap); end $tap$;''', sql, flags=re.M)
    assert 'TAP%' in sql, path + ': no finish() + rollback at the end'
    req = urllib.request.Request(f'https://api.supabase.com/v1/projects/{ref}/database/query', json.dumps({'query': sql}).encode(),
        {'Authorization': 'Bearer ' + os.environ['SUPABASE_ACCESS_TOKEN'], 'Content-Type': 'application/json', 'User-Agent': 'pgtap-runner'})
    try:
        body = urllib.request.urlopen(req, timeout=120).read().decode()
    except urllib.error.HTTPError as e:
        body = e.read().decode()
    msg = json.loads(body).get('message', body) if body.startswith('{') else body
    m = re.search(r'TAP(\[.*?\])\s*(?:\nCONTEXT|$)', msg, re.S)
    if not m:
        return path, plan, 0, ['did not finish: ' + msg[:600]]
    out = json.loads(m.group(1))
    bad = [r for r in out if not r.startswith('ok')]
    if len(out) != plan:
        bad.append(f'planned {plan}, ran {len(out)}')
    return path, plan, len(out) - len([r for r in out if not r.startswith('ok')]), bad


failed = 0
with concurrent.futures.ThreadPoolExecutor(3) as pool:
    for path, plan, good, bad in pool.map(run, files):
        failed += bool(bad)
        print(('FAIL' if bad else 'ok  '), os.path.basename(path), f'{good}/{plan}', *bad, sep='\n     ' if bad else ' ')
sys.exit(1 if failed else 0)
