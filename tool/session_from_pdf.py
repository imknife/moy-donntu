import json
import pathlib
import re
import sys

import pymupdf

KINDS = {'конс': 'consultation', 'экз': 'exam'}
GROUP = re.compile(r'гр\.\s*([А-Яа-я]+-\d{2}[а-я]?)')


def clean(value):
    return re.sub(r'\s+', ' ', value or '').strip()


def items_of(page):
    out = [(t.bbox[1], 'table', t.extract()) for t in page.find_tables().tables]
    for block in page.get_text('dict')['blocks']:
        for line in block.get('lines', []):
            text = clean(''.join(s['text'] for s in line['spans']))
            found = GROUP.search(text)
            if found:
                out.append((line['bbox'][1], 'group', found.group(1)))
    return sorted(out, key=lambda x: x[0])


def rows_by_group(document):
    groups, current = {}, None
    for page in document:
        for _, kind, value in items_of(page):
            if kind == 'group':
                current = groups.setdefault(value, [])
                continue
            for row in value:
                cells = [clean(c) for c in row]
                if cells[1] in KINDS:
                    current.append(cells)
    return groups


def time_of(value):
    return value.replace('.', ':')


def date_of(value, year):
    day, month = value.split('.')
    return f'{year}-{month}-{day}'


def events(rows, year):
    out = []
    for i in range(0, len(rows), 2):
        first, second = rows[i], rows[i + 1]
        if (first[1], second[1]) != ('конс', 'экз'):
            sys.exit(f'нарушен порядок строк: {first} {second}')
        subject = clean(f'{first[5]} {second[5]}').rstrip('*')
        teacher = clean(f'{first[6]} {second[6]}')
        if teacher and not teacher.endswith('.'):
            teacher += '.'
        for row in (first, second):
            start, end = row[3].split('-')
            out.append({
                'date': date_of(row[2], year),
                'start': time_of(start),
                'end': time_of(end),
                'kind': KINDS[row[1]],
                'subject': subject,
                'rooms': [row[4]],
                'teachers': [teacher],
            })
    return out


def apply_changes(groups, changes):
    for change in changes:
        found = [r for r in groups[change['group']] if all(r[k] == change[k] for k in ('date', 'kind', 'subject'))]
        if len(found) != 1:
            sys.exit(f'правка не нашла занятие: {change}')
        found[0].update(change['set'])


def main(pdf, credits, changes, seed, target):
    groups = {code: events(rows, 2027) for code, rows in rows_by_group(pymupdf.open(pdf)).items()}
    for code, rows in json.load(open(credits, encoding='utf-8')).items():
        groups[code] = rows + groups.get(code, [])
    apply_changes(groups, json.load(open(changes, encoding='utf-8')))
    known = {g['code'] for g in json.load(open(seed, encoding='utf-8'))['entries']['public:/groups']['groups'] if g['hasSchedule']}
    if set(groups) != known:
        sys.exit(f'лишние {sorted(set(groups) - known)}, нет {sorted(known - set(groups))}')
    data = {'from': '2027-01-11', 'to': '2027-01-30', 'groups': {k: groups[k] for k in sorted(groups)}}
    before = pathlib.Path(target)
    if before.exists():
        data['calendars'] = json.loads(before.read_text(encoding='utf-8')).get('calendars', [])
    with open(target, 'w', encoding='utf-8', newline='\n') as f:
        json.dump(data, f, ensure_ascii=False, separators=(',', ':'))
    exams = sum(1 for rows in groups.values() for r in rows if r['kind'] == 'exam')
    print(len(groups), 'групп,', exams, 'экзаменов')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main(*sys.argv[1:6])
