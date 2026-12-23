"""Transport test only. No microphone or model files required."""
import socket,sys
from worker import serve
class TestDouble:
    device="fixture"
    tts=True
    def hear(self,pcm):
        assert len(pcm)==120000
        return "Merhaba"
    def answer(self,text,context,history):
        assert text=="Merhaba" and context
        return "Deneme tamam."
    def speak(self,text,ref):
        assert text=="Deneme tamam." and len(ref)==120000
        yield bytes(8192)
        yield bytes(8192)
if __name__=="__main__":
    with socket.create_connection(("127.0.0.1",int(sys.argv[2]))) as conn:
        conn.sendall((sys.argv[3]+"\n").encode("ascii"))
        serve(conn,TestDouble())
