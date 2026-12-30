package main

import (
	"context"
	"fmt"
	mqtt "github.com/eclipse/paho.mqtt.golang"
	broker "github.com/mochi-mqtt/server/v2"
	"github.com/mochi-mqtt/server/v2/hooks/auth"
	"github.com/mochi-mqtt/server/v2/listeners"
	sdk "github.com/thingspanel/device-connector-sdk-go"
	"net"
	"testing"
	"time"
)

func TestFreshRadioIdentity(t *testing.T) {
	now := time.Now()
	mk := func(id int, at time.Time) receivedFrame {
		d := parseFrames("a", []frame{{"a/events", []byte(fmt.Sprintf(`{"model":"Ambientweather-F007TH","id":%d,"channel":1,"temperature_C":0,"humidity":22,"battery_ok":false,"button":1}`, id)), false}})
		if len(d) != 1 {
			t.Fatal(d)
		}
		return receivedFrame{d: d[0], at: at}
	}
	since := now.Add(-2 * time.Minute)
	valid := mk(17, now.Add(-time.Minute))
	if deviceNumber("a/"+valid.d.ID) == deviceNumber("a/"+mk(18, now).d.ID) {
		t.Fatal("changed house code aliased")
	}
	data, at := freshData([]receivedFrame{mk(17, now.Add(-3*time.Minute)), valid, mk(18, now)}, valid.d.ID, since, now, 3*time.Minute)
	if len(data) != 3 || data[fieldName("temperature_C")] != 0.0 || data[fieldName("battery_ok")] != false || at != valid.at {
		t.Fatal(data, at)
	}
	if data, _ := freshData([]receivedFrame{valid}, valid.d.ID, since, now, time.Minute); len(data) != 0 {
		t.Fatal("expired")
	}
	if data, _ := freshData([]receivedFrame{valid}, valid.d.ID, now, now, 3*time.Minute); len(data) != 0 {
		t.Fatal("pre-binding replay")
	}
}
func TestSlowMQTT(t *testing.T) {
	l, e := net.Listen("tcp", "127.0.0.1:0")
	if e != nil {
		t.Fatal(e)
	}
	addr := l.Addr().String()
	l.Close()
	b := broker.New(nil)
	if e = b.AddHook(new(auth.AllowHook), nil); e != nil {
		t.Fatal(e)
	}
	if e = b.AddListener(listeners.NewTCP(listeners.Config{ID: "slow", Address: addr})); e != nil {
		t.Fatal(e)
	}
	if e = b.Serve(); e != nil {
		t.Fatal(e)
	}
	defer b.Close()
	uri := "tcp://" + addr
	t.Setenv("MQTT_SOURCE_BROKER", uri)
	t.Setenv("MQTT_SOURCE_ALLOWED_PREFIXES", "authorized")
	p := mqtt.NewClient(mqtt.NewClientOptions().AddBroker(uri).SetClientID("slow-fixture"))
	tok := p.Connect()
	if !tok.WaitTimeout(time.Second) || tok.Error() != nil {
		t.Fatal("connect")
	}
	defer p.Disconnect(0)
	type observed struct{ topic, payload string }
	got := make(chan observed, 100)
	tok = p.SubscribeMultiple(map[string]byte{"devices/telemetry": 1, "devices/status/slow-id": 1}, func(_ mqtt.Client, m mqtt.Message) { got <- observed{m.Topic(), string(m.Payload())} })
	if !tok.WaitTimeout(time.Second) || tok.Error() != nil {
		t.Fatal("subscribe")
	}
	send := func(topic string, id int, value int, retain bool) {
		tok = p.Publish(topic, 1, retain, fmt.Sprintf(`{"model":"Ambientweather-F007TH","id":%d,"channel":1,"temperature_C":%d}`, id, value))
		if !tok.WaitTimeout(time.Second) || tok.Error() != nil {
			t.Fatal("send")
		}
	}
	send("authorized/events", 17, 99, true)
	h := newHandler(sdk.ConnectorInfo{MQTTBroker: uri})
	ctx, cancel := context.WithCancel(context.Background())
	defer cancel()
	cfg := map[string]any{"topic_prefix": "authorized", "remote_id": "Ambientweather-F007TH/17/1", "sample_seconds": float64(4), "offline_after_seconds": float64(30)}
	if e = h.OnDeviceAdd(ctx, sdk.DeviceAddRequest{DeviceID: "slow-id", DeviceConfig: cfg, AccessToken: "fixture-token"}); e != nil {
		t.Fatal(e)
	}
	go h.runTelemetry(ctx)
	quiet := func(d time.Duration) {
		timer := time.NewTimer(d)
		defer timer.Stop()
		select {
		case x := <-got:
			t.Fatalf("unexpected frame %+v", x)
		case <-timer.C:
		}
	}
	state := func(v int) {
		deadline := time.After(5 * time.Second)
		read, status := false, false
		for !(read && status) {
			select {
			case x := <-got:
				if x.topic == "devices/telemetry" {
					a := jsonMap([]byte(x.payload))
					if a[fieldName("temperature_C")] != float64(v) || a["observed_at"] == nil {
						t.Fatal(a)
					}
					read = true
				} else if x.payload == "1" {
					status = true
				} else {
					t.Fatal(x)
				}
			case <-deadline:
				t.Fatal("no fresh status/telemetry")
			}
		}
	}
	quiet(2 * time.Second)
	send("authorized/events", 17, 20, false)
	state(20)
	// Longer than the old 4-second lab window, no replay or false offline.
	quiet(6 * time.Second)
	send("authorized/events", 18, 89, false)
	send("unauthorized/events", 17, 88, false)
	quiet(2 * time.Second)
	send("authorized/events", 17, 37, false)
	state(37)
	select {
	case x := <-got:
		if x.topic != "devices/status/slow-id" || x.payload != "0" {
			t.Fatalf("bad expiry %+v", x)
		}
	case <-time.After(34 * time.Second):
		t.Fatal("no expiry")
	}
	quiet(time.Second)
	send("authorized/events", 17, 42, false)
	state(42)
	if e = h.OnDeviceDelete(ctx, sdk.DeviceDeleteRequest{DeviceID: "slow-id"}); e != nil {
		t.Fatal(e)
	}
	send("authorized/events", 17, 43, false)
	quiet(3 * time.Second)
}
