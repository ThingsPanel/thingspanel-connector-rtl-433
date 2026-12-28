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
