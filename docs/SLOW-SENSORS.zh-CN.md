# RTL_433 低频传感器配置（候选评审）
使用原 rtl-433 标识、原设备号与十六进制字段；不新建重复插件。已有 rtl_433 解码器在获授权的 MQTT broker 上输出精确 `<prefix>/events` 非保留 JSON；使用授权私网和仅订阅 ACL，保留解码器侧型号/ID白名单，不接入安全遥控器或RF控制。连接器不验证无线设备身份。
接入点填 topic_prefix、私有MQTT账号（如需）；发现窗口默认45秒（4–120），60秒慢报传感器可能需重复发现，只有实际前端/代理允许时才增加窗口。绑定后持续订阅，不再依靠发现窗口。不刷新缓存、不伪造零。
offline_after_seconds 默认300秒（30–86400）；F007TH 60秒报告可设180秒，现场根据实际周期设置。模型如用显式状态，应使用专用配置 heartbeat=0、online_timeout=0，不能覆盖其他设备共享配置。
F007TH换电可能改变无线house code；同频道不代表同一个传感器。保留精确model/id/channel；物理核实后由运维更新解码器白名单并显式确认映射，不自动迁移或合并历史。
厂家[说明书](https://ambientweather.com/mwdownloads/download/link/id/594/)；上游[解码代码](https://github.com/merbanan/rtl_433/blob/master/src/devices/ambient_weather.c)。

## 已验证范围与现场验收
- [真实平台隔离测试](https://github.com/ThingsPanel/thingspanel-connector-rtl-433/actions/runs/52765124255)（原后端 v1.4.9 原生 MQTT/Mosquitto、PostgreSQL 和实际 SDK；独立模拟报告，不是实际无线设备）：发现、绑定、慢报静默时仍在线且不新增历史、超限后离线、下一次新鲜数据恢复在线、解绑后不入库。六阶段历史 1/1/2/2/3/3，温度 20/20/37/37/42/42，湿度真实零值始终保留。
- 现场核对物理传感器的实际报送周期、授权独立 broker/ACL、旧设备号、设备状态及历史；停止传感器直到超过设定离线秒数并恢复报告，再确认历史仅在新数据到达时增加。不要把界面保留的离线旧读数当成实时值。
- 评审候选尚未正式签名安装/上市更新，实际射频、跨租户部署及硬件稳定性尚未验收。

## 2027-01-01 实际 Agent 安装测试
[双原生隔离验收](https://github.com/ThingsPanel/thingspanel-connector-rtl-433/actions/runs/53024430885) AMD64 与 ARM64 均成功。校验正式 v121 Agent，使用实际候选本地归档及独立临时实验签名；安装非 root、只读、无挂载。实际内部 MQTT 夹具仅允许配置的精确主题，保留消息、其他主题及未授权的前缀均拒绝；真实 0 和 false 以及稳定身份保留，断开 broker 时拒绝，恢复仍使用原身份，撤销后容器停止。实验根不进入正式目录；不表示实际 RF 设备验收，也不表示生产多租户隔离或正式签名发布。
