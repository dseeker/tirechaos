"""Pure failure-injection tests for the CI gate, NOT gameplay test results."""
import copy
import unittest
import json
from pathlib import Path
from tempfile import TemporaryDirectory
from dataclasses import replace
from contextlib import redirect_stdout
import io
import os
import sys
from unittest.mock import patch
import run_campaign_qa as runner
from campaign_shard_plan import MAX_PLAN_BYTES, load_shard_plan, validate_plan
from run_campaign_qa import SUITES, SUMMARY_SCHEMA, registry_digest, select_suites, count_assertions
from validate_campaign_shards import validate

SHA="a"*40
N=4

def fake_summaries(plan=None):
    # Fabricated result manifests intentionally exercise gate logic only.
    # No such fixtures are uploaded as native gameplay evidence.
    result=[]
    for index in range(1,N+1):
        suites=select_suites(shard=(index,N),plan=plan)
        rows=[{"suite":s[0],"status":"pass","assertions":2,"trace_validations":1,"seconds":.01} for s in suites]
        result.append({"schema":SUMMARY_SCHEMA,"source_commit":SHA,"registry_sha256":registry_digest(),
                       "selection":"shard","shard_index":index,"shard_count":N,"suites":len(rows),
                       "passed":len(rows),"assertions":len(rows)*2,"trace_validations":len(rows),"results":rows})
        if plan is not None:
            result[-1]["partition_plan_sha256"]=plan.sha256
            result[-1]["workers_per_shard"]=plan.workers_per_shard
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

    def plan_data(self):
        # The checked-in performance plan is exact for v0.4.4. A future
        # registry edit must fail closed if that plan is explicitly selected,
        # but must NOT break ordinary/default QA. Pure gate tests can exercise
        # a synthetic current partition; never use it as performance evidence.
        data=json.loads(Path(__file__).with_name("native-shard-plan-v044.json").read_text())
        if data["registry_sha256"]!=registry_digest():
            data={"schema":1,"registry_sha256":registry_digest(),"shard_count":N,"workers_per_shard":3,
                  "assignments":[list(reversed([s[0] for s in select_suites(shard=(i,N))])) for i in range(1,N+1)]}
        return data

    def current_plan(self):
        return validate_plan(self.plan_data(),registry_digest(),[s[0] for s in SUITES])

    def test_explicit_plan_exact_current_registry_unmodified_arguments(self):
        plan=self.current_plan()
        committed=Path(__file__).with_name("native-shard-plan-v044.json")
        raw=json.loads(committed.read_text())
        if raw["registry_sha256"]==registry_digest():
            self.assertEqual(load_shard_plan(committed,registry_digest(),[s[0] for s in SUITES]),plan)
            self.assertEqual(plan.sha256,"1df02b433f1780841a1eaa118476c68fdf7521651cbe9fe82b192d719b3d40bc")
            self.assertEqual([len(s) for s in plan.assignments],[67,69,68,69])
        else:
            with self.assertRaises(ValueError):
                load_shard_plan(committed,registry_digest(),[s[0] for s in SUITES])
        by_name={s[0]:s for s in SUITES}
        for index,assignment in enumerate(plan.assignments,1):
            self.assertEqual(select_suites(shard=(index,N),plan=plan),[by_name[n] for n in assignment])
        merged=validate(fake_summaries(plan),SHA,N,plan)
        self.assertEqual([r["suite"] for r in merged["results"]],[s[0] for s in SUITES])
        self.assertEqual(merged["partition_plan_sha256"],plan.sha256)
        self.assertEqual(merged["workers_per_shard"],3)
        self.assertEqual(merged["assertions"],len(SUITES)*2)
        default=validate(fake_summaries(),SHA,N)
        self.assertNotIn("partition_plan_sha256",default)
        self.assertNotIn("workers_per_shard",default)
        for index in range(1,N+1):
            self.assertEqual(select_suites(shard=(index,N)),SUITES[index-1::N])

    def test_plan_rejects_bad_fields_duplicate_omitted_order_and_type(self):
        names=[s[0] for s in SUITES]
        data=self.plan_data()
        cases=[
            lambda d:d.update(schema=True),
            lambda d:d.update(extra=True),
            lambda d:d.pop("schema"),
            lambda d:d.update(registry_sha256="bad"),
            lambda d:d.update(shard_count=3),
            lambda d:d.update(shard_count=True),
            lambda d:d.update(workers_per_shard=4),
            lambda d:d.update(workers_per_shard=True),
            lambda d:d["assignments"].pop(),
            lambda d:d["assignments"].__setitem__(0,[]),
            lambda d:d["assignments"].__setitem__(0,"not-a-list"),
            lambda d:d["assignments"][0].append(d["assignments"][0][0]),
            lambda d:d["assignments"][0].append(d["assignments"][1][0]),
            lambda d:d["assignments"][0].pop(),
            lambda d:d["assignments"][0].__setitem__(0,"unknown"),
            lambda d:d["assignments"][0].__setitem__(0,None),
        ]
        for change in cases:
            with self.subTest(case=change):
                wrong=copy.deepcopy(data)
                change(wrong)
                with self.assertRaises(ValueError):
                    validate_plan(wrong,registry_digest(),names)
        # Reordering a valid entire plan is allowed only with a DIFFERENT
        # exact digest; the runner and aggregator must agree on ordering.
        reordered=copy.deepcopy(data)
        reordered["assignments"][0][0],reordered["assignments"][0][1]=reordered["assignments"][0][1],reordered["assignments"][0][0]
        other=validate_plan(reordered,registry_digest(),names)
        self.assertNotEqual(other.sha256,self.current_plan().sha256)
        with self.assertRaises(ValueError):
            validate(fake_summaries(self.current_plan()),SHA,N,other)

    def test_plan_strict_json_file_bound_and_missing(self):
        names=[s[0] for s in SUITES]
        raw=(json.dumps(self.plan_data(),indent=2)+"\n").encode()
        with TemporaryDirectory() as td:
            f=Path(td)/"plan.json"
            cases=[b"{",b"\xff",b" "* (MAX_PLAN_BYTES+1),b'{"schema":1,"schema":1}',b'{"schema":NaN}',
                   raw.replace(b'"schema": 1,',b'"schema": 1, "schema": 1,',1)]
            for data in cases:
                with self.subTest(data=data[:30]):
                    f.write_bytes(data)
                    with self.assertRaises(ValueError):
                        load_shard_plan(f,registry_digest(),names)
            with self.assertRaises(ValueError):
                load_shard_plan(Path(td)/"absent.json",registry_digest(),names)
            f.write_bytes(raw)
            self.assertEqual(load_shard_plan(f,registry_digest(),names),self.current_plan())

    def test_future_registry_edit_does_not_change_default_gate(self):
        # Explicit historical plan fails for changed names/registry; ordinary
        # partition still follows exact current SUITES. This is a gate unit
        # test only, not a change to the actual suite registry.
        committed=Path(__file__).with_name("native-shard-plan-v044.json")
        SUITES.append(("future-suite-test-only","not-real-script",[],None))
        try:
            with self.assertRaises(ValueError):
                load_shard_plan(committed,registry_digest(),[s[0] for s in SUITES])
            self.assertEqual(validate(fake_summaries(),SHA,N)["passed"],len(SUITES))
            synthetic=self.current_plan()
            self.assertEqual(validate(fake_summaries(synthetic),SHA,N,synthetic)["passed"],len(SUITES))
        finally:
            SUITES.pop()

    def test_runner_cli_wires_explicit_plan_to_order_and_optional_summary(self):
        # Pure orchestration fixture, not a single real gameplay assertion.
        # The existing actual old manifests are checked separately.
        def fake_suite(s,*_args):
            return {"suite":s[0],"status":"pass","assertions":2,"trace_validations":1,"seconds":.01}
        p=self.current_plan()
        with TemporaryDirectory() as td:
            path=Path(td)/"test-only-plan.json"
            path.write_text(json.dumps(self.plan_data()))
            for arm,plan in (("default",None),("explicit",p)):
                out=Path(td)/arm
                args=["run_campaign_qa.py","--out",str(out),"--jobs","3","--shard","1/4"]
                if plan is not None:args+=["--shard-plan",str(path)]
                with patch.object(sys,"argv",args),patch.dict(os.environ),patch.object(runner,"run_logged"),patch.object(runner,"run_suite",side_effect=fake_suite),patch.object(runner,"source_commit",return_value=SHA),redirect_stdout(io.StringIO()):
                    self.assertEqual(runner.main(),0)
                actual=json.loads((out/"summary.json").read_text())
                self.assertEqual(actual,fake_summaries(plan)[0])

    def test_explicit_plan_invalid_selectors_and_forged_object(self):
        plan=self.current_plan()
        for kwargs in ({"plan":plan},{"only":[SUITES[0][0]],"plan":plan},
                       {"shard":(1,2),"plan":plan},{"shard":(1,N),"plan":replace(plan,sha256="wrong")},
                       {"shard":(1,N),"plan":replace(plan,assignments=None)}):
            with self.subTest(kwargs=kwargs),self.assertRaises(ValueError):
                select_suites(**kwargs)

    def test_explicit_plan_mixed_mismatch_and_order_fail_closed(self):
        plan=self.current_plan()
        with self.assertRaises(ValueError):
            validate(fake_summaries(plan),SHA,N)
        with self.assertRaises(ValueError):
            validate(fake_summaries(),SHA,N,plan)
        cases=[
            lambda xs:xs.__setitem__(0,fake_summaries()[0]),
            lambda xs:xs[0].pop("partition_plan_sha256"),
            lambda xs:xs[0].update(partition_plan_sha256="bad"),
            lambda xs:xs[0].pop("workers_per_shard"),
            lambda xs:xs[0].update(workers_per_shard=True),
            lambda xs:xs[0].update(workers_per_shard=2),
            lambda xs:xs[0]["results"].reverse(),
            lambda xs:xs[0]["results"].pop(),
            lambda xs:xs[0]["results"].append(xs[1]["results"][0]),
            lambda xs:xs[0].update(source_commit="b"*40),
            lambda xs:xs[0].update(registry_sha256="bad"),
            lambda xs:xs[0]["results"][0].update(assertions=0),
            lambda xs:xs[0]["results"][0].update(status="fail"),
        ]
        for change in cases:
            with self.subTest(case=change):
                wrong=fake_summaries(plan)
                change(wrong)
                with self.assertRaises(ValueError):
                    validate(wrong,SHA,N,plan)
        wrong=fake_summaries()
        wrong[0]["partition_plan_sha256"]=None
        with self.assertRaises(ValueError):
            validate(wrong,SHA,N)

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
