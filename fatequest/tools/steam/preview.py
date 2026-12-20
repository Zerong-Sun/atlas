"""Generate SteamPipe preview-only config locally. Never uploads or logs in."""
import argparse
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('--playtest-app',type=int,required=True)
p.add_argument('--windows-depot',type=int,required=True)
a=p.parse_args()
if min(a.playtest_app,a.windows_depot)<1 or a.playtest_app==a.windows_depot:
    p.error('Two distinct positive Steamworks IDs required')
build=Path(__file__).resolve().parents[2]/'build/steam-test'
depot=build/'windows'
allowed={'FateQuest.exe','FateQuest.pck','feedback.html','START.txt','Godot-Notices.txt','Attribution.txt'}
if {x.name for x in depot.iterdir()} != allowed or any(not (depot/x).is_file() or (depot/x).is_symlink() for x in allowed):
    raise SystemExit('Check Windows build files')
out=build/'preview'
out.mkdir(exist_ok=True)
def path(d):
    value=d.as_posix()
    if any(ch in value for ch in '"\r\n'): raise ValueError(value)
    return value
file=out/'playtest.vdf'
file.write_text(f'''"AppBuild"
{{
    "AppID" "{a.playtest_app}"
    "Desc" "FateQuest Playtest PT1 Windows preview"
    "Preview" "1"
    "ContentRoot" "{path(depot)}"
    "BuildOutput" "{path(out)}"
    "Depots"
    {{
        "{a.windows_depot}"
        {{
            "FileMapping"
            {{
                "LocalPath" "*"
                "DepotPath" "."
                "Recursive" "0"
            }}
        }}
    }}
}}
''')
print(file)
