"""Rebuild the bilingual, per-page review ledger. No dependency on a save."""
import argparse
import csv
import json
import re
from collections import Counter, defaultdict
from pathlib import Path

import continuity as c


def verify(key, pair):
    zh, en = pair
    variables = r"\{[\w.]+\}|%[ds]"
    c.require(all(t.strip() and "\ufffd" not in t for t in pair), (key, "empty or corrupted"))
    c.require(Counter(re.findall(variables, zh)) == Counter(re.findall(variables, en)), (key, "variables"))


def compact(value):
    return json.dumps(value, ensure_ascii=False, separators=(",", ":"))


def describe(q):
    effects = []
    if q.get("purchase"):
        purchase = q["purchase"]
        effects.append(f'按市价买入 {purchase["id"]} × {purchase["quantity"]}')
    for name in ("needs", "showWhen", "divination"):
        if q.get(name):
            effects.append(name+" "+compact(q[name]))
    for stage, branch in [("", q), ("成功 ", q.get("pass", {})), ("失败 ", q.get("fail", {}))]:
        for fx in branch.get("effects", []):
            op, v = fx["op"], fx.get("value")
            if op == "coins":
                part = f"{v/100:+g} 银"
            elif op == "days":
                part = f"{v:+} 天"
            else:
                part = compact({k: x for k, x in fx.items() if k != "reason"})
            effects.append(stage+part)
    return " / ".join(effects) or "正文反馈"


def review(path):
    events, cities = c.table("events/*.json"), c.table("cities/*.json")
    pages = c.static_pages(events, cities)
    routes = c.voyage_paths(events, cities, pages)
    c.personal_paths(routes, pages)
    c.dynamic_pages(pages)
    c.inspection_pages(pages)
    visits = defaultdict(list)
    for route in routes:
        for key, _ in route["trail"]:
            visits[key].append(route["branch"])
    towns = c.table("events/followups_town_station.json")
    incoming = defaultdict(list)
    for key, page in pages.items():
        for q in page["choices"]:
            for target in q["next"]:
                incoming[target].append(page["title"][0] + " · " + q["label"][0])
    for lang in (0, 1):
        bodies = Counter(p["body"][lang].strip() for p in pages.values())
        c.require(max(bodies.values()) == 1, ("duplicate body", lang, bodies.most_common(1)))
    counts = Counter()
    rows = []
    for key, page in pages.items():
        qs = page["choices"]
        for lang in (0, 1):
            c.require(len({q["label"][lang].strip() for q in qs}) == len(qs), ("ambiguous label", key))
        for pair in [page["title"], page["body"]] + page.get("ferry", []) + page.get("inspect", []):
            verify(key, pair)
        outcomes, effects, notes = [], [], []
        for i, q in enumerate(qs):
            verify(key, q["label"])
            if q["result"]:
                verify(key, q["result"])
            text = q["result"][0].split("\n")[0] if q["result"] else q.get("method") or "转场"
            follow = "、".join(pages[n]["title"][0] for n in q["next"])
            outcomes.append(q["label"][0]+" → "+text+(" → "+follow if follow else ""))
            if key in events:
                effects.append(str(i+1)+"　"+describe(events[key]["choices"][i]))
        if key in visits:
            notes.append("五城连读 "+"/".join(visits[key]))
            if "-3" in key:
                c.require("inspect" in page, key)
            if "-4" in key:
                c.require("echo" in page, key)
            if "-5" in key:
                notes.append("告别后在旧物处接续")
        if "inspect" in page:
            c.require(page["inspect"][1] != page["inspect"][2], key)
            counts["画面调查"] += 1
            notes.append("两处观察 → "+pages[page["related"][0]]["body"][0])
        if "echo" in page:
            counts["查证回应"] += 1
            verify(key, page["echo"])
            notes.append("查全才读　"+page["echo"][0])
        if "ferry" in page:
            notes.append("镇江卸货另稿　"+page["ferry"][0][0])
        if key in towns:
            first = key.removesuffix("-followup")
            opts = pages[first]["choices"]
            c.require([key in q["next"] for q in opts] == [True, True, False], key)
            c.require(opts[0]["purchase"] and not opts[1]["purchase"], key)
            counts["城镇续篇"] += 1
            notes.append("前页首项显示 "+opts[0]["purchase"]["id"]+"，次项显示地图。即走与拒购不进此页")
        if key.startswith("ev-thread-") and key.endswith("-view"):
            city, = page["places"]
            fx = qs[0]["effects"]
            c.require(key == "ev-thread-"+city+"-view" and not page["once"] and len(qs) == len(fx) == 1
                      and fx[0]["op"] == "reveal_map" and fx[0]["value"] == city and not qs[0]["next"]
                      and not any(qs[0][k] for k in ("purchase","needs","method","visible")), key)
            counts["原地街谈"] += 1
            notes.append("街景内展开，保留原追踪")
        if key in {"ev-thread-"+place for place in page["places"]}:
            c.require(len(qs) == 2 and all(key+"-return" in q["next"] for q in qs), key)
            c.require(all(qs[0]["result"][i] != qs[1]["result"][i] for i in (0,1)), key)
            counts["街坊双前情"] += 1
            notes.append("两次选择各自记录，旧档未知时不补写")
        if page["group"] == "收购":
            c.require("letter.parcel" in qs[0]["next"] and "letter.scale" in qs[1]["next"], key)
            counts["收购"] += 1
            notes.append("交货与帮工的来信来源分开")
        if key in c.COMPAT:
            notes.append("仅保留旧档入口")
        if not notes:
            notes.append({"终章":"核对触发条件与变量", "书信":"寄信来源与回报",
                          "生计":"委托与回信", "调查笔记":"记录与查看，不自动发奖"}.get(
                page["group"], "选择后收束" if not any(q["next"] for q in qs) else "核对去向与回报"))
        source = list(dict.fromkeys(incoming[key] + [pages[n]["title"][0] for n in page.get("back", []) if n not in events]))
        rows.append([key, page["group"], "、".join(c.BOOKS[0][cities[loc]["name"]] for loc in page["places"]),
                     page["title"][0], page["title"][1], page["body"][0].split("\n")[0], " / ".join(notes),
                     "\n".join(source), "\n".join(outcomes), "\n".join(effects), compact(page.get("when", {})),
                     " ".join(page.get("related", [])), "双语字段、变量、正文与同页选项去重通过"])
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", encoding="utf-8-sig", newline="") as handle:
        writer = csv.writer(handle)
        writer.writerow(["事件编号","类型","所在城","题名","英文题名","开场或记录首段","核对要点","来源与前情",
                         "行动 → 现场结果 → 后续题名","静态选项条件与结算（按编号）","页面条件","关联阅读","机器检查"])
        writer.writerows(rows)
    print("rows",len(rows),dict(counts))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("output", type=Path, nargs="?", default=c.ROOT/"build/story-audit.csv")
    review(parser.parse_args().output)
