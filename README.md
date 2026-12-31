# ThingsPanel RTL_433 MQTT environmental data connector | 1.0.0 candidate

Read-only southbound service-go / SDK v1.1.0. Distinct from generic MQTT mapping: discovers device identities from source protocol and reconciles bindings. No production or real hardware validation.

## Supported profile
Requires separate pre-existing rtl_433 decoder and authorized source, exact <prefix>/events non-retained JSON output. Discovers exact transmitted identities model + id + optional channel (not guaranteed to survive a power cycle), publishes only temperature_C, humidity, battery_ok, pressure_hPa, rain_mm, wind_avg_km_h, wind_max_km_h, wind_dir_deg, moisture, light_lux. No RF hardware control, decoding, security remotes or access control. Radio source not authenticated; operate only in authorized private environment. Use approved decoder-side model/ID allowlist before publishing into the connector broker.

Sources: [RTL_433 MQTT environmental data documentation](https://github.com/merbanan/rtl_433/blob/master/docs/OPERATION.md); independently implemented protocol parsing, no upstream addon source copied.

## Configuration and installation
Use manifest and candidate catalog entry. The GHCR reference is intended, not verified; catalog image ID placeholder requires actual local inspect. Official signed catalog independent. Operator sets MQTT_SOURCE_BROKER to approved broker (tcp://host:1883 on isolated private net or ssl://host:8883, certificate verified) and MQTT_SOURCE_ALLOWED_PREFIXES to comma-separated exact prefixes. Tenant sets topic_prefix, MQTT username/password (private restricted read-only source credentials), sample_seconds 4–120 default 45 (discovery only); offline_after_seconds 30–86400 default 300. The source broker is operator-owned; tenant cannot select arbitrary endpoint. Require tenant-separated broker or ACL and separate connector instance/networks; global prefix list alone is not tenant security. Do not expose any source broker anonymously. Fixture is loopback-only. Platform supplies CONNECTOR_SERVICE_IDENTIFIER=rtl-433, CONNECTOR_INSTANCE_ID, managed token, backend address and TP_MQTT_BROKER. Source and platform credentials remain separate. Use health /health (9001), then service access → discover → bind to a read-only model.

Fields are named p_ plus lowercase UTF-8 hex path, preserving original path without key collisions; e.g. p_74656d70657261747572655f43 = temperature_C. Discovery AdditionalInfo previews actual values. After binding, only fresh exact-topic non-retained environmental reports are sent; no synthetic zeros or cached replay. The status timeout is independent of the discovery window.

## Validation
Run go test ./..., go test -race ./..., go vet ./..., go mod verify. Tests include synthetic MQTT source through actual isolated broker, SDK handler discovery and add/delete, and downstream MQTT telemetry with platform-device token. No live ThingsPanel v1.4.10, signed catalog, hardware, or production access. See TEST_REPORT.md for results.

## License
First-party connector code Apache-2.0; retained independent dependencies under their own licenses, see NOTICE. SDK distribution authorized separately for these builds. No original WebThings MPL code copied.

## Low-rate battery sensors (review candidate)
Discovery uses a bounded window (default 45 seconds, explicit 4–120). A sensor reporting every 60 seconds may not appear in a 45-second window. Trigger a fresh sensor report if supported or repeat discovery; only choose a longer window if the actual client/proxy timeout permits it. After binding the connector maintains continuous exact-topic subscriptions, rejects retained data, publishes fresh receipt timestamps only and marks offline only after `offline_after_seconds` (30–86400, default 300). Set this above the device's normal interval, e.g. 180 for a 60-second device. Cached data is not refreshed or fabricated.
The Ambient Weather F007TH [manufacturer manual](https://ambientweather.com/mwdownloads/download/link/id/594/) gives 60-second reporting. The upstream [decoder](https://github.com/merbanan/rtl_433/blob/master/src/devices/ambient_weather.c) describes a house code that can change at power-up. Model/id/channel remain the exact original identity, not channel alone. If batteries change the radio ID, explicitly verify the physical unit and update the upstream allowlist and mapping; never automatically merge or move historical data. RF device identity is not authenticated.

The low-rate candidate's [isolated native ThingsPanel platform CI](https://github.com/ThingsPanel/thingspanel-connector-rtl-433/actions/runs/52765124255) passed actual SDK discovery/binding and native v1.4.9 MQTT/PostgreSQL telemetry, history, expiry/recovery and post-unbind rejection against synthetic events. This is not a signed installer, RF or production validation. [中文配置及现场验收](docs/SLOW-SENSORS.zh-CN.md).
