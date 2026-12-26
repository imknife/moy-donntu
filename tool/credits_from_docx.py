import json
import re
import sys

import docx
from docx.table import Table
from docx.text.paragraph import Paragraph

GROUP = re.compile(r'гр\.\s*([А-Яа-я]+-\d{2}[а-я]?)')
SHARED = re.compile(r'\s*\((?=[^()]*\d{2})[^()]*\)\s*$')
TIME = re.compile(r'(\d{1,2})\.(\d{2})[-.](\d{1,2})\.(\d{2})')
ROOM = re.compile(r'\d{1,2}\.(?:\d{3}[а-я]?|БАЗ)')
TEACHER = re.compile(r'[А-ЯЁ][а-яё]+(?:-[А-ЯЁ][а-яё]+)?\s[А-ЯЁ]\.[А-ЯЁ]\.')


def clean(value):
    return re.sub(r'\s+', ' ', value).strip()


def whole(pattern, text, row):
    found = pattern.findall(text)
    if not found or re.sub(r'[\s,]', '', ''.join(found)) != re.sub(r'[\s,]', '', text):
        sys.exit(f'не разобрано: {text} в строке {row}')
    return found


def event(row, year):
    date, time, rooms, subject, teachers = row
    day, month = date.split('.')
    parsed = TIME.fullmatch(time)
    if not parsed:
        sys.exit(f'не разобрано время: {row}')
    start_hour, start_minute, end_hour, end_minute = parsed.groups()
    return {
        'date': f'{year}-{month}-{day}',
        'start': f'{int(start_hour):02}:{start_minute}',
        'end': f'{int(end_hour):02}:{end_minute}',
        'kind': 'credit',
        'subject': SHARED.sub('', subject),
        'rooms': whole(ROOM, rooms, row),
        'teachers': whole(TEACHER, teachers, row),
    }


def groups_of(document, year):
    groups, current = {}, None
    for element in document.element.body.iterchildren():
        if element.tag.endswith('}p'):
            found = GROUP.search(Paragraph(element, document).text)
            if found:
                current = found.group(1)
        elif element.tag.endswith('}tbl'):
            if current is None or current in groups:
                sys.exit(f'таблица без своей группы после {current}')
            rows = [[clean(c.text) for c in r.cells] for r in Table(element, document).rows]
            groups[current] = sorted((event(r, year) for r in rows[1:]), key=lambda e: (e['date'], e['start']))
    return groups


def main(source, target):
    groups = groups_of(docx.Document(source), 2026)
    lines = [f'  {json.dumps(code, ensure_ascii=False)}: [\n' + ',\n'.join('    ' + json.dumps(e, ensure_ascii=False) for e in events) + '\n  ]' for code, events in groups.items()]
    with open(target, 'w', encoding='utf-8', newline='\n') as f:
        f.write('{\n' + ',\n'.join(lines) + '\n}\n')
    print(len(groups), 'групп,', sum(map(len, groups.values())), 'зачётов')


if __name__ == '__main__':
    sys.stdout.reconfigure(encoding='utf-8')
    main(*sys.argv[1:3])
