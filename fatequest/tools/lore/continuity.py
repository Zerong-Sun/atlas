"""Check story links in the shipping dictionaries. Optionally build an offline reader."""
import argparse
import base64
import csv
import json
import re
from collections import defaultdict
from itertools import product
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
CONTENT = ROOT / "content"
LANGS = ("zh", "en")
BOOKS = [json.loads((CONTENT / "i18n" / f"{lang}.json").read_text()) for lang in LANGS]
# The combined Baghdad lesson supersedes the old independent menu. Alexandria's
# second meal is still loadable when it comes from an old pending event queue.
COMPAT = {"ev-baldacum-mentor-geomancy", "ev-alexandria-welcome-meal"}


def require(ok, detail):
    if not ok:
        raise ValueError(detail)


def table(path):
    rows = {}
    for p in sorted((CONTENT / "tables").glob(path)):
        for row in json.loads(p.read_text())["records"]:
            require(row["id"] not in rows, f"duplicate {row['id']}")
            rows[row["id"]] = row
    return rows


def pair(key):
    texts = [book[key] for book in BOOKS]
    require(all(v.strip() for v in texts), key)
    return texts


def page(group, title, body, places=()):
    return dict(group=group, title=pair(title), body=pair(body), places=list(places), choices=[])


def effects(choice):
    for part in (choice, choice.get("pass", {}), choice.get("fail", {})):
        yield from part.get("effects", [])


def static_pages(events, cities):
    consumers = defaultdict(set)
    by_flag = defaultdict(set)
    required = defaultdict(set)
    timed = defaultdict(set)
    for key, row in events.items():
        when = row.get("when", {})
        required[key].update(when.get("flags", []))
        for flag in required[key]:
            consumers[flag].add(key)
        if "return_after" in when:
            timed[when["return_after"]["memory"]].add(key)
            required[key].add(("dated", when["return_after"]["memory"]))
    slots = set()
    for city, row in cities.items():
        for key in row["sites"] + [row["entryEvent"]] + ([row["mentorEvent"]] if "mentorEvent" in row else []):
            require(city in events[key].get("when", {}).get("cities", [city]), f"{city} / {key}")
            slots.add(key)
    pages, pending = {}, set()
    queues = 0
    for key, row in events.items():
        kind = row["kind"]
        group = {"site":"地点", "mentor":"师徒", "entry":"入城", "road":"路遇", "consequence":"后续"}[kind]
        for stem, name in (("ev-thread-", "城中故事"), ("ev-voyage-", "远行"), ("ev-order-", "收购")):
            if key.startswith(stem):
                group = name
        if key in COMPAT:
            group = "旧档"
        when = row.get("when", {})
        item = page(group, row["title"], row["body"], when.get("cities", []))
        pages[key] = item
        item["when"] = when
        item["once"] = row.get("once", False)
        for index, choice in enumerate(row["choices"]):
            targets = set()
            for fx in effects(choice):
                op, value = fx["op"], fx.get("value")
                if op == "queue_event":
                    require(value in events and value != key, (key, index, value))
                    queues += 1
                    pending.add(value)
                    targets.add(value)
                if op == "flag":
                    by_flag[value].add(key)
                    targets.update(consumers.get(value, set()))
                    if fx.get("remember"):
                        targets.update(timed.get(value, set()))
            result = choice.get("resultText")
            require(result or targets or choice.get("divination"), (key, index, "no outcome"))
            item["choices"].append(dict(label=pair(choice["label"]), result=pair(result) if result else None,
                                        next=sorted(targets), needs=choice.get("needs", {}),
                                        effects=list(effects(choice)), purchase=choice.get("purchase"),
                                        method=choice.get("divination"), visible=choice.get("showWhen", {})))
        require(item["choices"], key)
    require(not consumers.keys() - by_flag.keys(), consumers.keys() - by_flag.keys())
    # Positive dependencies must grow from a real source, never a closed loop.
    starts = slots | {k for k, ev in events.items() if ev["kind"] in ("road", "entry")}
    reached, flags = set(), set()
    while True:
        ready = {k for k in starts - reached if required[k] <= flags}
        if not ready:
            break
        for k in ready:
            for choice in events[k]["choices"]:
                for fx in effects(choice):
                    if fx["op"] == "flag":
                        flags.add(fx["value"])
                        if fx.get("remember"):
                            flags.add(("dated", fx["value"]))
                    if fx["op"] == "queue_event":
                        starts.add(fx["value"])
        reached.update(ready)
    require(set(events) - reached == COMPAT, sorted((set(events) - reached) ^ COMPAT))
    print(f"events={len(events)} choices={sum(len(p['choices']) for p in pages.values())} "
          f"queued={queues} targets={len(pending)} linked={len(reached)} compatibility={len(COMPAT)}")
    return pages


def voyage_paths(events, cities, pages):
    paths, covered = [], set()
    for key in sorted(k for k in events if k.startswith("ev-voyage-") and k.endswith("-1")):
        line = key.split("-")[2]
        coastal = line.startswith("coast")
        for first, last in product(range(2), repeat=2):
            node = key
            trail = []
            branch = "ab"[first] + ("ab" if coastal else "cd")[last]
            for i, pick in enumerate((first, 0, 0, last, 0)):
                suffix = "1" if not i else "5" + branch if i == 4 else str(i+1) + branch[0]
                require(node == f"ev-voyage-{line}-{suffix}", (line, branch, node))
                covered.add(node)
                trail.append([node, pick])
                scene = events[node]
                choice = scene["choices"][pick]
                city, = scene["when"]["cities"]
                require(node in cities[city]["sites"], (node, city))
                if i == 4:
                    pair(f"ui.handoff.{line}.{suffix}")
                    require(not pages[node]["choices"][pick]["next"], node)
                    break
                target, = pages[node]["choices"][pick]["next"]
                dest, = events[target]["when"]["cities"]
                require(any(f["op"] == "reveal_city" and f["value"] == dest for f in effects(choice)), node)
                step = target.split("-")[-1]
                task = f"ui.track.task.{line}.{step}"
                if f"first.{line}.{step}.todo" in BOOKS[0]:
                    task = f"first.{line}.{step}.todo"
                pages[target]["task"] = pair(task)
                for book in BOOKS:
                    reaction, direction = book[choice["resultText"]].split("\n\n")
                    require(reaction and book[task] in direction and book[cities[dest]["name"]] in direction
                            and direction.endswith(book[events[target]["title"]]), (node, pick, direction))
                node = target
            paths.append(dict(line=line, branch=branch, trail=trail))
    require(covered == {k for k in events if k.startswith("ev-voyage-")}, "unvisited scenes")
    require(len({p["trail"][-1][0] for p in paths}) == len(paths) >= 144, "duplicate endings")
    print(f"voyage paths={len(paths)} scenes={len(covered)} directions={len(covered) - len(paths)//4}")
    return paths


def personal_paths(paths, pages):
    """Project the named overlay in the same order as FirstFour.page and the dialog."""
    script = (ROOT / "core/character/first_four.gd").read_text()
    rows = re.findall(r'^\s*"(\w+)": (\{"person":.*?\}),$', script, re.M)
    profiles = {line: json.loads(row) for line, row in rows}
    people = table("character_names.json")
    roles = table("archetypes.json")
    require(len(profiles) == len(people) == 20, "missing named itinerary")
    require({v["person"] for v in profiles.values()} == set(people), "duplicate traveller")
    result = []
    for i, path in enumerate(paths):
        line = path["line"]
        if line not in profiles:
            continue
        profile = profiles[line]
        require(profile["name"] == people[profile["person"]]["name"], line)
        trail = path["trail"]
        require(pages[trail[0][0]]["places"] == [profile["from"]] and
                pages[trail[-1][0]]["places"] == [profile["to"]], line)
        stem = "first."+line+"."
        role = stem+"role" if stem+"role" in BOOKS[0] else roles[profile["role"]]["name"]
        for key in ("origin", "task", "intro"):
            pair(stem+key)
        for second, third in product(range(2), repeat=2):
            work = []
            for stage, pick in ((1, second), (2, third)):
                prefix = stem + trail[stage][0].split("-")[-1] + "."
                for field in ("act", "result", "echo"):
                    pair(prefix + field)
                work.append(prefix if pick else "")
            picks = [trail[0][1], second, third, trail[3][1]]
            notes = []
            for idx, (scene, _) in enumerate(trail):
                key = "ui.notebook.brief." + scene
                if idx in (0, 3) or (idx in (1, 2) and picks[idx]):
                    key += "." + str(picks[idx])
                notes.append(pair(key))
                require(len(notes[-1][0]) <= 10, key)
            actions = [key for key in work if key]
            end = actions[0]+"end" if len(actions) == 1 else stem+"end"+str(len(actions))
            pair(end)
            result.append(dict(route=i, name=pair(profile["name"]), role=pair(role), work=work, end=end, notes=notes,
                               picks="".join(str(v + 1) for v in picks)))
    order = {line: index for index, line in enumerate(profiles)}
    result.sort(key=lambda r: (order[paths[r["route"]]["line"]], r["picks"]))
    for line in profiles:
        codes = {r["picks"] for r in result if paths[r["route"]]["line"] == line}
        require(len(codes) == 16, (line, "personal branches"))
        endings = {r["end"] for r in result if paths[r["route"]]["line"] == line}
        for book in BOOKS:
            require(len({book[k] for k in endings}) == 6, (line, "distinct personal postscripts"))
    print(f"travellers={len(profiles)} paths={len(result)} postscripts={len({r['end'] for r in result})}")
    return result


def dynamic_pages(pages):
    for row in table("*endings.json").values():
        item = page("终章", row["name"], row["epilogue"])
        item["when"] = row["conditions"]
        for text in item["body"]:
            require(set(re.findall(r"\{(\w+)\}", text)) <= set(row.get("variables", [])), row["id"])
        pages[row["id"]] = item
    for key in BOOKS[0]:
        if not key.endswith(".body"):
            continue
        stem = key[:-5]
        if stem.startswith("letter."):
            item = page("书信", stem+".title", key)
            if stem.count(".") == 1:
                for act, kind in (("copy", "copies"), ("seal", "private")):
                    item["choices"].append(dict(label=pair("letter."+act), result=pair("letter."+act+".result"),
                                                next=["letter."+kind+"."+stem.split(".")[1]]))
            else:
                for act in ("accept", "give"):
                    result = stem+"."+act
                    item["choices"].append(dict(label=pair("letter."+act), result=pair(result), next=[]))
        elif stem.startswith("trade."):
            item = page("生计", stem+".title", key)
            role, phase = stem.rsplit(".", 1)
            actions = [stem+".a", stem+".b"]
            if phase in ("cash", "share"):
                actions[1] = role+".favor"
            if phase == "share":
                actions.append(role+".exchange")
            for i, act in enumerate(actions):
                targets = []
                if phase == "open":
                    targets = [role+(".cash" if i == 0 else ".share")]
                elif phase != "work":
                    targets = [role+".work", ("letter.pay", "letter.favor", "letter.lesson")[i]]
                item["choices"].append(dict(label=pair(act), result=pair(act+".result"), next=targets))
        elif stem.startswith("ui.field.") and stem+".title" in BOOKS[0]:
            item = page("调查笔记", stem+".title", key)
        else:
            continue
        pages[stem] = item
    # These are reading links between notes, not additional playable actions.
    links = {
        "journey.family.send": ["journey.family.reply"],
        "port.mark": ["port.mat", "port.porter", "port.seller"],
        "port.mat": ["port.review"], "port.porter": ["port.review"], "port.seller": ["port.review"],
        "port.review": ["port.post", "port.decline"], "port.post": ["port.names"],
        "port.names": ["port.answer", "port.late"], "port.answer": ["port.reunion"],
        "port.late": ["port.reunion"],
    }
    for key in list(pages):
        if key.startswith("ui.field.work.") and key.endswith(".proof"):
            stem = key.removeprefix("ui.field.").removesuffix("proof")
            links[stem+"proof"] = [stem+"used_a", stem+"used_b"]
            pair(stem+"open")
            for side in ("a", "b"):
                pair("ui.field."+stem+"used_"+side+".action")
        if key.startswith("ui.field.handoff.") and key.endswith((".a", ".b")):
            stem, side = key.removeprefix("ui.field.").rsplit(".", 1)
            links[stem+"."+side] = [stem+".verify_"+side]
            links[stem+".verify_"+side] = [stem+".return_"+side]
    for stem, targets in links.items():
        source = "ui.field."+stem
        for target in targets:
            key = "ui.field."+target
            pages[source].setdefault("related", []).append(key)
            pages[key].setdefault("back", []).append(source)
    # Use the actual order of the dispatch table. Only the first four Zayton
    # choices generate letters. A fifth leads straight into a different event.
    mail = (ROOT / "core/narrative/letters.gd").read_text()
    for sender, kinds in re.findall(r'"(ev-[\w-]+)": (\[[^\]]+\])', mail):
        for i, kind in enumerate(json.loads(kinds)):
            pages[sender]["choices"][i]["next"].append("letter."+kind)
    for key, item in pages.items():
        if key.startswith("ev-order-"):
            for i, kind in enumerate(("parcel", "scale")):
                item["choices"][i]["next"].append("letter."+kind)
        for choice in item["choices"]:
            for target in choice["next"]:
                require(target in pages, (key, target))
                pages[target].setdefault("back", []).append(key)
    for key in pages:
        if key.startswith("letter."):
            require(pages[key].get("back"), f"no source for {key}")
    for key in BOOKS[0]:
        if key.startswith("ui.company.ask."):
            pair(key.replace(".ask.", ".secret."))
    for path in (key for key in pages if key.startswith("ev-voyage-") and key.endswith("-1")):
        for phase in ("ask", "look", "a", "b"):
            stem = "handoff." + path.split("-")[2] + "." + phase
            pair("ui."+stem)
            require("ui.field."+stem in pages, stem)
    print(" ".join(f"{group}={sum(v['group']==group for v in pages.values())}"
                   for group in ("书信", "生计", "终章", "调查笔记")))


def inspection_pages(pages):
    """Optional artwork is independent of occupation and the main choice."""
    # The runtime appends a choice at different indices for Lin An and
    # visitors. Never renumber a saved choice or count it as a static action.
    for step, keys in {
        "2b": ["unload", "work", "visit.intro", "visit.near", "visit.far", "visit.two", "visit.wrong", "visit.right"],
        "4b": ["4b.body"],
        "5bc": ["5bc.body", "5bc.act", "5bc.end"],
        "5bd": ["5bd.body", "5bd.act", "5bd.end"],
    }.items():
        pages["ev-voyage-east5-"+step]["ferry"] = [pair("ferry."+k) for k in keys]
    for key in BOOKS[0]:
        if not key.startswith("compare.") or not key.endswith(".question"):
            continue
        prefix, line, arm, _ = key.split(".")
        stem = f"{prefix}.{line}.{arm}"
        note = "ui.field." + stem
        local = {"compare.caiju.bag":"ev-thread-caiju-return","compare.road.tide":"ev-road-13",
                 "compare.balc.map":"ev-balc-mentor","compare.caiju.bank":"ev-caiju-entry"}
        third = local.get(stem, f"ev-voyage-{line}-3{arm}")
        fourth = f"ev-voyage-{line}-4{arm}"
        pages[third]["inspect"] = [pair(stem+"."+field) for field in ("question", "0", "1")]
        pages[third]["related"] = [note]
        pages[note]["back"] = [third]
        if stem in local:
            continue
        pages[note]["related"] = [fourth]
        pages[fourth]["echo"] = pair(stem+".echo")


def inventory(path, pages, cities):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.writer(stream)
        writer.writerow(["编号", "分类", "地点", "题名", "公众静态选项或本页动作数", "初筛提示（不等于缺陷）",
                         "可能前因", "可能后续及相关笔记", "触发条件", "正文", "行动与结果", "查证或有条件回应"])
        for key, item in pages.items():
            choices = item["choices"]
            tags = []
            if len(choices) == 1:
                tags.append("单项，区分收束和代办")
            if choices and len(choices) > 1 and choices[0]["next"] and all(
                    c["next"] == choices[0]["next"] for c in choices):
                tags.append("同去向，核对不同后果")
            if any(c.get("purchase") for c in choices):
                tags.append("按市价购货，检查未买分支")
            if any(not c["result"] for c in choices):
                tags.append("检查转场或占问承接")
            if "inspect" in item or "echo" in item:
                tags.append("画面调查" if "inspect" in item else "跨城回应")
            targets = dict.fromkeys([n for c in choices for n in c["next"]] + item.get("related", []))
            writer.writerow([key, item["group"], "、".join(BOOKS[0][cities[c]["name"]] for c in item["places"]),
                             item["title"][0], len(choices), " / ".join(tags),
                             " ".join(dict.fromkeys(item.get("back", []))), " ".join(targets),
                             json.dumps(item.get("when", {}), ensure_ascii=False), item["body"][0],
                             "\n".join(c["label"][0] + " → " + (c["result"][0] if c["result"] else
                                      c.get("method") or " / ".join(c["next"])) for c in choices),
                             "\n".join(pair[0] for pair in item.get("inspect", []) + item.get("ferry", [])) or item.get("echo", [""])[0]])
    print(f"inventory={len(pages)}")


def main():
    args = argparse.ArgumentParser(description=__doc__)
    args.add_argument("--reader", type=Path)
    args.add_argument("--plates", type=Path, help="directory rendered by smoke_story_gallery.gd")
    args.add_argument("--inventory", type=Path, help="export the full Chinese scene inventory")
    args.add_argument("--csv", type=Path)
    args.add_argument("--people", type=Path, help="export all named choice paths to CSV")
    options = args.parse_args()
    events, cities = table("events/*.json"), table("cities/*.json")
    pages = static_pages(events, cities)
    paths = voyage_paths(events, cities, pages)
    personal = personal_paths(paths, pages)
    dynamic_pages(pages)
    inspection_pages(pages)
    if options.inventory:
        inventory(options.inventory, pages, cities)
    if options.people:
        options.people.parent.mkdir(parents=True, exist_ok=True)
        with options.people.open("w", newline="", encoding="utf-8-sig") as output:
            writer = csv.writer(output)
            writer.writerow(["旅人", "故事", "五站", "前四幕选项", "第一城", "第二城", "第三城", "第四城",
                             "末幕", "个人后记", "末幕编号", "笔记一", "笔记二", "笔记三", "笔记四", "笔记五"])
            for branch in personal:
                path = paths[branch["route"]]
                scenes = [pages[node] for node, _ in path["trail"]]
                stops = [BOOKS[0][cities[s["places"][0]]["name"]] for s in scenes]
                actions = [pages[node]["choices"][pick]["label"][0] for node, pick in path["trail"][:4]]
                for stage, prefix in enumerate(branch["work"], 1):
                    if prefix:
                        actions[stage] = BOOKS[0][prefix+"act"]
                writer.writerow([branch["name"][0], scenes[0]["title"][0], " → ".join(stops), branch["picks"],
                                 *actions, scenes[4]["choices"][0]["result"][0], BOOKS[0][branch["end"]],
                                 path["trail"][-1][0], *(note[0] for note in branch["notes"])])
    if options.csv:
        options.csv.parent.mkdir(parents=True, exist_ok=True)
        with options.csv.open("w", newline="", encoding="utf-8-sig") as output:
            writer = csv.writer(output)
            writer.writerow(["故事", "分支", "五站", "选项顺序", "起因", "第四站决定", "收尾", "交接", "末幕编号"])
            for path in paths:
                route = [pages[k] for k, _ in path["trail"]]
                final = path["trail"][-1][0]
                writer.writerow([route[0]["title"][0], path["branch"],
                                 " → ".join(BOOKS[0][cities[r["places"][0]]["name"]] for r in route),
                                 " → ".join(str(i+1) for _, i in path["trail"]),
                                 route[0]["choices"][path["trail"][0][1]]["label"][0],
                                 route[3]["choices"][path["trail"][3][1]]["label"][0],
                                 route[-1]["choices"][0]["result"][0],
                                 BOOKS[0]["ui.handoff."+path["line"]+".5"+path["branch"]], final])
    if options.reader:
        template = Path(__file__).with_name("continuity.html").read_text()
        # Include the separate street, return, companion and lesson scripts.
        # Keep raw keys searchable even if a template is filled only at runtime.
        extras = {k: pair(k) for k in BOOKS[0]}
        require(not pages.keys() & extras.keys(), "ambiguous reader id")
        data = dict(pages=pages, paths=paths, personal=personal, extras=extras,
                    cities={k:pair(v["name"]) for k,v in cities.items()})
        data["plates"] = {}
        if options.plates:
            for key, item in pages.items():
                if "inspect" not in item:
                    continue
                for suffix in ("", "-after"):
                    image = options.plates / (key + suffix + ".webp")
                    if suffix and not image.exists():
                        continue
                    data["plates"][key + suffix] = "data:image/webp;base64," + base64.b64encode(image.read_bytes()).decode("ascii")
            require(len(set(data["plates"].values())) == len(data["plates"]), "identical gallery frames")
        options.reader.parent.mkdir(parents=True, exist_ok=True)
        options.reader.write_text(template.replace("/*BOOK*/null", json.dumps(data, ensure_ascii=False).replace("<", r"\u003c")))


if __name__ == "__main__":
    main()
