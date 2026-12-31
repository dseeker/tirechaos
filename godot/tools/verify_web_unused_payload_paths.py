#!/usr/bin/env python3
"""Compare exact actual Web pack path receipts before and after exclusion."""
import pathlib,sys,re,json
ref=json.loads(pathlib.Path(sys.argv[1]).read_text())
log=pathlib.Path(sys.argv[2]).read_text()
new=set(x.strip() for x in re.findall(r'Storing File: (res://[^\x1b\r\n]+)',log))
old=set(ref['paths']);expected=set(ref['expected_removed_paths'])
removed=old-new;added=new-old
report={'source_reference':ref['source'],'old_actual_pack_bytes':ref['old_actual_pack_bytes'],'new_actual_pack_bytes':pathlib.Path(sys.argv[3]).stat().st_size,'old_paths':len(old),'new_paths':len(new),'removed':sorted(removed),'added':sorted(added),'unexpected_removed':sorted(removed-expected),'expected_but_retained':sorted(expected-removed)}
print(json.dumps(report,indent=2))
assert removed==expected and not added,report
assert report['new_actual_pack_bytes']<=167772160 and report['new_actual_pack_bytes']<report['old_actual_pack_bytes'],report
