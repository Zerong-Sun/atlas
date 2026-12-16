extends AudioStreamPlayer
## A short original pentatonic answer to the three chime notes.
const RATE := 22050
var tunes := {}

func play_phrase(full: bool) -> void:
	if not tunes.has(full):
		var notes := [76,79,74, 71,74,67, 69,71,74,76,74,71,67] if full else [76,79,74]
		var beats := [0.,.24,1.06, 2.1,2.42,3.12, 4.12,4.56,5.2,5.47,5.79,6.4,7.13]
		var samples := PackedFloat32Array()
		samples.resize(int((beats[notes.size()-1]+2.2)*RATE))
		for i in notes.size():
			var hz := 440*pow(2.,(notes[i]-69.)/12.)
			var offset := int(beats[i]*RATE)
			for j in RATE*2:
				var t := float(j)/RATE
				var a := TAU*hz*t
				var wave := sin(a)+.33*sin(a*2.007)+.16*sin(a*(3.03 if full else 4.15))
				samples[offset+j] += wave*exp(-t*(3.7 if full else 2.8))*minf(1,t*120)
		var wav := AudioStreamWAV.new()
		var pcm := PackedByteArray()
		pcm.resize(samples.size()*2)
		for i in samples.size():
			pcm.encode_s16(i*2,clampi(int(samples[i]*7600),-32767,32767))
		wav.mix_rate = RATE
		wav.format = AudioStreamWAV.FORMAT_16_BITS
		wav.data = pcm
		tunes[full] = wav
	stream = tunes[full]
	play()
