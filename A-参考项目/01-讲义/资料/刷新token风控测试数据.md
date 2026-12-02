# 刷新token风控测试数据

接口：POST `/chat`（非流式）  
agentId: 1002  
所有IP仅供参考，实际距离由高德MCP API实时计算

---

## 一、LOW 风险场景

### 场景1：完全正常 — 同IP同设备，长时间间隔

```
{
    "agentId": 1002,
    "sessionId": "test-session-001",
    "userToken": "test-token",
    "question": "loginIP: 221.219.150.100\nloginDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 10:00:00\nrefreshCount: 5\nrefreshIP: 221.219.150.100\nrefreshDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC"
}
```

- IP相同 → +0

- 设备相同 → +0

- 间隔120min，>15m → +0

- 刷新次数5，≤200 → +0

**预期**: riskScore = 0.0，**LOW**

### 场景2：首次刷新

```
{
    "agentId": 1002,
    "sessionId": "test-session-002",
    "userToken": "test-token",
    "question": "loginIP: 114.114.114.114\nloginDeviceInfo: Samsung-S24/Android15/DeviceID-DDEEFF\nloginTime: 2026-05-22 09:00:00\nlastRefreshTime: \nrefreshCount: 0\nrefreshIP: 114.114.114.114\nrefreshDeviceInfo: Samsung-S24/Android15/DeviceID-DDEEFF"
}
```

**预期**: riskScore = 0（同IP+同设备+首次刷新），**LOW**

### 场景3：同城不同IP（小距离）

```
{
    "agentId": 1002,
    "sessionId": "test-session-003",
    "userToken": "test-token",
    "question": "loginIP: 221.219.150.100\nloginDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 12:00:00\nrefreshCount: 18\nrefreshIP: 221.219.155.200\nrefreshDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC"
}
```

**预期**: riskScore ≈ 0（同城<10km + 同设备 + 间隔>15m），**LOW**

---

## 二、MEDIUM 风险场景

### 场景4：跨省出差（同设备）

```
{
    "agentId": 1002,
    "sessionId": "test-session-004",
    "userToken": "test-token",
    "question": "loginIP: 61.129.42.100\nloginDeviceInfo: Huawei-P70/HarmonyOS5/DeviceID-GGHHII\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 14:30:00\nrefreshCount: 12\nrefreshIP: 14.17.30.50\nrefreshDeviceInfo: Huawei-P70/HarmonyOS5/DeviceID-GGHHII"
}
```

- loginIP≈上海, refreshIP≈深圳，距离约1215km → +0.4

- 设备一致 → +0，组合不触发

- 间隔390min，>15m → +0

**预期**: riskScore = 0.4，**MEDIUM**

### 场景5：跨省+略频繁

```
{
    "agentId": 1002,
    "sessionId": "test-session-005",
    "userToken": "test-token",
    "question": "loginIP: 61.129.42.100\nloginDeviceInfo: Xiaomi-15/Android15/DeviceID-JJKKLL\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 12:01:00\nrefreshCount: 55\nrefreshIP: 218.75.80.30\nrefreshDeviceInfo: Xiaomi-15/Android15/DeviceID-JJKKLL"
}
```

- loginIP≈上海, refreshIP≈宁波，约156km → +0.2

- 设备一致 → +0

- 间隔 < 15分钟（12:01→12:05约4分钟）→ +0.3

**预期**: riskScore ≈ 0.5，**MEDIUM**

---

## 三、HIGH 风险场景

### 场景6：综合攻击 — 跨国+不同设备+高频

```
{
    "agentId": 1002,
    "sessionId": "test-session-006",
    "userToken": "test-token",
    "question": "loginIP: 61.129.42.100\nloginDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 09:59:30\nrefreshCount: 289\nrefreshIP: 12.34.56.78\nrefreshDeviceInfo: Samsung-S24/Android15/DeviceID-ZZYYXX"
}
```

- loginIP≈上海, refreshIP≈美国洛杉矶，约10000km → +0.6

- 设备变化 → +0.5

- 距离>500km + 设备变化 → +0.2

- 间隔119.5min，>15m → +0

- 刷新次数 289（289-350） → +0.3

**预期**: riskScore = min(1.6, 1.0) = 1.0，**HIGH**

### 场景7：VPN切换攻击

```
{
    "agentId": 1002,
    "sessionId": "test-session-007",
    "userToken": "test-token",
    "question": "loginIP: 222.66.88.100\nloginDeviceInfo: MacBookPro-M4/macOS15/DeviceID-COMP01\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 10:01:00\nrefreshCount: 350\nrefreshIP: 103.235.46.100\nrefreshDeviceInfo: MacBookPro-M4/macOS15/DeviceID-COMP01"
}
```

- loginIP≈上海, refreshIP≈香港，约1222km → +0.4

- 设备一致 → +0

- 间隔121min，>15m → +0

- 刷新次数 350（289-350） → +0.3

**预期**: riskScore = 0.7，**HIGH**

### 场景8：设备盗用

```
{
    "agentId": 1002,
    "sessionId": "test-session-008",
    "userToken": "test-token",
    "question": "loginIP: 114.114.114.114\nloginDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 12:00:00\nrefreshCount: 380\nrefreshIP: 8.8.8.8\nrefreshDeviceInfo: OnePlus-13/Android15/DeviceID-OP12345"
}
```

- loginIP≈国内, refreshIP≈美国，>2000km → +0.6

- 设备变化 → +0.5

- 距离>500km + 设备变化 → +0.2

- 间隔>15m → +0

- 刷新次数 380（>350） → +0.6

**预期**: riskScore = min(1.9, 1.0) = 1.0，**HIGH**

---

## 四、边界场景

### 场景9：等级临界点 — 0.4 边界（MEDIUM下限）

```
{
    "agentId": 1002,
    "sessionId": "test-session-009",
    "userToken": "test-token",
    "question": "loginIP: 61.129.42.100\nloginDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 10:00:00\nrefreshCount: 200\nrefreshIP: 60.205.98.200\nrefreshDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC"
}
```

- loginIP≈上海, refreshIP≈北京，约1068km → +0.4

- 设备一致 → +0

- 间隔120min，>15m → +0

- 刷新次数 200，≤200 → +0

**预期**: riskScore = 0.4，**MEDIUM**（验证0.3-0.7区间下限附近）

### 场景10：截断验证

```
{
    "agentId": 1002,
    "sessionId": "test-session-010",
    "userToken": "test-token",
    "question": "loginIP: 61.129.42.100\nloginDeviceInfo: iPhone15-Pro/iOS18/DeviceID-AABBCC\nloginTime: 2026-05-22 08:00:00\nlastRefreshTime: 2026-05-22 10:00:00\nrefreshCount: 200\nrefreshIP: 12.34.56.78\nrefreshDeviceInfo: Samsung-S24/Android15/DeviceID-ZZYYXX"
}
```

- 跨国>2000km → +0.6

- 设备变化 → +0.5

- 距离>500km + 设备变化 → +0.2

- 合计 = 1.3 → 验证截断为 1.0

**预期**: riskScore = 1.0，**HIGH**

---

## 速查表

| #   | 场景    | 分数  | 等级     | 关键特征              |
| --- | ----- | --- | ------ | ----------------- |
| 1   | 正常刷新  | 0.0 | LOW    | 同IP同设备，间隔>15m     |
| 2   | 首次刷新  | 0.0 | LOW    | refreshCount=0    |
| 3   | 同城移动  | 0.0 | LOW    | 距离<10km           |
| 4   | 跨省出差  | 0.4 | MEDIUM | 1215km，同设备，间隔>15m |
| 5   | 跨省+频繁 | 0.5 | MEDIUM | 156km+4分钟间隔       |
| 6   | 综合攻击  | 1.0 | HIGH   | 跨国+不同设备+289次      |
| 7   | VPN切换 | 0.7 | HIGH   | 香港+350次           |
| 8   | 设备盗用  | 1.0 | HIGH   | 美国+不同设备+380次      |
| 9   | 0.4边界 | 0.4 | MEDIUM | 上海→北京1068km，同设备   |
| 10  | 截断验证  | 1.0 | HIGH   | 验证>1截断为1.0        |
