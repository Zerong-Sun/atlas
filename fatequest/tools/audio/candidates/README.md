# Performance source inspection

Files here were downloaded for source and sound inspection. The runtime does
not load this directory; `.gdignore` keeps it out of Godot's asset scan.
Four sources were accepted and rendered into runtime loops. Hashes and
original URLs are in `SOURCES.json`.

- `sitar_raga_sri.ogg`: live sitar excerpt by Ranjit Makkuni and Mithilesh
  Jha, shared by TheRealRanjitMakkuni at
  [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:RagaSri_%2C_Ranjit_Makkuni.ogg)
  under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/).
  The downloaded encoding is 11.025 kHz and has overfull peaks, so it is not
  suitable as a clean game loop without further work.
- `steppe_long_song.webm`: short film uploaded by LittleT889 at
  [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Long_song.webm)
  under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Its audio
  lasts 4.23 seconds and includes more than one instrument, so it cannot
  supply a continuous solo morin khuur phrase.
- `sitar_toni_preview.mp3`: public preview of Toni_Quiroga's
  [CC0 Freesound recording](https://freesound.org/people/Toni_Quiroga/sounds/339970/)
  of a friend playing sitar. This is a performance reference, not a verified
  historical tune; the original recording was not downloaded.
- `sitar_yaman.ogg`: 8 kHz recording on Wikimedia Commons, labeled as Yaman.
  The file credits Santosh Biswas as performer and Tito Dutta as recorder;
  the page lists Tito Dutta as author and CC BY-SA 3.0. It was not used because
  its bandwidth is too narrow for the intended clean foreground music and the
  performer-rights chain needs more checking.
- `tovshuur_sabardang.webm`: original 58-second video of ojutan performing
  *Paidang Sabardang* on dombra/tovshuur, licensed CC BY 3.0 on
  [Wikimedia Commons](https://commons.wikimedia.org/wiki/File:%D0%9F%D0%B0%D0%B9%D0%B4%D0%B0%D0%BD%D0%B3_%D0%A1%D0%B0%D0%B1%D0%B0%D1%80%D0%B4%D0%B0%D2%A3_-_Paidang_Sabardang_-_traditional_mongolian_music_on_Dombra_-_Tovshuur.webm).
  Accepted. The audio-only WAV is pinned in `samples/tovshuur/`; runtime loops
  preserve three continuous phrases. This recording is not a morin khuur.
- `tovshuur_sabardang.wav`: local 44.1 kHz mono PCM extraction of that video,
  copied to `samples/tovshuur/paidang_sabardang.wav` for reproducible builds.
- `oud_maqam_saba.webm`: Faisal Al Otaibi's video of Abdulrahim playing oud
  in maqam Saba, with percussion. Wikimedia Commons reviewed its CC BY 3.0
  status. Accepted as three West Asian phrases after audio extraction.
- `oud_maqam_saba.wav`: local audio-only PCM extraction, copied to
  `samples/oud/maqam_saba.wav` for reproducible builds.
- `sitar_sohini_1904.ogg`: Imdad Khan's 1904 sitar solo in raga Sohini,
  [public domain on Wikimedia Commons](https://commons.wikimedia.org/wiki/File:Sohini_Qawwali.ogg).
  Accepted as three Indian Ocean phrases. Its narrow archival bandwidth is
  retained, with a gentle high-frequency noise cut.
- `latin_mainerio_saltarello.webm`: Ernst Stolz's viol-consort and Hauptwerk
  organ performance of Mainerio's 1578 *Saltarello*; CC BY 3.0 reviewed by
  Wikimedia Commons. Accepted as three Latin phrases. The composition is
  later than the game's main medieval period.
- `latin_mainerio_saltarello.wav`: audio-only PCM extraction, copied to
  `samples/viol_consort/mainerio_saltarello.wav` for reproducible builds.
