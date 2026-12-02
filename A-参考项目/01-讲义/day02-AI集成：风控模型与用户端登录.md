# 课程安排

- AI风控初步
  - 登录风控的业务场景与需求分析
  - 企业中需要风控的场景特点与常见场景列表
  - 基于规则引擎的风险判断维度（IP、设备、频次等）
  - Python Agent 服务调用与结果处理
- 用户端的登录
  - 理解用户端登录的实现
  - 在网关中进行用户端请求的校验
- 双Token三验证解决方案
  - 单Token方案的安全隐患
  - AccessToken + RefreshToken 双Token机制设计
  - 三验证流程：令牌校验 + 用户状态 + Token状态
- 刷新Token AI风控
  - 刷新Token场景的风险分析
  - 风险维度：IP归属地、登录地点距离、设备指纹
  - Agent智能体实现：高德MCP集成（IP定位、距离计算）
  - 风控决策与登录策略调整（验证码校验）
- Java系统集成刷新Token风控
  - Feign接口定义与服务调用
  - 风控服务端实现

# 课程目标

今天课程，将带领学生深入理解AI风控在物流系统中的实际应用，完成用户端（微信小程序）登录业务开发，掌握双Token三验证的安全解决方案，并实现统一网关的终端适配与刷新Token的AI风险控制。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解AI风控在登录场景中的核心价值与业务流程
- 认识企业中需要风控的场景特点，并能列举常见业务场景
- 了解微信小程序登录的业务流程与用户注册机制
- 认识双Token机制对系统安全性的提升作用

**【AI 开发】**

- 掌握Python Agent服务的调用方式与结果处理
- 理解MCP（Model Context Protocol）在智能体中的应用
- 能够基于规则引擎实现风控判断逻辑
- 掌握AI风控的Java端集成方法（Feign + 两步验证）

**【业务开发】**

- 能够独立完成微信小程序登录业务的开发
- 掌握AccessToken + RefreshToken的双Token设计与实现
- 理解三验证流程：令牌校验、用户状态校验、Token状态校验
- 掌握网关自定义过滤器实现不同终端的认证鉴权

# 1. AI风控

## 1.1. 登录为什么需要风控？

### 1.1.1. 存在的问题

当前系统三个端：管理端后台、快递员 APP、司机 APP，登录流程完全相同。

![](https://cdn.nlark.com/yuque/__puml/d9fd92a8cca0fc999f007558001b8f78.svg)

**⚡****存在的问题：**

| **攻击场景** | **后果**       | **无风控** | **增加风控后**       |
| -------- | ------------ | ------- | --------------- |
| 密码泄露     | 攻击者任意设备/IP登录 | ❌ 直接被盗用 | ✅ 新设备/IP触发验证码   |
| 暴力破解     | 无限试密码        | ❌ 系统无感知 | ✅ 10分钟内失败≥5次→锁定 |
| 账号被盗     | 数据泄露、资金损失    | ❌ 系统无拦截 | ✅ AI判断风险等级      |
| SIM换卡    | 短信验证码劫持      | ❌ 固定流程  | ✅ 低风险无感，高风险加强验证 |

### 1.1.2. 为什么选择 AI 风控？

- **不选择传统规则引擎的原因：**
  - 规则写死在代码中，调整需重新部署
  - 复杂场景组合判断难以编码
  - 出差换IP等正常场景易误报
- **选择 AI 的优势：**
  - 灵活：修改提示词即可调整规则，无需改代码
  - 智能：能理解上下文，综合多条记录判断
  - 可热更新：提示词存储在 Nacos，实现热更新

### 1.1.3. 企业中哪些场景需要风控？

登录只是风控的一个切入口。风控的**核心**是：在不确定、有对抗的情况下，实时判断「这次请求能不能信」。

拆开看就三件事：

1. **识别风险** —— 这次操作像不像本人、正不正常
2. **量化决策** —— 给出等级或分数（放行 / 加强校验 / 拒绝）
3. **控制损失** —— 在造成损失前拦住或加验

一句话：**用尽量少的误伤，拦住会亏钱、会被骗的那一刀。**

凡是「有损失、有对抗、规则说不死、还要当场拍板」的节点，都适用这套思路，常见场景如下：

| **类别** | **场景** |
| -------- | -------- |
| 账号安全 | 登录、注册、找回密码、换绑手机、刷新/延长登录态 |
| 资金交易 | 支付、充值、提现、转账、大额下单 |
| 营销增长 | 领券、红包、拉新返利、秒杀、积分兑换 |
| 交易履约 | 异常改址、异常退款/退货、虚假签收、刷单 |
| 内容合规 | 发帖评论、私信、广告投放、敏感信息发布 |
| 身份审核 | 实名认证、企业认证、信贷/保险材料审核 |
| 权限操作 | 后台越权、批量导出、非工作时段敏感操作 |
| 资源滥用 | 接口刷量、短信/验证码盗刷、免费额度薅羊毛 |
| 设备网络 | 黑产设备、代理 IP 集群、短时多账号同环境 |
| 供应链 | 异常轨迹/绕路、集中理赔、虚假运单 |

今天我们先落在**登录风控**，支付、营销、履约等场景设计思路相通。

## 1.2. 整体架构设计

### 1.2.1. 跨语言微服务架构

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779349825427-b148cf22-d00d-409b-bc70-34bff20c9f93.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 1.2.2. 风控流程

## 1.3. 代码拉取与环境搭建

### 1.3.1. 拉取代码

先fork,然后clone拉取代码，git地址：https://gitee.com/itheima-chain-cloud/chain-cloud-agent-server.git

**分支说明：**

- master 分支 --> 完整代码（供参考/答案）
- stu分支 --> 骨架工程（删除了所有智能体实现，保留基础设施，**上课中使用的分支**）

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779348842872-9ed757ce-3e33-4101-8cc5-7600686ac9c7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 1.3.2. 代码结构说明

```
 chain-cloud-agent-server/ (stu 分支)
 ├── main.py                          ✅ 服务入口（已提供）
 ├── application.yml                  ✅ 配置文件（已提供）
 ├── environment.yml                  ✅ Conda 依赖（已提供）
 ├── .env.example                     ✅ 环境变量模板（已提供）
 │
 ├── agent/
 │   ├── __init__.py                  ✅ 导出 AGENTS（已提供）
 │   ├── BaseAgent.py                 ✅ 智能体抽象基类（已提供）
 │   ├── Agents.py                    ⚠️ 注册表空骨架（需填写）
-│   ├── risk/                        ❌ 需创建：风控智能体模块
-│   ├── prompts/                     ❌ 需创建：提示词配置模块
-│   ├── carriage/ ...                ❌ 后续课程实现
-│   ├── categorie/ ...               ❌ 后续课程实现
-│   ├── dispatch/ ...                ❌ 后续课程实现
-│   ├── service_scope/ ...           ❌ 后续课程实现
-│   ├── transport/ ...               ❌ 后续课程实现
-│   └── mcp/ ...                     ❌ 后续课程实现
 │
 ├── web/
 │   ├── __init__.py                  ✅ 导出 app（已提供）
 │   ├── WebApp.py                    ✅ FastAPI实例（已提供）
 │   └── routers/
 │       ├── ChatRouter.py            ✅ 对话路由（已提供）
 │       └── HelloRouter.py           ✅ 健康检查（已提供）
 │
 ├── config/                          ✅ 全部已提供
 ├── common/                          ✅ 全部已提供
 ├── util/                            ✅ 全部已提供
-└── tools/                           ⚠️ 空骨架（后续课程填充）
```

### 1.3.3. 运行环境

本项目 `Python` 版本为：`3.13.13`。

#### 方案一：conda（推荐）

如果没有安装 conda，参考文档：[Conda安装教程](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/pxog0danrgdx3qkr)

```
# 第一步：创建 Conda 环境（约5-10分钟，依赖网络）
conda env create -f environment.yml

# 第二步：激活环境
conda activate cc_env_31313

# 第三步：配置 .env（可在idea中手动复制）
cp .env.example .env

# 编辑 .env，配置 AI 模型（根据自己的实际情况配置，不强制使用哪一种模型）
AI_OPENAI_MODEL=xxxx
AI_OPENAI_API_KEY=sk-xxxxxxxx
AI_OPENAI_BASE_URL=https://xxxxx/compatible-mode/v1
AI_OPENAI_TEMPERATURE=0.8
AI_OPENAI_TIMEOUT=30
AI_OPENAI_MAX_TOKENS=4096
# tokenhub 网关兼容模式：只透传 max_tokens，避免与网关补发的参数冲突导致 400
AI_OPENAI_USE_MAX_TOKENS=true
AMAP_MCP_URL=https://mcp.amap.com/mcp?key={your_key_here}

# 第四步：验证启动（可在idea中启动）
python main.py

# 打开浏览器验证： http://localhost:28001/hello
# 预期输出: "hello world!"
```

如果 `conda env create -f environment.yml` 执行失败，可以尝试下面的离线方式构造环境：

第一步，创建一个空的环境：`conda create --name ac_env_31313 python=3.13.13`

第二步，通过 `conda env list` 命令，查找创建的环境的目录，例如：![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1788852773975-3ab3f23b-1575-4fc2-b68c-07deae6eccc5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_41%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

第三步，在提供的课程资料中，找到 `cc_env_31313.tar.gz` 压缩包，将其完全解压，**全部覆盖拷贝**到上述找到的目录中。

此操作的核心思想是：先创建一个空的环境，再将提供的文件复制进去，这样就省去通过网络下载了。

启动不报错，就说明运行环境搭建好了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779349406775-64ea189f-0ba2-4972-ac0f-ab4d2d975ec3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_45%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779349443407-750137f7-8448-4fbd-8ba7-933f84c00e2a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

在nacos中也注册了服务：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779354881543-fbe75233-8245-4097-a026-3f3889d3a7e8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_31%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.4. 使用AI编写一个测试Agent

### 1.4.1. 代码生成

下面将使用AI来编写一个测试Agent，帮助我们快速的理解项目的代码结构。**完整对话** https://opncd.ai/share/5tNgUjzl

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779354953470-669fa738-0301-4fd7-bd88-fc5926b60ca2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，AI给出的生成代码的计划：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779355276315-b2144eda-a50a-492c-a86e-abe4d656b9e4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_18%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

我们让AI创建 git 的 `test` 分支进行编写代码，不要在 `stu`上直接修改：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779355395886-f8f35743-40b5-4e72-8753-8bb325b3d352.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

结果：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779360783762-166ef975-0ceb-4a31-95b2-aba591ccc9ff.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "完整对话：https://opncd.ai/share/5tNgUjzl")

### 1.4.2. 功能测试

克隆导入apifox测试接口，进行功能测试：[https://chain-cloud.apifox.cn/](https://chain-cloud.apifox.cn/)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779361514194-e45cc006-69e0-42c1-8821-d1e27a4c6750.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779361544425-04bc80b7-7f46-4c53-b394-00810fe85fac.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 1.4.3. 总结

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779361678769-abf547fd-1008-41e0-804e-22bd4d89a611.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779361769337-9c9280de-2bab-40a1-a090-6646c42458d4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.5. 核心代码解读

### 1.5.1. main.py — 服务入口

这个文件是整个 AI 服务的启动入口。主要做了三件事：

1. 从 `**web**`模块导入 FastAPI 应用实例 `**app**`
2. 读取 `**application.yml**` 中的 `**server.port**` 和 `**server.host**` 配置
3. 用 `**uvicorn**` 启动 FastAPI 服务

其中有一行 `**SelectorEventLoop**` 是 Windows 系统下的兼容处理，Linux/Mac 上不需要。

运行方式：

```
python main.py
```

当你看到 `**Uvicorn running on http://0.0.0.0:28001**` 时，说明服务启动成功。

### 1.5.2. web/WebApp.py — FastAPI 应用实例

这个文件创建了 FastAPI 应用，并配置了生命周期管理。

你需要关注的是 `**lifespan**` 函数——它是 FastAPI 的启动/关闭钩子：

**启动阶段做的事情：**

```
遍历 AGENTS 字典中的所有 Agent
  └─ 对每个 Agent 调用  await agent.init()
      └─ RiskControlAgent 的 init() 会初始化 LLM 连接
注册服务到 Nacos（供 Java 端通过 Feign 发现）
```

**关闭阶段做的事情：**

```
遍历 AGENTS 字典中的所有 Agent
  └─ 对每个 Agent 调用  await agent.destroy()
从 Nacos 注销服务
```

**这意味着：** 你只需要把 Agent 注册到 `**AGENTS`** 字典中，启动时框架会自动调用它的 `**init(****)`** 方法。不需要手动管理生命周期。

### 1.5.3. web/routers/ChatRouter.py — 路由分发与 AGENTS 注册机制

这是 **理解 Agent 工作原理最关键的文件**。请求的流转过程如下：

```
① 请求到达 POST /chat
② ChatRouter 从请求体中取出 agentId（如 1001）
③ 从 AGENTS 字典查找 agentId 对应的 Agent 实例
   └─ AGENTS.get(1001) → 如果找不到，返回 "Agent not found"
④ 调用 Agent 的 execute_one_shot() 方法
⑤ 返回结果
```

核心代码只有四行：

```
agent = AGENTS.get(req.agentId, None)    # 按 ID 查找 Agent
if agent is None:                         # 找不到就报错
    return f"Agent not found"
return await agent.execute_one_shot(...)  # 找到就执行
```

`**AGENTS**` **注册表是整个系统的调度核心。** 它是一个 `**dict[int, BaseAgent]`**，键是 Agent ID，值是 Agent 实例。所有进入** `**/chat` 的请求，最终都会经过这个字典路由到对应的处理逻辑。

### 1.5.4. agent/BaseAgent.py — 智能体抽象基类

所有`**Agent**`智能体 都继承自这个类，需要注意以下抽象方法 —— **编写的 Agent 必须实现它们：**

| **方法**                   | **用途**                               |
| ------------------------ | ------------------------------------ |
| `**execute()**`          | 流式输出，返回 SSE 流                        |
| `**execute_one_shot()**` | 一次性返回结果                              |
| `**id()**`               | 返回 Agent 的唯一编号，如：1001,1002,1003，xxxx |
| `**session_detail()**`   | 获取会话历史                               |
| `**delete_session()**`   | 删除会话                                 |

`**init_llm()**` **方法**最常用的工具方法。它从 `**application.yml`** 中读取 AI 模型的配置（Model、API Key、Base URL 等），自动创建 `**ChatOpenAI`** 实例。你在自己的 Agent 中只需一行：

```
self.llm = super().init_llm("openai")
```

此外，文件下半部分提供了一些工具函数：

- `**make_sse_event()**` — 构造 SSE 事件格式消息（流式输出用，本课不涉及）
- `**parse_agent_response()**` — **重点函数**，用于解析 LLM 的返回结果，提取结构化数据。它在 `**agent.ainvoke()`** 返回的原始结果中查找 `**structured_response`** 字段，如果有就返回，否则从消息列表中提取

### 1.5.5. agent/Agents.py — 注册Agent

```
from agent.BaseAgent import BaseAgent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {

}
```

这是一个空的字典。它就是你在动手环节中需要填充的位置。 预期的最终状态是：

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent  # 你自己编写的 Agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
    ............
}
```

Agent注册流程：

```
你编写 RiskControlAgent.py
  └─ 定义 class RiskControlAgent(BaseAgent)
  └─ 实现 id() → return 1001
  └─ 创建全局实例  risk_control_agent = RiskControlAgent()
      │
      ▼
你编写 risk/__init__.py
  └─ from .RiskControlAgent import risk_control_agent
      │
      ▼
你修改 Agents.py
  └─ from agent.risk import risk_control_agent
  └─ AGENTS[risk_control_agent.id()] = risk_control_agent
      │
      ▼
服务启动 → WebApp.py 遍历 AGENTS → 调用 risk_control_agent.init()
      │
      ▼
Java 端发请求 POST /chat {agentId: 1001}
  → ChatRouter 查 AGENTS → 找到 RiskControlAgent
  → 调用 execute_one_shot() → AI 评估风控 → 返回结果
```

**如果漏掉了某个环节：**

| **遗漏**                      | **后果**                                         |
| --------------------------- | ---------------------------------------------- |
| 忘记在 `**Agents.py**` 注册      | 请求 `**agentId=1001**`时返回 "Agent not found"     |
| 忘记创建 `**risk/__init__.py**` | `**from agent.risk import ...**` 报 ImportError |
| 忘记创建全局实例                    | `**Agents.py**` 中 `**risk_control_agent**` 未定义 |

### 1.5.6. config/ 和 common/Common.py — 配置体系

`**config/**` 目录提供了四个全局可用的配置对象：

| **对象**               | **来源**                 | **用途**                  |
| -------------------- | ---------------------- | ----------------------- |
| `**config_manager**` | `**ConfigManager.py**` | 读取 YAML 和 `**.env**` 配置 |
| `**nacos_config**`   | `**NacosConfig.py**`   | Nacos 配置中心操作            |
| `**redis_config**`   | `**RedisConfig.py**`   | Redis 连接管理              |
| `**logger**`         | `**Logger.py**`        | 日志输出                    |

`**common/Common.py**` 定义了所有配置项的 Key 常量。

```
# Common.py 中的关键常量
PROMPT_RISK_CHAT_DATA_ID = "prompt.risk"

# 在 application.yml 中对应的配置：

# prompt:
#   risk: risk-agent-system-message.txt
```

这串连接是：`**Common.py**` 定义 Key → `**ConfigManager**` 从 YAML 读值（`**risk-agent-system-message.txt**`）→ `**NacosConfig**` 用这个 Data ID 去 Nacos 拉取提示词内容。

## 1.6. 风控实现分析

### 1.6.1. 风控需要哪些数据？

登录风控的核心是 **对比当前登录行为和历史登录行为**，所以需要：

| **数据**    | **来源**                  | **用途**     |
| --------- | ----------------------- | ---------- |
| 当前登录的 IP  | 请求中获取                   | 判断是否为常用 IP |
| 当前登录的设备信息 | 请求中获取（User-Agent等）      | 判断是否为常用设备  |
| 当前登录的账号   | 请求中获取                   | 查询该账号的历史记录 |
| 历史登录记录    | `**cc_login_record**` 表 | 分析登录规律     |

**表结构：**

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779369192686-ead1b5db-9243-494a-a5bd-fc3797f510bb.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**结论：** Java 端负责收集和存储这些数据，Python 端负责分析判断。

### 1.6.2. 风控规则是什么？

规则必须是 **可量化、可编程** 的判断条件：

| **规则**    | **条件**              | **风险等级** | **判定依据**           |
| --------- | ------------------- | -------- | ------------------ |
| 短时间登录失败   | 10分钟内失败 ≥5 次        | HIGH     | loginStatus=0 的记录数 |
| 短时间登录失败   | 10分钟内失败 ≥3 次        | MEDIUM   | 同上                 |
| 新IP登录     | 当前IP从未出现在历史记录中      | MEDIUM   | 对比 loginIp 字段      |
| 新设备登录     | 当前设备从未出现在历史记录中      | MEDIUM   | 对比 deviceInfo 字段   |
| 新IP + 新设备 | 同时满足以上两条            | HIGH     | 组合判定               |
| IP变化频繁    | 最近5次成功登录的 IP ≥3 个不同 | MEDIUM   | 统计去重               |

**结论：** 规则可以分为两类——计数类（失败次数、IP数量）和匹配类（是否出现过）。AI 能同时处理这两类判断。

### 1.6.3. 接口如何定义？

Java 端和 Python 端之间需要约定好接口格式：

```
{
  "question": "评估账号：admin，最近登录信息：[{...}, {...}]",
  "sessionId": "1",
  "userToken": "DEFAULT_USER_TOKEN",
  "agentId": 1001
}
```

```
{
  "riskLevel": "LOW",
  "needCaptcha": false,
  "reason": "登录环境正常"
}
```

**结论：** 接口确定后，Java 和 Python 可以并行开发。

## 1.7. 实现风控 AI Agent

### 1.7.1. 任务列表

1. 创建 `agent/risk/`风控智能体模块
2. 创建 `agent/prompts/` 提示词配置模块
3. 在 `Agents.py` 注册智能体
4. 在 `Nacos` 配置提示词
5. 启动测试 `/chat` 接口

### 1.7.2. 创建风控Agent

```
from dataclasses import dataclass
from enum import Enum
from typing import Optional

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage

from agent.BaseAgent import *


class RiskLevel(Enum):
    """风险等级枚举"""
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"


@dataclass
class RiskLoginResponse:
    """登录风险响应（LangChain结构化输出）"""
    riskLevel: RiskLevel
    needCaptcha: bool
    reason: str


class RiskControlAgent(BaseAgent):

    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None
        self.agent = None

    async def init(self):
        """初始化：创建 LLM + 创建 LangChain Agent"""
        # 1. 从 BaseAgent 继承的 LLM 初始化方法
        self.llm = super().init_llm(self.provider)

        # 2. 创建 Agent 并指定结构化输出格式
        self.agent = create_agent(
            model=self.llm
        )

    async def execute_one_shot(self, question, session_id, user_token):
        """非流式执行：调用LLM并解析结果"""
        # 1. 构建消息：SystemMessage(提示词) + HumanMessage(问题)
        prompts = [
            SystemMessage(system_prompt_config.chat_risk_message),
            HumanMessage(question)
        ]

        # 2. 调用 LLM
        result = await self.agent.ainvoke({"messages": prompts})

        # 3. 解析结构化结果
        return parse_agent_response(result, RiskLoginResponse)

    def id(self) -> int:
        return 1001

    def is_streaming(self) -> bool:
        return False

    async def execute(self, question, session_id, user_token):
        raise NotImplementedError("暂不提供流式实现")

    async def session_detail(self, user_id, session_id):
        raise NotImplementedError("暂不提供实现")

    async def delete_session(self, session_id):
        raise NotImplementedError("暂不提供实现")


# 全局单例
risk_control_agent = RiskControlAgent()
```

```
from .RiskControlAgent import risk_control_agent
```

**关键代码讲解：**

| **代码**                                                  | **作用**         | **如果不这样做会怎样？** |
| ------------------------------------------------------- | -------------- | -------------- |
| `create_agent(response_format=RiskLoginResponse)`       | 强制LLM输出结构化JSON | AI可能乱回复        |
| `SystemMessage(system_prompt_config.chat_risk_message)` | 注入系统提示词（风控规则）  | AI不知道规则        |
| `HumanMessage(question)`                                | 传入具体的登录数据      | AI不知道评估谁       |
| `parse_agent_response(result)`                          | 从LLM响应中提取结构化数据 | 解析失败           |

### 1.7.3. 提示词配置

```
class SystemPromptConfig:
    """支持热更新（轮询）的系统提示词配置"""

    chat_risk_message: str = ""

    _config_map: dict = field(default_factory=lambda: {
        PROMPT_RISK_CHAT_DATA_ID: "chat_risk_message",
    })

    _snapshots: dict = field(default_factory=dict)  # 用于存放 MD5 快照
    _lock: threading.Lock = field(default_factory=threading.Lock)

    def __post_init__(self):
        self.client = nacos_config.get_config_client()

        # 初次加载
        self.load_all_configs()

        # 启动热更新线程
        threading.Thread(target=self._watch_loop, daemon=True).start()
        logger.info("[HOT-UPDATE] 配置热更新线程已启动")

### 省略其他代码 ###
```

### 1.7.4. 注册Agent

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
}
```

### 1.7.5. 配置 Nacos 提示词

将下面提示词写到到nacos的配置中心：

```
##定义

你是一个 **登录安全风控 AI**，需要根据用户当前登录信息与历史登录记录判断登录风险。

历史登录数据主要字段：

- account：账号
- userType：用户类型（1管理员 2快递员 3司机 4用户）
- loginIp：登录IP
- deviceInfo：设备信息
- loginStatus：登录状态（0失败 1成功）
- failReason: 登录失败原因
- loginTime：登录时间

---

## 风险等级

LOW：正常  
MEDIUM：需要验证码  
HIGH：高风险登录

如果命中多个规则，取最高风险等级。

---

## 风控规则

1. **短时间登录失败**
- 10分钟内失败 ≥5 次 → HIGH
- 10分钟内失败 ≥3 次 → MEDIUM

2. **新IP登录**
- 当前 IP 从未出现 → MEDIUM

3. **新设备登录**
- device_info 从未出现 → MEDIUM

4. **新IP + 新设备**
- 同时出现 → HIGH

5. **IP变化频繁**
- 最近5次成功登录 IP ≥3 个 → MEDIUM

---

## 输出格式（必须是 JSON）
{
  "riskLevel": "LOW | MEDIUM | HIGH",
  "needCaptcha": true | false,
  "reason": "风险原因"
}

规则：
- LOW → needCaptcha = false
- MEDIUM / HIGH → needCaptcha = true
- reason 用中文说明原因，多个原因用逗号分隔

示例：
{"riskLevel": "MEDIUM","needCaptcha": true,"reason": "新IP登录"}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779370981997-d402ef1e-1d14-40e3-8e25-9450837e8156.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 1.7.6. 接口测试

启动 chain-cloud-agent-server 服务进行测试：

```
########## 测试1（正常登录）：
请求体：
{
    "question": "评估账号：admin，当前登录信息：loginIp:192.168.1.100, deviceInfo:Chrome-Windows，最近登录信息：[{\"account\":\"admin\",\"userType\":1,\"loginIp\":\"192.168.1.100\",\"deviceInfo\":\"Chrome-Windows\",\"loginStatus\":1,\"loginTime\":\"2026-05-20T10:00:00\"},{\"account\":\"admin\",\"userType\":1,\"loginIp\":\"192.168.1.100\",\"deviceInfo\":\"Chrome-Windows\",\"loginStatus\":1,\"loginTime\":\"2026-05-20T09:00:00\"}]",
    "sessionId": "1",
    "userToken": "test",
    "agentId": 1001
}

预期响应：
{
    "riskLevel": "LOW",
    "needCaptcha": false,
    "reason": "登录环境正常，IP和设备均为常用"
}


########## 测试2（新IP登录）：
请求体：
{
    "question": "评估账号：admin，当前登录信息：loginIp:10.0.0.99, deviceInfo:Chrome-Windows，最近登录信息：[{\"account\":\"admin\",\"userType\":1,\"loginIp\":\"192.168.1.100\",\"deviceInfo\":\"Chrome-Windows\",\"loginStatus\":1,\"loginTime\":\"2026-05-20T10:00:00\"},{\"account\":\"admin\",\"userType\":1,\"loginIp\":\"192.168.1.100\",\"deviceInfo\":\"Chrome-Windows\",\"loginStatus\":1,\"loginTime\":\"2026-05-20T09:00:00\"}]",
    "sessionId": "1",
    "userToken": "test",
    "agentId": 1001
}

预期响应：
{
    "riskLevel": "MEDIUM",
    "needCaptcha": true,
    "reason": "新IP登录"
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779373027316-447faf8b-e416-47a0-9230-82347ee4b43f.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_26%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

更多的测试数据参考：👉 [登录风控测试数据](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/login-risk-test-data)

# 2. Java集成AI风控服务

## 2.1. 业务流程

```
登录请求发起
    │
    ▼
Controller → HttpUtil 获取 IP + 设备信息
    │
    ▼
Service → AIGCFeign.assessLoginRisk(account, userType, loginIp, deviceInfo)
    │
    ▼
AIGC 内部 → RiskControlController → RiskControlServiceImpl
    │                                        │
    │                                  查询登录记录(AuthFeign)
    │                                  构造问题 → 调 Python(AgentServerClient)
    │                                  解析 → 返回 RiskLoginResponse
    ▼
Service 根据 riskLevel 决策：
  ├─ HIGH   → 拒绝登录
  ├─ MEDIUM → 标记需验证码
  └─ LOW    → 正常登录
```

## 2.2. 代码实现

### 2.2.1. 实现步骤

- [x] Step 1: 实现 AIGC 风控服务内部逻辑

└─ 新建 RiskControlServiceImpl + 编排 Controller

- [x] Step 2: 各端登录集成风控

└─ 管理端/快递员/司机端，注入 AIGCFeign → 先风控 → 再登录

- [x] Step 3: 全链路测试

└─ 启动所有服务 → 功能测试

### 2.2.2. Step 1: 实现 AIGC 风控服务内部逻辑

RiskControlService的方法定义：

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.RiskLoginResponse;
import com.itheima.chaincloud.domain.aigc.domain.RiskRefreshTokenResponse;

public interface RiskControlService {

    /**
     * 登录风险评估
     *
     * @param account  评估账号
     * @param userType 用户类型，1-管理员 2-快递员 3-司机 4-用户
     * @param loginIp    登录 IP 地址
     * @param deviceInfo 设备信息
     * @return 风险评估结果
     */
    RiskLoginResponse assessLoginRisk(String account, Integer userType, String loginIp, String deviceInfo);

    /**
     * refreshToken风险评估
     *
     * @param body 评估的信息
     * @return 风险评估结果
     */
    RiskRefreshTokenResponse assessRefreshTokenRisk(String body);
}
```

逻辑流程图：

```
assessLoginRisk(account, userType, loginIp, deviceInfo)
    │
    ├─ AuthFeign.queryRecordList() → 最近 10 条登录记录
    │
    ├─ 记录为空？ → return MEDIUM("首次登录")
    │
    ├─ 构造 question：
    │   "评估账号：xxx，当前登录信息：loginIp:xxx, deviceInfo:xxx，最近登录信息：[...]"
    │
    ├─ AgentServerClient.chat() → Python AI 服务
    │
    └─ JSONUtil.toBean() → RiskLoginResponse
```

实现风控方法：

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.core.collection.CollUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.auth.AuthFeign;
import com.itheima.chaincloud.common.util.StrUtil;
import com.itheima.chaincloud.domain.aigc.domain.RiskLoginResponse;
import com.itheima.chaincloud.domain.aigc.domain.RiskRefreshTokenResponse;
import com.itheima.chaincloud.domain.aigc.enums.RiskLevel;
import com.itheima.chaincloud.domain.auth.domain.LoginRecordDTO;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.RiskControlService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class RiskControlServiceImpl implements RiskControlService {

    private final AuthFeign authFeign;
    private final AgentServerClient agentServerClient;

    @Value("${agent.risk.login}")
    private Long riskLoginAgentId;

    @Override
    public RiskLoginResponse assessLoginRisk(String account, Integer userType, String loginIp, String deviceInfo) {
        log.info("【风控服务】开始进行风险评估，账号：{}", account);

        // 1. 根据账号查询最近的登录信息
        var loginRecords = authFeign.queryRecordList(account, userType);

        // 2. 调用外部的 AI 服务，将最近的登录信息传递过去，由 AI 大模型进行识别风险等级
        var aiResult = callAiRiskService(account, loginIp, deviceInfo, loginRecords);

        log.info("【风控服务】风险评估完成，账号：{}, 风险等级：{}, 需要验证码：{}, 原因：{}",
                account, aiResult.getRiskLevel().getCode(), aiResult.getNeedCaptcha(), aiResult.getReason());

        return aiResult;
    }

    /**
     * 调用外部 AI 服务进行风险评估（目前模拟实现）
     *
     * @param account      账号
     * @param loginRecords 登录记录列表
     * @return 风险评估结果
     */
    private RiskLoginResponse callAiRiskService(String account, String loginIp, String deviceInfo, List<LoginRecordDTO> loginRecords) {
        if (CollUtil.isEmpty(loginRecords)) {
            return new RiskLoginResponse(RiskLevel.MEDIUM, true, "首次登录");
        }

        log.debug("【AI风控服务(Login)】开始调用 AI 服务，账号：{}, 登录记录数：{}", account, loginRecords.size());
        var question = StrUtil.format("""
                评估账号：{},
                当前登录信息：loginIp:{}, deviceInfo:{},
                最近登录信息：{}
                """, account, loginIp, deviceInfo, JSONUtil.toJsonStr(loginRecords));

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(question)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.riskLoginAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        return JSONUtil.toBean(result, RiskLoginResponse.class);
    }

    @Override
    public RiskRefreshTokenResponse assessRefreshTokenRisk(String body) {
        return null;
    }
}
```

在bootstrap-local.yml中增加智能体id的配置：

```
agent:
  risk:
    login: 1001
```

Controller调用Service：

```
package com.itheima.ms.aigc.controller;

import com.itheima.chaincloud.domain.aigc.domain.RiskLoginResponse;
import com.itheima.ms.aigc.service.RiskControlService;
import io.swagger.annotations.Api;
import io.swagger.annotations.ApiOperation;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Slf4j
@RestController
@Api(tags = "AI 风控接口")
@RequestMapping("/aigc/risk")
@RequiredArgsConstructor
public class RiskControlController {

    private final RiskControlService riskControlService;

    /**
     * 登录账号的风险评估
     *
     * @param account    评估账号
     * @param userType   用户类型，1-管理员 2-快递员 3-司机 4-用户
     * @param loginIp    登录 IP 地址
     * @param deviceInfo 设备信息
     * @return 风险评估结果
     */
    @PostMapping("/login")
    @ApiOperation("登录风险评估")
    public RiskLoginResponse assessLoginRisk(@RequestParam("account") String account,
                                             @RequestParam("userType") Integer userType,
                                             @RequestParam("loginIp") String loginIp,
                                             @RequestParam("deviceInfo") String deviceInfo) {
        return this.riskControlService.assessLoginRisk(account, userType, loginIp, deviceInfo);
    }

}
```

### 2.2.3. Step 2: 各端登录集成风控

三个端都能集成风控服务，由于快递员端和司机端的前端（APP）没有集成验证码功能，所以就只在管理员端集成了，实际上道理都是一样的。

```
    private final AIGCFeign aigcFeign;

    /**
     * 登录
     *
     * @param login 用户登录信息
     * @return 登录结果
     */
    @Override
    public R<LoginDTO> login(LoginParamDTO login) {
        //1. 进行风险评估
        log.debug("【登录】开始进行风险评估，账号：{}", login.getAccount());
        // 获取客户端 IP 和设备信息
        var clientIp = HttpUtil.getClientIp();
        var deviceInfo = HttpUtil.getDeviceInfo();

        var riskResponse = this.aigcFeign.assessLoginRisk(login.getAccount(), 1, clientIp, deviceInfo);
        log.debug("【登录】风险评估结果：风险等级={}, 需要验证码={}, 原因={}", riskResponse.getRiskLevel().getCode(), riskResponse.getNeedCaptcha(), riskResponse.getReason());

        //2. 根据风险等级决定是否需要验证码
        if(riskResponse.getNeedCaptcha() && StrUtil.isEmpty(login.getCode())){
            return R.error("当前登录存在风险，需要验证码");
        }

        if (riskResponse.getNeedCaptcha()) {
            //需要验证码，校验验证码参数
            if (ObjectUtil.hasEmpty(login.getCode(), login.getKey())) {
                return R.error("验证码不能为空");
            }

            //校验验证码
            String redisKey = CAPTCHA_REDIS_PREFIX + login.getKey();
            String redisValue = this.stringRedisTemplate.opsForValue().get(redisKey);
            if (ObjectUtil.isEmpty(redisValue)) {
                return R.error("验证码已过期");
            }
            //验证码只能使用一次，所以需要将验证码删除
            this.stringRedisTemplate.delete(redisKey);
            boolean verify = captchaGenerator.verify(redisValue, login.getCode());
            if (!verify) {
                return R.error("验证码不正确");
            }
            log.debug("【登录】验证码验证通过，账号：{}", login.getAccount());
        }

        //3. 校验用户名密码（如果不需要验证码，则跳过上面的验证码校验）
        if (ObjectUtil.hasEmpty(login.getAccount(), login.getPassword())) {
            return R.error("用户名、密码不能为空");
        }


        //4. 调用权限管家接口进行登录
        log.debug("【登录】开始执行登录操作，账号：{}, IP: {}, 设备：{}", login.getAccount(), clientIp, deviceInfo);
        var loginDTO = this.authFeign.login(login.getAccount(), login.getPassword(), 1, clientIp, deviceInfo);

        if (ObjectUtil.isNotEmpty(loginDTO)) {
            //登录成功
            log.debug("【登录】登录成功，账号：{}", login.getAccount());
            return R.success(loginDTO);
        }

        //登录失败
        log.debug("【登录】登录失败，账号：{}", login.getAccount());
        return R.error("用户名或密码错误");
    }
```

### 2.2.4. Step 3: 全链路测试

测试前，可以将 `cc_login_record` 表的数据清空：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779418822678-09a8db88-c333-4774-87e7-4d5440d7c536.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_16%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

首次登录，需要验证码：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779418786040-aae77c4a-530e-4dfe-9124-72722829e3e7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

查看 `aigc` 服务日志：（第一次需要验证码，第二次就不需要了）

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779418995115-79777981-fc84-427f-9cfa-43ee18297fa3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 3. 用户端登录

## 3.1. 功能需求

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779436936089-05c9df0c-2ab4-4aca-93ab-427fd7385295.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_62%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 3.2. 运行前端系统

参考： [前端部署文档](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/gbbx240on940uyv2) ，将前端系统跑起来，进行功能测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779437114839-eaf54c7c-64f9-4e07-ac52-a2726f0e0d62.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_41%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

🚨 确认 `utils/env.js` 文件中配置的后端url地址是否正确。

## 3.3. 功能测试

需要将 `chain-cloud-ms-web-customer` 运行起来：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779437282007-80bd4fde-3bfc-499d-a10b-120767e21add.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_16%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779437367139-6d48d4e1-f2b5-4190-871e-446993326bb3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_10%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779437399953-14936b04-9d11-4fe5-9caf-ed560f75c1a2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到已经登录成功了，返回了2个token。

检查redis中是否写入用户登录信息：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779437487996-273d1f4c-1be7-449b-bc81-1c83d6595158.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

这就说明已经登录成功了。

但是，由于网关中没有实现对于用户端请求的校验，所以，有些请求依然是失败的：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779437844650-aaf802d1-8591-4653-ba9c-c8cfdb806301.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

这是正常的，后面我将完善网关后这些请求就正常可以访问了。

## 3.4. 登录功能实现

关于用户端登录的实现，我们就不作为课堂内容讲解了，这部分作为学生自学内容，希望同学们能认真学习。（这部分内容还是很有含金量的）

文档：👉 [用户端登录的实现](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/dpr7vhd7eeuyyoc6)

## 3.5. 实现网关校验

接下来，我们来实现网关对用户端请求的校验，这个的实现依然使用AI来完成：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779440717061-dfbebd8d-e82c-4114-8574-5871bb1685c0.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_57%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

完整对话记录：https://opncd.ai/share/6pM0lqyB

执行完成：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779443471425-427076d8-32cb-4d18-b546-aa6607382cb5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_56%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

生成的代码`return BeanUtil.toBean(MapUtil.of(Constants.GATEWAY.USER_ID, userId), AuthUserInfoDTO.class);`中由于 `AuthUserInfoDTO` 中的`userId`字段添加了`@Alias("sub")`注解，导致设置值失败，所以采用new对象的方式进行构造对象，改造完成的代码如下：

```
package com.itheima.gateway.filter;

import com.itheima.auth.sdk.dto.AuthUserInfoDTO;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.common.util.JwtUtils;
import com.itheima.gateway.config.MyConfig;
import com.itheima.gateway.properties.JwtProperties;
import lombok.extern.slf4j.Slf4j;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.factory.AbstractGatewayFilterFactory;
import org.springframework.stereotype.Component;

import javax.annotation.Resource;

/**
 * 用户端token拦截处理
 * <p>
 * 用户端使用自定义 RSA-256 JWT（仅包含 userId），与 itcast-auth SDK 的 token 机制不同。
 * 从 access_token 请求头获取 token，使用 JwtUtils + RSA 公钥校验，
 * 不需要做角色权限校验。
 */
@Slf4j
@Component
public class CustomerTokenGatewayFilterFactory extends AbstractGatewayFilterFactory<Object> implements AuthFilter {

    @Resource
    private MyConfig myConfig;

    @Resource
    private JwtProperties jwtProperties;

    @Override
    public GatewayFilter apply(Object config) {
        return new TokenGatewayFilter(myConfig, this);
    }

    @Override
    public AuthUserInfoDTO check(String token) {
        var claims = JwtUtils.checkToken(token, jwtProperties.getPublicKey());
        if (claims == null) {
            return null;
        }
        var userIdObj = claims.get(Constants.GATEWAY.USER_ID);
        if (userIdObj == null) {
            return null;
        }
        var userId = Long.valueOf(userIdObj.toString());
        var userInfo = new AuthUserInfoDTO();
        userInfo.setUserId(userId);
        return userInfo;
    }

    @Override
    public Boolean auth(String token, AuthUserInfoDTO authUserInfoDTO, String path) {
        return true;
    }

    @Override
    public String tokenHeaderName() {
        return Constants.GATEWAY.ACCESS_TOKEN;
    }
}
```

启动相关的服务进行测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779444396224-f220f77a-db41-4cf3-987a-bbfdffbd4e00.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，数据已经成功获取到了，说明请求经过网关已经校验通过了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779444664122-9ec65c5f-d652-4e87-a012-e70347fd56b8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 4. 刷新token AI风控

## 4.1. 为什么需要刷新token风控？

### 4.1.1. 回顾双token三验证

在上一章实现的双token三验证解决方案中，我们引入了两个token：

| **Token**       | **有效期** | **用途**           |
| --------------- | ------- | ---------------- |
| `access_token`  | 15分钟    | 接口访问凭证           |
| `refresh_token` | 240小时   | 用于刷新access_token |

这一方案的核心思想是：`**access_token**`**短命降低泄露风险，`****refresh_token`****长命提升用户体验**。

### 4.1.2. 存在的问题

前面我们通过**登录风控**解决了登录环节的安全问题——识别异常IP、异常设备、暴力破解等风险。但是，攻击者不一定非要通过登录来攻破系统：

**攻击场景一：refresh_token泄露**

1. 攻击者通过XSS、中间人攻击等手段获取用户的`refresh_token`
2. 攻击者在自己的设备上调用刷新接口，获取新的`access_token`
3. 攻击者持续刷新，长期维持登录态
4. 系统无法区分"合法用户"和"攻击者"

**攻击场景二：session劫持后的持续性攻击**

1. 用户在某公共场所（网吧、咖啡厅）登录系统
2. 攻击者通过本地存储窃取refresh_token
3. 用户离开后，攻击者仍然可以用refresh_token操控账号

**攻击场景三：多设备分发**

1. 一个团队共享一个付费账号
2. 通过各种手段获取`refresh_token`
3. 在多台设备上同时使用，系统无法约束

### 4.1.3. 登录风控 vs 刷新token风控

| **对比维度** | **登录风控**                         | **刷新token风控**                  |
| -------- | -------------------------------- | ------------------------------ |
| 触发时机     | 用户登录时                            | 每次刷新token时                     |
| 验证频率     | 一次性                              | 持续迭代（每15分钟可能触发一次）              |
| 核心数据     | 当前IP、设备、历史登录记录                   | 登录时IP/设备 vs 刷新时IP/设备           |
| 新增维度     | -                                | 刷新间隔、刷新次数、两地距离                 |
| 外部依赖     | 不需要                              | 需要高德地图API（IP定位+距离计算）           |
| 输出       | {riskLevel, needCaptcha, reason} | {riskLevel, riskScore, reason} |
| 风险模型     | 离散规则分类                           | 连续评分聚合                         |

📚 **核心差异一句话总结**：登录风控是**"准入控制"**，看你**能不能进**；刷新token风控是**"持续评估"**，看你**是不是越来越可疑**。

## 4.2. 方案设计

### 4.2.1. 风险维度分析

刷新token场景下，我们可以捕获以下关键信息进行风险判断：

```
输入字段：
  loginIP            - 登录时的IP
  loginDeviceInfo    - 登录时的设备信息
  loginTime          - 登录时间
  lastRefreshTime    - 上次刷新token的时间
  refreshCount       - 累计刷新次数
  refreshIP          - 本次刷新请求的IP
  refreshDeviceInfo  - 本次刷新请求的设备信息
```

基于这些字段，我们设计了 **5个风险维度 + 2个组合加分项**。

### 4.2.2. 维度一：IP变化风险

如果刷新IP和登录IP相同，说明用户没有更换网络环境，风险为0。

如果不同，我们需要知道**这两个IP之间的距离**。距离越远，可疑程度越高。

| 距离范围       | 风险加分 | 典型场景   |
| ---------- | ---- | ------ |
| ≤10km      | +0   | 同城不同基站 |
| 10-100km   | +0.1 | 跨区通勤   |
| 100-500km  | +0.2 | 跨城市出差  |
| 500-2000km | +0.4 | 跨省出行   |
| >2000km    | +0.6 | 跨国/跨大区 |

📚 要想计算出两个IP对应的地址之间的距离，就得引入三方地图服务，如：高德地图、百度地图，所以，我们就可以让AI大模型通过MCP来拥有地图能力。

### 4.2.3. 维度二：设备变化风险

设备信息是判断身份的重要依据。

| 条件                                   | 风险加分 |
| ------------------------------------ | ---- |
| refreshDeviceInfo == loginDeviceInfo | +0   |
| 刷新设备与登录设备不一致                         | +0.5 |

### 4.2.4. 维度三：IP+设备组合异常

单看IP变化或设备变化可能误判，但**两者同时异常**时风险显著上升。

| 条件                          | 风险加分 |
| --------------------------- | ---- |
| distance > 500km **且** 设备变化 | +0.2 |

📚 例如：用户在北京登录，5分钟后刷新请求从美国IP发起，且设备从iPhone变成了Android——这极大概率是攻击。

### 4.2.5. 维度四：刷新间隔风险

如果这是**首次刷新**（refreshCount == 0），说明是正常的单次刷新，风险为0。

否则，计算距离上次刷新的时间间隔：

| 刷新间隔   | 风险加分 | 场景分析          |
| ------ | ---- | ------------- |
| >15分钟  | +0   | 正常频率          |
| 5-15分钟 | +0.1 | 略频繁           |
| 1-5分钟  | +0.3 | 较频繁，可能自动脚本    |
| <1分钟   | +0.7 | 极频繁，极可能是自动化攻击 |

📚 正常情况下，如果access_token有效期15分钟，用户15分钟后刷新一次是合理的。但如果1分钟刷新一次，基本可以断定是脚本在持续拉取token。

### 4.2.6. 维度五：刷新次数风险

一个正常用户短期内刷新次数是有限的。刷新次数过多说明可能存在自动化行为。

| 刷新次数    | 风险加分 |
| ------- | ---- |
| ≤200    | +0   |
| 201-288 | +0.1 |
| 289-350 | +0.3 |
| >350    | +0.6 |

### 4.2.7. 组合加分：快速跨地域

同时满足以下两个条件，说明攻击者在快速切换地域：

| **条件**                            | **风险加分** |
| --------------------------------- | -------- |
| 刷新间隔 < 5分钟 **且** distance > 500km | +0.3     |

📚 这是对"IP变化大 + 刷新频率高"组合场景的进一步惩罚。物理上不可能5分钟跨越500km。

### 4.2.8. 风险值的应用

riskScore = 所有维度风险值之和

| riskScore 范围 | 等级     | 处理策略        |
| ------------ | ------ | ----------- |
| <0.3         | LOW    | 放行，正常刷新     |
| 0.3 ~ 0.7    | MEDIUM | 加强验证（验证码）   |
| ≥0.7         | HIGH   | 拒绝刷新，要求重新登录 |

## 4.3. 整体流程

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779457029102-43c5608f-dfec-47fc-a89a-c57b1f898bb3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.4. 代码实现

### 4.4.1. 高德地图MCP Server

高德地图官方提供了MCP Server，将地图能力以工具的形式暴露给LLM。其官方文档地址：

https://lbs.amap.com/api/mcp-server/summary

高德MCP Server目前提供 **12 大核心能力**，下面是本项目中用到的两个：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779458151355-8a833732-a39f-4662-b225-b4b2ec46aba8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_26%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779458172086-b91e89fc-1091-4e71-bdfa-7f752d31da0e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_26%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 4.4.2. 集成高德MCP服务

集成高德MCP服务需要先注册开发者账号，如果没有注册过的同学，请自行注册，地址：https://lbs.amap.com/api/mcp-server/create-project-and-key

**第一步**，在.env文件中进行配置：

`AMAP_MCP_URL=https://mcp.amap.com/mcp?key={your_key_here}`

**第二步**，编写代码：

```
import asyncio

from langchain_mcp_adapters.client import MultiServerMCPClient

from config import config_manager, logger

class MCPService:
    """
    封装MCP服务的客户端
    """

    def __init__(self):
        servers_config = {}
        for item in config_manager.get("mcp-servers", []):
            servers_config[item["name"]] = {
                "transport": item["transport"],
                "url": item["url"]
            }

        self.client = MultiServerMCPClient(servers_config)

    async def get_tools(self, server_name: str | None = None):
        """
        获取所有工具列表
        """
        return await self.client.get_tools(server_name = server_name)

    async def get_tool(self, name: str):
        """
        根据名字获取工具
        """
        try:
            tools = await self.get_tools()
        except Exception as e:
            # 记录日志或处理异常
            logger.error(f"获取工具列表失败: {str(e)}")
            return None

        for tool in tools:
            if tool.name == name:
                return tool
        return None


mcp_service = MCPService()

if __name__ == "__main__":
    # 测试代码
    tools = asyncio.run(mcp_service.get_tools())
    print(f"tools:{tools}")

    print("-" * 100)

    tools = asyncio.run(mcp_service.get_tools("amap_mcp"))
    print(f"tools:{tools}")

    print("-"*100)


    tool = asyncio.run(mcp_service.get_tool("maps_ip_location"))
    print(f"maps_ip_location:{tool}")

    tool = asyncio.run(mcp_service.get_tool("maps_distance"))
    print(f"maps_distance:{tool}")
```

运行测试，可以看到已经获取到了所需要的工具：

```
maps_ip_location:name='maps_ip_location' description='IP 定位根据用户输入的 IP 地址，定位 IP 的所在位置' args_schema={'type': 'object', 'properties': {'ip': {'type': 'string', 'description': 'IP地址'}}, 'required': ['ip']} response_format='content_and_artifact' coroutine=<function convert_mcp_tool_to_langchain_tool.<locals>.call_tool at 0x00000264BA8CF380>
maps_distance:name='maps_distance' description='测量两个经纬度坐标之间的距离,支持驾车、步行以及球面距离测量' args_schema={'type': 'object', 'properties': {'origins': {'type': 'string', 'description': '起点经度，纬度，可以传多个坐标，使用竖线隔离，比如120,30|120,31，坐标格式为：经度，纬度'}, 'destination': {'type': 'string', 'description': '终点经度，纬度，坐标格式为：经度，纬度'}, 'type': {'type': 'string', 'description': '距离测量类型,1代表驾车距离测量，0代表直线距离测量，3步行距离测量'}}, 'required': ['origins', 'destination']} response_format='content_and_artifact' coroutine=<function convert_mcp_tool_to_langchain_tool.<locals>.call_tool at 0x00000264BA8CF920>
```

```
from .MCPService import mcp_service
```

**关键点解释：**

1. `servers_config` **的构建**：从 `application.yml` 的 `mcp-servers` 段读取配置，支持配置多个 MCP Server（但目前只有高德地图一个）
2. `MultiServerMCPClient`：`langchain-mcp-adapters` 提供的客户端类。它内部维护了到多个 MCP Server 的连接，并将 MCP Server 暴露的工具**转换为 LangChain 的** `BaseTool` **对象**。这样这些工具就可以直接被 LangChain Agent 使用了。
3. `get_tool(name)`：遍历工具列表，根据 `tool.name` 匹配。这里输入的 `maps_ip_location` 必须与 MCP Server 返回的 `name` 完全一致。

**对应的** `application.yml` **配置：**

```
mcp-servers:
  - name: amap_mcp
    transport: streamable_http
    url: ${AMAP_MCP_URL}
```

各字段含义：

- `name`：给这个MCP Server起的别名（随意命名，用于区分多个Server）
- `transport`：传输协议，高德支持 `streamable_http`（推荐）和 `stdio` 两种
- `url`：高德MCP服务的访问地址，通过环境变量 `AMAP_MCP_URL` 传入（避免敏感信息硬编码）

### 4.4.3. Agent系统提示词

在Nacos中创建配置：

- Data ID: `refresh-token-risk-agent-system-message.txt`
- Group: `DEFAULT_GROUP`

内容如下：

```
你是登录风控AI，判断 refresh_token 刷新风险。

输入字段：
loginIP
loginDeviceInfo
loginTime
lastRefreshTime
refreshCount
refreshIP
refreshDeviceInfo

可用工具：
maps_ip_location → 返回经纬度
maps_distance → 返回两地距离(km)

规则：

IP风险

若 refreshIP==loginIP → +0

否则，基于tools进行计算：

≤10km:+0
10-100km:+0.1
100-500km:+0.2
500-2000km:+0.4
>2000km:+0.6


设备变化

refreshDeviceInfo==loginDeviceInfo:+0
否则:+0.5


IP+设备异常

若 distance>500km 且 设备变化 → +0.2


首次刷新

refreshCount==0:+0


否则计算刷新间隔
interval = 当前时间-lastRefreshTime

>15m:+0
5-15m:+0.1
1-5m:+0.3
<1m:+0.7


快速跨地域

若 interval<5m 且 distance>500km → +0.3


刷新次数 refreshCount

≤200:+0
201-288:+0.1
289-350:+0.3
>350:+0.6


评分

riskScore = 所有风险值之和
若 >1 则按1计算


等级

riskScore <0.3 → LOW
0.3 ≤ riskScore <0.7 → MEDIUM
riskScore ≥0.7 → HIGH


返回JSON

{"riskLevel":"","riskScore":0.00,"reason":""}


要求

仅返回JSON
riskScore保留2位
reason≤40字
```

`application.yml` 中已经配置好了映射关系：

```
prompt:
  refresh-token-risk: refresh-token-risk-agent-system-message.txt
```

`Common.py` 中定义了常量：

```
PROMPT_REFRESH_TOKEN_RISK_CHAT_DATA_ID = "prompt.refresh-token-risk"
```

`SystemPromptConfig` 在启动时会自动从Nacos加载并将内容赋值到 `chat_refresh_token_risk_message` 字段，供Agent使用。同时内置轮询线程实现**热更新**——修改Nacos中的提示词后最多60秒自动生效，无需重启服务。

### 4.4.4. 代码实现Agent

```
from dataclasses import dataclass
from enum import Enum
from typing import Optional

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage
from langgraph.graph.state import CompiledStateGraph

from agent.BaseAgent import *
from agent.mcp import mcp_service
from agent.prompts import system_prompt_config


class RiskLevel(Enum):
    """风险等级枚举"""
    LOW = "LOW"
    MEDIUM = "MEDIUM"
    HIGH = "HIGH"


@dataclass
class RefreshTokenRiskResponse:
    """登录风险响应"""
    riskLevel: RiskLevel
    riskScore: float
    reason: str


class RefreshTokenRiskControlAgent(BaseAgent):

    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None  # LLM 实例
        self.agent: Optional[CompiledStateGraph] = None  # LangChain agent 实例

    async def init(self):
        """
        初始化 RiskControlAgent：
        1. 创建 LLM 实例
        2. 创建 LangChain Agent
        """
        # 初始化 LLM（统一走 openai-compatible 接口）
        self.llm = super().init_llm(self.provider)

        # 查询高德MCP工具
        ip_tool = await mcp_service.get_tool("maps_ip_location")
        distance_tool = await mcp_service.get_tool("maps_distance")

        # 通用智能体(包含了2个工具)
        self.agent = create_agent(
            model=self.llm,
            tools=[ip_tool, distance_tool]
        )

    async def execute(self, question: str, session_id: str, user_token: str) -> AsyncIterable[str]:
        pass

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        prompts = [
            SystemMessage(system_prompt_config.chat_refresh_token_risk_message),
            HumanMessage(question)
        ]

        result = await self.agent.ainvoke({"messages": prompts})
        return parse_agent_response(result, RefreshTokenRiskResponse)

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """RefreshTokenRiskControlAgent 的唯一 ID，用于系统标识"""
        return 1002

    # --- 以下两个方法 RefreshTokenRiskControlAgent 不支持，会话不需要状态保存 ---

   async def session_detail(self, user_id: int, session_id: str) -> list:
        """RefreshTokenRiskControlAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

   async def delete_session(self, session_id: str):
        """RefreshTokenRiskControlAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
refresh_token_risk_control_agent = RefreshTokenRiskControlAgent()
```

### 4.4.5. 注册智能体

```
from .RiskControlAgent import risk_control_agent
from .RefreshTokenRiskControlAgent import refresh_token_risk_control_agent
```

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent, refresh_token_risk_control_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
    refresh_token_risk_control_agent.id(): refresh_token_risk_control_agent,  # 1002
}
```

## 4.5. 接口测试

参考 [刷新token风控测试数据](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/dm1doutbqgelqpd9) 中的测试数据进行接口测试。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779504861175-2e4f97bc-b913-4e36-8308-8f72be7c0204.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.6. Java系统集成

前面我们完成了刷新 Token 风控的 AI Agent（ID 1002）以及对应的高德 MCP 服务，接下来需要在 Java 后端中将风控能力集成到业务链路中。

### 4.6.1. 集成思路

回顾一下**登录风控**的集成方式：

```
AuthServiceImpl(web-manager)
  └─► AIGCFeign.assessLoginRisk()   ← Feign 调用
       └─► RiskControlController     ← REST 端点
            └─► RiskControlServiceImpl  ← 核心逻辑
                 └─► AgentServerClient  ← 调用 AI Agent
```

刷新 Token 风控的集成模式完全相同，涉及 4 个文件的修改：

| 文件                                                                         | 变更                                     |
| -------------------------------------------------------------------------- | -------------------------------------- |
| `chain-cloud-ms-aigc-service/.../bootstrap-local.yml`                      | 新增 `agent.risk.refreshToken: 1002`     |
| `chain-cloud-ms-api/.../aigc/AIGCFeign.java`                               | 新增 Feign 方法 `assessRefreshTokenRisk()` |
| `chain-cloud-ms-aigc-service/.../service/impl/RiskControlServiceImpl.java` | 新增 `assessRefreshTokenRisk()`          |
| `chain-cloud-ms-web-customer/.../service/impl/TokenServiceImpl.java`       | 在 `refreshToken()` 中调用风控               |

整体流程如下：

```
用户端请求 /user/refresh
  └─► TokenServiceImpl.refreshToken()
       ├─► checkRefreshTokenRisk()
       │    ├─ 快速检查：IP 和设备是否同时变化
       │    └─ AI 评估：AIGCFeign.assessRefreshTokenRisk()
       │         └─► RiskControlServiceImpl
       │              └─► AgentServerClient(agentId=1002)
       │
       └─► 低风险 → 生成新 token
           ► 高风险 → 抛出异常，要求重新登录
```

### 4.6.2. 完善AIGC服务

#### 4.6.2.1. 添加配置

在 `bootstrap-local.yml` 中新增 refreshToken 风控的 Agent ID：

```
agent:
  risk:
    login: 1001
    refreshToken: 1002       # 新增
```

`refreshToken` 是 agent.risk 下的平级属性，使用了驼峰命名，这与 YAML 的多级嵌套风格保持一致。

#### 4.6.2.2. 实现Service

```
    @Value("${agent.risk.refreshToken}")
    private Long riskRefreshTokenAgentId;

    @Override
    public RiskRefreshTokenResponse assessRefreshTokenRisk(String body) {
        log.debug("【AI风控服务(RefreshToken)】开始调用 AI 服务，body：{}", body);

        var question = StrUtil.format("分析 refresh_token 风险：{}", body);
        var chatRequestDTO = ChatRequestDTO.builder()
                .question(question)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.riskRefreshTokenAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        return JSONUtil.toBean(result, RiskRefreshTokenResponse.class);
    }
```

#### 4.6.2.3. 实现Controller

```
    /**
     * refreshToken风险评估
     *
     * @param body  评估的信息
     * @return 风险评估结果
     */
    @ApiOperation("评估刷新令牌的风险")
    @PostMapping("/refreshToken")
    public RiskRefreshTokenResponse assessRefreshTokenRisk(@RequestBody String body) {
        return riskControlService.assessRefreshTokenRisk(body);
    }
```

#### 4.6.2.4. 增加Feign接口

```
    /**
     * refreshToken 风险评估
     *
     * @param body 评估的信息
     * @return 风险评估结果
     */
    @PostMapping("/risk/refreshToken")
    RiskRefreshTokenResponse assessRefreshTokenRisk(@RequestBody String body);
```

#### 4.6.2.5. 测试

重启 `aigc` 服务，进行接口测试：http://localhost:18200/doc.html

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779526212944-9cf669fc-39a7-4b65-bb8c-5d4048658534.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_53%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 4.6.3. 在刷新 Token 时调用风控

刷新 Token 的核心逻辑在 `TokenServiceImpl.refreshToken()` 中。我们需要在生成新 Token 之前，先进行风险检测。

#### 4.6.3.1. 设计思路

采用**三步验证法**，减少对 AI 服务的无效调用：

1. **快速检查**：如果刷新 IP 与登录 IP **相同**，且刷新设备与登录设备**也相同** → 直接判定为低风险（无需调用 AI）
2. **快速检查**：如果刷新 IP 与登录 IP **不同**，且刷新设备与登录设备**也不同** → 直接判定为高风险（无需调用 AI）
3. **AI 评估**：未通过快速检查的，调用 AI Agent 进行精确评分

正常用户在同一设备同一网络下刷新 Token 是安全的，而 IP 和设备同时变化大概率是攻击行为。

#### 4.6.3.2. 代码实现

```
    private boolean checkRefreshTokenRisk(Long userId) {
        // 根据用户id获取用户登录信息
        var loginInfo = this.memberService.getLoginInfo(userId);

        // 补充当前刷新ip和设备信息
        loginInfo.setRefreshIP(HttpUtil.getClientIp());
        loginInfo.setRefreshDeviceInfo(HttpUtil.getDeviceInfo());

        // 第一步：快速检查 - IP 和设备是否都没有变化
        if (StrUtil.equals(loginInfo.getLoginIP(), loginInfo.getRefreshIP())
                && StrUtil.equals(loginInfo.getLoginDeviceInfo(), loginInfo.getRefreshDeviceInfo())) {
            // ip和设备信息都与登录时一致，属于安全情况
            return false;
        }

        // 第二步：快速检查 - IP 和设备是否同时变化
        if (StrUtil.notEquals(loginInfo.getLoginIP(), loginInfo.getRefreshIP())
                && StrUtil.notEquals(loginInfo.getLoginDeviceInfo(), loginInfo.getRefreshDeviceInfo())) {
            // 刷新ip和登录ip不一致 并且 刷新设备信息和登录设备信息不一致，属于高风险情况
            return true;
        }

        // 第三步：调用AI服务进行精确评估（仅IP或仅设备变化的情况）
        var riskRefreshTokenResponse = this.aigcFeign.assessRefreshTokenRisk(JSONUtil.toJsonStr(loginInfo));
        // 高风险，拒绝生成新的token
        return riskRefreshTokenResponse.getRiskLevel() == RiskLevel.HIGH;
    }
```

在 `refreshToken()` 方法中调用：

```
@Override
public UserLoginVO refreshToken(String refreshToken) {
    // ... 前置校验（refreshToken 为空、JWT 校验、Redis 校验）...

    // 从claims中获取用户id
    var userId = MapUtil.getLong(originClaims, Constants.GATEWAY.USER_ID);

    // ★ 评估刷新token的风险
    if (this.checkRefreshTokenRisk(userId)) {
        throw new CCWebException("此次刷新token操作处于高风险等级，请重新登录");
    }

    // 更新用户登录信息
    this.memberService.updateLoginInfo(userId);

    // 删除原token，重新生成长短令牌
    // ...
}
```

#### 4.6.3.3. 测试

为了在短时间内测试刷新token功能，可以将accessToken有效期设置的短一些，测试完成后改回去，这样方便测试一些：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779535347041-5a898cb4-cdcf-48b7-85bb-9ca610ed1181.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 5. 每日作业

## 5.1. 作业一：用户端登录功能实现

**难度系数：**★★★★☆

**说明：用户端（微信小程序）与管理端/快递员端/司机端的登录方式不同——它不依赖 itcast-auth 的账号密码体系，而是基于微信小程序登录**（OAuth 2.0 授权码模式 + 手机号获取）。[用户端登录的实现](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/dpr7vhd7eeuyyoc6)

## 5.2. 作业二：为风控系统添加功能开关

**难度系数：**★★☆☆☆

**说明：在开发和测试阶段，频繁调用 AI Agent 影响调试效率；生产环境中也可能会因为 AI 服务异常导致登录/刷新链路故障。因此需要一个功能开关**来控制是否启用风控，关闭时直接放行，不影响主流程。

## 5.3. 作业三：为 AIGC 服务增加服务降级功能

**难度系数：★★★☆☆**

**说明：**`RiskControlServiceImpl` 通过 `AgentServerClient`（Feign）调用外部的 Python AI 服务。当 AI 服务因网络问题、负载过高或宕机而不可用时，Feign 调用会抛出异常（如 `RetryableException`、`HystrixTimeoutException`），导致登录/刷新链路直接断裂。需要一个**服务降级**机制：AI 不可用时，以默认风险（低风险）返回，保证主流程可用。

# 6. 面试连环问

**面试官问：**

- 有对接过微信小程序登录吗？说说集成的流程？
- 在项目中，用户登录成功后的token你们是怎么生成的？有效期是多久？有考虑过双token模式吗？谈谈你的想法。
- refresh_token 是怎么保证安全的？
- 项目中的登录风控是怎么实现的？AI 在其中扮演什么角色？
- 在刷新 Token 时，你们是如何判断是否存在风险的？具体有哪些维度？
- 你们是如何在 Java 后端中集成 AI 风控的？Feign 降级是怎么做的？


