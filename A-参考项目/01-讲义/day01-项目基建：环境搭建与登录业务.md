# 课程安排

- 项目认知

- 智链云途项目概述与业务定位

- 物流核心业务流程解析（寄件→取件→运输→派件→签收）

- 系统架构与技术架构全景图

- 开发环境搭建

- 虚拟机环境导入与服务清单

- 本地 hosts 配置与 Nginx 反向代理原理

- 代码拉取与分支管理（master / stu）

- JDK17 + Maven 配置与微服务启动验证

- AI VibeCoding 工具链

- Claude Code 安装与 IDEA 插件配置

- OpenCode 服务端部署与 Web 端使用

- AI 辅助开发的常见问题与解决技巧

- 登录业务实现（管理端）

- 登录接口分析与 AI 辅助设计

- 基于 Feign 调用 auth-service 实现登录

- 权限管家架构与接入方式

- 统一网关鉴权

- 网关路由设计与终端路径区分

- AI 解读网关模块代码结构

- 自定义 ManagerToken 过滤器实现 token 校验与角色鉴权

- Nacos 配置驱动的多角色登录控制

- 实战与总结

- 每日作业：独立完成司机端与快递员端登录

- 面试连环问梳理

# 课程目标

今天是智链云途项目的第一天。课程将带领学生全面了解智慧物流项目的业务场景与技术架构，完成开发环境搭建，并基于 AI 辅助开发的方式实现管理端登录业务与统一网关鉴权。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解物流行业的核心业务流程（下单→取件→转运→派件→签收）
- 了解智链云途项目的系统架构、技术架构与微服务模块划分

**【工程能力】**

- 能够独立完成虚拟机环境导入与基础服务验证
- 掌握项目代码拉取、分支管理与微服务启动调试
- 理解 Nginx 反向代理在开发环境中的作用

**【AI 开发】**

- 掌握 Claude Code / OpenCode 等 AI 编程工具的安装与使用
- 能够通过 AI 辅助进行接口分析、代码生成与代码优化
- 具备与 AI 高效协作的能力（补充上下文、纠正偏差、迭代优化）

**【业务开发】**

- 理解权限管家的架构定位与接入方式
- 能够基于 Feign 调用认证服务完成登录业务开发
- 掌握网关自定义过滤器的编写，实现 token 校验与角色鉴权
- 培养中台化服务思想，理解微服务间的调用链路

**【实战延伸】**

- 能够独立参考管理端逻辑，完成司机端与快递员端的登录实现
- 能够回答物流项目相关的常见面试问题

# 1. 项目介绍

## 1.1. 概述

**智链云途 AI 版** 是一个基于 **Spring Cloud Alibaba 微服务架构** 打造的【生产级】智慧物流项目。

项目完整覆盖物流核心业务，包括运单、仓储、运输、调度、配送等核心场景，真实还原企业级物流系统的业务复杂度与微服务架构设计，让你真正理解大型分布式系统是如何开发与运行的。

在传统微服务体系基础上，项目进一步将 **AI 技术与物流业务深度融合**，引入大模型、智能调度、智能风控、机器学习预测等能力，打造更贴近未来企业需求的智能物流系统。

你不仅可以学习：

- 企业级微服务架构设计
- 分布式系统开发与治理
- 物流调度核心业务
- 高并发与高可用实践

还可以深入了解：

- AI + 业务融合落地
- LLM 智能体调用
- XGBoost 智能预测
- AI 风控与智能决策

这是一个兼具 **业务完整度、技术深度、工程实践与 AI 含金量** 的真实项目课程。

## 1.2. 基本业务流程

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779276198225-78620ddc-2268-4925-abb3-9123c4d9b23f.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_49%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

流程说明：

- 客户在【**智链云途微信小程序**】中填写收、发件人地址，以及物品信息，提交订单
- 下单成功后，【**快递员上门取件**】，并要求用户进行【**在线支付**】
- 快递员取件成功后，会将快件送回到【**营业网点**】
- 快件到达营业网点后，司机开始运输，将快件交由【**转运中心**】进行一系列的转运
- 最后，快件会到达收件人所在的【**营业网点**】，再由【**快递员**】进行【**派件**】操作
- 收件人可以进行【**签收**】或【**拒收**】操作

## 1.3. 系统架构

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779282629435-01971020-d32c-45c6-9a9e-890daa39e468.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 2. 项目环境搭建

在学习项目课程的过程中，我们会用到一个已经准备好的虚拟机。这个虚拟机里预装了支持项目运行所需的各种基础服务，比如MySQL、Nacos、RabbitMQ和Redis等，这样一来，您就可以更加专注于学习本身而无需担心环境配置的问题了。

## 2.1. 虚拟机环境

### 2.1.1. 导入虚拟机

导入虚拟机具体参考文档：[智链云途 - 虚拟机环境手册](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/mgyv4b2y85141b4p "智链云途 - 虚拟机环境手册")

注意：只要按照文档导入虚拟机即可，其他软件无需自己安装，都已经安装了，并且开机自启。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779114434799-a7a5ee52-faed-4a23-8db0-d1d0e53da340.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_40%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

通过dps命令可以查询上述列表，dps是自定义命令。

自定义命令方法如下：

```
vim ~/.bashrc

#增加如下内容
alias dps='docker ps --format "table{{.ID}}\t{{.Names}}\t{{.Status}}\t{{.Ports}}"'
#保存退出

#生效
source ~/.bashrc
```

### 2.1.2. 配置本机hosts

修改本机的hosts文件：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1679476834536-c199d03c-845e-4207-aa73-7703c9fcbf1d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

一般不建议直接对该文件修改，推荐使用 [uTools](https://www.u.tools/) 工具中的`hosts`插件修改：*（uTools安装包在资料中有提供）*

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1679476801635-64802cdb-0194-4d31-9d30-2f0e4cb74fe0.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779114743842-c9359d62-e387-4fe7-8080-9f594cc08fd4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

内容如下：需要以管理员打开utools否则无法写入到hosts文件中，如果是本地容器需要修改127.0.0.1

```
192.168.150.101 auth.chain-cloud.com
192.168.150.101 rabbitmq.chain-cloud.com
192.168.150.101 nacos.chain-cloud.com
192.168.150.101 neo4j.chain-cloud.com
192.168.150.101 xxl-job.chain-cloud.com
192.168.150.101 eaglemap.chain-cloud.com
192.168.150.101 seata.chain-cloud.com
192.168.150.101 admin.chain-cloud.com
```

打开浏览器测试：[http://admin.chain-cloud.com/](http://admin.chain-cloud.com/)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779114809932-c749be24-e80a-4ebf-817e-3176f4c80945.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

看到这个页面就说明`hosts`已经生效。

### 2.1.3. 服务列表

在虚拟机中提供了一些基础服务，具体如下：

| 服务        | 容器名         | URL                                                                | 端口           | 用户名/密码         |
| --------- | ----------- | ------------------------------------------------------------------ | ------------ | -------------- |
| Nginx     | cc-nginx    | -                                                                  | 80           | -              |
| MySQL     | cc-mysql    | -                                                                  | 3306         | root / 123     |
| Redis     | cc-redis    | -                                                                  | 6379         | 密码：123321      |
| Nacos     | cc-nacos    | http://nacos.chain-cloud.com/nacos                                 | 8848         | nacos / nacos  |
| RabbitMQ  | cc-rabbitmq | [http://rabbitmq.chain-cloud.com](http://rabbitmq.chain-cloud.com) | 15672 / 5672 | cc / cc123     |
| MongoDB   | cc-mongodb  | -                                                                  | 27017        | cc / 123321    |
| XXL-JOB   | cc-xxl-job  | http://xxl-job.chain-cloud.com/xxl-job-admin                       | 28080        | admin / 123456 |
| Neo4j     | cc-neo4j    | [http://neo4j.chain-cloud.com](http://neo4j.chain-cloud.com)       | 7474 / 7687  | neo4j / neo4j  |
| Seata     | cc-seata    | [http://seata.chain-cloud.com](http://seata.chain-cloud.com)       | 8091 / 7091  | seata / seata  |
| Leaf      | cc-leaf     | -                                                                  | 28838        | -              |
| Eagle Map | cc-eaglemap | http://eaglemap.chain-cloud.com/login                              | 8484         | eagle / eagle  |
| Auth      | cc-auth     | http://auth.chain-cloud.com/api/authority/static/index.html        | 8764         | admin / 123456 |

🔖 需要注意的是在本机配置hosts映射才能访问。

### 2.1.4. 环境说明

通过上面的测试，可以通过域名访问各种服务了，访问过程是怎么样的呢？其实，在101机器中安装了nginx，通过反向代理功能访问到各种对应的服务。如下：

![](https://cdn.nlark.com/yuque/0/2026/jpeg/27683667/1779159152244-84b9b237-683a-4120-9725-9bae01c37440.jpeg)

说明：

- 通过浏览器访问地址，如：http://nacos.chain-cloud.com/nacos ，先通过本地系统的`hosts`文件找到映射的ip地址
- 此时，就会访问到虚拟机环境，由于请求没有加端口号，默认访问80端口
- 由于在101机器部署安装nginx服务并且占用的是80端口，请求就会进入nginx
- nginx会根据不同的域名将请求转发到不同的服务，例如：nacos.chain-cloud.com -> nacos:8848 （nacos是指docker容器的名称）  
  通过`vim /cc/chain-cloud-vm-env/docker-compose/shared/nginx/nginx.conf`命令查看nginx的配置文件：  
  ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779159266580-aac22664-e569-4c2b-a2e3-ee31705e1a00.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.2. 拉取代码

项目所需要的代码都发布到了gitee代码仓库中，地址：https://gitee.com/itheima-chain-cloud

https://gitee.com/itheima-chain-cloud

下面拉取后端代码，git地址：https://gitee.com/itheima-chain-cloud/chain-cloud.git

📌 **代码分支说明：**

- master 主分支，包含了完整的代码
- **stu** 分支，删除了部分代码，配合课程学习（学习阶段，统一使用该分支）

导入到idea中，如下：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779159801137-6fafce39-7887-4aec-9da8-45ad6f9a0838.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

项目代码目录说明：

```
chain-cloud/
├── chain-cloud-common/                       # 通用模块
├── chain-cloud-ms-domain/                    # 实体模块，存放了各种DTO、枚举代码
├── chain-cloud-ms-api/                       # API 层（Feign 接口）
├── chain-cloud-mq/                           # 消息队列微服务
├── chain-cloud-gateway/                      # API 网关微服务 (9527)
├── chain-cloud-ms-auth-service/              # 认证微服务 (18100)
├── chain-cloud-ms-base-service/              # 基础微服务 (18081)
├── chain-cloud-ms-oms-service/               # 订单微服务 (18082)
├── chain-cloud-ms-user-service/              # 用户微服务 (18084)
├── chain-cloud-ms-work-service/              # 作业微服务 (18085)
├── chain-cloud-ms-dispatch-service/          # 调度微服务 (18086)
├── chain-cloud-ms-transport-info-service/    # 运输信息微服务 (18087)
├── chain-cloud-ms-courier-service/           # 快递员微服务 (18088)
├── chain-cloud-ms-service-scope-service/     # 服务范围微服务 (18089)
├── chain-cloud-ms-trade-service/             # 交易微服务 (18079)
├── chain-cloud-ms-carriage-service/          # 运费微服务 (18094)
├── chain-cloud-ms-driver-service/            # 司机微服务 (18098)
├── chain-cloud-ms-track-service/             # 轨迹微服务 (18097)
├── chain-cloud-ms-sms-service/               # 短信微服务 (18095)
├── chain-cloud-ms-search-service/            # 搜索微服务 (18099)
├── chain-cloud-ms-transport-service/         # 运输微服务 (18096)
├── chain-cloud-ms-aigc-service/              # AIGC 智能微服务 (18200)
├── chain-cloud-ms-web-courier/               # 快递员端 Web (18090)
├── chain-cloud-ms-web-customer/              # 客户端 Web (18091)
├── chain-cloud-ms-web-driver/                # 司机端 Web (18092)
└── chain-cloud-ms-web-manager/               # 管理端 Web (18093)
```

## 2.3. 运行代码

### 2.3.1. jdk17

项目运行需要使用jdk17：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779160834151-a27e86ec-2d3b-42fa-b455-305f0056b418.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 2.3.2. Maven配置

Maven统一使用阿里云仓库，Maven版本：3.6 +。

```
<?xml version="1.0" encoding="UTF-8"?>
<settings
        xmlns="http://maven.apache.org/SETTINGS/1.0.0"
        xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
        xsi:schemaLocation="http://maven.apache.org/SETTINGS/1.0.0 http://maven.apache.org/xsd/settings-1.0.0.xsd">

    <!-- 本地仓库  这里要改成你自己的本地仓库位置 -->
    <localRepository>F:\maven\repository</localRepository>

    <!-- 使用阿里云maven镜像 -->
    <mirrors>
        <mirror>
            <id>mirror</id>
            <mirrorOf>*</mirrorOf>
            <name>mirror</name>
            <url>https://maven.aliyun.com/repository/public</url>
        </mirror>
    </mirrors>

</settings>
```

### 2.3.3. 运行代码

这里以 **chain-cloud-ms-base-service** 为例运行：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779163107088-87093f47-8f01-4a03-b872-3e82b1df83a8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

启动成功后，会nacos中注册服务：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779163162928-f9f93945-d0fe-4ee6-a02d-6fc5c3ef45cd.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

这样就证明了，服务启动成功了。其他的微服务也类似，需要注意的是，`**stu**`分支的代码不全，有些微服务是启动不了的。

## 2.4. AI VibeCoding

智链云途项目的开发也是要基于`AI VibeCoding`的方式，对于AI工具的使用，我们不做强制要求，学生可根据自己的使用习惯来选择。

本套课程中使用的AI工具，主要是 `Claude Code` 和 `OpenCode`, 没有安装的同学，需要先安装一下环境，这里建议使用 `OpenCode`，因为它有免费的大模型额度可以使用，基本够开发使用。

https://code.claude.com/docs/zh-CN/overview

[https://opencode.ai/](https://opencode.ai/)

### 2.4.1. Claude Code

对应`Claude Code`的使用，我们建议不仅使用 cli 客户端，还要在Idea中安装2个插件：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779177276748-3ba0e80c-6e69-49d7-b78e-349c1cc237f2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以使用claude code按钮快速打开对话终端：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779177522619-cdaf9ad8-4860-4fa1-b0d8-9ca2921eb30c.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

CC GUI是可视化插件，基于 `claude code sdk` 实现：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779178974013-40390d71-43af-4d14-838f-c2df72484049.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_20%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

使用之前，需要先设置【授权】和【安装sdk】：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779179032444-cbb5eff2-29b6-4326-92a3-334dba95bd19.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779179054108-2dd24008-e746-4270-a461-ceb5b7cb3924.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 2.4.2. OpenCode

OpenCode的使用方式比较多，可以选择用桌面版，也可以是web版，这里我以web版为例进行使用，执行命令行来启动服务：

```
# 启动opencode的服务端并且指定端口
opencode serve --port 13811

# 可选：更新
opencode upgrade
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779179883108-c7f8397b-c102-4fe8-9708-11df397c61d0.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

在浏览器中打开地址：[http://127.0.0.1:13811/](http://127.0.0.1:13811/)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779180068522-79c0d035-bb40-4d2b-b42b-0bc816ffd50d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

选择打开项目：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779180384548-c70c897d-07b4-42f2-ad7a-b0bf4a5cd198.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

目前OpenCode提供的免费模型有：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779180519133-62a3d808-df73-4b57-95df-45d36e477877.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_13%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 3. 登录业务

登录业务分别在四个终端都有涉及，这里的讲解以【**管理端为例**】，快递员端和司机端作为练习，由学生来完成。

## 3.1. 业务分析

访问后台系统，进行功能测试，[http://admin.chain-cloud.com/](http://admin.chain-cloud.com/)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779197729713-d7c8a720-b886-456b-9239-bb36062a42cb.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，目前的状态，无论输入什么用户名和密码，都会提示错误，也就是该功能目前没有实现。

## 3.2. 实现分析

### 3.2.1. 接口分析

怎么实现呢？就需要我们来看下登录接口：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779197996413-1390b16d-b905-489c-bcfc-77159ed979bb.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_25%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看出，这个接口返回了【用户名或密码错误】信息，也就是实现了这个接口，登录功能就实现了。

### 3.2.2. AI分析

🤖 **AI提示词：**

我现在开发后台系统的登录功能，需要帮我分析一下，这个功能该如何实现，先给出实现分析，不编写代码。

功能测试接口：http://192.168.150.1:9527/manager/login

响应数据：

{"code":1,"msg":"用户名或密码错误","data":null}

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779199489655-89b0588a-475b-4ba9-8661-1bf85e9b6231.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

AI的分析结果：https://opncd.ai/share/2fR6onpB

结果截图

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779236515734-59ad4a86-3d27-4443-bfc9-ae27f9f93636.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_88%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

通过AI分析已经是很清楚了，请求链路是：

```
前端 → Gateway(9527) → /manager/login → chain-cloud-ms-web-manager → AuthController.login()
```

就可以找到对应的代码：

```
    /**
     * 管理端登录
     *
     * @param login 登录信息
     * @return 用户信息
     */
    @PostMapping(value = "/login")
    @ApiOperation(value = "登录", notes = "登录")
    public R<LoginDTO> login(@RequestBody LoginParamDTO login) {
        return this.authService.login(login);
    }
```

```
    /**
     * 登录
     *
     * @param login 用户登录信息
     * @return 登录结果
     */
    @Override
    public R<LoginDTO> login(LoginParamDTO login) {
        return R.error("用户名或密码错误");
    }
```

也就是只需要在service中实现login方法即可。

顺手，可以让AI把前面的分析生成 PlantUML格式的 登录流程图：

![](https://cdn.nlark.com/yuque/__puml/ac75a4710aba3c44a572b36113cbacf7.svg)

## 3.3. 代码实现

通过上面的分析，可以知道，登录时会涉及到2个接口，一个是验证码，另一个是登录接口。实际上，验证码接口是已经写好的，可以看到正常的请求：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779239119816-32a2e47d-47c2-4544-bfd7-49b2746a9442.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_36%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

只是，这样验证码没有显示出来，为什么没显示呢？是因为，在后台系统登录时，正常情况下是不需要验证码的，只有登录逻辑中认为此次登录有风险，才需要验证码。

所以，我们先不考虑验证码的校验功能，只实现登录即可。

### 3.3.1. 实现登录

根据前面的分析，我们按照AI给出的方案A开始实现。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779239645284-f72c5c00-99ba-4657-84e6-15a908cb2b31.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

🤖 **AI提示词：**

按照【方案A：通过 Feign 调用 auth-service】编写代码，不考虑验证码校验功能，仅实现登录功能。

下面是AI完成的代码：

```
    /**
     * 登录
     *
     * @param login 用户登录信息
     * @return 登录结果
     */
    @Override
    public R<LoginDTO> login(LoginParamDTO login) {
        LoginDTO loginDTO = authFeign.login(
                login.getAccount(),
                login.getPassword(),
                1,
                "",
                ""
        );
        if (ObjectUtil.isNotEmpty(loginDTO)) {
            return R.success(loginDTO);
        }
        return R.error("用户名或密码错误");
    }
```

可以看到，已经实现了基本的代码功能。

📌 在与AI对话生成代码时，可能会出现以下的问题，需要注意一下。

1. AI解析代码时，如果类是引入外部的jar包，会进行反编译jar包，非常的耗时与低下，这时可以停止对话，补充相关的代码到对话中，提升效率  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779241582708-c3b8bb02-2f89-4654-b55f-cf7c4a386ffa.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779241607640-8c71c130-dcf8-4242-808a-a67ef877f5e2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779241653799-361d08ef-a537-4886-9862-0ff45424e75d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)
2. 编译环境问题，比如：项目使用的jdk是17版本，而在系统环境变量中设置的jdk为11，AI就会拿着11去编译项目代码，可能会出错，这种情况可以忽略，或直接告诉AI使用JDK17的位置，或者让AI不要测试编译，只写代码就行  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779241841243-8145cbbe-72ba-4fd6-b0bd-9dc1573efa3d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779242058303-20cd3a75-0df2-4279-8744-a61648ad900d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779242158219-759aeae3-286f-4d2a-bd75-49995239a629.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)  

### 3.3.2. 功能测试

重启 `chain-cloud-ms-web-manager` 和 `chain-cloud-ms-auth-service` 服务进行测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779242455963-4e2b6c59-0961-4a4e-800a-6b42ebce9918.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "正确用户名密码测试")

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779242533978-682ac1e7-9310-4dae-8e31-452bec984532.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_25%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "错误用户名密码测试")

可以看到，登录接口已经测试通了。

除了通过前端测试，也可以基于接口测试，访问地址：http://localhost:18100/doc.html

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779242714898-39c25f3b-f088-4f0c-baa0-30487947c7cd.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

📌 **说明：**

基于前端测试目前只能测试登录接口，在登录成功后还无法正常进入后台首页，原因是在`com.itheima.ms.web.manager.config.ManagerWebConfig`中配置了`com.itheima.chaincloud.common.interceptor.UserInterceptor`拦截器，这个拦截器是对请求是否来源于网关的校验，而目前网关的代码还不完善，没有对请求进行校验和添加请求头，所以暂时先不测试成功跳转首页。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779243086790-217c186c-2a45-46be-89e0-8695e9bef6d3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 3.3.3. 代码解读

从上面的调用链路来看，`chain-cloud-ms-web-manager` 调用了 `chain-cloud-ms-auth-service` 的登录方法，`auth-service`服务是如何实现的呢？

下面是代码实现：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779245883483-09846104-faee-44c4-ba13-561140a9248a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_31%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看出，最底层的登录实现是调用了【权限管家】的接口服务。

## 3.4. 权限管家

关于权限管家的使用参考文档：[权限管家使用说明](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/tg8ep7c2c57z989y "权限管家使用说明")

完整登录的架构：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779248321555-8cc64d45-423e-4728-9232-7757f11af7ee.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

由上图可以看出，快递员端、司机端、PC端的登录最终都会接入权限管家中。

# 4. 统一网关

由前面的分析可以知道，项目中的请求是需要经过网关，再转发给其他微服务的，也就是这样的架构：

![](https://cdn.nlark.com/yuque/0/2026/jpeg/27683667/1779249358615-3edf7dea-bebe-4c27-b514-790f7c038a23.jpeg)

可以看到，不同终端的请求都会进入网关，并且会通过不同的路径区分来自不同的终端的请求。请求路径如下：

● 快递员端：/courier/**

● 用户端：/customer/**

● 司机端：/driver/**

● 管理端：/manager/**

实际上，在网关中除了需要对token是否有效进行校验外，还需要对用户的是否有权限进行校验，比如说：司机不能登录到快递员端，快递员不能登录到司机端等。

## 4.1. AI解读代码

网关的模块是【chain-cloud-gateway】，让AI解读下网关的代码，以便能够快速的了解网关模块的设计。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779249832104-885b20c7-5279-4f67-914c-c421a574260d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

AI分析的结果：https://opncd.ai/share/dm6XzZ08

结果截图

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779250223684-19210ed7-d468-4d1f-803d-82b2bc0d5619.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_88%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.2. 实现管理端token校验

下面将通过AI来完成管理端的校验token的逻辑：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779258654716-43cd9c21-73e5-4dbc-86ca-3c084bfab7b5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

AI回复的结果：https://opncd.ai/share/dm6XzZ08

可以看到AI的分析是非常正确的：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779258869612-d6e41e7b-e3e4-4e27-b05c-84d62e58729a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

AI在编写代码时，有些不确定的，是需要向人工确认的，如：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779258935707-68301bc6-b680-49ab-a9f5-97fcfffac392.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

我们来确认这几个问题：

1. 我们自己来看源码，发现`com.itheima.auth.sdk.service.TokenCheckService#parserToken`的确是返回`AuthUserInfoDTO`对象，和推断的一样：  
   ![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779259176729-8b25c59d-6eeb-4197-8804-ddedf5b82a49.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)
2. 由于AI没有获取到`AuthUserInfoDTO`的代码，所以不确定类中的属性，这个是正常的，AI推断是可能`AuthUserInfoDTO`会返回角色列表，实际上并没有返回，而是需要通过权限管家的API来获取，所以这个就需要给AI补充知识了，否则代码写不对

再次给AI补充内容：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779260255243-1d0b3d96-02f9-4461-9a85-f694acdb82ca.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

补充之后，AI依然需要补充，说明补充的资料还不够：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779260791858-da0acd6e-1392-455a-8553-b24b057f8224.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

主要补充的是，`com.itheima.auth.sdk.dto.AuthUserInfoDTO` 和 `com.itheima.auth.sdk.ops.impl.RoleOperationsImpl` 源码：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779261004722-be857211-3d41-497d-aa10-c9acbfd617bf.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

下面的代码是AI生成的：

```
package com.itheima.gateway.filter;

import cn.hutool.core.convert.Convert;
import cn.hutool.core.util.StrUtil;
import com.itheima.auth.factory.AuthTemplateFactory;
import com.itheima.auth.sdk.AuthTemplate;
import com.itheima.auth.sdk.common.Result;
import com.itheima.auth.sdk.dto.AuthUserInfoDTO;
import com.itheima.auth.sdk.service.TokenCheckService;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.gateway.config.MyConfig;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.factory.AbstractGatewayFilterFactory;
import org.springframework.stereotype.Component;

import javax.annotation.Resource;
import java.util.List;

/**
 * 管理端 token 校验过滤器工厂
 * <p>
 * 继承 AbstractGatewayFilterFactory 以支持在路由配置中通过 - ManagerToken 引用；
 * 实现 AuthFilter 接口，为 TokenGatewayFilter 提供 token 校验与权限鉴定回调。
 * <p>
 * 执行链路：
 * 配置文件启用 - ManagerToken 过滤器 →
 * {@link #apply(Object)} 创建 {@link TokenGatewayFilter} →
 * {@link TokenGatewayFilter#filter} 编排：白名单放行 → check() 校验 token
 * → auth() 鉴权 → 注入 userInfo/token 请求头 → 转发至下游服务
 */
@Slf4j
@Component
public class ManagerTokenGatewayFilterFactory
        extends AbstractGatewayFilterFactory<Object> implements AuthFilter {

    @Resource
    private MyConfig myConfig;

    @Resource
    private TokenCheckService tokenCheckService;

    @Value("${role.manager}")
    private String managerRoleId;

    /**
     * 创建网关过滤器实例
     * <p>
     * 将当前工厂作为 AuthFilter 回调传入 TokenGatewayFilter，
     * 由 TokenGatewayFilter 执行统一的鉴权编排流程：
     * 白名单匹配 → 获取 token → 校验 → 鉴权 → 传递用户信息
     */
    @Override
    public GatewayFilter apply(Object config) {
        return new TokenGatewayFilter(myConfig, this);
    }

    /**
     * 指定 token 在 HTTP 请求头中的名称
     * <p>
     * 下游 web-manager 模块的 TokenInterceptor 从 "token" 请求头读取 token，
     * 因此返回 Constants.GATEWAY.TOKEN（即 "token"），
     * 覆盖 AuthFilter 默认的 "Authorization"。
     */
    @Override
    public String tokenHeaderName() {
        return Constants.GATEWAY.TOKEN;
    }

    /**
     * 校验 token 并提取用户信息
     * <p>
     * 委托 TokenCheckService.parserToken() 解析 JWT 格式的 token，
     * 返回 AuthUserInfoDTO，其字段与 JWT payload 的声明对应：
     * <ul>
     *   <li>userId（JWT sub 声明）</li>
     *   <li>account</li>
     *   <li>name</li>
     *   <li>orgId（JWT orgid 声明）</li>
     *   <li>stationId（JWT stationid 声明）</li>
     *   <li>administrator</li>
     * </ul>
     *
     * @param token 请求头中携带的 JWT token
     * @return 解析成功返回用户信息 DTO，解析失败返回 null
     */
    @Override
    public AuthUserInfoDTO check(String token) {
        return tokenCheckService.parserToken(token);
    }

    /**
     * 鉴权：校验用户是否拥有管理员角色
     * <p>
     * AuthUserInfoDTO 不包含角色信息，需要通过用户 ID 查询角色列表：
     * <ol>
     *   <li>从 authUserInfo 获取 userId</li>
     *   <li>通过 AuthTemplateFactory.get(token) 创建认证上下文</li>
     *   <li>调用 opsForRole().findRoleByUserId() 查询用户角色 ID 列表</li>
     *   <li>判断列表是否包含配置的管理员角色 ID（${role.manager}）</li>
     * </ol>
     *
     * @param token         原始 JWT token
     * @param authUserInfo  check() 解析出的用户信息
     * @param path          当前请求路径（保留扩展，当前未使用）
     * @return true 表示鉴权通过，false 表示拒绝访问
     */
    @Override
    public Boolean auth(String token, AuthUserInfoDTO authUserInfo, String path) {
        if (authUserInfo == null) {
            log.warn("用户信息为空，拒绝访问");
            return false;
        }

        Long userId = authUserInfo.getUserId();
        if (userId == null) {
            log.warn("token 中未包含用户 ID，拒绝访问");
            return false;
        }

        // 创建认证上下文，内部已携带 token 信息
        AuthTemplate authTemplate = AuthTemplateFactory.get(token);

        // 查询用户拥有的角色 ID 列表
        Result<List<Long>> roleResult = authTemplate.opsForRole().findRoleByUserId(userId);

        if (roleResult == null || roleResult.getCode() != 0 || roleResult.getData() == null) {
            log.warn("查询用户角色失败, userId: {}", userId);
            return false;
        }

        // 将配置的管理员角色 ID（String）转为 Long 后比较
        Long managerId = Convert.toLong(managerRoleId);
        if (managerId == null) {
            log.error("管理员角色 ID 配置错误: {}", managerRoleId);
            return false;
        }

        boolean isManager = roleResult.getData().contains(managerId);
        if (!isManager) {
            log.warn("用户无管理员权限, userId: {}, roles: {}", userId, roleResult.getData());
        }
        return isManager;
    }
}
```

从生成的代码来看，会发现一个问题，就是`managerRoleId`是注入的，并且是一个值，这个显然是不正确的，因为不仅是一种角色可以登录后台，比如，运营人员、客服也是可以登录的，所以必然是多个。

在nacos的配置文件中，可以看到网关有配置多个：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779261417696-874fa8cb-ef85-46e7-8dc0-824d5fbfa58c.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

所以这个信息也得给AI：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779261506165-2888d1c6-3253-4e05-b5f0-ff349555b104.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，AI看懂了，代码也改对了，并且还给了优化建议：  
![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779261665751-4ce827d7-48fb-4530-b348-0bc3e38fc90f.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

我们就先不优化了，直接开始让AI修改代码：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779261704627-52a4e674-b701-4cbd-a200-7e707dbd27c4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

生成的代码，还稍微有点问题，请求头携带token的名称AI的判断是：

```
    /**
     * 指定 token 在 HTTP 请求头中的名称
     * <p>
     * 下游 web-manager 模块的 TokenInterceptor 从 "token" 请求头读取 token，
     * 因此返回 Constants.GATEWAY.TOKEN（即 "token"），
     * 覆盖 AuthFilter 默认的 "Authorization"。
     */
    @Override
    public String tokenHeaderName() {
        return Constants.GATEWAY.TOKEN;
    }
```

实际上是（Authorization）：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779262048331-a9137a08-5c55-469e-818a-8dcd2dd0b743.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_35%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

所以，保持默认就可以了。

再次让AI修改代码：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779262141373-60c3c70b-5812-45c1-b207-090631169ded.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

最终代码如下：

```
package com.itheima.gateway.filter;

import cn.hutool.core.convert.Convert;
import cn.hutool.core.util.StrUtil;
import com.itheima.auth.factory.AuthTemplateFactory;
import com.itheima.auth.sdk.AuthTemplate;
import com.itheima.auth.sdk.common.Result;
import com.itheima.auth.sdk.dto.AuthUserInfoDTO;
import com.itheima.auth.sdk.service.TokenCheckService;
import com.itheima.gateway.config.MyConfig;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.factory.AbstractGatewayFilterFactory;
import org.springframework.stereotype.Component;

import javax.annotation.Resource;
import java.util.List;
import java.util.Objects;
import java.util.stream.Collectors;

/**
 * 管理端 token 校验过滤器工厂
 * <p>
 * 继承 AbstractGatewayFilterFactory 以支持在路由配置中通过 - ManagerToken 引用；
 * 实现 AuthFilter 接口，为 TokenGatewayFilter 提供 token 校验与权限鉴定回调。
 * <p>
 * 执行链路：
 * 配置文件启用 - ManagerToken 过滤器 →
 * {@link #apply(Object)} 创建 {@link TokenGatewayFilter} →
 * {@link TokenGatewayFilter#filter} 编排：白名单放行 → check() 校验 token
 * → auth() 鉴权 → 注入 userInfo/token 请求头 → 转发至下游服务
 */
@Slf4j
@Component
public class ManagerTokenGatewayFilterFactory
        extends AbstractGatewayFilterFactory<Object> implements AuthFilter {

    @Resource
    private MyConfig myConfig;

    @Resource
    private TokenCheckService tokenCheckService;

    @Value("${role.manager}")
    private String managerRoleIds;

    /**
     * 创建网关过滤器实例
     * <p>
     * 将当前工厂作为 AuthFilter 回调传入 TokenGatewayFilter，
     * 由 TokenGatewayFilter 执行统一的鉴权编排流程：
     * 白名单匹配 → 获取 token → 校验 → 鉴权 → 传递用户信息
     */
    @Override
    public GatewayFilter apply(Object config) {
        return new TokenGatewayFilter(myConfig, this);
    }

    /**
     * 校验 token 并提取用户信息
     * <p>
     * 委托 TokenCheckService.parserToken() 解析 JWT 格式的 token，
     * 返回 AuthUserInfoDTO，其字段与 JWT payload 的声明对应：
     * <ul>
     *   <li>userId（JWT sub 声明）</li>
     *   <li>account</li>
     *   <li>name</li>
     *   <li>orgId（JWT orgid 声明）</li>
     *   <li>stationId（JWT stationid 声明）</li>
     *   <li>administrator</li>
     * </ul>
     *
     * @param token 请求头中携带的 JWT token
     * @return 解析成功返回用户信息 DTO，解析失败返回 null
     */
    @Override
    public AuthUserInfoDTO check(String token) {
        return tokenCheckService.parserToken(token);
    }

    /**
     * 鉴权：校验用户是否拥有管理员角色
     * <p>
     * AuthUserInfoDTO 不包含角色信息，需要通过用户 ID 查询角色列表：
     * <ol>
     *   <li>从 authUserInfo 获取 userId</li>
     *   <li>通过 AuthTemplateFactory.get(token) 创建认证上下文</li>
     *   <li>调用 opsForRole().findRoleByUserId() 查询用户角色 ID 列表</li>
     *   <li>判断列表是否与 Nacos 配置的管理员角色 ID 存在交集</li>
     * </ol>
     *
     * @param token         原始 JWT token
     * @param authUserInfo  check() 解析出的用户信息
     * @param path          当前请求路径（保留扩展，当前未使用）
     * @return true 表示鉴权通过，false 表示拒绝访问
     */
    @Override
    public Boolean auth(String token, AuthUserInfoDTO authUserInfo, String path) {
        if (authUserInfo == null) {
            log.warn("用户信息为空，拒绝访问");
            return false;
        }

        Long userId = authUserInfo.getUserId();
        if (userId == null) {
            log.warn("token 中未包含用户 ID，拒绝访问");
            return false;
        }

        // 解析 Nacos 配置的管理员角色 ID 列表（逗号分隔，如 "986227712144197857,989278284569131905"）
        List<Long> allowedRoleIds = StrUtil.split(managerRoleIds, ",")
                .stream()
                .map(s -> Convert.toLong(s.trim()))
                .filter(Objects::nonNull)
                .collect(Collectors.toList());

        if (allowedRoleIds.isEmpty()) {
            log.error("管理员角色 ID 配置为空: {}", managerRoleIds);
            return false;
        }

        // 创建认证上下文，内部已携带 token 信息
        AuthTemplate authTemplate = AuthTemplateFactory.get(token);

        // 查询用户拥有的角色 ID 列表
        Result<List<Long>> roleResult = authTemplate.opsForRole().findRoleByUserId(userId);

        if (roleResult == null || roleResult.getCode() != 0 || roleResult.getData() == null) {
            log.warn("查询用户角色失败, userId: {}", userId);
            return false;
        }

        // 用户角色列表与管理员角色列表存在交集即通过
        boolean isManager = roleResult.getData().stream().anyMatch(allowedRoleIds::contains);
        if (!isManager) {
            log.warn("用户无管理员权限, userId: {}, userRoles: {}, allowedRoles: {}",
                    userId, roleResult.getData(), allowedRoleIds);
        }
        return isManager;
    }
}
```

## 4.3. 功能测试

重启网关服务进行功能测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779268685535-52fdb4f2-9175-4127-88ee-574bdccf2179.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，已经正常请求到login之后的接口数据了，同时也可以正常登录到后台系统了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779268758538-1a2b2ffe-5340-4dbf-9846-8f836da8d245.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.4. 代码优化

AI一般第一次生成的代码虽然可以运行，但没有经过优化的，建议换一个模型或Agent来优化代码，优化后的代码：（参考）

```
package com.itheima.gateway.filter;

import com.itheima.auth.factory.AuthTemplateFactory;
import com.itheima.auth.sdk.dto.AuthUserInfoDTO;
import com.itheima.auth.sdk.service.TokenCheckService;
import com.itheima.gateway.config.MyConfig;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cloud.gateway.filter.GatewayFilter;
import org.springframework.cloud.gateway.filter.factory.AbstractGatewayFilterFactory;
import org.springframework.stereotype.Component;

import javax.annotation.Resource;
import java.util.List;

/**
 * 管理端 token 校验过滤器工厂
 * <p>
 * 继承 AbstractGatewayFilterFactory 以支持在路由配置中通过 - ManagerToken 引用；
 * 实现 AuthFilter 接口，为 TokenGatewayFilter 提供 token 校验与权限鉴定回调。
 * <p>
 * 执行链路：
 * 配置文件启用 - ManagerToken 过滤器 →
 * {@link #apply(Object)} 创建 {@link TokenGatewayFilter} →
 * {@link TokenGatewayFilter#filter} 编排：白名单放行 → check() 校验 token
 * → auth() 鉴权 → 注入 userInfo/token 请求头 → 转发至下游服务
 */
@Slf4j
@Component
public class ManagerTokenGatewayFilterFactory
        extends AbstractGatewayFilterFactory<Object> implements AuthFilter {

    /** 白名单路径配置 */
    @Resource
    private MyConfig myConfig;

    /** Token 校验服务 */
    @Resource
    private TokenCheckService tokenCheckService;

    /**
     * 管理员角色 ID 列表
     * <p>
     * Spring Boot 自动将逗号分隔的配置值转换为 List<Long>
     * 配置示例：role.manager: 986227712144197857,989278284569131905
     */
    @Value("${role.manager}")
    private List<Long> managerRoleIds;

    /**
     * 创建网关过滤器实例
     * <p>
     * 将当前工厂作为 AuthFilter 回调传入 TokenGatewayFilter，
     * 由 TokenGatewayFilter 执行统一的鉴权编排流程：
     * 白名单匹配 → 获取 token → 校验 → 鉴权 → 传递用户信息
     */
    @Override
    public GatewayFilter apply(Object config) {
        return new TokenGatewayFilter(myConfig, this);
    }

    /**
     * 校验 token 并提取用户信息
     * <p>
     * 委托 TokenCheckService.parserToken() 解析 JWT 格式的 token，
     * 返回 AuthUserInfoDTO，其字段与 JWT payload 的声明对应：
     * <ul>
     *   <li>userId（JWT sub 声明）</li>
     *   <li>account</li>
     *   <li>name</li>
     *   <li>orgId（JWT orgid 声明）</li>
     *   <li>stationId（JWT stationid 声明）</li>
     *   <li>administrator</li>
     * </ul>
     *
     * @param token 请求头中携带的 JWT token
     * @return 解析成功返回用户信息 DTO，解析失败返回 null
     */
    @Override
    public AuthUserInfoDTO check(String token) {
        return tokenCheckService.parserToken(token);
    }

    /**
     * 鉴权：校验用户是否拥有管理员角色
     * <p>
     * AuthUserInfoDTO 不包含角色信息，需要通过用户 ID 查询角色列表：
     * <ol>
     *   <li>从 authUserInfo 获取 userId</li>
     *   <li>通过 AuthTemplateFactory.get(token) 创建认证上下文</li>
     *   <li>调用 opsForRole().findRoleByUserId() 查询用户角色 ID 列表</li>
     *   <li>判断列表是否与配置的管理员角色 ID 存在交集</li>
     * </ol>
     *
     * @param token         原始 JWT token
     * @param authUserInfo  check() 解析出的用户信息
     * @param path          当前请求路径（保留扩展，当前未使用）
     * @return true 表示鉴权通过，false 表示拒绝访问
     */
    @Override
    public Boolean auth(String token, AuthUserInfoDTO authUserInfo, String path) {
        // 校验用户信息完整性
        if (authUserInfo == null || authUserInfo.getUserId() == null) {
            log.warn("用户信息或用户ID为空，拒绝访问");
            return false;
        }

        // 校验管理员角色配置是否有效
        if (managerRoleIds.isEmpty()) {
            log.error("管理员角色 ID 配置为空");
            return false;
        }

        // 创建认证上下文并查询用户角色列表
        var authTemplate = AuthTemplateFactory.get(token);
        var roleResult = authTemplate.opsForRole().findRoleByUserId(authUserInfo.getUserId());

        // 校验角色查询结果
        if (roleResult == null || roleResult.getCode() != 0 || roleResult.getData() == null) {
            log.warn("查询用户角色失败, userId: {}", authUserInfo.getUserId());
            return false;
        }

        // 判断用户角色是否与管理员角色存在交集
        var isManager = roleResult.getData().stream().anyMatch(managerRoleIds::contains);
        if (!isManager) {
            log.warn("用户无管理员权限, userId: {}, userRoles: {}, allowedRoles: {}",
                    authUserInfo.getUserId(), roleResult.getData(), managerRoleIds);
        }
        return isManager;
    }
}
```

# 5. 每日作业

## 5.1. 作业一：实现【司机端】和【快递员端】的登录功能

**难度系数：★★☆☆☆**

**说明：**参考管理端的登录逻辑，实现【司机端】和【快递员端】的登录业务功能，已完成登录测试，能够正常通过网关登录到各个终端。

**提示：**

- 司机端web工程：**chain-cloud-ms-web-driver**
- 快递员端web工程：**chain-cloud-ms-web-courier**
- 司机端和快递员端的登录测试先基于swagger测试，再整合网关进行APP端测试
- 参考文档 [前端部署文档](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/gbbx240on940uyv2 "前端部署文档") 运行快递员端 和 司机端

## 5.2. 作业二：使用AI编写网关README文件

**难度系数：★☆☆☆☆**

**说明：**使用AI编写网关README文件，目的是让AI或其他人能够快速的了解网关是如何设计的，如果以后要再加入新的终端该如何添加？

# 6. 面试连环问

**面试官问：**

- 简单介绍下你做的物流项目。
- 项目开发过程中采用AI VibeCoding的方式吗？使用了什么工具？使用过程中有没有遇到什么问题？你是怎么解决的？
- 聊聊你们项目中的权限管家，它有什么用？为什么要这么做？
- 你负责了哪个端的登录业务的开发？具体聊聊是怎么做的。
- 说说统一网关中是如何进行认证与鉴权工作的？在网关中如何自定义过滤器？
