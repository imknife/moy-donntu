import json
import pathlib
import re
import sys
from concurrent.futures import ProcessPoolExecutor

import pymupdf

SOURCE = 'https://donntu.ru/sveden/education'
CONTROL = {'Эк': 'e', 'За': 'c', 'ЗаО': 'g', 'КП': 'p', 'КР': 'w'}


def clean(cell):
    text = ' '.join((cell or '').replace('\n', ' ').split())
    text = re.sub(r'(?<=[а-яё])- (?=[а-яё])', '-', text)
    return text.replace(' ,', ',').strip()


def number(cell):
    try:
        return float(cell.replace(',', '.'))
    except ValueError:
        return 0


def short(value):
    return int(value) if value == int(value) else value


def semesters(head):
    starts = [(i, int(m[1])) for i, c in enumerate(head[0]) if (m := re.match(r'Семестр (\d+)$', c))]
    total = next((i for i, c in enumerate(head[0]) if c.startswith('Итого за')), len(head[0]))
    out = []
    for k, (start, semester) in enumerate(starts):
        end = starts[k + 1][0] if k + 1 < len(starts) else total
        names = {}
        for j in range(start, end):
            for row in head[1:3]:
                if j < len(row) and row[j]:
                    names.setdefault(row[j], j)
        out.append((semester, names))
    return out


def departments(table):
    out = {}
    for row in table:
        cells = [clean(c) for c in row]
        for code, name in zip(cells, cells[1:]):
            if re.fullmatch(r'\d{4}', code) and re.match(r'[А-ЯЁ][а-яё]+', name) and len(name) > 5:
                name = re.sub(r'\bим\.?\s*(?=[А-Я]\.)', 'им. ', name)
                out[code] = re.sub(r'(?<=[А-Я]\.)(?=[А-Я][а-я])', ' ', name)
    return out


def group_of(index):
    choice = re.match(r'Б1\.[А-Я]\.ДЭ\.(\d+)', index)
    if choice:
        return f'v{int(choice[1])}'
    if index.startswith('ФТД'):
        return 'o'
    if index.startswith('Б2'):
        return 'p'
    return 'd' if index.startswith('Б3') else ''


def parse(path):
    rows, deps = [], {}
    columns, width, name_at, dep_at = None, 0, 0, None
    for page in pymupdf.open(path):
        for found in page.find_tables().tables:
            table = found.extract()
            if not table:
                continue
            deps.update(departments(table))
            table = [[clean(c) for c in row] for row in table]
            if any(re.match(r'Семестр \d', c) for c in table[0]):
                columns = semesters(table)
                width = len(table[0])
                name_at = table[0].index('Наименование')
                dep_at = table[0].index('Каф.') if 'Каф.' in table[0] else None
            elif columns is None or len(table[0]) != width:
                continue
            for row in table:
                index = next((c for c in row[:3] if re.match(r'^(Б\d|ФТД)', c) and re.search(r'\d$|\)$', c)), None)
                if not index:
                    continue
                dep = row[dep_at] if dep_at else ''
                for semester, at in columns:
                    value = lambda key: row[at[key]] if key in at else ''
                    control = value('Контроль')
                    units, hours = number(value('з.е.')), number(value('Всего'))
                    if not (control or units or hours) or (index.startswith('Б2') and not dep):
                        continue
                    marks = ''.join(CONTROL[p] for p in re.sub(r'\(\d\)', '', control).split() if p in CONTROL)
                    rows.append([semester, row[name_at], marks, *[short(number(value(k))) for k in ('Лек', 'Лаб', 'Пр')], short(hours), short(units), dep, group_of(index)])
    unique = list({(r[0], r[1].lower(), r[9]): r for r in rows}.values())
    unique.sort(key=lambda r: r[0])
    return pathlib.Path(path).stem, unique, deps


def main(folder, target, date):
    with ProcessPoolExecutor(6) as pool:
        parsed = sorted(pool.map(parse, sorted(map(str, pathlib.Path(folder).glob('*.pdf')))))
    deps, names, plans = {}, {}, {}
    for _, _, found in parsed:
        deps.update(found)
    for code, rows, _ in parsed:
        plans[code] = [[r[0], names.setdefault(r[1], len(names)), *r[2:]] for r in rows]
    used = {r[8] for rows in plans.values() for r in rows}
    data = {'source': SOURCE, 'date': date, 'departments': {k: v for k, v in sorted(deps.items()) if k in used}, 'subjects': list(names), 'plans': plans}
    pathlib.Path(target).write_text(json.dumps(data, ensure_ascii=False, separators=(',', ':')), encoding='utf-8', newline='\n')
    print('планов', len(plans), 'предметов', len(names), 'кафедр', len(data['departments']), 'без названия', sorted(used - set(data['departments'])))


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main(*sys.argv[1:4])
