import json,sys,time
from urllib.request import urlopen
from urllib.parse import urlencode
phase=sys.argv[1]
for i in range(60):
    try:
        with urlopen('http://rtl-433:9001/health',timeout=2) as r:
            if json.load(r)['serviceIdentifier']=='rtl-433':break
    except OSError: time.sleep(.5)
else:raise RuntimeError('connector not ready')
v={'topic_prefix':'other' if phase=='denied' else 'lab','mqtt_username':'','mqtt_password':'','sample_seconds':4,'offline_after_seconds':30}
q=urlencode({'voucher':json.dumps(v),'page':1,'page_size':10})
with urlopen('http://rtl-433:9001/api/v1/plugin/device/list?'+q,timeout=15) as r:
    obj=json.load(r)
if phase=='denied':
    assert obj.get('code')!=200
    print('PASS unauthorized prefix rejected')
    sys.exit(0)
if phase=='empty':
    assert obj.get('code')!=200
    print('PASS disconnected broker rejected')
    sys.exit(0)
assert obj.get('code')==200, obj.get('code')
d=obj['data']; assert d['total']==1 and len(d['list'])==1,d
item=d['list'][0]; pc=json.loads(item['protocol_config']); data=json.loads(item['additional_info'])
assert pc['remote_id']=='Synthetic/17/1'
assert data['p_74656d70657261747572655f43']==0 and data['p_626174746572795f6f6b'] is False and data['p_68756d6964697479']==22,data
import pathlib
p=pathlib.Path('/lab/identity.json')
if phase=='ready':p.write_text(json.dumps(pc))
else:assert json.loads(p.read_text())==pc
print('PASS',phase,'exact identity, retained/other-topic rejection, zero and false')
