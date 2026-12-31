package main

import (
	mqtt "github.com/eclipse/paho.mqtt.golang"
	broker "github.com/mochi-mqtt/server/v2"
	"github.com/mochi-mqtt/server/v2/hooks/auth"
	"github.com/mochi-mqtt/server/v2/listeners"
	"log"
	"time"
)

func main() {
	// Ephemeral internal test broker: never exposed to the host or internet.
	b := broker.New(nil)
	if err := b.AddHook(new(auth.AllowHook), nil); err != nil {
		log.Fatal(err)
	}
	if err := b.AddListener(listeners.NewTCP(listeners.Config{ID: "rtl-lab", Address: "0.0.0.0:1883"})); err != nil {
		log.Fatal(err)
	}
	if err := b.Serve(); err != nil {
		log.Fatal(err)
	}
	defer b.Close()
	p := mqtt.NewClient(mqtt.NewClientOptions().AddBroker("tcp://127.0.0.1:1883").SetClientID("rtl-synthetic-publisher"))
	t := p.Connect()
	if !t.WaitTimeout(3*time.Second) || t.Error() != nil {
		log.Fatal("fixture connect failed")
	}
	defer p.Disconnect(0)
	send := func(topic, payload string, retain bool) {
		t := p.Publish(topic, 1, retain, payload)
		if !t.WaitTimeout(3*time.Second) || t.Error() != nil {
			log.Fatal("fixture send failed")
		}
	}
	// Retained frame is published once before discovery; it must never be included.
	send("lab/events", `{"model":"Synthetic","id":99,"channel":1,"temperature_C":99}`, true)
	tick := time.NewTicker(400 * time.Millisecond)
	defer tick.Stop()
	for range tick.C {
		send("lab/events", `{"model":"Synthetic","id":17,"channel":1,"temperature_C":0,"humidity":22,"battery_ok":false}`, false)
		send("other/events", `{"model":"Synthetic","id":18,"channel":1,"temperature_C":88}`, false)
		send("lab/other", `{"model":"Synthetic","id":19,"channel":1,"temperature_C":89}`, false)
	}
}
