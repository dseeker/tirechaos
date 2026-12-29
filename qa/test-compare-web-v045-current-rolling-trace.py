"""Small synthetic row comparison tests, not actual game evidence."""
import importlib.util
from pathlib import Path
import unittest

p=Path(__file__).with_name("compare-web-v045-current-rolling-trace.py")
spec=importlib.util.spec_from_file_location("trace_compare",p)
m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)

class FirstDivergence(unittest.TestCase):
    def test_exact(self):
        rows=[{"tick":1,"camera":2},{"tick":2,"camera":3}]
        self.assertIsNone(m.first_different(rows,rows,("camera",)))
    def test_changed_field_and_length(self):
        a=[{"tick":1,"camera":2},{"tick":2,"camera":3}]
        b=[{"tick":1,"camera":2},{"tick":2,"camera":4}]
        result=m.first_different(a,b,("camera",))
        self.assertEqual(result["index"],1)
        self.assertEqual(result["fields"],["camera"])
        self.assertEqual(m.first_different(a,a[:1],("camera",))["different_lengths"],[2,1])

if __name__=="__main__":
    unittest.main()
