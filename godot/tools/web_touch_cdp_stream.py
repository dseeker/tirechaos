"""Exact initial CDP response byte witnesses. No body refetch or header-only proof.

Official ChromeDevTools Network.streamResourceContent returns bufferedData and
later Network.dataReceived.data. Match both, in order, to the actual request.
https://chromedevtools.github.io/devtools-protocol/tot/Network/#method-streamResourceContent
"""
from __future__ import annotations
import base64, hashlib, math, time
from urllib.parse import urlsplit, unquote

PROTECTED=("index.html","index.js","index.pck","index.wasm")
SMALL=("index.html","index.js")
LARGE=("index.pck","index.wasm")
MAX_SMALL_BODY=1024*1024
MAX_PENDING_BYTES=16*1024*1024
MAX_TOTAL_BUFFER=64*1024*1024
MAX_RESOURCE_BUFFER=32*1024*1024

class InitialResponseStream:
    def __init__(self,cdp,inventory,base,*,clock=time.monotonic):
        self.cdp=cdp;self.inventory={name:dict(inventory[name]) for name in PROTECTED}
        assert all(0<self.inventory[n]["bytes"]<=MAX_SMALL_BODY for n in SMALL),("tiny sealed response exceeds 1MiB hard cap",self.inventory)
        self.base=urlsplit(base);self.clock=clock;self.started=clock()
        assert self.base.scheme in ("http","https") and self.base.path.endswith("/")
        self.rows={};self.by_name={};self.errors=[];self.closed=False;self.verified_at=None
        for name,handler in (("requestWillBeSent",self._request),("responseReceived",self._response),("dataReceived",self._data),("loadingFinished",self._finished),("loadingFailed",self._failed),("requestServedFromCache",self._cached)):
            def guarded(event, fn=handler, name=name):
                if self.closed:return
                try:fn(event)
                except Exception as exc:
                    self.errors.append({"event":name,"request_id":event.get("requestId"),"error":repr(exc)})
            cdp.on("Network."+name,guarded)
        cdp.send("Network.enable",{"maxTotalBufferSize":MAX_TOTAL_BUFFER,"maxResourceBufferSize":MAX_RESOURCE_BUFFER})

    def _name(self,url):
        x=urlsplit(url)
        if (x.scheme,x.netloc)!=(self.base.scheme,self.base.netloc):return None
        name=unquote(x.path)
        if not name.startswith(self.base.path):return None
        name=name[len(self.base.path):] or "index.html"
        return name if name in self.inventory else None

    def _request(self,event):
        rid=event["requestId"];request=event["request"]
        name=self._name(request["url"])
        if rid in self.rows:raise AssertionError(("duplicate or redirected protected request",rid,name))
        if not name:return
        assert name not in self.by_name,("duplicate initial request",name,rid,self.by_name.get(name))
        assert not event.get("redirectResponse") and request["method"]=="GET",("redirect/non-GET",name,request)
        row={"name":name,"request_id":rid,"url":request["url"],"requested":self.clock(),
             "response":None,"response_at":None,"stream_enabled":False,"stream_pending":False,"small_retrieved":False,
             "buffered":None,"pending":[],"pending_bytes":0,"max_pending_bytes":0,"data_events":0,
             "stream_events":0,"nonstream_events":0,"event_data_bytes":0,"nonstream_data_bytes":0,
             "stream_byte_count":0,"byte_count":0,"max_chunk_bytes":0,"finished":False,
             "failed":False,"cached":False,"hash":hashlib.sha256(),"finish_at":None,"finished_info":None}
        self.rows[rid]=row;self.by_name[name]=rid

    def _decode(self,value):
        assert isinstance(value,str),"missing actual base64 bytes"
        return base64.b64decode(value,validate=True)

    def _append(self,row,chunk):
        assert row["byte_count"]+len(chunk)<=self.inventory[row["name"]]["bytes"],("oversize body",row["name"],row["byte_count"],len(chunk))
        row["hash"].update(chunk);row["byte_count"]+=len(chunk)

    def _response(self,event):
        rid=event["requestId"];response=event["response"];name=self._name(response["url"])
        if rid not in self.rows:
            assert name is None,("protected response without actual request",rid,name)
            return
        row=self.rows[rid]
        assert name==row["name"] and response["url"]==row["url"],("redirect/mismatched URL",row["url"],response["url"])
        assert row["response"] is None and not row["cached"],("duplicate or cached response",rid)
        assert response["status"]==200 and not any(response.get(k,False) for k in ("fromDiskCache","fromServiceWorker","fromPrefetchCache")),("not initial uncached HTTP 200",response)
        headers={k.lower():str(v) for k,v in response["headers"].items()}
        assert headers.get("content-encoding","identity").lower()=="identity" and int(headers["content-length"])==self.inventory[name]["bytes"],("unexpected encoded body or length",name,headers)
        row["response"]={"status":response["status"],"headers":headers,"protocol":response.get("protocol")}
        row["response_at"]=self.clock()
        # Tiny original HTML/JS can finish before the experimental streaming
        # command. They are the ONLY allowlisted bounded same-request bodies.
        # Large WASM/PCK never take this path, even if streaming fails.
        if name in SMALL:return
        assert name in LARGE
        row["stream_pending"]=True
        # The responseReceived callback runs while the original request is
        # still in flight. CDP may deliver streaming chunks reentrantly before
        # the command reply, so retain only a bounded prefix queue. No second
        # request and no Network.getResponseBody fallback.
        reply=self.cdp.send("Network.streamResourceContent",{"requestId":rid})
        front=self._decode(reply["bufferedData"])
        row["buffered"]=len(front);assert len(front)<=MAX_RESOURCE_BUFFER,("unbounded buffered response",name,len(front))
        self._append(row,front)
        for chunk in row["pending"]:self._append(row,chunk)
        row["pending"].clear();row["pending_bytes"]=0
        row["stream_pending"]=False;row["stream_enabled"]=True

    def _data(self,event):
        rid=event["requestId"]
        if rid not in self.rows:return
        row=self.rows[rid]
        assert not row["finished"],("data after loadingFinished",rid)
        length=event["dataLength"];assert isinstance(length,int) and length>=0
        row["data_events"]+=1;row["event_data_bytes"]+=length
        if "data" not in event:
            # Browser may already have buffered these bytes before streaming
            # was enabled. They must be exactly accounted for by bufferedData.
            row["nonstream_events"]+=1;row["nonstream_data_bytes"]+=length
            return
        assert row["stream_pending"] or row["stream_enabled"],("unexpected streaming data before enabling",rid)
        chunk=self._decode(event["data"]);assert len(chunk)==length,("CDP chunk dataLength mismatch",rid,length,len(chunk))
        row["stream_events"]+=1;row["stream_byte_count"]+=len(chunk)
        row["max_chunk_bytes"]=max(row["max_chunk_bytes"],len(chunk))
        if row["stream_pending"]:
            row["pending_bytes"]+=len(chunk)
            assert row["pending_bytes"]<=MAX_PENDING_BYTES,("reentrant queue exceeds bound",rid)
            row["max_pending_bytes"]=max(row["max_pending_bytes"],row["pending_bytes"])
            row["pending"].append(chunk)
        else:self._append(row,chunk)

    def _finished(self,event):
        rid=event["requestId"]
        if rid not in self.rows:return
        row=self.rows[rid];assert not row["finished"] and not row["failed"]
        row["finished"]=True;row["finish_at"]=self.clock()
        row["finished_info"]={k:event[k] for k in ("encodedDataLength","encodedBodyLength") if k in event}

    def _failed(self,event):
        rid=event["requestId"]
        if rid not in self.rows:return
        row=self.rows[rid];row["failed"]=True
        raise AssertionError(("actual loadingFailed",row["name"],event.get("errorText"),event))

    def _cached(self,event):
        rid=event["requestId"]
        if rid not in self.rows:return
        row=self.rows[rid];row["cached"]=True
        raise AssertionError(("actual cache hit, not initial network response",row["name"]))

    def _retrieve_small_finished(self,row):
        name=row["name"];rid=row["request_id"];expected=self.inventory[name]["bytes"]
        assert name in SMALL and 0<expected<=MAX_SMALL_BODY and row["response"] and row["response"]["status"]==200
        assert row["finished"] and not row["failed"] and not row["cached"] and not row["small_retrieved"]
        assert row["event_data_bytes"]==expected and row["nonstream_data_bytes"]==expected and not row["stream_events"] and not row["stream_enabled"] and not row["stream_pending"]
        # The same immutable browser requestId, not a second request.
        # Bound both expected size and returned representation before decode.
        body=self.cdp.send("Network.getResponseBody",{"requestId":rid})
        assert isinstance(body.get("body"),str) and isinstance(body.get("base64Encoded"),bool)
        raw=body["body"]
        if body["base64Encoded"]:
            assert len(raw)<=4*((MAX_SMALL_BODY+2)//3),("tiny body representation exceeds 1MiB bound",name)
            value=self._decode(raw)
        else:
            assert len(raw)<=MAX_SMALL_BODY,("tiny text representation exceeds 1MiB bound",name)
            value=raw.encode("utf-8")
        assert len(value)<=MAX_SMALL_BODY and len(value)==expected,("tiny actual body length mismatch",name,len(value),expected)
        self._append(row,value);row["small_retrieved"]=True

    def snapshot(self):
        rows=[]
        for name in PROTECTED:
            if name not in self.by_name:continue
            r=self.rows[self.by_name[name]]
            rows.append({"path":name,"request_id":r["request_id"],"url":r["url"],
                 "actual_status":r["response"]["status"] if r["response"] else None,
                 "actual_sha256":r["hash"].hexdigest(),"actual_bytes":r["byte_count"],"expected":self.inventory[name],
                 "method":("CDP Network.getResponseBody bounded same original request" if name in SMALL else "CDP Network.streamResourceContent + dataReceived"),"buffered_bytes":r["buffered"],"small_body_retrieved":r["small_retrieved"],"small_body_hard_cap":MAX_SMALL_BODY if name in SMALL else None,
                 "streamed_bytes":r["stream_byte_count"],"data_event_bytes":r["event_data_bytes"],
                 "unstreamed_event_bytes":r["nonstream_data_bytes"],"data_events":r["data_events"],
                 "stream_events":r["stream_events"],"unstreamed_events":r["nonstream_events"],
                 "max_chunk_bytes":r["max_chunk_bytes"],"max_pending_bytes":r["max_pending_bytes"],
                 "stream_enabled":r["stream_enabled"],"pending_bytes":r["pending_bytes"],
                 "loading_finished":r["finished"],"loading_failed":r["failed"],"cached":r["cached"],
                 "loading_finished_actual":r["finished_info"],
                 "request_to_finished_s":r["finish_at"]-r["requested"] if r["finish_at"] is not None else None})
        return {"actual_browser_response_sha256":rows,"stream_errors":list(self.errors),"elapsed_s":(self.verified_at if self.verified_at is not None else self.clock())-self.started}

    def verify(self,evidence):
        # Preserve partial per-resource actual byte/hash witnesses even on
        # strict failure. Do not silently downgrade to server/file hashes.
        # Retrieve ONLY completed small original responses, once. Even when
        # a large-stream arm failed, preserve any complete actual small proof.
        for name in SMALL:
            if name not in self.by_name:continue
            row=self.rows[self.by_name[name]]
            try:self._retrieve_small_finished(row)
            except Exception as exc:self.errors.append({"event":"boundedOriginalBody","request_id":row["request_id"],"error":repr(exc)})
        report=self.snapshot();evidence.extend(report["actual_browser_response_sha256"])
        assert not self.errors,("CDP response streaming failed",report)
        assert set(self.by_name)==set(PROTECTED),("missing actual initial request",report)
        for info in evidence:
            r=self.rows[info["request_id"]];n=info["expected"]["bytes"]
            assert r["finished"] and not r["failed"] and not r["cached"] and not r["stream_pending"] and not r["pending"],("incomplete actual response",info)
            assert info["actual_status"]==200 and info["actual_sha256"]==info["expected"]["sha256"] and info["actual_bytes"]==n,("actual byte/hash mismatch",info)
            if info["path"] in SMALL:
                assert r["small_retrieved"] and not r["stream_enabled"] and info["buffered_bytes"] is None and info["streamed_bytes"]==0 and info["data_event_bytes"]==n and info["unstreamed_event_bytes"]==n and n<=MAX_SMALL_BODY,("actual small-body accounting mismatch",info)
            else:
                assert info["path"] in LARGE and r["stream_enabled"] and not r["small_retrieved"] and info["buffered_bytes"]+info["streamed_bytes"]==n and info["data_event_bytes"]==n and info["buffered_bytes"]==info["unstreamed_event_bytes"],("actual stream event accounting mismatch",info)
            encoded=(r["finished_info"] or {}).get("encodedBodyLength")
            if encoded is not None:assert math.isfinite(encoded) and encoded==n,("actual encoded body length mismatch",info)
        assert len(evidence)==4
        self.verified_at=self.clock();self.closed=True # Initial witness complete; same-origin restarts unchanged.
        print("Exact initial CDP bounded-small + streamed-large response body hashes verified",[(x["path"],x["actual_bytes"],x["buffered_bytes"],x["streamed_bytes"]) for x in evidence],flush=True)
        return self.snapshot()
