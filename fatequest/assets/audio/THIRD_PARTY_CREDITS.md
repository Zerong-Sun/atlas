# Music source credits

Indian Ocean and Latin retain six regional loops each. East Asia, West Asia
and Steppe each have two new synthesized compositions for towns and journeys.
The 36 voyage themes and 144 closing phrases also use original synthesized
voices. The scores are in tools/audio/compose_voyage_scores.py and
tools/audio/voyage_parts.txt. No archived performances are included in these tracks.

Source files, SHA-256 hashes, and download
pages for the retained recordings and archived experiments are recorded in
`tools/audio/samples/songbook/SOURCE.json`,
`tools/audio/samples/china/SOURCE.json`, the sitar and guqin `SOURCE.json`
files, and the performance `PERFORMANCES.json` files.

The opening theme uses recorded recorder, plucked psaltery, and frame drum
samples from [VCSL](https://github.com/sgossner/VCSL), published under CC0.

| Culture | Recorded sources and attribution | License |
|---|---|---|
| Opening theme | VCSL recorder, plucked psaltery and frame drum | CC0. Previous guzheng, oud and tovshuur recordings are archived sources only; none are in the opening theme. |
| Indian Ocean | [Recorded sitar sample set](https://github.com/sfzinstruments/Discord-SFZ-GM-Bank/tree/master/Discord%20GM/Melodic/105-Sitar) contributed by Dr. Narayan Bhagawan Raikar; [tabla strokes](https://doi.org/10.5281/zenodo.4327350) by Subodh Deolekar through [tabla_app](https://github.com/SimardeepSG/tabla_app/blob/main/ATTRIBUTIONS.md) | Sitar CC0; tabla CC BY 4.0. Both current source sets are lossless. |
| Latin | [VCSL](https://github.com/sgossner/VCSL) Baroque alto recorder, plucked psaltery and frame drum | CC0. These are original game melodies, not the previous Mainerio excerpts. |

FateQuest extracts instrument attacks, high-pass filters, balances, and fades
the retained regional sources. No source artist endorses FateQuest. The old
[pipa source](https://commons.wikimedia.org/wiki/File:Pipa_-_sound.ogg) is
archived under CC BY-SA 4.0 and absent from the current outputs.

Earlier guqin, jaw-harp and MP3 tanpura samples remain in the source archive
but are absent from the current regional runtime tracks.

## Minigame performances

This table lists the 34 edits in assets/audio/recitals/. The
regional score, ambience, title music and voyage cues are separate. Each edit
uses one continuous selection. FateQuest trimmed the recording, filtered
rumble and treble, balanced loudness, added fades and a rest, and encoded
Vorbis. Vocal and santur excerpts have additional room reflections. No
endorsement is implied. The recording licenses below apply to the named
recordings. Exact cuts and input hashes are in tools/audio/recitals.json.

| Selection | Performer and recording credit | License | Game file stems |
|---|---|---|---|
| [伊朗桑图尔扬琴 · Santur](https://freesound.org/people/xserra/sounds/125654/) | Peyman Heydarian · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | ormus, astrodice |
| [卡农琴 · Ruhi-Ayangil-Kanun-2](https://freesound.org/people/xserra/sounds/115224/) | Ruhi Ayangil · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | tile, geomancy |
| [萨罗德琴 · Parag-Chordia-1](https://freesound.org/people/xserra/sounds/126403/) | Parag Chordia · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | reef, palmistry |
| [奈伊笛 · Segah-Ney](https://freesound.org/people/xserra/sounds/115614/) | SegahNey · İzmir · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | jade |
| [正乙祠古琴现场 · guqin-concert-1](https://freesound.org/people/xserra/sounds/162023/) | Beijing · Temple Theater · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | liuyao, bazi, ziwei |
| [古筝音乐会 · GuZheng](https://freesound.org/people/xserra/sounds/162088/) | Central Conservatory of Music, Beijing · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | qimen |
| [琵琶音乐会 · Pipa-1](https://freesound.org/people/xserra/sounds/162087/) | Central Conservatory of Music, Beijing · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | zayton |
| [南印度吟唱 · Carnatic music aalap, Raaga Kalyani](https://freesound.org/people/sankalp/sounds/193922/) | Vignesh Ishwar · sankalp | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | vedic |
| [北印度吟唱 · Hindustani music alap, Rag Bilaskhani Todi](https://freesound.org/people/sankalp/sounds/193916/) | Kaustuv Kanti Ganguli · sankalp | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | dream |
| [酒狂 · 神奇秘谱](https://commons.wikimedia.org/wiki/File:Jiu_Kuang.ogg) | Charlie Huang | [CC BY 2.5](https://creativecommons.org/licenses/by/2.5/) | quay, jiaobei, lot |
| [平沙落雁 · 蕉庵琴谱](https://commons.wikimedia.org/wiki/File:Pingsha_Luoyan.ogg) | Charlie Huang | [CC BY 2.5](https://creativecommons.org/licenses/by/2.5/) | echo, iching, meihua, bazi-relationship, fengshui, xiangmian |
| [托布秀尔 · Paidang Sabardang](https://commons.wikimedia.org/wiki/File:%D0%9F%D0%B0%D0%B9%D0%B4%D0%B0%D0%BD%D0%B3_%D0%A1%D0%B0%D0%B1%D0%B0%D1%80%D0%B4%D0%B0%D2%A3_-_Paidang_Sabardang_-_traditional_mongolian_music_on_Dombra_-_Tovshuur.webm) | ojutan | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | chase |
| [乌德琴 · Maqam Saba](https://commons.wikimedia.org/wiki/File:%D8%B9%D8%B2%D9%81_%D9%85%D9%82%D8%A7%D9%85_%D8%A7%D9%84%D8%B5%D8%A8%D8%A7.webm) | Abdulrahim (as named in the uploader's Arabic description) · Faisal Al Otaibi | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | bid, coffee |
| [维奥尔琴 · Mainerio, Saltarello](https://commons.wikimedia.org/wiki/File:Saltarello_-_Giorgio_Mainerio_(c.1535-1582)_-_viol_consort_%26_organ.webm) | Ernst Stolz / Ernst's Early Music Project | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | runes |
| [欧洲鲁特琴合奏 · Praetorius, 1612](https://commons.wikimedia.org/wiki/File:European_Lute_Orchestra.webm) | European Lute Orchestra · arr. & dir. Gian Luca Lastraioli · Jean-Marie Poirier · video Joyce Reeve | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) | venice, numerology, western, lenormand |
| [Medieval Dream](https://commons.wikimedia.org/wiki/File:Medieval_Dream_by_Frank_Schr%C3%B6ter.ogg) | Frank Schröter | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) | reading, oracle |
| [鲁特琴与歌 · Dowland, Flow, my tears](https://commons.wikimedia.org/wiki/File:Flow%2C_my_tears.ogg) | Makemi | [CC BY 2.5](https://creativecommons.org/licenses/by/2.5/) | scrying |

## City performances

These arrangements in assets/audio/cities/ use the source performances
listed below. FateQuest edited phrases, crossfaded overlaps, filtered and
balanced the sound, and encoded Vorbis. The voices and santur also have
added room reflections. The selections include later works and modern
performances intended to evoke the setting. No endorsement is implied.
The source hashes and edit points are in tools/audio/city_music.json and
tools/audio/recitals.json.

| City and filename stem | Recording | Performer and recording credit | License |
|---|---|---|---|
| 大不里士 (tauris) | [伊朗桑图尔扬琴 · Santur](https://freesound.org/people/xserra/sounds/125654/) | Peyman Heydarian · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 报达（巴格达） (baldacum) | [乌德琴 · Istanbul-Sazendeleri-4](https://freesound.org/people/xserra/sounds/126093/) | Yurdal Tokcan · Istanbul Sazendeleri · recorded by xserra (Xavier Serra) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 忽鲁谟斯 (ormus) | [卡农琴 · Ruhi-Ayangil-Kanun-2](https://freesound.org/people/xserra/sounds/115224/) | Ruhi Ayangil · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 撒马尔罕 (samarcanda) | [坦布尔琴 · sufi-2](https://freesound.org/people/xserra/sounds/162199/) | Ruhi Ayangil studio, Istanbul · recorded by xserra (Xavier Serra) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 巴里黑 (balc) | [萨罗德琴 · Parag-Chordia-1](https://freesound.org/people/xserra/sounds/126403/) | Parag Chordia · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 可失合儿（喀什噶尔） (cascar) | [卡农琴 · Istanbul-Sazendeleri-5](https://freesound.org/people/xserra/sounds/126094/) | Göksel Baktagir · Istanbul Sazendeleri · recorded by xserra (Xavier Serra) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 于阗（和田） (cotan) | [琵琶音乐会 · Pipa-1](https://freesound.org/people/xserra/sounds/162087/) | Central Conservatory of Music, Beijing · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 罗卜 (lop) | [奈伊笛 · Segah-Ney](https://freesound.org/people/xserra/sounds/115614/) | SegahNey · İzmir · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 上都 (chandu) | [托布秀尔 · Paidang Sabardang](https://commons.wikimedia.org/wiki/File:%D0%9F%D0%B0%D0%B9%D0%B4%D0%B0%D0%BD%D0%B3_%D0%A1%D0%B0%D0%B1%D0%B0%D1%80%D0%B4%D0%B0%D2%A3_-_Paidang_Sabardang_-_traditional_mongolian_music_on_Dombra_-_Tovshuur.webm) | ojutan | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| 燕京／大都（北京） (cambaluc) | [正乙祠古琴现场 · guqin-concert-1](https://freesound.org/people/xserra/sounds/162023/) | Beijing · Temple Theater · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 行在（杭州） (kinsay) | [平沙落雁 · 蕉庵琴谱](https://commons.wikimedia.org/wiki/File:Pingsha_Luoyan.ogg) | Charlie Huang | [CC BY 2.5](https://creativecommons.org/licenses/by/2.5/) |
| 刺桐（泉州） (zayton) | [古筝音乐会 · GuZheng](https://freesound.org/people/xserra/sounds/162088/) | Central Conservatory of Music, Beijing · xserra | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 苏州 (suju) | [酒狂 · 神奇秘谱](https://commons.wikimedia.org/wiki/File:Jiu_Kuang.ogg) | Charlie Huang | [CC BY 2.5](https://creativecommons.org/licenses/by/2.5/) |
| 威尼斯 (venice) | [欧洲鲁特琴合奏 · Praetorius, 1612](https://commons.wikimedia.org/wiki/File:European_Lute_Orchestra.webm) | European Lute Orchestra · arr. & dir. Gian Luca Lastraioli · Jean-Marie Poirier · video Joyce Reeve | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| 热那亚 (genoa) | [维奥尔琴 · Mainerio, Saltarello](https://commons.wikimedia.org/wiki/File:Saltarello_-_Giorgio_Mainerio_(c.1535-1582)_-_viol_consort_%26_organ.webm) | Ernst Stolz / Ernst's Early Music Project | [CC BY 3.0](https://creativecommons.org/licenses/by/3.0/) |
| 佛罗伦萨 (florence) | [Medieval Dream](https://commons.wikimedia.org/wiki/File:Medieval_Dream_by_Frank_Schr%C3%B6ter.ogg) | Frank Schröter | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 伦敦 (london) | [鲁特琴与歌 · Dowland, Flow, my tears](https://commons.wikimedia.org/wiki/File:Flow%2C_my_tears.ogg) | Makemi | [CC BY 2.5](https://creativecommons.org/licenses/by/2.5/) |
| 君士坦丁堡 (constantinopolis) | [卡农琴与弦鼓合奏 · sufi-5](https://freesound.org/people/xserra/sounds/162204/) | Ruhi Ayangil and ensemble · recorded by xserra (Xavier Serra) | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 迦尸（瓦拉纳西） (varanasi) | [北印度吟唱 · Hindustani music alap, Rag Bilaskhani Todi](https://freesound.org/people/sankalp/sounds/193916/) | Kaustuv Kanti Ganguli · sankalp | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
| 古里（马拉巴尔） (melibar) | [南印度吟唱 · Carnatic music aalap, Raaga Kalyani](https://freesound.org/people/sankalp/sounds/193922/) | Vignesh Ishwar · sankalp | [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) |
