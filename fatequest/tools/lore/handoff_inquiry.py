"""Compile the optional continuation manuscript, without touching legacy voyages."""
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "docs/campaign/handoff_inquiry.psv"
LANG = {
    "zh": ["%s（去%s核实）", "核实「%s」", "回去说说「%s」", "追踪查证地点 · %s", "回访 · %s", "另听一桩事 · %s", "接回旧约 · %s"],
    "en": ["%s (check in %s)", "Check the evidence for %s", "Report back on %s", "Follow up in %s", "Return to %s", "Follow a lead · %s", "Resume · %s"],
}
BASE = ["commit", "verify", "return", "go", "back", "lead", "voyage"]
PHASES = ["ask", "look", "a", "b", "verify_a", "verify_b", "return_a", "return_b"]
LABELS = {"zh":["人证","物证","约定","约定","核实","核实","回访","回访"],
          "en":["Account","Trace","Promise","Promise","Evidence","Evidence","Return","Return"]}


def read():
    result = {lang: {} for lang in LANG}
    for i, row in enumerate(SOURCE.read_text(encoding="utf-8").splitlines(), 1):
        if not row or row.startswith("#"):
            continue
        cols = row.split("|")
        assert len(cols) == 13 and all(col.strip() == col and col for col in cols), (i, cols)
        lang, line, *words = cols
        assert line not in result[lang], (i, line)
        result[lang][line] = words
    return result


def build(lang, rows):
    target = {"ui.handoff." + k: v for k, v in zip(BASE, LANG[lang])}
    for line, words in rows.items():
        title, echoes, question, account, trace, a, pa, ra, b, pb, rb = words
        prefix = "ui.handoff." + line + "."
        target[prefix + "title"] = title
        versions = ["5aa", "5ab", "5ba", "5bb"] if line.startswith("coast") else ["5ac", "5ad", "5bc", "5bd"]
        variants = echoes.split("/")
        assert len(set(variants)) == len(variants) == 4 and all(variants), line
        for suffix, memory in zip(versions, variants):
            target[prefix + suffix] = memory + " " + question
        target[prefix + "ask"], testimony = account.split("~")
        target[prefix + "look"], observation = trace.split("~")
        target[prefix + "a"], target[prefix + "b"] = a, b
        assert a != b and pa != pb and ra != rb, line
        promise = "我答应%s。" if lang == "zh" else "I agreed to %s."
        notes = [testimony, observation, promise % (a[0].lower()+a[1:]), promise % (b[0].lower()+b[1:]), pa, pb, ra, rb]
        for phase, label, note in zip(PHASES, LABELS[lang], notes):
            stem = "ui.field.handoff." + line + "." + phase
            heading = title + ("·" if lang == "zh" else " · ") + label
            assert note and (lang != "zh" or len(heading) <= 10), line
            target[stem + ".title"] = heading
            target[stem + ".body"] = note
    return target


def check_case_table(rows, write):
    """Keep the player decisions and consequences in the handoff sheet in sync."""
    path = ROOT / "docs/VOYAGE_HANDOFFS.md"
    original = path.read_text(encoding="utf-8")
    head, start, rest = original.partition("<!-- handoff-cases -->")
    _, end, tail = rest.partition("<!-- /handoff-cases -->")
    if not start or not end:
        raise SystemExit(f"Missing handoff table markers in {path}")
    table = ["| 交接与选择 | 在外地核实 | 回到原城 |", "|---|---|---|"]
    for line, words in rows.items():
        title, _, _, _, _, a, proof_a, reply_a, b, proof_b, reply_b = words
        table.append(f"| {line} · {title} · 甲<br>{a} | {proof_a} | {reply_a} |")
        table.append(f"| {line} · {title} · 乙<br>{b} | {proof_b} | {reply_b} |")
    updated = head + start + "\n\n" + "\n".join(table) + "\n\n" + end + tail
    if updated != original:
        if not write:
            raise SystemExit("VOYAGE_HANDOFFS.md is stale. Run tools/lore/handoff_inquiry.py --write")
        path.write_text(updated, encoding="utf-8")


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--write", action="store_true", help="refresh handoff keys and the case table in VOYAGE_HANDOFFS.md")
    args = parser.parse_args()
    rows = read()
    ids = set()
    for name in ["voyages", "ports"]:
        events = json.loads((ROOT / f"content/tables/events/{name}.json").read_text(encoding="utf-8"))
        ids.update(e["id"] for e in events["records"] if e["id"].startswith("ev-voyage-") and "-5" in e["id"])
    assert len(ids) == 144 and set(rows["en"]) == set(rows["zh"]) == {k.split("-")[2] for k in ids}
    translations = {}
    for lang in LANG:
        result = build(lang, rows[lang])
        for event in ids:
            _, _, line, suffix = event.split("-")
            assert f"ui.handoff.{line}.{suffix}" in result
        translations[lang] = result

    check_case_table(rows["zh"], args.write)
    mismatches = []
    for lang, result in translations.items():
        path = ROOT / f"content/i18n/{lang}.json"
        data = json.loads(path.read_text(encoding="utf-8"))
        old = {k: v for k, v in data.items() if k.startswith(("ui.handoff.", "ui.field.handoff."))}
        changes = sorted(k for k in old.keys() | result.keys() if old.get(k) != result.get(k))
        if changes and args.write:
            for key in old:
                del data[key]
            data.update(result)
            path.write_text(json.dumps(data, indent=2, ensure_ascii=False, sort_keys=True) + "\n", encoding="utf-8")
        elif changes:
            mismatches.append(f"{lang} has {len(changes)} changed keys, including {changes[:5]}")
        print(lang, len(result), "keys", path.relative_to(ROOT))
    if mismatches:
        raise SystemExit("\n".join(mismatches) + "\nRun tools/lore/handoff_inquiry.py --write after reviewing the manuscript.")


if __name__ == "__main__":
    main()
