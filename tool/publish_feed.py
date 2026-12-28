import datetime
import hashlib
import json
import pathlib
import sys

NAMES = ('seed', 'teachers', 'session')
KIND = {'credit': 'Зачёт', 'exam': 'Экзамен', 'consultation': 'Консультация'}


def load(path):
    return json.loads(path.read_text(encoding='utf-8'))


def packages(seed):
    entries = seed['entries']
    return {p['group']['code']: p for k, p in entries.items() if k.endswith('/package')}


def day(value):
    _, month, number = value.split('-')
    return f'{number}.{month}'


def session_notes(old, new):
    notes = {}
    for code, rows in new['groups'].items():
        before = {}
        for r in old['groups'].get(code, []):
            before.setdefault((r['kind'], r['subject']), []).append(r)
        lines = []
        for r in rows:
            queue = before.get((r['kind'], r['subject']), [])
            was = queue.pop(0) if queue else None
            if was == r:
                continue
            head = f"{KIND[r['kind']]}, {r['subject']}"
            if was is None:
                lines.append(f"{head}: добавлен, {day(r['date'])} в {r['start']}")
            elif (was['date'], was['start']) != (r['date'], r['start']):
                lines.append(f"{head}: {day(r['date'])} в {r['start']}")
            elif was['rooms'] != r['rooms']:
                lines.append(f"{head}: аудитория {', '.join(r['rooms'])}")
            else:
                lines.append(f'{head}: изменено')
        lines += [f'{KIND[kind]}, {subject}: убрано' for (kind, subject), left in before.items() if left]
        if lines:
            notes[code] = lines
    return notes


def lesson_notes(old, new):
    left, right = packages(old), packages(new)
    return {code: ['Обновлены пары'] for code, p in right.items() if code not in left or left[code]['contentHash'] != p['contentHash']}


def previous(target):
    index = target / 'index.json'
    if not index.exists():
        return None, None
    data = load(index)
    return data, {n: load(target / data['files'][n]['path']) for n in NAMES}


def next_version(last):
    today = int(datetime.date.today().strftime('%Y%m%d')) * 100 + 1
    return max(today, last + 1)


def main(assets, target):
    assets, target = pathlib.Path(assets), pathlib.Path(target)
    target.mkdir(parents=True, exist_ok=True)
    meta_path = assets / 'seed-meta.json'
    meta = load(meta_path)
    index, old = previous(target)
    raw = {n: (assets / f'{n}.json').read_bytes() for n in NAMES}
    sha = {n: hashlib.sha256(b).hexdigest() for n, b in raw.items()}
    if index and all(index['files'][n]['sha256'] == sha[n] for n in NAMES):
        print('изменений нет, версия', index['version'])
        return
    version = next_version(index['version'] if index else meta.get('feed', 0))
    groups = dict(index['groups']) if index else {}
    if old:
        fresh = {n: json.loads(raw[n]) for n in NAMES}
        notes = session_notes(old['session'], fresh['session'])
        for code, lines in lesson_notes(old['seed'], fresh['seed']).items():
            notes[code] = lines + notes.get(code, [])
        for code, lines in notes.items():
            more = f' и ещё {len(lines) - 1}' if len(lines) > 1 else ''
            groups[code] = {'version': version, 'note': lines[0] + more}
    files = {}
    for n in NAMES:
        path = f'{n}-{sha[n][:8]}.json'
        (target / path).write_bytes(raw[n])
        files[n] = {'path': path, 'sha256': sha[n]}
    data = {'schema': 1, 'version': version, 'files': files, 'groups': groups}
    (target / 'index.json').write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), encoding='utf-8', newline='\n')
    meta['feed'] = version
    meta_path.write_text(json.dumps(meta, separators=(',', ':')), encoding='utf-8', newline='\n')
    print('версия', version, '· групп с изменениями:', sum(1 for g in groups.values() if g['version'] == version))


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main(*sys.argv[1:3])
