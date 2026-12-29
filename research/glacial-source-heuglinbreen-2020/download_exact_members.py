import urllib.request,io,zipfile,struct,hashlib,zlib,json,pathlib,urllib.parse
URL="https://dataverse.no/api/access/datafile/188611";SIZE=2406219339;LIMIT=185_000_000
out=pathlib.Path("native-terrain-review/glacial-source-heuglinbreen-2020");out.mkdir(exist_ok=True)
total=0
def req(start,end):
 global total
 assert 0<=start<=end<SIZE and total+end-start+1<=LIMIT
 h={"User-Agent":"Mozilla/5.0","Range":f"bytes={start}-{end}","Accept-Encoding":"identity"}
 r=urllib.request.urlopen(urllib.request.Request(URL,headers=h),timeout=90)
 assert r.status==206 and r.headers.get("Content-Range")==f"bytes {start}-{end}/{SIZE}",(r.status,r.headers)
 return r
class RemoteZip(io.RawIOBase):
 def __init__(self):self.pos=0;self.cache=[]
 def readable(self):return True
 def seekable(self):return True
 def tell(self):return self.pos
 def seek(self,offset,whence=0):
  if whence==0:self.pos=offset
  elif whence==1:self.pos+=offset
  elif whence==2:self.pos=SIZE+offset
  assert 0<=self.pos<=SIZE
  return self.pos
 def read(self,n=-1):
  global total
  if n<0:n=SIZE-self.pos
  n=min(n,SIZE-self.pos)
  if not n:return b""
  start=self.pos;end=start+n-1
  for x,b in self.cache:
   if x<=start and end<x+len(b):
    self.pos+=n;return b[start-x:start-x+n]
  a=max(0,start-65536);z=min(SIZE-1,end+65536)
  assert z-a+1<1_000_000
  with req(a,z) as r:b=r.read(z-a+2)
  assert len(b)==z-a+1;total+=len(b);self.cache.append((a,b));self.pos+=n;return b[start-a:start-a+n]
metaurl="https://dataverse.no/api/datasets/:persistentId/?persistentId="+urllib.parse.quote("doi:10.18710/KLISS5")
m=json.load(urllib.request.urlopen(urllib.request.Request(metaurl,headers={"User-Agent":"Mozilla/5.0"}),timeout=60))["data"]["latestVersion"]
assert m["license"]["rightsIdentifier"]=="CC0-1.0" and m["versionState"]=="RELEASED"
archive=[x for x in m["files"] if x["dataFile"]["id"]==188611][0];assert archive["dataFile"]["filesize"]==SIZE and not archive["restricted"]
fields=m["metadataBlocks"]["citation"]["fields"];title=next(x["value"] for x in fields if x["typeName"]=="title");authors=[x["authorName"]["value"] for x in next(x["value"] for x in fields if x["typeName"]=="author")]
z0=RemoteZip();z=zipfile.ZipFile(z0);assert len(z.infolist())==35
stem="04_Models/OBJ/Heuglinbreen_Spring_2020_Model"
manifest={"dataset_doi":"10.18710/KLISS5","version":[m["versionNumber"],m["versionMinorNumber"]],"title":title,"authors":authors,"license":m["license"],"source_archive_id":188611,"source_archive_size":SIZE,"source_archive_url":URL,"official_archive_md5":archive["dataFile"]["checksum"]["value"],"full_archive_md5_verified":False,"exact_member CRC+SHA verified":True,"scope":"Representative genuine Svalbard, not Mt Everest. Exact stored ZIP member ranges only, not full archive.","files":[]}
for ext in (".mtl",".jpg",".obj"):
 x=z.getinfo(stem+ext);assert x.compress_type==zipfile.ZIP_STORED and x.file_size==x.compress_size
 z0.seek(x.header_offset);h=z0.read(30);assert h[:4]==b"PK\x03\x04";nl,el=struct.unpack_from("<HH",h,26);start=x.header_offset+30+nl+el;end=start+x.file_size-1
 name=pathlib.Path(x.filename).name;path=out/name;crc=0;sha=hashlib.sha256();n=0
 print("fetch exact member",name,x.file_size,"range",start,end,flush=True)
 with req(start,end) as response,path.open("wb") as dest:
  while True:
   b=response.read(1024*1024)
   if not b:break
   n+=len(b);total+=len(b);assert n<=x.file_size and total<=LIMIT;crc=zlib.crc32(b,crc);sha.update(b);dest.write(b)
 assert n==x.file_size and crc==x.CRC,(name,n,hex(crc),hex(x.CRC))
 manifest["files"].append({"member":x.filename,"size":n,"crc32":f"{crc:08x}","sha256":sha.hexdigest(),"official_byte_range":[start,end],"local_filename":name});print("verified",sha.hexdigest(),"CRC",f"{crc:08x}","actual transferred",total,flush=True)
manifest["total_range_bytes"]=total;(out/"SOURCE-MANIFEST.json").write_text(json.dumps(manifest,indent=2)+"\n")
print("ACTUAL BOUNDED RANGE TOTAL",total,"<=",LIMIT,flush=True)
