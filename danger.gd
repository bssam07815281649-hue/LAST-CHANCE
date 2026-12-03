extends RefCounted

# Original four-beat low drum layer. Generate once, then loop on the audio thread.
static func drums()->AudioStreamWAV:
	var stream:=AudioStreamWAV.new()
	stream.mix_rate=12000
	stream.format=AudioStreamWAV.FORMAT_16_BITS
	var samples:=PackedByteArray()
	var count:=int(1.92*stream.mix_rate)
	samples.resize(count*2)
	for i in count:
		var t:=float(i)/stream.mix_rate
		var beat:=fmod(t,.48)
		var grace:=fmod(t+.12,.48)
		var pulse:=sin(TAU*(48*beat+1.8*(1-exp(-beat*22))))*exp(-beat*12)
		var tick:=sin(TAU*145*grace)*exp(-grace*52)*.18
		samples.encode_s16(i*2,int((pulse+tick)*10500))
	stream.data=samples
	stream.loop_mode=AudioStreamWAV.LOOP_FORWARD
	stream.loop_end=count
	return stream
