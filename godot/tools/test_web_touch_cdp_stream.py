"""Deterministic event-accounting tests; synthetic protocol events, not browser proof."""
import base64, hashlib, io, unittest
from contextlib import redirect_stdout
from web_touch_cdp_stream import InitialResponseStream, PROTECTED

BASE="http://127.0.0.1:8123/tirechaos/"
CONTENT={n:(n.encode()+b"\x00\xff\x01")*17 for n in PROTECTED}
INV={n:{"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()} for n,b in CONTENT.items()}
def b64(b):return base64.b64encode(b).decode()

class Fake:
    def __init__(self):self.handlers={};self.plans={};self.calls=[]
    def on(self,event,fn):self.handlers[event]=fn
    def emit(self,event,row):self.handlers["Network."+event](row)
    def send(self,method,args):
        self.calls.append((method,args))
        if method=="Network.enable":return {}
        assert method=="Network.streamResourceContent",method
        rid=args["requestId"];prefix,pending,finish=self.plans[rid]
        if pending:self.emit("dataReceived",{"requestId":rid,"dataLength":len(pending),"data":b64(pending),"encodedDataLength":len(pending)})
        if finish:self.emit("loadingFinished",{"requestId":rid,"encodedDataLength":len(prefix)+len(pending)+120,"encodedBodyLength":len(prefix)+len(pending)})
        return {"bufferedData":b64(prefix)}

def start(fake,name,rid,prefix,pending=b"",finish=False,**fields):
    url=BASE+("" if name=="index.html" else name)
    fake.emit("requestWillBeSent",{"requestId":rid,"request":{"url":url,"method":"GET"}})
    fake.plans[rid]=(prefix,pending,finish)
    if prefix:fake.emit("dataReceived",{"requestId":rid,"dataLength":len(prefix),"encodedDataLength":len(prefix)})
    fake.emit("responseReceived",{"requestId":rid,"response":{"url":url,"status":200,"headers":{"Content-Length":str(INV[name]["bytes"])},"protocol":"http/1.1",**fields}})

def rest(fake,rid,body,encoded_size=None):
    if body:fake.emit("dataReceived",{"requestId":rid,"dataLength":len(body),"data":b64(body),"encodedDataLength":len(body)})
    row={"requestId":rid,"encodedDataLength":len(body)+120}
    if encoded_size is not None:row["encodedBodyLength"]=encoded_size
    fake.emit("loadingFinished",row)

def valid(fake):
    for i,name in enumerate(PROTECTED):
        b=CONTENT[name];rid=str(i)
        if i==0:
            start(fake,name,rid,b,b"",True)
        elif i==1:
            start(fake,name,rid,b[:9],b[9:],True)
        else:
            start(fake,name,rid,b[:11],b[11:29]);rest(fake,rid,b[29:],len(b))

class TestStream(unittest.TestCase):
    def make(self):
        f=Fake();s=InitialResponseStream(f,INV,BASE);return f,s
    def check_red(self,s):
        evidence=[]
        with self.assertRaises(AssertionError):s.verify(evidence)
        self.assertIsInstance(evidence,list)
        return evidence
    def test_exact_buffered_reentrant_and_streaming(self):
        f,s=self.make();valid(f);e=[]
        with redirect_stdout(io.StringIO()):s.verify(e)
        self.assertEqual(len(e),4)
        self.assertGreater(e[1]["max_pending_bytes"],0)
        self.assertEqual(e[0]["streamed_bytes"],0)
        self.assertGreater(e[2]["streamed_bytes"],0)
        self.assertEqual(sum(r["actual_bytes"] for r in e),sum(len(b) for b in CONTENT.values()))
        self.assertEqual([x[0] for x in f.calls],["Network.enable"]+["Network.streamResourceContent"]*4)
        self.assertTrue(s.closed)
        f.emit("requestWillBeSent",{"requestId":"reload","request":{"url":BASE,"method":"GET"}})
        self.assertEqual(len(s.by_name),4) # restart not part of initial witness
    def test_missing_data_rejected_even_with_declared_length(self):
        f,s=self.make();name=PROTECTED[0];b=CONTENT[name]
        start(f,name,"0",b[:5]);f.emit("dataReceived",{"requestId":"0","dataLength":len(b)-5,"encodedDataLength":len(b)-5});rest(f,"0",b"")
        for i,name in enumerate(PROTECTED[1:],1):start(f,name,str(i),CONTENT[name],finish=True)
        e=self.check_red(s);self.assertEqual(len(e),4);self.assertEqual(e[0]["actual_bytes"],5)
    def test_same_size_wrong_body_rejected(self):
        f,s=self.make()
        for i,name in enumerate(PROTECTED):
            b=CONTENT[name] if i!=2 else b"x"*INV[name]["bytes"]
            start(f,name,str(i),b[:5]);rest(f,str(i),b[5:],len(b))
        self.check_red(s)
    def test_malformed_stream_chunk_rejected(self):
        f,s=self.make();name=PROTECTED[0];start(f,name,"0",b"")
        f.emit("dataReceived",{"requestId":"0","dataLength":1,"data":"!notbase64","encodedDataLength":1})
        self.assertTrue(s.errors);self.check_red(s)
    def test_duplicated_initial_request_rejected(self):
        f,s=self.make();valid(f)
        f.emit("requestWillBeSent",{"requestId":"new","request":{"url":BASE,"method":"GET"}})
        self.assertTrue(s.errors);self.check_red(s)
    def test_redirect_rejected(self):
        f,s=self.make()
        f.emit("requestWillBeSent",{"requestId":"0","request":{"url":BASE,"method":"GET"},"redirectResponse":{"status":302}})
        self.assertTrue(s.errors);self.check_red(s)
    def test_cache_rejected(self):
        f,s=self.make();name=PROTECTED[0];start(f,name,"0",CONTENT[name],fromDiskCache=True)
        self.assertTrue(s.errors);self.check_red(s)
    def test_loading_failed_rejected(self):
        f,s=self.make();name=PROTECTED[0];start(f,name,"0",b"")
        f.emit("loadingFailed",{"requestId":"0","errorText":"test network failure"})
        self.assertTrue(s.errors);self.check_red(s)
    def test_wrong_stream_event_accounting_rejected_even_with_exact_hash(self):
        f,s=self.make()
        for i,name in enumerate(PROTECTED):
            b=CONTENT[name];start(f,name,str(i),b[:5]);rest(f,str(i),b[5:],len(b))
        s.rows["2"]["nonstream_data_bytes"]+=1
        self.check_red(s)
    def test_wrong_encoded_body_length_rejected(self):
        f,s=self.make();valid(f);s.rows["2"]["finished_info"]["encodedBodyLength"]+=1
        self.check_red(s)
    def test_missing_protected_request_rejected(self):
        f,s=self.make();name=PROTECTED[0];start(f,name,"0",CONTENT[name],finish=True)
        self.check_red(s)
    def test_unrelated_response_not_substitute(self):
        f,s=self.make();f.emit("responseReceived",{"requestId":"0","response":{"url":"http://127.0.0.1:8123/other/index.html"}})
        self.check_red(s)
    def test_reentrant_queue_bounded(self):
        import web_touch_cdp_stream as mod
        f,s=self.make();limit=mod.MAX_PENDING_BYTES
        try:
            mod.MAX_PENDING_BYTES=2
            start(f,PROTECTED[0],"0",b"",b"123")
            self.assertTrue(s.errors);self.check_red(s)
        finally:mod.MAX_PENDING_BYTES=limit

if __name__=="__main__":unittest.main(verbosity=2)
