#!/usr/bin/env bash
# Test-only exact official Agent (v121 bytes), ephemeral signing root and a synthetic MQTT broker.
set -euo pipefail
[[ ${GITHUB_ACTIONS:-} == true && ${RUNNER_OS:-} == Linux && ${TP_RTL_AGENT_LAB:-} == 1 ]]
arch=amd64; [[ $(uname -m) != aarch64 ]] || arch=arm64
case "$arch" in amd64) agent_sha=baf9c6f92c012e97fe4797d029ffd16b3484ccbbcb097ff580699ccd08473656;; arm64) agent_sha=99882cf93a7d7e090ee0d76aa637538bc1a2d9590a690adae927149b63329c64;; esac
network="rtl-lab-${GITHUB_RUN_ID}-${GITHUB_RUN_ATTEMPT}"
fixture="$network-fixture"; image="$network:local"; fixture_image="$network-fixture:local"
work=$(mktemp -d); pid=; cid=
cleanup(){
  if [[ -z $cid && -f $work/candidate.id ]]; then cid=$(cat "$work/candidate.id"); fi
  [[ -z $pid ]] || { kill "$pid" 2>/dev/null || true; wait "$pid" 2>/dev/null || true; }
  [[ -z $cid ]] || docker rm -f "$cid" >/dev/null 2>&1 || true
  docker rm -f "$fixture" >/dev/null 2>&1 || true
  docker network rm "$network" >/dev/null 2>&1 || true
  docker image rm "$image" "$fixture_image" >/dev/null 2>&1 || true; rm -rf -- "$work"
}
trap cleanup EXIT
curl -fsSL --retry 3 "https://github.com/ThingsPanel/thingspanel-installer/releases/download/plugin-connectors-v1.0.21/tp-agent-linux-$arch" -o "$work/agent"
printf '%s  %s\n' "$agent_sha" "$work/agent" | sha256sum -c -
chmod 700 "$work/agent"
mkdir "$work/fixture" "$work/probe"; chmod 755 "$work/fixture" "$work/probe"
cp review/agent-install/fixture.go "$work/fixture/"
cp go.mod go.sum "$work/fixture/"
cat >"$work/fixture/Dockerfile" <<'DOCKER'
FROM golang:1.23.12-alpine AS build
WORKDIR /src
COPY go.mod go.sum ./
RUN go mod download
COPY fixture.go .
RUN CGO_ENABLED=0 go build -o /fixture fixture.go
FROM alpine:3.20
COPY --from=build /fixture /fixture
USER 65534:65534
ENTRYPOINT ["/fixture"]
DOCKER
docker build -t "$fixture_image" "$work/fixture"
cp review/agent-install/probe.py "$work/probe/"
touch "$work/probe/identity.json"; chmod 666 "$work/probe/identity.json" # Synthetic identifiers only, within private lab workdir.
docker build --pull -t "$image" .
docker pull python:3.12-alpine
image_id=$(docker image inspect --format '{{.Id}}' "$image")
docker save -o "$work/candidate.tar" "$image"
archive_sha=$(sha256sum "$work/candidate.tar" | awk '{print $1}')
archive_size=$(stat -c %s "$work/candidate.tar")
docker network create --internal --subnet 172.31.222.0/24 "$network" >/dev/null
start_fixture(){
  docker run -d --name "$fixture" --network "$network" --ip 172.31.222.10 --read-only --cap-drop ALL --security-opt no-new-privileges --user 65534:65534 "$fixture_image" >/dev/null
}
start_fixture
sleep 2
python - "$image_id" "$work/catalog.json" "$arch" "$agent_sha" "$archive_sha" "$archive_size" <<'PY'
import json,sys,time
from pathlib import Path
e=json.load(open('plugin-catalog-entry.example.json'))
e.update(image_id=sys.argv[1],version='0.0.1',image_platform='linux/'+sys.argv[3],image_archive_sha256=sys.argv[5],image_archive_size=int(sys.argv[6]))
e['env']=['CONNECTOR_SERVICE_IDENTIFIER=rtl-433','CONNECTOR_INSTANCE_ID=synthetic-rtl-agent','CONNECTOR_LISTEN_ADDR=:9001']
e['platform']['network_alias']='rtl-433'
e['env_user']={
    'MQTT_SOURCE_BROKER':{'description':'Explicit operator-approved test broker URI','pattern':'(?:tcp|ssl)://[a-zA-Z0-9.-]+:[0-9]{1,5}','required':True,'secret':False},
    'MQTT_SOURCE_ALLOWED_PREFIXES':{'description':'Exact operator-approved prefix list','pattern':'[a-zA-Z0-9_/-]+(?: *, *[a-zA-Z0-9_/-]+)*','required':True,'secret':False}}
Path(sys.argv[2]).write_text(json.dumps({'schema':'thingspanel.plugin-catalog.v1','version':'0.0.1-lab','target_platform':'linux/'+sys.argv[3],'agent_sha256':sys.argv[4],'published_at':int(time.time()),'release_tag':'plugin-connectors-v0.0.0','expires_at':int(time.time()+3600),'plugins':[e]}))
PY
openssl ecparam -name prime256v1 -genkey -noout -out "$work/lab-sign.key"
openssl ec -in "$work/lab-sign.key" -pubout -out "$work/lab-root.pem" >/dev/null 2>&1
openssl dgst -sha256 -sign "$work/lab-sign.key" -out "$work/catalog.json.sig" "$work/catalog.json"
rm -f "$work/lab-sign.key"
openssl dgst -sha256 -verify "$work/lab-root.pem" -signature "$work/catalog.json.sig" "$work/catalog.json"
openssl rand -hex 32 > "$work/token"; chmod 600 "$work/token"
"$work/agent" -state "$work/state.json" -init "$network"
"$work/agent" -state "$work/state.json" -socket "$work/agent.sock" -token-file "$work/token" -catalog "$work/catalog.json" -trust-root "$work/lab-root.pem" -network "$network" -secrets "$work/secrets.json" -docker-socket /var/run/docker.sock > "$work/agent.log" 2>&1 & pid=$!
for n in $(seq 1 30); do [[ ! -S "$work/agent.sock" ]] || break; sleep .2; done
[[ -S "$work/agent.sock" ]]
python - "$work" <<'PY'
import json,sys,subprocess
from pathlib import Path
w=Path(sys.argv[1]);token=(w/'token').read_text().strip()
identity='pri_'+'a'*16+'.'+'b'*32
header=w/'curl.conf';header.write_text('header = "Authorization: Bearer '+token+'"\nheader = "Content-Type: application/json"\n');header.chmod(0o600)
body=w/'request.json'
def call(path,payload,ok=True):
    body.write_text(json.dumps(payload));body.chmod(0o600)
    r=subprocess.run(['curl','-sS','--unix-socket',str(w/'agent.sock'),'--config',str(header),'--data-binary','@'+str(body),'http://localhost/v1/'+path],capture_output=True,check=True)
    obj=json.loads(r.stdout)
    if bool(obj.get('ok'))!=ok: raise RuntimeError('Unexpected Agent result: '+path+' '+str(obj.get('error','')))
    print('PASS Agent',path,'ok='+str(ok),flush=True);return obj
base={'instance':'rtl-433','generation':1,'request_key':'rtl-lab-1'}
entry=next(e for e in call('catalog',{})['catalog'] if e.get('id')=='rtl-433')
assert all(entry['env_user'][k]['required'] for k in ('MQTT_SOURCE_BROKER','MQTT_SOURCE_ALLOWED_PREFIXES'))
call('config-put',{'instance':'rtl-433','key':'UNDECLARED','value':'synthetic'},False)
call('accept-generation',base)
q=call('prepare',dict(base,profile='rtl-433',identity_token=identity,values={'MQTT_SOURCE_BROKER':'tcp://172.31.222.10:1883','MQTT_SOURCE_ALLOWED_PREFIXES':'lab'}))
assert q['preparation']['state']=='prepared'
(w/'candidate.id').write_text(q['preparation']['container_id'])
assert identity not in (w/'state.json').read_text()
call('grant',dict(base,grant_id='rtl-lab-grant',ttl_seconds=300));call('activate',base)
PY
cid=$(cat "$work/candidate.id")
python - "$cid" "$image_id" <<'PY'
import json,sys,subprocess
q=json.loads(subprocess.check_output(['docker','inspect',sys.argv[1]]))[0]
h=q['HostConfig'];assert q['Image']==sys.argv[2] and q['State']['Running'] and q['Config']['User']=='65534:65534' and h['ReadonlyRootfs'] and not h['Binds'] and not q['Mounts'] and not h['Privileged'] and h['CapDrop']==['ALL']
print('PASS exact candidate image, nonroot, read-only, no mounts')
PY
probe(){
 docker run --rm --network "$network" --read-only --cap-drop ALL --security-opt no-new-privileges --user 65534:65534 --mount type=bind,src="$work/probe",dst=/lab python:3.12-alpine python -B /lab/probe.py "$1"
}
probe ready
probe denied
docker rm -f "$fixture" >/dev/null
probe empty
start_fixture
sleep 2; probe recovered
curl -fsS --unix-socket "$work/agent.sock" --config "$work/curl.conf" -d '{"instance":"rtl-433","generation":1,"reason":"synthetic-review-complete"}' http://localhost/v1/revoke | python -c 'import json,sys; assert json.load(sys.stdin)["ok"]'
[[ $(docker inspect --format '{{.State.Running}}' "$cid") == false ]]
echo 'PASS exact official Agent, candidate archive, synthetic discovery/prefix denial/broker recovery/revoke; lab trust root only'
