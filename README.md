# ThingsPanel RTL_433 MQTT environmental data connector | 1.0.0 candidate

Read-only southbound service-go / SDK v1.1.0. Distinct from generic MQTT mapping: discovers device identities from source protocol and reconciles bindings. No production or real hardware validation.

## Supported profile
Requires separate pre-existing rtl_433 decoder and authorized source, exact <prefix>/events non-retained JSON output. Discovers stable identities model + id + optional channel, publishes only temperature_C, humidity, battery_ok, pressure_hPa, rain_mm, wind_avg_km_h, wind_max_km_h, wind_dir_deg, moisture, light_lux. No RF hardware control, decoding, security remotes or access control. Radio source not authenticated; operate only in authorized private environment. Use approved decoder-side model/ID allowlist before publishing into the connector broker.

Sources: [RTL_433 MQTT environmental data documentation](https://github.com/merbanan/rtl_433/blob/master/docs/OPERATION.md); independently implemented protocol parsing, no upstream addon source copied.

## Configuration and installation
Use manifest and candidate catalog entry. The GHCR reference is intended, not verified; catalog image ID placeholder requires actual local inspect. Official signed catalog independent. Operator sets MQTT_SOURCE_BROKER to approved broker (tcp://host:1883 on isolated private net or ssl://host:8883, certificate verified) and MQTT_SOURCE_ALLOWED_PREFIXES to comma-separated exact prefixes. Tenant sets topic_prefix, MQTT username/password (private restricted read-only source credentials), sample_seconds 4–120 default 15. The source broker is operator-owned; tenant cannot select arbitrary endpoint. Require tenant-separated broker or ACL and separate connector instance/networks; global prefix list alone is not tenant security. Do not expose any source broker anonymously. Fixture is loopback-only. Platform supplies CONNECTOR_SERVICE_IDENTIFIER=rtl-433, CONNECTOR_INSTANCE_ID, managed token, backend address and TP_MQTT_BROKER. Source and platform credentials remain separate. Use health /health (9001), then service access → discover → bind to a read-only model.

Fields are named p_ plus lowercase UTF-8 hex path, preserving original path without key collisions; e.g. p_74656d70657261747572655f43 = temperature_C. Discovery AdditionalInfo previews actual values. On no fresh data in window, offline status is sent, never synthetic zeros. For Homie retained data timestamp is receipt only. The bounded snapshot implementation should be considered preview for slow/bursty devices until continuous ingestion is validated.

## Validation
Run go test ./..., go test -race ./..., go vet ./..., go mod verify. Tests include synthetic MQTT source through actual isolated broker, SDK handler discovery and add/delete, and downstream MQTT telemetry with platform-device token. No live ThingsPanel v1.4.10, signed catalog, hardware, or production access. See TEST_REPORT.md for results.

## License
First-party connector code Apache-2.0; retained independent dependencies under their own licenses, see NOTICE. SDK distribution authorized separately for these builds. No original WebThings MPL code copied.
