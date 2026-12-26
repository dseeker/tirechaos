"""Pure failure-injection tests for the CI gate, NOT gameplay test results."""
import copy
import unittest
from run_campaign_qa import SUITES, SUMMARY_SCHEMA, registry_digest, select_suites, count_assertions
from validate_campaign_shards import validate

SHA="a"*40
N=4

def fake_summaries():
    # Fabricated result manifests intentionally exercise gate logic only.
    # No such fixtures are uploaded as native gameplay evidence.
    result=[]
    for index in range(1,N+1):
        suites=select_suites(shard=(index,N))
        rows=[{"suite":s[0],"status":"pass","assertions":2,"trace_validations":1,"seconds":.01} for s in suites]
        result.append({"schema":SUMMARY_SCHEMA,"source_commit":SHA,"registry_sha256":registry_digest(),
                       "selection":"shard","shard_index":index,"shard_count":N,"suites":len(rows),
                       "passed":len(rows),"assertions":len(rows)*2,"trace_validations":len(rows),"results":rows})
    return result

class CampaignShardGate(unittest.TestCase):
    def test_partition_covers_registry_exactly(self):
        for count in (1,2,4,7,len(SUITES)):
            selected=[s[0] for i in range(1,count+1) for s in select_suites(shard=(i,count))]
            self.assertCountEqual(selected,[s[0] for s in SUITES])
        merged=validate(fake_summaries(),SHA,N)
        self.assertEqual(merged["suites"],len(SUITES))
        self.assertEqual(merged["passed"],len(SUITES))
        self.assertEqual(merged["assertions"],len(SUITES)*2)

    def test_incomplete_or_wrong_manifest_fails_closed(self):
        cases=[
            lambda xs:xs.pop(),
            lambda xs:xs[0]["results"].pop(),
            lambda xs:xs[0]["results"].append(xs[0]["results"][0]),
            lambda xs:xs[0].update(shard_index=2),
            lambda xs:xs[0].update(source_commit="b"*40),
            lambda xs:xs[0].update(registry_sha256="bad"),
            lambda xs:xs[0].update(selection="only"),
            lambda xs:xs[0].update(schema=-1),
            lambda xs:xs[0]["results"][0].update(status="fail"),
            lambda xs:xs[0]["results"][0].update(assertions=0),
            lambda xs:xs[0]["results"][0].update(trace_validations=None),
            lambda xs:xs[0]["results"][0].update(seconds=float("nan")),
            lambda xs:xs[0].update(assertions=0),
            lambda xs:xs[0].update(trace_validations=0),
            lambda xs:xs[0]["results"][0].update(suite="not-real"),
        ]
        for change in cases:
            with self.subTest(case=change):
                manifest=copy.deepcopy(fake_summaries())
                change(manifest)
                with self.assertRaises(ValueError):
                    validate(manifest,SHA,N)

    def test_unknown_duplicate_and_mixed_selectors(self):
        name=SUITES[0][0]
        for kwargs in ({"only":["not-real"]},{"only":[name,name]},
                       {"only":[name],"shard":(1,2)},{"shard":(0,4)},{"shard":(5,4)}):
            with self.subTest(kwargs=kwargs), self.assertRaises(ValueError):
                select_suites(**kwargs)

    def test_assertions_fail_closed_even_with_zero_process_exit(self):
        self.assertEqual(count_assertions("PASS one\nPASS two\n"),2)
        self.assertEqual(count_assertions("PASS one\n300 assertions, 0 failures\n"),300)
        for log in ("PASS one\nFAIL two\n", "PASS one\nFAIL: two\n",
                    "PASS one\n2 assertions, 1 failure\n", "no evidence"):
            with self.subTest(log=log), self.assertRaises(RuntimeError):
                count_assertions(log)

if __name__=="__main__":
    unittest.main()
