import html
import json
import math
import re
import sys
from pathlib import Path

source = Path(sys.argv[1])
target = Path(sys.argv[2])
LAT, LON = 48.0141, 37.7999
KY = 111320.0
KX = KY * math.cos(math.radians(48.0))
CAMPUS = {108887643: '1', 108887597: '2', 108887620: '4', 108887611: '5', 240089836: '8', 108887668: '9', 114853918: '11'}
EXTRA = {108887664: 'Легкоатлетический манеж', 114853907: 'Манеж', 114853914: 'Общежитие 2'}
WIDTH = {'primary': 15, 'primary_link': 8, 'secondary': 12, 'tertiary': 10, 'residential': 7, 'unclassified': 6, 'service': 4, 'footway': 2, 'steps': 2, 'cycleway': 2}


def line(points):
    out, px, py = [], 0, 0
    for p in points:
        x = round((p['lon'] - LON) * KX * 2)
        y = round((LAT - p['lat']) * KY * 2)
        if out and x == px and y == py:
            continue
        out.append(f'{x - px},{y - py}')
        px, py = x, y
    return ' '.join(out)


def rows(name):
    text = (source / 'dn' / name).read_text(encoding='utf-8')
    for row in re.findall(r'<tr.*?</tr>', text, re.S | re.I):
        yield [re.sub(r'\s+', ' ', html.unescape(re.sub(r'<[^>]+>', ' ', c))).strip() for c in re.findall(r'<t[dh][^>]*>(.*?)</t[dh]>', row, re.S | re.I)]


green, blocks, roads, names = [], [], [], {}
campus, extra, heights, floors = {}, [], [], {}
seen = set()
for file in ('osm/a.json', 'dn/mid.json'):
    for e in json.loads((source / file).read_text(encoding='utf-8'))['elements']:
        if e['id'] in seen:
            continue
        seen.add(e['id'])
        t = e['tags']
        levels = int(re.match(r'\d+', t.get('building:levels', '0'))[0])
        g = e.get('geometry') or next(m['geometry'] for m in e['members'] if m['role'] == 'outer')
        if e['id'] in CAMPUS:
            campus[CAMPUS[e['id']]] = line(g)
            floors[CAMPUS[e['id']]] = levels
        elif e['id'] in EXTRA:
            extra.append((EXTRA[e['id']], levels, line(g)))
        elif 'building' in t:
            blocks.append(line(g))
            heights.append(levels)
        elif t.get('highway') in WIDTH:
            roads.append((WIDTH[t['highway']], line(g)))
            name = t.get('name:ru') or t.get('name')
            if name and WIDTH[t['highway']] >= 7:
                names.setdefault(re.sub(r'^(.*) (улица|проспект|бульвар|переулок)$', r'\2 \1', name), []).append(g)
        elif t.get('leisure') in ('park', 'garden', 'pitch', 'common') or t.get('landuse') == 'grass':
            green.append(line(g))

labels = []
for name, ways in names.items():
    spans = []
    for g in ways:
        for a, b in zip(g, g[1:]):
            ax, ay = (a['lon'] - LON) * KX, (LAT - a['lat']) * KY
            bx, by = (b['lon'] - LON) * KX, (LAT - b['lat']) * KY
            size = math.hypot(bx - ax, by - ay)
            if size > 45:
                spans.append((size, (ax + bx) / 2, (ay + by) / 2, math.degrees(math.atan2(by - ay, bx - ax))))
    taken = []
    for size, x, y, angle in sorted(spans, reverse=True):
        if all(math.hypot(x - q[0], y - q[1]) > 220 for q in taken):
            taken.append((x, y))
            turn = angle + 180 if angle < -90 else angle - 180 if angle > 90 else angle
            labels.append((name, round(x), round(y), round(turn)))

RENAME = [
    (r'^Учебная (компьютерная )?аудитор\w+.*компьютерный класс.*', 'Компьютерный класс'),
    (r'^Учебная компьютерная аудитор\w+.*', 'Компьютерный класс'),
    (r'^(Компьютерный класс|Дисплейный класс)( курсового проектирования| дипломного проектирования.*)?,?$', 'Компьютерный класс'),
    (r'^Учебная лаборатория \(компьютерный класс\)$', 'Компьютерный класс'),
    (r'^(Учебная )?аудитор\w+( НИЧ)?$', 'Аудитория'),
    (r'^Учебная аудитория \(лаборатория\)$', 'Лаборатория'),
    (r'^Лекционная аудитория$', 'Лекционная аудитория'),
    (r'^(Учебная лаборатория|Лаборатория (НИЧ|УНИ|\(оборудование\)|учебная \(оборудования\)|НИЧ, аспирантская))$', 'Лаборатория'),
    (r'^Помещение (УНИ|ЛАК)$', 'Лаборатория'),
    (r'^Пункт проката.*', 'Пункт проката'),
    (r'^Учебно-методический кабинет.*', 'Учебно-методический кабинет'),
    (r'^Помещение учебного телецентра.*', 'Учебный телецентр'),
    (r'^Стендовая.*', 'Стендовая'),
    (r'^Лаборатория опробования.*', 'Лаборатория опробования'),
    (r'^Лаборатория магнитных.*', 'Лаборатория магнитных и электрических методов обогащения'),
    (r'^Лаборатория металорежущих', 'Лаборатория металлорежущих'),
    (r'^Лаборатория инжинирингового центра.*', 'Лаборатория инжинирингового центра'),
    (r'^Лаборатория компьютерной техники, УНИ$', 'Лаборатория компьютерной техники'),
    (r'^Кабинет дипломного проектирования, НИЧ$', 'Кабинет дипломного проектирования'),
    (r'^(Кабинет|Класс|Аудитория)( НИРС,)?( курсового и)? дипломного проектирования$', 'Кабинет дипломного проектирования'),
    (r'^Кабинет отдела технического обслуживания.*', 'Обслуживание компьютеров, ЦИКТ'),
    (r'^Учебно-научная лаборатория', 'Лаборатория'),
    (r'^Учебная лаборатория ', 'Лаборатория '),
    (r'^Научно-исследовательская лаборатория по изучению.*', 'Лаборатория водорода в металлах'),
    (r'^Лаборатория тензометрических.*', 'Лаборатория тензометрии'),
    (r'^Отраслевая лаборатория по коррозии.*', 'Лаборатория коррозии металлоконструкций'),
    (r'^Лаборатория по электробезопасности.*', 'Лаборатория электробезопасности'),
    (r'^Специализированная лаборатория средств', 'Лаборатория средств'),
]
rooms = {}
for cells in rows('objects.html'):
    for i, cell in enumerate(cells):
        m = re.match(r'^(.*?)\s*\((\d{1,2}\.\d{3}[а-я]*)\)\s*$', cell)
        if not m:
            continue
        name = re.sub(r'\s*(,?\s*используем\w+|для (проведения|занятий|самостоятельной|выполнения|прохождения|исследования|хранения)).*$', '', m[1], flags=re.I).strip(' ,')
        for pattern, value in RENAME:
            name = re.sub(pattern, value, name)
        if name.startswith('Аудитория'):
            name = 'Аудитория'
        rooms[m[2]] = name[:1].upper() + name[1:]
        break
kinds = {}
for room, name in rooms.items():
    kinds.setdefault(name, []).append(room)

offices, head = [], ''
for cells in rows('struct.html'):
    if len(cells) < 5:
        continue
    place = next((c for c in cells[2:6] if re.search(r'(корпус|каб|аудитория|ауд)', c) and re.search(r'\d', c)), None)
    if not place:
        continue
    found = re.findall(r'(?<![\d.])(\d{1,2})\s?[.,]\s?(\d{3})(-?\s?[а-я]{0,2})(?![\d])', place)
    codes = list(dict.fromkeys(f'{a}.{b}{re.sub("[- ]", "", c)}' for a, b, c in found))
    name = cells[0].strip()
    if name.startswith(('I Отдел', 'II Отдел')) or name == 'Ректорат' or not codes:
        continue
    chair = any(re.search(r'зав\.\s?кафедр', c) for c in cells)
    name = name.replace('"Донецкий политехник"', '«Донецкий политехник»')
    name = re.sub(r'\s+(им\.?|имени)\s?.*$', '', name)
    offices.append(('к' if chair else 'д' if re.match(r'(Факультет|Горный факультет|Инженерно-экономический|Многофункциональный|Институт)', name) else 'с', name, codes))


def text(value):
    return "'" + value.replace("'", '’') + "'"


out = ['const mapCampus = <String, String>{', *[f'  {text(k)}: {text(campus[k])},' for k in sorted(campus, key=int)], '};', '',
       'const mapFloors = <String, int>{', *[f'  {text(k)}: {floors[k]},' for k in sorted(floors, key=int) if floors[k]], '};', '',
       'const mapExtra = <(String, int, String)>[', *[f'  ({text(a)}, {n}, {text(b)}),' for a, n, b in extra], '];', '',
       f'const mapBlocks = {text(";".join(blocks))};', '', f'const mapHeights = {text(" ".join(map(str, heights)))};', '', f'const mapGreen = {text(";".join(green))};', '',
       'const mapRoads = <(int, String)>[', *[f'  ({w}, {text(";".join(l for v, l in roads if v == w))}),' for w in sorted({w for w, _ in roads})], '];', '',
       'const mapStreets = <(String, int, int, int)>[', *[f'  ({text(n)}, {x}, {y}, {a}),' for n, x, y, a in labels], '];', '']
(target / 'campus_map_data.dart').write_text('\n'.join(out), encoding='utf-8', newline='\n')
out = ['const roomKinds = <String, String>{', *[f'  {text(k)}: {text(" ".join(v))},' for k, v in kinds.items()], '};', '',
       'const campusOffices = <(String, String, String)>[', *[f'  ({text(a)}, {text(b)}, {text(" ".join(c))}),' for a, b, c in offices], '];', '']
(target / 'campus_rooms_data.dart').write_text('\n'.join(out), encoding='utf-8', newline='\n')
print(len(rooms), len(kinds), len(offices), len(blocks), len(green), len(roads), labels)
