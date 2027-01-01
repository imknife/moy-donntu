import datetime
import html
import json
import pathlib
import re
import sys

KINDS = {'': 'study', 'Э': 'exams', 'К': 'break', 'У': 'practice', 'П': 'practice', 'Д': 'diploma', 'Г': 'diploma'}


def grid(text, monday):
    text = text[text.find('Календарный вид (на'):]
    days = {}
    for shift, name in enumerate(['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб']):
        row = re.search(r'<tr[^>]*>\s*<td[^>]*>\s*(?:<[^>]+>)*\s*' + name + r'\s*(?:</[^>]+>)*\s*</td>(.*?)</tr>', text, re.S)
        for week, cell in enumerate(re.findall(r'<td[^>]*>(.*?)</td>', row[1], re.S)):
            days[monday + datetime.timedelta(week * 7 + shift)] = html.unescape(re.sub('<[^>]+>', '', cell)).strip()
    return days


def spans(days):
    out = []
    for day in sorted(days):
        code = days[day]
        if code == '*':
            continue
        kind = KINDS[code]
        if out and out[-1]['kind'] == kind:
            out[-1]['to'] = day.isoformat()
        else:
            out.append({'kind': kind, 'from': day.isoformat(), 'to': day.isoformat()})
    return out


if __name__ == '__main__':
    start = datetime.date.fromisoformat(sys.argv[1])
    for name in sys.argv[2:]:
        print(name, json.dumps(spans(grid(pathlib.Path(name).read_text(encoding='cp1251', errors='replace'), start)), ensure_ascii=False))
