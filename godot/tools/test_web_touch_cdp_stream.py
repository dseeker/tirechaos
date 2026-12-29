"""Deterministic protocol accounting tests; synthetic events, not browser proof."""
import base64, hashlib, io, unittest
from contextlib import redirect_stdout
from web_touch_cdp_stream import InitialResponseStream, PROTECTED, SMALL, LARGE, MAX_SMALL_BODY
BASE="http://127.0.0.1:8123/tirechaos/"
CONTENT={n:(n.encode()+b"\x00\xff\x01")*17 for n in PROTECTED}
INV={n:{"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()} for n,b in CONTENT.items()}
def b64(b):return base64.b64encode(b).decode()
class Fake:
    def __init__(self):self.handlers={};self.plans={};self.bodies={};self.calls=[]
    def on(self,event,fn):self.handlers[event]=fn
    def emit(self,event,row):self.handlers["Network."+event](row)
    def send(self,method,args):
        self.calls.append((method,args))
        if method=="Network.enable":return {}
        rid=args["requestId"]
        if method=="Network.getResponseBody":return self.bodies[rid]
        assert method=="Network.streamResourceContent",method
        prefix,pending,finish=self.plans[rid]
        if pending:self.emit("dataReceived",{"requestId":rid,"dataLength":len(pending),"data":b64(pending),"encodedDataLength":len(pending)})
        if finish:self.emit("loadingFinished",{"requestId":rid,"encodedDataLength":len(prefix)+len(pending)+120,"encodedBodyLength":len(prefix)+len(pending)})
        return {"bufferedData":b64(prefix)}
def request(fake,name,rid):
    url=BASE+("" if name=="index.html" else name)
    fake.emit("requestWillBeSent",{"requestId":rid,"request":{"url":url,"method":"GET"}})
    return url
def response(fake,name,rid,url,**fields):
    fake.emit("responseReceived",{"requestId":rid,"response":{"url":url,"status":200,"headers":{"Content-Length":str(INV[name]["bytes"])},"protocol":"http/1.1",**fields}})
def small(fake,name,rid,body=None,finish=True,**fields):
    assert name in SMALL
    b=CONTENT[name] if body is None else body;url=request(fake,name,rid)
    fake.bodies[rid]={"body":b64(b),"base64Encoded":True};response(fake,name,rid,url,**fields)
    fake.emit("dataReceived",{"requestId":rid,"dataLength":len(b),"encodedDataLength":len(b)})
    if finish:fake.emit("loadingFinished",{"requestId":rid,"encodedDataLength":len(b)+120,"encodedBodyLength":len(b)})
def large(fake,name,rid,prefix,pending=b"",finish=False,**fields):
    assert name in LARGE;url=request(fake,name,rid);fake.plans[rid]=(prefix,pending,finish)
    if prefix:fake.emit("dataReceived",{"requestId":rid,"dataLength":len(prefix),"encodedDataLength":len(prefix)})
    response(fake,name,rid,url,**fields)
def rest(fake,rid,body,encoded_size=None):
    if body:fake.emit("dataReceived",{"requestId":rid,"dataLength":len(body),"data":b64(body),"encodedDataLength":len(body)})
    row={"requestId":rid,"encodedDataLength":len(body)+120}
    if encoded_size is not None:row["encodedBodyLength"]=encoded_size
    fake.emit("loadingFinished",row)
def valid(fake,skip=()):
    for i,name in enumerate(PROTECTED):
        if name in skip:continue
        b=CONTENT[name];rid=str(i)
        if name in SMALL:small(fake,name,rid)
        elif i==2:large(fake,name,rid,b[:9],b[9:],True)
        else:large(fake,name,rid,b[:11],b[11:29]);rest(fake,rid,b[29:],len(b))
class TestStream(unittest.TestCase):
    def make(self):
        f=Fake();s=InitialResponseStream(f,INV,BASE);return f,s
    def check_red(self,s):
        evidence=[]
        with self.assertRaises(AssertionError):s.verify(evidence)
        self.assertIsInstance(evidence,list)
        return evidence
    def test_exact_bounded_small_and_large_buffered_reentrant_streaming(self):
        f,s=self.make();valid(f);e=[]
        with redirect_stdout(io.StringIO()):s.verify(e)
        self.assertEqual(len(e),4)
        self.assertTrue(all(r["small_body_retrieved"] and r["buffered_bytes"] is None and r["streamed_bytes"]==0 for r in e[:2]))
        self.assertGreater(e[2]["max_pending_bytes"],0)
        self.assertTrue(all(r["streamed_bytes"]>0 and not r["small_body_retrieved"] for r in e[2:]))
        self.assertEqual(sum(r["actual_bytes"] for r in e),sum(len(b) for b in CONTENT.values()))
        self.assertEqual([x[0] for x in f.calls],["Network.enable"]+["Network.streamResourceContent"]*2+["Network.getResponseBody"]*2)
        self.assertEqual([x[1]["requestId"] for x in f.calls if x[0]=="Network.getResponseBody"],["0","1"])
        self.assertTrue(s.closed)
        f.emit("requestWillBeSent",{"requestId":"reload","request":{"url":BASE,"method":"GET"}})
        self.assertEqual(len(s.by_name),4)
    def test_missing_data_rejected_even_with_declared_length(self):
        f,s=self.make();valid(f,("index.pck",));b=CONTENT["index.pck"]
        large(f,"index.pck","2",b[:5]);f.emit("dataReceived",{"requestId":"2","dataLength":len(b)-5,"encodedDataLength":len(b)-5});rest(f,"2",b"")
        e=self.check_red(s);self.assertEqual(len(e),4);self.assertEqual(e[2]["actual_bytes"],5)
    def test_same_size_wrong_large_body_rejected(self):
        f,s=self.make();valid(f,("index.pck",));b=b"x"*INV["index.pck"]["bytes"]
        large(f,"index.pck","2",b[:5]);rest(f,"2",b[5:],len(b));self.check_red(s)
    def test_same_size_wrong_small_body_rejected(self):
        f,s=self.make();valid(f,("index.js",));small(f,"index.js","1",b"x"*INV["index.js"]["bytes"]);self.check_red(s)
    def test_malformed_stream_chunk_rejected(self):
        f,s=self.make();large(f,"index.pck","2",b"")
        f.emit("dataReceived",{"requestId":"2","dataLength":1,"data":"!notbase64","encodedDataLength":1});self.assertTrue(s.errors);self.check_red(s)
    def test_duplicated_initial_request_rejected(self):
        f,s=self.make();valid(f);f.emit("requestWillBeSent",{"requestId":"new","request":{"url":BASE,"method":"GET"}});self.assertTrue(s.errors);self.check_red(s)
    def test_redirect_rejected(self):
        f,s=self.make();f.emit("requestWillBeSent",{"requestId":"0","request":{"url":BASE,"method":"GET"},"redirectResponse":{"status":302}});self.assertTrue(s.errors);self.check_red(s)
    def test_cache_rejected(self):
        f,s=self.make();small(f,"index.html","0",fromDiskCache=True);self.assertTrue(s.errors);self.check_red(s)
    def test_loading_failed_rejected(self):
        f,s=self.make();large(f,"index.pck","2",b"")
        f.emit("loadingFailed",{"requestId":"2","errorText":"test network failure"});self.assertTrue(s.errors);self.check_red(s)
    def test_wrong_stream_event_accounting_rejected_even_with_exact_hash(self):
        f,s=self.make();valid(f);s.rows["2"]["nonstream_data_bytes"]+=1;self.check_red(s)
    def test_wrong_encoded_body_length_rejected(self):
        f,s=self.make();valid(f);s.rows["2"]["finished_info"]["encodedBodyLength"]+=1;self.check_red(s)
    def test_missing_protected_request_rejected(self):
        f,s=self.make();small(f,"index.html","0");self.check_red(s)
    def test_unrelated_response_not_substitute(self):
        f,s=self.make();f.emit("responseReceived",{"requestId":"0","response":{"url":"http://127.0.0.1:8123/other/index.html"}});self.check_red(s)
    def test_reentrant_queue_bounded(self):
        import web_touch_cdp_stream as mod
        f,s=self.make();limit=mod.MAX_PENDING_BYTES
        try:
            mod.MAX_PENDING_BYTES=2;large(f,"index.pck","2",b"",b"123");self.assertTrue(s.errors);self.check_red(s)
        finally:mod.MAX_PENDING_BYTES=limit
    def test_small_original_utf8_text_body_exact(self):
        inv={n:dict(v) for n,v in INV.items()};text="actual UTF8 café";body=text.encode("utf-8")
        inv["index.html"]={"bytes":len(body),"sha256":hashlib.sha256(body).hexdigest()}
        f=Fake();s=InitialResponseStream(f,inv,BASE);valid(f,("index.html",));url=request(f,"index.html","0")
        f.bodies["0"]={"body":text,"base64Encoded":False}
        f.emit("responseReceived",{"requestId":"0","response":{"url":url,"status":200,"headers":{"Content-Length":str(len(body))}}})
        f.emit("dataReceived",{"requestId":"0","dataLength":len(body),"encodedDataLength":len(body)})
        f.emit("loadingFinished",{"requestId":"0","encodedDataLength":len(body)+120})
        e=[]
        with redirect_stdout(io.StringIO()):s.verify(e)
        self.assertEqual(e[0]["actual_sha256"],inv["index.html"]["sha256"])
    def test_small_sealed_cap_rejects_before_network(self):
        inv={n:dict(v) for n,v in INV.items()};inv["index.html"]["bytes"]=MAX_SMALL_BODY+1;f=Fake()
        with self.assertRaises(AssertionError):InitialResponseStream(f,inv,BASE)
        self.assertEqual(f.calls,[])
    def test_small_retrieval_requires_actual_loading_finished(self):
        f,s=self.make();valid(f,("index.html",));small(f,"index.html","0",finish=False);self.check_red(s)
        self.assertNotIn(("Network.getResponseBody",{"requestId":"0"}),f.calls)
    def test_small_returned_representation_cap(self):
        f,s=self.make();valid(f);f.bodies["0"]={"body":"a"*(4*((MAX_SMALL_BODY+2)//3)+1),"base64Encoded":True};self.check_red(s)
    def test_large_finished_without_stream_never_falls_back(self):
        f,s=self.make();valid(f,("index.wasm",));b=CONTENT["index.wasm"];url=request(f,"index.wasm","3")
        # Simulates actual Chrome already-finished error, e.g. previous tiny
        # WASM RED; no body retrieval permitted regardless of body length.
        send=f.send
        def fail(method,args):
            if method=="Network.streamResourceContent" and args["requestId"]=="3":raise RuntimeError("Request already finished")
            return send(method,args)
        f.send=fail;response(f,"index.wasm","3",url)
        f.emit("dataReceived",{"requestId":"3","dataLength":len(b),"encodedDataLength":len(b)})
        f.emit("loadingFinished",{"requestId":"3","encodedDataLength":len(b)+120})
        self.assertTrue(s.errors);self.check_red(s)
        self.assertNotIn(("Network.getResponseBody",{"requestId":"3"}),f.calls)
if __name__=="__main__":unittest.main(verbosity=2)
