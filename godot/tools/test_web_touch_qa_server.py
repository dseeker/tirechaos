"""Deterministic QA server pacing controls. No browser/GPU/load claim."""
import hashlib,io,unittest
from web_touch_qa_server import copy_paced_large,verify_initial_large_pace,CHUNK_BYTES,INTER_CHUNK_DELAY_SECONDS

def expected(b):return {"bytes":len(b),"sha256":hashlib.sha256(b).hexdigest()}
class TestPace(unittest.TestCase):
    def make(self,name,b,records):
        source=io.BytesIO(b);writer=io.BytesIO();sleeps=[]
        copy_paced_large(source,writer,name,expected(b),records,sleep=sleeps.append,clock=lambda:1.)
        self.assertEqual(writer.getvalue(),b)
        self.assertEqual(sleeps,[INTER_CHUNK_DELAY_SECONDS]*(records[-1]["chunks"]-1))
        return writer
    def test_exact_pck_and_wasm_no_byte_change(self):
        rows=[];pck=bytes(range(256))*600;wasm=b"Z"*(CHUNK_BYTES+1)
        self.make("index.pck",pck,rows);self.make("index.wasm",wasm,rows)
        inv={"index.pck":expected(pck),"index.wasm":expected(wasm)}
        self.assertEqual(verify_initial_large_pace(rows,inv),rows)
        self.assertEqual([x["chunks"] for x in rows],[3,2])
    def test_nonprotected_not_paced(self):
        b=b"html";rows=[];w=io.BytesIO()
        with self.assertRaises(AssertionError):copy_paced_large(io.BytesIO(b),w,"index.html",expected(b),rows,sleep=lambda _:None)
        self.assertEqual(rows,[]);self.assertEqual(w.getvalue(),b"")
    def test_same_size_wrong_bytes_preserved_red(self):
        rows=[];w=io.BytesIO()
        with self.assertRaises(AssertionError):copy_paced_large(io.BytesIO(b"bad"),w,"index.pck",expected(b"yes"),rows,sleep=lambda _:None)
        self.assertFalse(rows[0]["complete"])
    def test_short_write_red(self):
        class Short(io.BytesIO):
            def write(self,b):return super().write(b[:-1])
        rows=[]
        with self.assertRaises(AssertionError):copy_paced_large(io.BytesIO(b"abc"),Short(),"index.wasm",expected(b"abc"),rows,sleep=lambda _:None)
        self.assertFalse(rows[0]["complete"])
    def test_missing_or_duplicate_initial_record_red(self):
        rows=[];pck=b"a";wasm=b"b";self.make("index.pck",pck,rows)
        inv={"index.pck":expected(pck),"index.wasm":expected(wasm)}
        with self.assertRaises(AssertionError):verify_initial_large_pace(rows,inv)
        self.make("index.wasm",wasm,rows);self.make("index.wasm",wasm,rows)
        with self.assertRaises(AssertionError):verify_initial_large_pace(rows,inv)
    def test_oversize_original_red(self):
        rows=[];w=io.BytesIO()
        with self.assertRaises(AssertionError):copy_paced_large(io.BytesIO(b"abc"),w,"index.pck",expected(b"ab"),rows,sleep=lambda _:None)
        self.assertEqual(w.getvalue(),b"");self.assertFalse(rows[0]["complete"])
if __name__=="__main__":unittest.main(verbosity=2)
