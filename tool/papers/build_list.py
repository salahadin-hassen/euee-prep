#!/usr/bin/env python3
"""Writes assets/papers/papers.json, the list of papers the app always shows.

    python3 tool/papers/build_list.py PACK_ZIP_DIR

Reads finished packs (<pack id>.zip). Only ids, counts and sizes go into the
app: never a question. The free papers are the ones in the trial seed.
"""
import json, os, re, sys, zipfile

root = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
seed = open(f'{root}/content-studio/supabase/seed/trial_papers.sql').read()
free = set(re.findall(r"\('([a-z0-9_-]+)',\s*'trial'", seed))
papers = []
for name in sorted(os.listdir(sys.argv[1])):
    path = f'{sys.argv[1]}/{name}'
    pack = json.loads(zipfile.ZipFile(path).read('content-pack.json'))
    papers.append({
        'id': pack['pack_id'],
        'questions': len(pack['questions']),
        'size': os.path.getsize(path),
        **({'free': True} if pack['pack_id'] in free else {}),
    })
assert free <= {p['id'] for p in papers}, 'a free paper has no pack'
with open(f'{root}/assets/papers/papers.json', 'w') as out:
    out.write('{"papers": [\n' + ',\n'.join(json.dumps(p) for p in papers) + '\n]}\n')
print(len(papers), 'papers,', len(free), 'free')
