extends RefCounted
signal received(message:Dictionary)
var listener:=TCPServer.new()
var peer:StreamPeerTCP
var token:=""
var pid:=-1
var buffer:=PackedByteArray()
var outbox:=PackedByteArray()
var deadline:=0
var verified:=false
var ready:=false
var voice:=false
var gpu:=false

func start()->bool:
	var home:=OS.get_environment("LOCALAPPDATA") if OS.get_name()=="Windows" else OS.get_environment("HOME").path_join(".local/share")
	var root:=home.path_join("Koz6AI")
	var exe:=root.path_join("runtime/Scripts/pythonw.exe" if OS.get_name()=="Windows" else "runtime/bin/python")
	if not FileAccess.file_exists(root.path_join("ready")): return false
	return launch(exe,root.path_join("worker.py"))

func launch(exe:String,worker:String)->bool:
	stop()
	if not FileAccess.file_exists(exe) or not FileAccess.file_exists(worker): return false
	if listener.listen(0,"127.0.0.1")!=OK: return false
	token=Crypto.new().generate_random_bytes(24).hex_encode()
	pid=OS.create_process(exe,[worker,"play",str(listener.get_local_port()),token])
	if pid<=0:
		stop()
		return false
	deadline=Time.get_ticks_msec()+210000
	return true

func stop():
	if peer: peer.disconnect_from_host()
	peer=null
	listener.stop()
	if pid>0 and OS.is_process_running(pid): OS.kill(pid)
	pid=-1
	buffer.clear()
	outbox.clear()
	token=""
	verified=false
	ready=false
	voice=false
	gpu=false
	deadline=0

func send(request:Dictionary)->bool:
	if not ready or not outbox.is_empty(): return false
	outbox=(JSON.stringify(request)+"\n").to_utf8_buffer()
	deadline=Time.get_ticks_msec()+180000
	return true

func failed():
	stop()
	received.emit({"event":"failed"})

func poll():
	if pid<=0: return
	if deadline>0 and Time.get_ticks_msec()>deadline:
		failed()
		return
	if not peer and listener.is_connection_available(): peer=listener.take_connection()
	if not peer:
		if not OS.is_process_running(pid): failed()
		return
	peer.poll()
	if peer.get_status()!=StreamPeerTCP.STATUS_CONNECTED:
		failed()
		return
	if not outbox.is_empty():
		var sent:=peer.put_partial_data(outbox)
		if sent[0]!=OK:
			failed()
			return
		outbox=outbox.slice(sent[1])
	var count:=mini(65536,peer.get_available_bytes())
	if count==0: return
	var read:=peer.get_partial_data(count)
	if read[0]!=OK:
		failed()
		return
	buffer.append_array(read[1])
	if buffer.size()>512000:
		failed()
		return
	while not buffer.is_empty():
		var n:=buffer.find(10)
		if n<0: return
		var line:=buffer.slice(0,n).get_string_from_utf8()
		buffer=buffer.slice(n+1)
		if not verified:
			if line!=token:
				failed()
				return
			verified=true
			listener.stop()
			token=""
			continue
		var msg=JSON.parse_string(line)
		if not msg is Dictionary or not msg.get("event") is String:
			failed()
			return
		match msg.event:
			"ready":
				ready=true
				voice=msg.get("voice",false)==true
				gpu=msg.get("device")=="cuda"
				deadline=0
			"failed":
				failed()
				return
			"end","error": deadline=0
			"pcm","heard","answer": deadline=Time.get_ticks_msec()+180000
			_:
				failed()
				return
		received.emit(msg)
