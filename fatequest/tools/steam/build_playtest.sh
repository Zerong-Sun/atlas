#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/../.."
root="$PWD"
godot="${GODOT_BIN:-/Applications/Godot.app/Contents/MacOS/Godot}"
edition=${FQ_EDITION:-PT1}
case "$edition" in
 PT1) app="FateQuest Playtest"; bundle=com.fatequest.playtest ;;
 P2) app="FateQuest P2"; bundle=com.fatequest.p2 ;;
 *) echo "Unknown playtest edition: $edition" >&2; exit 2 ;;
esac
out="$root/build/steam-test"
if [[ "$edition" == P2 ]]; then
 out="$root/build/steam-p2"
fi
mkdir -p "$out/windows" "$out/mac"
stage=$(mktemp -d "${TMPDIR:-/tmp}/fq-export.XXXXXXXX")
trap 'rm -rf "$stage"' EXIT
# Prefer APFS clones for the large read-only art library.
cp -cR assets core game content .godot project.godot default_bus_layout.tres export_presets.cfg "$stage/" ||
 cp -R assets core game content .godot project.godot default_bus_layout.tres export_presets.cfg "$stage/"
"$godot" --headless --path . --script tools/steam/notices.gd
cd "$stage"
rm -rf assets/books content/story .godot/exported assets/decks/lenormand assets/astrodice assets/decks/tarot/_sources_rws assets/decks/tarot/_legacy_cloud_ridge
sed -i '' "s|^config/name=.*|config/name=\"$app\"|;s|^config/version=.*|config/version=\"3.3.0\"|" project.godot
sed -i '' "s|com.fatequest.game|$bundle|g;s|application/name=\"FateQuest 远行之书\"|application/name=\"$app\"|" export_presets.cfg
"$godot" --headless --path . --export-release Windows "$out/windows/FateQuest.exe" > "$out/windows.log" 2>&1
node "$root/tools/validate/verify_pck.mjs" "$out/windows/FateQuest.pck" --playtest > "$out/pack-check.log"
"$godot" --headless --path . --export-release macOS "$out/FateQuest-Playtest-macOS.zip" > "$out/mac.log" 2>&1
ditto -x -k "$out/FateQuest-Playtest-macOS.zip" "$out/mac"
macpack=$(find "$out/mac" -name '*.pck' -print -quit)
node "$root/tools/validate/verify_pck.mjs" "$macpack" --playtest >> "$out/pack-check.log"
: > "$out/launch.log"
for binary in "$out/windows/FateQuest.pck" "$macpack"; do
 "$godot" --headless --main-pack "$binary" --quit-after 80 >> "$out/launch.log" 2>&1
done
if grep -Eq 'SCRIPT ERROR|^ERROR:' "$out/launch.log" "$out/windows.log" "$out/mac.log"; then
 echo "Review build logs"; exit 1
fi
for dir in "$out/windows" "$out/mac"; do
 cp "$root/docs/steam/feedback.html" "$root/docs/steam/START.txt" "$out/Godot-Notices.txt" "$dir/"
 if [[ "$edition" == P2 ]]; then
  printf '\n已有 P1 自动存档时，可在全新的 P2 书案选择复制并继续。原存档留在 P1。\n路线缺钱时可选短工，结识同行者后在行囊查看心愿。\n' >> "$dir/START.txt"
  sed -i '' 's/FateQuest Playtest/FateQuest P2/g;s/Playtest 01/P2 · 2026-12-20/g' "$dir/START.txt"
 fi
 cat "$root/assets/audio/THIRD_PARTY_CREDITS.md" "$root/assets/decks/tarot/SOURCES.md" > "$dir/Attribution.txt"
 echo 'https://creativecommons.org/licenses/by/4.0/' >> "$dir/Attribution.txt"
done
cd "$out"
(cd windows && zip -q -0 ../FateQuest-${edition}-Windows.zip FateQuest.exe FateQuest.pck feedback.html START.txt Godot-Notices.txt Attribution.txt)
ditto -c -k --zlibCompressionLevel 0 --keepParent mac FateQuest-${edition}-macOS.zip
LC_ALL=C shasum -a 256 FateQuest-${edition}-*.zip > SHA256SUMS.txt
