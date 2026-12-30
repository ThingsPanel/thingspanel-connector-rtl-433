# RTL_433 低频传感器配置（候选评审）
使用原 rtl-433 标识、原设备号与十六进制字段；不新建重复插件。已有 rtl_433 解码器在获授权的 MQTT broker 上输出精确 `<prefix>/events` 非保留 JSON；使用授权私网和仅订阅 ACL，保留解码器侧型号/ID白名单，不接入安全遥控器或RF控制。连接器不验证无线设备身份。
接入点填 topic_prefix、私有MQTT账号（如需）；发现窗口默认45秒（4–120），60秒慢报传感器可能需重复发现，只有实际前端/代理允许时才增加窗口。绑定后持续订阅，不再依靠发现窗口。不刷新缓存、不伪造零。
offline_after_seconds 默认300秒（30–86400）；F007TH 60秒报告可设180秒，现场根据实际周期设置。模型如用显式状态，应使用专用配置 heartbeat=0、online_timeout=0，不能覆盖其他设备共享配置。
F007TH换电可能改变无线house code；同频道不代表同一个传感器。保留精确model/id/channel；物理核实后由运维更新解码器白名单并显式确认映射，不自动迁移或合并历史。
厂家[说明书](https://ambientweather.com/mwdownloads/download/link/id/594/)；上游[解码代码](https://github.com/merbanan/rtl_433/blob/master/src/devices/ambient_weather.c)。
