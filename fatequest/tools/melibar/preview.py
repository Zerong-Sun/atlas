"""Run the real game in a separate Godot user directory, without editing the project."""
from pathlib import Path
import subprocess, tempfile

project = Path(__file__).resolve().parents[2]
with tempfile.TemporaryDirectory(prefix='melibar-preview-') as folder:
    root = Path(folder)
    for name in ['.godot','assets','content','core','game','scripts','tools','worldmap','default_bus_layout.tres']:
        (root/name).symlink_to(project/name)
    config = (project/'project.godot').read_text().splitlines()
    config = ['config/name="FateQuest-Melibar-Preview"' if line.startswith('config/name=') else line for line in config]
    (root/'project.godot').write_text('\n'.join(config)+'\n')
    raise SystemExit(subprocess.call(['/Applications/Godot.app/Contents/MacOS/Godot','--path',folder,'--script','tools/melibar/preview.gd']))
