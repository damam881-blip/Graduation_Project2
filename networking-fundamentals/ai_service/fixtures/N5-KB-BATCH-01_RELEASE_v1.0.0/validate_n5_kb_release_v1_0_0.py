import csv, hashlib, json, re
from pathlib import Path
ROOT = Path(__file__).parent
EN = ROOT / 'N5-KB-BATCH-01_EN_approved_v1.0.0.jsonl'
AR = ROOT / 'N5-KB-BATCH-01_AR_approved_v1.0.0.jsonl'
REG = ROOT / 'N5-KB-SOURCE-REGISTRY_v7_frozen.csv'
MAN = ROOT / 'N5-KB-RELEASE-MANIFEST_v1.0.0.json'
EXPECTED = ['KU-NET-001','KU-NET-002','KU-NET-003','KU-IP-001','KU-SUBNET-001']
POLICY = {'corpus':'shared_networking_kb','lessonContext':'boost_only','hardFilterByCurrentLesson':False}
def load(p): return [json.loads(x) for x in p.read_text(encoding='utf-8').splitlines() if x.strip()]
def digest(r):
    body={k:v for k,v in r.items() if k!='checksum'}
    return hashlib.sha256(json.dumps(body,ensure_ascii=False,sort_keys=True,separators=(',',':')).encode()).hexdigest()
en, ar = load(EN), load(AR)
with REG.open(encoding='utf-8-sig',newline='') as f: registry=list(csv.DictReader(f))
ids={x['source_id'] for x in registry}
assert len(en)==len(ar)==5
assert [x['unitId'] for x in en]==EXPECTED and [x['unitId'] for x in ar]==EXPECTED
assert len(registry)==34 and len(ids)==34
for rows,lang in ((en,'en'),(ar,'ar')):
  for r in rows:
    assert r['language']==lang and r['unitVersion']==2 and type(r['unitVersion']) is int
    assert r['contentStatus']=='approved' and r['approvalStatus']=='approved'
    assert r['schemaVersion']=='n5-knowledge-unit.v1'
    assert r['retrievalPolicy']==POLICY
    assert digest(r)==r['checksum']
    for ref in r.get('sourceRefs',[]):
      sid=ref.get('sourceId') if isinstance(ref,dict) else ref
      assert sid in ids
    for s in r['sections']:
      assert s.get('sourceRefs')
      for ref in s['sourceRefs']:
        sid=ref.get('sourceId') if isinstance(ref,dict) else ref
        assert sid in ids
    blob=json.dumps(r,ensure_ascii=False).lower()
    for token in ('correctoptionid','correctanswer','quizbank','checkpoint','bankanswers','gradingpayload'):
      assert token not in blob, (r['unitId'],token)
for e,a in zip(en,ar):
  assert e['unitId']==a['unitId']
  assert [s['sectionId'] for s in e['sections']]==[s['sectionId'] for s in a['sections']]
manifest=json.loads(MAN.read_text(encoding='utf-8'))
assert manifest['releaseStatus']=='frozen' and manifest['approvalStatus']=='approved'
assert manifest['retrievalIndexBuilt'] is False and manifest['productionExportPerformed'] is False
print('PASS: approved frozen release; 5 EN + 5 AR; bilingual parity; unitVersion=2; record SHA-256; 34 unique registry sources; unit/section source links; shared retrieval policy; no assessment leakage; no BM25/index or N3 export performed.')
