import heapq
import json
import math
import sys
from pathlib import Path

source = Path(sys.argv[1])
target = Path(sys.argv[2])
KY = 111320.0
KX = KY * math.cos(math.radians(48.0))
COST = {'footway': 1, 'steps': 1, 'pedestrian': 1, 'cycleway': 1.1, 'service': 1.1, 'residential': 1.4, 'tertiary': 2, 'secondary': 3, 'primary': 3, 'primary_link': 3}
YARD = (47.9926, 47.99574, 37.80205, 37.80453)
CLOSED_NODES = {1526560447, 2053541158, 2056374278, 2122836090, 2773616115}
CLOSED_WAYS = {194845326, 272433624, 238863324, 238863325}
CLOSED_AREAS = [(47.99528, 47.99562, 37.80248, 37.80412), (47.9931, 47.9932, 37.8031, 37.8034)]
DOORS = {
    '1': {'e1': (47.993752, 37.804133), 'e1s': (47.9941087, 37.8043646)},
    '2': {'e2': (47.995204, 37.804038), 'e2s': (47.9950347, 37.8043623)},
    '4': {'e4': (47.9942895, 37.8024867)},
    '5': {'e5w': (47.9932887, 37.8023426), 'e5e': (47.993271, 37.802695)},
    '8': {'e8': (47.99492, 37.802388), 'e8n': (47.9954881, 37.8022252)},
    '9': {'e9': (47.993495, 37.803685), 'e9s': (47.9928957, 37.8033795)},
    '11': {'e11': (48.012483, 37.803548)},
}
PATHS = {
    'e1': [(47.99374, 37.804012), (47.993711, 37.803803), (47.993688, 37.803645), (47.99365, 37.803607), (47.993553, 37.803582)],
    'e4': [(47.994343, 37.80246)],
    'e8': [(47.994835, 37.80244), (47.994778, 37.802552), (47.99476, 37.80258)],
    'e9': [(47.993512, 37.803582)],
}
THROUGH = [('e1', 'e1s'), ('e2', 'e2s'), ('e9', 'e9s')]


def flat(p):
    return p[1] * KX, p[0] * KY


def far(a, b):
    (ax, ay), (bx, by) = flat(a), flat(b)
    return math.hypot(ax - bx, ay - by)


def within(p, box):
    return box[0] <= p[0] <= box[1] and box[2] <= p[1] <= box[3]


shut, ways = [], {}
for name in ('street.json', 'yard11.json', 'yard.json'):
    for e in json.loads((source / name).read_text(encoding='utf-8'))['elements']:
        if e['type'] == 'node' and e['id'] in CLOSED_NODES:
            shut.append((e['lat'], e['lon']))
        elif e['type'] == 'way' and e['tags'].get('highway') in COST:
            ways[e['id']] = e
links = {}


def join(a, b, cost):
    if a == b:
        return
    links.setdefault(a, {})[b] = cost
    links.setdefault(b, {})[a] = cost


for key, e in ways.items():
    if key in CLOSED_WAYS:
        continue
    points = [(p['lat'], p['lon']) for p in e['geometry']]
    for a, b in zip(points, points[1:]):
        if any(far(a, s) < 0.5 or far(b, s) < 0.5 for s in shut):
            continue
        if any(within(a, box) and within(b, box) for box in CLOSED_AREAS):
            continue
        join(a, b, COST[e['tags']['highway']])


def nearest(p, walkable):
    best = None
    for a, near in links.items():
        for b, cost in near.items():
            if cost > walkable:
                continue
            (ax, ay), (bx, by), (px, py) = flat(a), flat(b), flat(p)
            size = (bx - ax) ** 2 + (by - ay) ** 2
            k = max(0, min(1, ((px - ax) * (bx - ax) + (py - ay) * (by - ay)) / size))
            at = (a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k)
            d = far(at, p)
            if best is None or d < best[0]:
                best = (d, a, b, cost, at)
    return best


def tie(p, via):
    line = [p, *via]
    distance, a, b, cost, at = nearest(line[-1], 1.1)
    for end in (a, b):
        if far(at, end) < 1.5:
            at = end
    if at not in (a, b):
        del links[a][b], links[b][a]
        join(a, at, cost)
        join(at, b, cost)
    line.append(at)
    for c, d in zip(line, line[1:]):
        join(c, d, 1)
    return distance


doors = {key: p for group in DOORS.values() for key, p in group.items()}
for key, p in doors.items():
    print(key, round(tie(p, PATHS.get(key, [])), 1))


def route(start, goal):
    cost, back, queue = {start: 0}, {}, [(0, start)]
    while queue:
        spent, at = heapq.heappop(queue)
        if at == goal:
            break
        if spent > cost[at]:
            continue
        for to, weight in links[at].items():
            total = spent + far(at, to) * weight
            if total < cost.get(to, math.inf):
                cost[to], back[to] = total, at
                heapq.heappush(queue, (total, to))
    line = [goal]
    while line[-1] in back:
        line.append(back[line[-1]])
    return line if line[-1] == start else []


used = {}


def keep(line):
    for a, b in zip(line, line[1:]):
        used.setdefault(a, set()).add(b)
        used.setdefault(b, set()).add(a)


for a in doors:
    for b in doors:
        if a < b:
            keep(route(doors[a], doors[b]))

names = {p: key for key, p in doors.items()}
for p in sorted(used, reverse=True):
    if p not in names and len(used[p]) != 2:
        names[p] = f'n{len(names) - len(doors) + 1}'


def straight(line):
    if len(line) < 3:
        return line
    (ax, ay), (bx, by) = flat(line[0]), flat(line[-1])
    size = math.hypot(bx - ax, by - ay) or 1
    gaps = [abs((bx - ax) * (ay - flat(p)[1]) - (ax - flat(p)[0]) * (by - ay)) / size for p in line[1:-1]]
    worst = max(range(len(gaps)), key=gaps.__getitem__)
    if gaps[worst] < 0.35:
        return [line[0], line[-1]]
    return straight(line[:worst + 2])[:-1] + straight(line[worst + 1:])


edges, seen = [], set()
for start in names:
    for step in used.get(start, ()):
        line = [start, step]
        while line[-1] not in names:
            line.append(next(p for p in used[line[-1]] if p != line[-2]))
        mark = frozenset(line)
        if mark in seen:
            continue
        seen.add(mark)
        edges.append((names[start], names[line[-1]], straight(line)[1:-1], False))
edges += [(a, b, [], True) for a, b in THROUGH]


def point(p):
    return f'({round(p[0], 6)}, {round(p[1], 6)})'


out = ['const gates = <(double, double)>[', *[f'  {point(p)},' for p in sorted(set(shut), reverse=True)], '];', '',
       'const entrances = <String, Map<String, (double, double)>>{',
       *[f"  '{k}': {{" + ', '.join(f"'{key}': {point(p)}" for key, p in group.items()) + '},' for k, group in DOORS.items()], '};', '',
       'const junctions = <String, (double, double)>{', *[f"  '{key}': {point(p)}," for p, key in names.items() if key not in doors], '};', '',
       'const edges = <({String a, String b, List<(double, double)> via, bool through})>[',
       *[f"  (a: '{a}', b: '{b}', via: [{', '.join(map(point, via))}], through: {str(through).lower()})," for a, b, via, through in edges], '];', '']
target.write_text('\n'.join(out), encoding='utf-8', newline='\n')
print(len(names), len(edges), sum(len(e[2]) for e in edges))
