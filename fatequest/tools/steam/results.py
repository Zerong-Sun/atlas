"""Read volunteer feedback saved as JSON. No network or personally identifying output."""
import json,statistics,sys,re
from pathlib import Path
from collections import Counter
def summarize(folder):
    reports={}
    for path in sorted(folder.glob('*.json')):
        row=json.loads(path.read_text(encoding='utf-8-sig'))
        assert row['build']=='PT1' and re.fullmatch('[a-zA-Z0-9]{4,12}',row['code']),path
        key=(row['code'].lower(),row['session'])
        if key in reports:
            raise ValueError(f'Duplicate tester/session: {path}')
        assert 0<=int(row['minutes'])<=1440,path
        reports[key]=row
    players={code for code,_ in reports}
    initial=[row for (code,day),row in reports.items() if day=='第一次']
    print('试玩代号数',len(players),'记录数',len(reports),'首轮记录数',len(initial))
    if not initial:
        print('暂无首轮结果，不能判断通过。')
        return
    print('首轮分钟中位数',statistics.median(int(r['minutes']) for r in initial))
    for name in ['second','cost','resume']:
        print(name,dict(Counter(row[name] for row in initial)))
    print('返场代号数',sum((code,'第一次') in reports and (code,'第二次') in reports for code in players))
    print('首轮独立到达',sum(r['second']=='独立到达' for r in initial),'/',len(initial))
if __name__=='__main__':
    folder=Path(sys.argv[1])
    if not folder.is_dir():raise SystemExit('Provide a folder of exported feedback')
    summarize(folder)
