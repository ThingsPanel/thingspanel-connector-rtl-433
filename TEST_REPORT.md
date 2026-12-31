# Local verification, 2026-12-28

- Go 1.24.5; SDK v1.1.0.
- go test ./... PASS (parser, embedded loopback broker; binding and telemetry; unsubscribe/delete; unauthorized prefix rejected).
- go test -race ./... PASS, including SDK HTTP health and config form.
- go vet ./... PASS; go mod verify PASS.
- linux/amd64 binary built and observed under /tmp; linux/arm64 cross-build passed.
- Docker daemon unavailable: Dockerfile prepared, actual registry digest not yet verified.
- No physical sensors, real ThingsPanel v1.4.10 or production tests performed. Labels and source are limited preview.

Binary SHA256:
```
2ead94852046fc25eb5d29698c05c57cebbf8a1f70601e3032917125211aba51  rtl-433-amd64
1db4c67ac13fa5787c1461a23dacf0012cdc241a9067c71995c63e085cc325c9  rtl-433-arm64
```

## 2026-12-30 low-rate review (candidate, not released)
Original v1.0.0 public registry dual-architecture index: sha256:cc8bf46ffc65435ca189acfdbcca8f34c94ec97356853a3820f24118acd99ec1. The old image is not this review candidate. Signed install catalog v117 currently does not contain this ID.
- [Regression CI 52764122474](https://github.com/ThingsPanel/thingspanel-connector-rtl-433/actions/runs/52764122474), job 163312057829: race, vet, module verification and linux amd64/arm64 static builds passed. Independent real MQTT source fixtures cover slow reports, expiry, retained/incorrect ID/prefix rejection and zero.
- [Native platform CI 52765124255](https://github.com/ThingsPanel/thingspanel-connector-rtl-433/actions/runs/52765124255), job 163315506440: SUCCESS, source head 6ab19acfabf469a74261bcd5501e4c22699c2557. Exact official backend v1.4.9 commit 333504939eac3723af937ed5e5171f3ecc3a0dc1, native Mosquitto, PostgreSQL, real SDK discovery and binding; synthetic F007TH reports. Current temperature 20/20/37/37/42/42; online 1/1/1/0/1 (prior to deletion); history 1/1/2/2/3/3, no data after deletion. Actual zero humidity preserved. See Chinese guide for operator settings and field acceptance.
- No actual RTL radio/hardware, production tenancy, official signed install or candidate registry image validated. Review only.
