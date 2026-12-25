"""Builds assets/chapters/chapters.json from units.json and the .map files.

A .map file says, for each year, which textbook unit each question number
belongs to ("12-2" is Grade 12, Unit 2; "x" has no unit in the new books).
Only numbers live here, never question text.

    python3 -I build.py <folder with the question files and catalog/papers.json>

Stops with an error unless every question of every paper is placed exactly
once in a unit that exists. English and SAT follow no textbook units.

SAME_UNITS: the History books of Grades 9 and 11 cover the same units, as do
those of 10 and 12. Questions are placed in the later book and shown in both.
"""
import collections
import json
import pathlib
import re
import sys

here = pathlib.Path(__file__).resolve().parent
content = pathlib.Path(sys.argv[1])
SAME_UNITS = {'history': {'9': '11', '10': '12'}}
units = json.loads((here / 'units.json').read_text())
catalog = json.loads((content / 'catalog/papers.json').read_text())
catalog = catalog['papers'] if isinstance(catalog, dict) else catalog


def read_map(path):
    years, year = {}, None
    for line in path.read_text().splitlines():
        line = line.strip()
        if re.fullmatch(r'20\d\d', line):
            year = years.setdefault(int(line), {})
            continue
        if not line:
            continue
        code, *numbers = line.split()
        for part in numbers:
            first, _, last = part.partition('-')
            for n in range(int(first), int(last or first) + 1):
                if n in year:
                    sys.exit(f'{path.name} {line}: {n} is placed twice')
                year[n] = code
    return years


problems, papers, totals = [], {}, collections.Counter()
for paper in sorted(catalog, key=lambda p: p['pack_id']):
    slug = paper['subject_slug']
    if slug not in units:
        continue
    file = pathlib.Path(paper['question_file'])
    name, year = file.stem.rsplit('-', 1)
    placed = read_map(here / f'{name}.map').get(int(year), {})
    numbers = [q['number'] for q in json.loads((content / file).read_text())['questions']]
    missing = [n for n in numbers if n not in placed]
    extra = sorted(set(placed) - set(numbers))
    if missing or extra:
        problems.append(f'{file.stem}: not placed {missing}, no such question {extra}')
        continue
    codes = [placed[n] for n in numbers]
    for code in set(codes) - {'x'}:
        grade, unit = code.split('-')
        if not 1 <= int(unit) <= len(units[slug].get(grade, [])):
            problems.append(f'{file.stem}: no unit {code}')
    papers[paper['pack_id']] = ' '.join(codes)
    totals.update((slug, c.split('-')[0]) for c in codes)
if problems:
    sys.exit('\n'.join(problems))
out = here.parents[1] / 'assets/chapters/chapters.json'
out.parent.mkdir(exist_ok=True)
out.write_text(json.dumps({'units': units, 'same_units': SAME_UNITS, 'papers': papers}, ensure_ascii=False, indent=1) + '\n')
for slug in units:
    row = {g: totals[slug, g] for g in ('9', '10', '11', '12', 'x')}
    print(f'{slug:12}', row, sum(row.values()))
print(len(papers), 'papers', sum(totals.values()), 'questions', out.stat().st_size, 'bytes')
