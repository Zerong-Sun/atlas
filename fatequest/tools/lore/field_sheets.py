"""Compile paired observation scripts. No changes to story flags or currencies."""
import re
import sys
from pathlib import Path

root = Path(__file__).resolve().parents[2]
data = root / 'docs/campaign/field'
unit = root / 'content/story/field-sheets'
unit.mkdir(exist_ok=True)
notes = {}
entries = {}
for line in (data/'notes.psv').read_text().splitlines():
    name, zh, en = line.split('|')
    assert name not in notes
    notes[name] = (zh,en)
for sheet in sorted(data.glob('*.psv')):
    if sheet.stem == 'notes':
        continue
    for row in sheet.read_text().splitlines():
        name, *values = row.split('|')
        assert len(values)==8 and all(values), row
        local = '.' in name
        suffix = name if local else name[:-1]+'.'+name[-1]
        key = 'compare.'+suffix
        assert key+'.question' not in entries
        title, first, second, end = list(zip(values[:4], values[4:]))
        entries[key+'.question'] = (title[0]+'？',title[1]+'?')
        entries[key+'.0'] = first
        entries[key+'.1'] = second
        entries['ui.field.'+key+'.title'] = title
        entries['ui.field.'+key+'.body'] = end if local else notes.pop(name)
        if not local:
            entries[key+'.echo'] = end
assert not notes and len(entries)==404
for index, lang in enumerate(('zh','en')):
    path = unit / (lang+'.md')
    meta = 'role: source' if lang=='en' else 'source: en\nsource_rev: pending'
    body = '\n\n'.join(f'## {k}\n\n{v[index]}' for k,v in entries.items())+'\n'
    if '--check' in sys.argv:
        assert path.read_text().split('---\n\n',1)[1]==body, path
    else:
        path.write_text(f'---\nunit: field-sheets\nlang: {lang}\n{meta}\n---\n\n'+body)
print(len(entries),'bilingual fields in 68 scenes')
