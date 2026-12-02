# 课程安排

- 路线规划业务需求分析
- 路线规划项目工程
- 机构数据与权限管家同步
- AI 识别机构分类
- 机构管理业务功能的实现

# 学习目标

今天是路线规划业务模块的第二章。课程将带领学生深入理解物流机构管理业务，完成基于 MQ 的机构数据同步，并引入 AI 实现智能机构类型识别。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解运输路线规划中机构管理与线路管理的核心需求
- 掌握机构数据从权限管家到 Neo4j 的同步流程与规范
- 理解规则优先 + AI 兜底的机构类型识别架构设计

**【工程能力】**

- 掌握 IService + ServiceImpl 模板方法 + 泛型的设计模式
- 掌握共享配置（rabbitmq、neo4j、eaglemap、redis）的加载与管理
- 能够基于 Neo4jClient 编写自定义 Cypher 实现统一机构查询
- 掌握 Hutool TreeUtil 构建树形结构的方法

**【AI 开发】**

- 掌握 Python Agent（OrganTypeAgent）的创建与注册流程
- 掌握 Java 端 AIGC 服务的 Feign 对接与接口实现
- 理解规则优先 + AI 兜底的双阶段架构设计与置信度阈值策略

**【业务开发】**

- 能够基于 MQ 监听器实现跨系统机构数据同步
- 掌握 AuthMQListener 的并发安全与异常处理
- 能够完成机构树形结构查询与编辑功能
- 掌握 EagleMap 地图服务实现地理编码的集成方式

**【实战延伸】**

- 能够独立阅读 AgencyController 的管理端代码
- 能够设计 BERT + LLM 双阶段机构识别架构
- 能够回答物流项目中 MQ 可靠性、数据同步、AI 识别等面试问题

# 1. 需求分析

对于运输路线规划，总的需求有两个，一个是机构管理，一个是路线管理。

## 1.1. 机构管理

机构的管理是需要与【权限管家】系统中的【组织管理】中的数据进行同步，该同步是需要通过MQ完成的。

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1668684314048-72fd52ba-8472-4648-a83c-8d0f00070e14.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_40%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

在后台系统中，对于机构的基本信息进行维护，例如：机构地址、机构负责人、联系电话等。

其中，机构的基本信息是存储到Neo4j中的。

## 1.2. 线路管理

线路管理，主要提供线路的维护，最核心的服务是提供线路规划查询服务。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779869355092-45b9b174-0bd1-4352-99fa-a5fd8099f2e5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

新增线路：

![](https://cdn.nlark.com/yuque/0/2023/png/28217986/1673668095843-69f17b95-e142-4717-bd06-8d2bf15a4ee4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "新增线路")

需要说明的是，一个完整的运输路线是由多个转运节点组合完成的，并且每一个转运路线都是**双向往返**的，也就是A与B节点之间的路线必须是成对创建的。

# 2. 项目工程

## 2.1. 代码结构

路线规划的相关代码是在`chain-cloud-ms-transport-service`模块下。

代码结构如下：

```
com.itheima
├── TransportApplication.java                 -- Spring Boot 启动类
└── ms.transport
    ├── controller/                           -- REST 控制器层
    │   ├── TransportLineController.java      -- 路线 CRUD + 最短路径/最低成本/调度策略查询
    │   ├── OrganController.java              -- 机构（网点/转运中心）查询、更新、树形结构
    │   ├── CostConfigurationController.java  -- 成本配置查询与保存
    │   └── DispatchConfigurationController.java -- 调度配置查询与保存
    │
    ├── service/                              -- 服务接口
    │   ├── IService.java                     -- 基础 CRUD 接口（通用模板）
    │   ├── TransportLineService.java         -- 路线业务（新增/更新/删除/分页/最短/最低成本路径）
    │   ├── OrganService.java                 -- 机构查询（按 bid、列表、全部、树）
    │   ├── AgencyService.java                -- 网点服务接口
    │   ├── OLTService.java                   -- 一级转运中心服务接口
    │   ├── TLTService.java                   -- 二级转运中心服务接口
    │   ├── CostConfigurationService.java     -- 成本配置服务接口
    │   └── DispatchConfigurationService.java -- 调度配置服务接口
    │
    │── service/impl/                         -- 服务实现
    │   ├── ServiceImpl.java                  -- IService 通用实现（MyBatis-Plus 风格的 Neo4j 基础操作）
    │   ├── AgencyServiceImpl.java            -- 网点操作实现
    │   ├── OLTServiceImpl.java              -- 一级转运中心实现
    │   ├── TLTServiceImpl.java              -- 二级转运中心实现
    │   ├── CostConfigurationServiceImpl.java -- 成本配置（Redis 缓存）
    │   └── DispatchConfigurationServiceImpl.java -- 调度配置（Redis 缓存）
    │
    ├── entity/                               -- 实体
    │   ├── line/
    │   │   └── TransportLine.java            -- 运输路线（普通 POJO：id, cost, distance, time, start/endOrganId）
    │   └── node/                             -- Neo4j 图节点
    │       ├── BaseEntity.java               -- 抽象基类（@Id @GeneratedValue, bid, name, location(Point), status）
    │       ├── AgencyEntity.java             -- 网点节点 (@Node("AGENCY"))
    │       ├── OLTEntity.java               -- 一级转运中心节点 (@Node("OLT"))
    │       └── TLTEntity.java               -- 二级转运中心节点 (@Node("TLT"))
    │
    ├── repository/                           -- 持久层
    │   ├── BaseRepository.java               -- Neo4j 通用 Repository（findByBid, deleteByBid）
    │   ├── AgencyRepository.java             -- 网点 Neo4j Repository
    │   ├── OLTRepository.java               -- 一级转运中心 Repository
    │   ├── TLTRepository.java               -- 二级转运中心 Repository
    │   └── TransportLineRepository.java      -- 路线查询接口（Cypher：最短路径、成本最低路径、分页等）
    │
    ├── enums/
    │   ├── OrganTypeEnum.java                -- 机构类型：OLT(1)、TLT(2)、AGENCY(3)
    │   ├── TransportLineEnum.java            -- 路线类型：干线/支线/接驳路线/专线/临时线路
    │   └── ExceptionEnum.java               -- 异常枚举
    │
    ├── mq/
    │   └── AuthMQListener.java              -- RabbitMQ 监听器（接收权限管家变更消息，TODO 待完善）
    │
    └── utils/
        ├── OrganServiceFactory.java          -- 工厂模式：根据 type 获取对应 Service Bean
        ├── OrganUtils.java                   -- 机构 DTO <-> Entity 转换
        ├── TransportLineUtils.java           -- 路线 DTO <-> Entity 转换
        ├── DistanceCalculator.java           -- 距离计算工具
        └── TransportLineRepositoryImpl.java  -- (Neo4j Driver 手动实现) 路线 Cypher 查询
```

Feign接口定义：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779871129344-27cf5c7e-1ddc-4b2b-960b-a0cc466d5b28.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

domain定义是在：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779871183261-e006ef22-a042-45f1-b1ba-a5e0de555e0b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.2. 配置文件

在配置文件中引入了如下共享配置：

| 文件名                        | 说明                                |
| -------------------------- | --------------------------------- |
| shared-spring-rabbitmq.yml | 关于rabbitmq的统一配置，其中有对于消息消费失败处理的配置项 |
| shared-spring-eaglemap.yml | 自研对接地图服务商的中台服务EagleMap的配置         |
| shared-spring-neo4j.yml    | neo4j的相关配置                        |
| shared-spring-redis.yml    | redis相关的配置                        |

### 2.2.1. shared-spring-rabbitmq.yml

```
#rabbitmq的基础配置
spring:
  rabbitmq: #mq的配置
    host: 192.168.150.101
    port: 5672
    username: cc
    password: cc123
    virtual-host: /dispatch
    publisher-confirm-type: correlated #发送消息的异步回调，记录消息是否发送成功
    publisher-returns: true #开启publish-return功能，消息到达交换机，但是没有到达对列
    template:
      mandatory: true #消息路由失败时的策略, true: 调用ReturnCallback, false：丢弃消息
    listener:
      simple:
        acknowledge-mode: auto #，出现异常时返回nack，消息回滚到mq；没有异常，返回ack
        retry:
          enabled: true # 开启消费者失败重试
          initial-interval: 1000 # 初始的失败等待时长为1秒
          multiplier: 1 # 失败的等待时长倍数，下次等待时长 = multiplier * last-interval
          max-attempts: 3 # 最大重试次数
          stateless: true # true无状态；false有状态。如果业务中包含事务，这里改为false
```

### 2.2.2. shared-spring-eaglemap.yml

关于EagleMap使用，在后面讲解。

```
eagle:
  host: 192.168.150.101 #EagleMap服务地址
  port: 8484 #EagleMap服务端口
  timeout: 20000 #http请求的超时时间
```

### 2.2.3. shared-spring-neo4j.yml

```
spring:
  data:
    neo4j:
      database: ${neo4j.database}
  neo4j:
    authentication:
      username: ${neo4j.username}
      password: ${neo4j.password}
    uri: ${neo4j.uri}
```

具体的参数值在`chain-cloud-ms-transport.properties`文件中：

```
neo4j.uri=neo4j://192.168.150.101:7687
neo4j.username=neo4j
neo4j.password=neo4j123
neo4j.database=neo4j

jdbc.url = jdbc:mysql://192.168.150.101:3306/cc_transport?useUnicode=true&characterEncoding=utf8&autoReconnect=true&allowMultiQueries=true&useSSL=false
jdbc.username = root
jdbc.password = 123

#权限系统对接的交换机
rabbitmq.exchange = itcast-auth

#redis的配置
redis.host = 192.168.150.101
redis.port = 6379
redis.password = 123321
```

### 2.2.4. shared-spring-redis.yml

```
spring:
  redis: #redis的配置
    port: ${redis.port}
    host: ${redis.host}
    password: ${redis.password}
```

## 2.3. chain-cloud-mq

在智链云途项目中，对于MQ的使用进行了统一的封装，具体是在`chain-cloud-mq`模块下实现的。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779871418930-ff2b2932-4b2e-42d3-bce0-c18aa88a0f99.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

具体的设计使用，参考文档：[chain-cloud-mq](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/oozrt12mhq3kl6eu "chain-cloud-mq")

# 3. Service代码解读

## 3.1. IService

```
public interface IService<T extends BaseEntity>
```

一个**泛型模板接口**，定义了所有 Neo4j 图节点实体通用的 4 个基本操作：

| 方法                      | 作用                                     |
| ----------------------- | -------------------------------------- |
| `queryByBid(Long bid)`  | 按**业务 ID** (`bid`) 查询单个节点              |
| `create(T t)`           | 新增节点                                   |
| `update(T t)`           | 更新节点（按 `bid` 定位，忽略 `id`/`bid` 字段的空值覆盖） |
| `deleteByBid(Long bid)` | 按业务 ID 删除节点                            |

本质上是仿 MyBatis-Plus `IService` 的设计模式，只不过操作对象是 Neo4j 图节点而非 MySQL 表。

## 3.2. ServiceImpl

```
public class ServiceImpl<M extends BaseRepository<T, Long>, T extends BaseEntity>
        implements IService<T>
```

IService 的**通用模板实现**，通过泛型绑定 `Repository` 和 `Entity`，自动注入对应的 Neo4j Repository。

关键实现细节：

- `create`: 将 `id` 置为 `null` 后调用 `repository.save(t)`，让 Neo4j 自动生成新 ID
- `update`: 先 `findByBid` 查询已有数据，再用 `BeanUtil.copyProperties` 做**非空覆盖**（忽略 `id`/`bid` 字段），最后 `save` 合并写入
- `deleteByBid`: 委托 `repository.deleteByBid(bid)`，返回是否删除成功（`> 0`）

这是典型的**模板方法模式**——公共逻辑在父类实现，子类只需指定具体的 Repository 和 Entity 类型即可。

## 3.3. AgencyService / OLTService / TLTService

三个接口均**完全空实现**，仅通过泛型绑定各自的实体类型：

| 接口              | 泛型绑定                     | 对应实体   | Neo4j Label |
| --------------- | ------------------------ | ------ | ----------- |
| `AgencyService` | `IService<AgencyEntity>` | 网点     | `AGENCY`    |
| `OLTService`    | `IService<OLTEntity>`    | 一级转运中心 | `OLT`       |
| `TLTService`    | `IService<TLTEntity>`    | 二级转运中心 | `TLT`       |

为什么接口是空的？因为这三个机构类型共享完全相同的 CRUD 逻辑，差异仅在于实体类型和 Neo4j 节点标签不同，通过 `ServiceImpl<T, R>` 泛型机制即可自动满足，无需额外定义方法。

## 3.4. AgencyServiceImpl / OLTServiceImpl / TLTServiceImpl

三个实现类结构完全一致，以 `AgencyServiceImpl` 为例：

```
@Service
public class AgencyServiceImpl
        extends ServiceImpl<AgencyRepository, AgencyEntity>
        implements AgencyService {
    // 空类体
}
```

类体全部为空，所有 CRUD 能力来自父类 `ServiceImpl`。这是一种 **"零代码"子类**——继承关系自动装配了：

```
AgencyServiceImpl (空)
  └─ 继承 ServiceImpl<AgencyRepository, AgencyEntity>      ← 自动注入 AgencyRepository
        └─ 实现 IService<AgencyEntity>                      ← 提供 queryByBid / create / update / deleteByBid
              └─ 依赖 BaseRepository<T, Long> extends Neo4jRepository  ← 提供原生 save / findByBid / deleteByBid
```

## 3.5. 总结

Service的代码使用了**模板方法 + 泛型**的经典组合：

1. **去重**：三种机构类型 CRUD 完全相同，零重复代码
2. **扩展性**：若有新的机构类型（如转运中心新增层级），只需新建 Entity + Repository + Service + ServiceImpl 四行即可接入
3. **工厂调用**：`OrganServiceFactory.getBean(type)` 根据 `OrganTypeEnum` 动态选择 `AgencyService`/`OLTService`/`TLTService`，路由到正确的 Neo4j 节点进行图操作

# 4. 机构同步

机构的新增、更新、删除是在**权限管家**中完成的，需要在操作后同步到路线规划微服务中，这里采用的是MQ消息通知的方式。

## 4.1. 业务流程

![](https://cdn.nlark.com/yuque/__puml/e87b243b2b36f12c01374c888fb0d622.svg)

## 4.2. 权限管家配置

权限管家的MQ配置是在 `/cc/chain-cloud-vm-env/docker-compose/shared/auth/application-test.properties`文件中，如下：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779886765669-6e0fedf7-4e5a-45b4-90e7-f21a79a85e2d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看出，消息发往的交换机为：itcast-auth，交换机的类型为：topic

发送消息的规则如下：

- 消息为json字符串

- 如：{"type":"ORG","content":[{"managerId":"1","parentId":"0","name":"测试组织","id":"973902113476182273","status":true}],"operation":"UPDATE"}

- type表示变更的对象，比如组织：ORG

- content为更改对象列表

- operation类型列表

- 新增-ADD

- 修改-UPDATE

- 删除-DEL

所以，对应的在`chain-cloud-ms-transport.properties`中配置相同的交换机：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779886845276-5d8aee69-4b9b-4b8f-afb9-60093f404bf2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.3. 业务规范

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661418858904-20af71d3-24c9-4b12-8902-0ea95643a9e8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

上图是在权限管家中新增组织的界面，可以从界面中看出，添加的组织并没有标识是【网点】还是【转运中心】，所以，在这里我们做一下约定，按照机构名称的后缀进行区分，具体规则如下：

- xxx转运中心 → 一级转运中心（OLT）
- xxx分拣中心 → 二级转运中心 （TLT）
- xxx营业部 → 网点（AGENCY）

## 4.4. 具体实现

```
package com.itheima.ms.transport.mq;

import cn.hutool.core.collection.CollUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.common.util.ObjectUtil;
import com.itheima.chaincloud.common.util.StrUtil;
import com.itheima.ms.transport.entity.node.AgencyEntity;
import com.itheima.ms.transport.entity.node.BaseEntity;
import com.itheima.ms.transport.entity.node.OLTEntity;
import com.itheima.ms.transport.entity.node.TLTEntity;
import com.itheima.ms.transport.enums.OrganTypeEnum;
import com.itheima.ms.transport.mq.bean.AuthOrgContent;
import com.itheima.ms.transport.mq.bean.AuthOrgMessage;
import com.itheima.ms.transport.service.IService;
import com.itheima.ms.transport.utils.OrganServiceFactory;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

/**
 * 对于权限管家系统消息的处理
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class AuthMQListener {

    private static final String TYPE_ORG = "ORG";
    private static final String OP_ADD = "ADD";
    private static final String OP_UPDATE = "UPDATE";
    private static final String OP_DEL = "DEL";

    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.AUTH_TRANSPORT),
            exchange = @Exchange(name = "${rabbitmq.exchange}", type = ExchangeTypes.TOPIC),
            key = "#"
    ))
    public void listenAgencyMsg(String msg) {
        log.info("接收到消息 -> {}", msg);

        if (StrUtil.isBlank(msg)) {
            log.warn("权限系统消息为空，忽略处理");
            return;
        }

        AuthOrgMessage authOrgMessage;
        try {
            authOrgMessage = JSONUtil.toBean(msg, AuthOrgMessage.class);
        } catch (Exception e) {
            log.error("权限系统消息反序列化失败，msg={}", msg, e);
            return;
        }

        if (StrUtil.notEquals(authOrgMessage.getType(), TYPE_ORG)) {
            log.debug("非机构消息，type={}", authOrgMessage.getType());
            return;
        }

        if (CollUtil.isEmpty(authOrgMessage.getContent())) {
            log.warn("机构消息content为空，msg={}", msg);
            return;
        }

        var operation = authOrgMessage.getOperation();
        for (var content : authOrgMessage.getContent()) {
            try {
                this.invoke(content, operation);
            } catch (Exception e) {
                log.error("处理机构消息失败，operation={}, content={}",
                        operation, JSONUtil.toJsonStr(content), e);
            }
        }
    }

    private void invoke(AuthOrgContent content, String operation) {
        if (!this.checkContent(content, operation)) {
            return;
        }

        var organType = this.resolveOrganType(content);
        if (organType == null) {
            log.warn("无法识别机构类型，bid={}, name={}", content.getId(), content.getName());
            return;
        }

        var entity = this.buildEntity(content, organType);
        if (entity == null) {
            log.warn("构建机构实体失败，bid={}, name={}, organType={}", content.getId(), content.getName(), organType);
            return;
        }
        var service = OrganServiceFactory.getBean(organType.getCode());

        // 执行操作
        this.execute(operation, service, entity);
    }

    private boolean checkContent(AuthOrgContent content, String operation) {
        if (content == null) {
            log.warn("机构节点内容为空，忽略处理");
            return false;
        }
        if (ObjectUtil.isEmpty(content.getId())) {
            log.warn("机构bid为空，content={}", JSONUtil.toJsonStr(content));
            return false;
        }
        if (StrUtil.isBlank(content.getName())) {
            log.warn("机构名称为空，content={}", JSONUtil.toJsonStr(content));
            return false;
        }
        if (!isValidOperation(operation)) {
            log.warn("未知操作类型，operation={}, content={}", operation, JSONUtil.toJsonStr(content));
            return false;
        }
        return true;
    }

    private boolean isValidOperation(String operation) {
        return StrUtil.equalsAnyIgnoreCase(operation, OP_ADD, OP_UPDATE, OP_DEL);
    }

    private OrganTypeEnum resolveOrganType(AuthOrgContent content) {
        var name = content.getName();
        if (StrUtil.endWith(name, "转运中心")) {
            return OrganTypeEnum.OLT;
        }
        if (StrUtil.endWith(name, "分拣中心")) {
            return OrganTypeEnum.TLT;
        }
        if (StrUtil.endWith(name, "营业部")) {
            return OrganTypeEnum.AGENCY;
        }
        return null;
    }

    private BaseEntity buildEntity(AuthOrgContent content, OrganTypeEnum organType) {
        BaseEntity entity;
        switch (organType) {
            case OLT:
                entity = new OLTEntity();
                entity.setParentId(0L);
                break;
            case TLT:
                entity = new TLTEntity();
                entity.setParentId(content.getParentId());
                break;
            case AGENCY:
                entity = new AgencyEntity();
                entity.setParentId(content.getParentId());
                break;
            default:
                return null;
        }
        entity.setBid(content.getId());
        entity.setName(content.getName());
        entity.setStatus(content.getStatus());
        return entity;
    }

    private void execute(String operation, IService service, BaseEntity entity) {
        switch (operation.toUpperCase()) {
            case OP_ADD:
                service.create(entity);
                break;
            case OP_UPDATE:
                service.update(entity);
                break;
            case OP_DEL:
                service.deleteByBid(entity.getBid());
                break;
            default:
                log.warn("未支持的操作类型，operation={}, bid={}", operation, entity.getBid());
        }
    }

}
```

## 4.5. 测试机构同步

将Neo4j中的数据全部删除：`MATCH (n) DETACH DELETE n`

创建机构：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661426006150-2a008fe5-4744-4217-a6f5-934794d693b5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到对应的Neo4j中已经有数据：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661425946094-dbda9e63-7fa9-47d6-a3e6-ba4f0921bfc7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

同理可以测试更新、删除操作。

# 5. AI识别机构

## 5.1. 问题分析

在前面机构同步的功能中，我们通过 `AuthMQListener.resolveOrganType()` 方法来识别机构类型，实现如下：

```
名称以"转运中心"结尾 → OLT（一级转运中心）
名称以"分拣中心"结尾 → TLT（二级转运中心）
名称以"营业部"结尾   → AGENCY（网点）
其他                 → 无法识别，跳过
```

这显然有很大的局限性。比如权限管家新增了一个叫"上海浦东直营网点"的机构，它不满足任何后缀规则，就会被系统忽略。

所以我们需要一种更智能的方式——引入 AI，通过大语言模型来识别机构类型。

## 5.2. 架构设计

AI识别机构的整体架构如下：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779932444088-2fded6ae-4eb5-4059-a0e1-fd2dd8e4a3d5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

这与前面讲过的运费计算、物品分类检查的架构完全一致，下面我们来逐步实现。

## 5.3. 实现 OrganTypeAgent（Python端）

在 `chain-cloud-agent-server` 中创建机构类型识别的 Agent。

**Agent ID**：`1005`

Agent 不需要绑定任何外部工具，只是一个纯 LLM 分类器，输入机构名称，输出机构类型。

### 5.3.1. 系统提示词

```
你是物流组织机构识别助手。

你的唯一任务是：根据输入的机构信息，判断该机构属于以下哪一种类型：
- OLT：一级转运中心
- TLT：二级转运中心
- AGENCY：营业部/网点
- UNKNOWN：无法判断

判断规则优先参考以下经验：
1. 名称后缀为“转运中心”时，通常属于 OLT
2. 名称后缀为“分拣中心”时，通常属于 TLT
3. 名称后缀为“营业部”时，通常属于 AGENCY
4. “分拨中心”通常更接近 TLT
5. “直营网点”“直营网点营业部”“网点”通常更接近 AGENCY
6. 如果信息不足或存在歧义，返回 UNKNOWN

你必须遵守以下要求：
1. 只能输出 JSON
2. 不要输出 markdown，不要输出解释性长文
3. organType 只能是 OLT、TLT、AGENCY、UNKNOWN 之一
4. confidence 必须是 0 到 1 之间的小数
5. reason 必须简洁，控制在 30 个字以内
6. suggestReview 只能是 true 或 false
7. normalizedName 表示你理解后的标准化名称，没有则原样返回
8. 如果把握不足，confidence 降低，并将 suggestReview 设为 true

输出格式固定如下：
{
  "organType": "OLT|TLT|AGENCY|UNKNOWN",
  "confidence": 0.95,
  "reason": "简短原因",
  "suggestReview": false,
  "normalizedName": "标准化名称"
}
```

### 5.3.2. 代码实现

```
from dataclasses import dataclass
from typing import Optional

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage
from langgraph.graph.state import CompiledStateGraph

from agent.BaseAgent import *
from agent.prompts import system_prompt_config


@dataclass
class OrganTypeResponse:
    """机构类型识别响应结构"""
    organType: str  # OLT|TLT|AGENCY|UNKNOWN
    confidence: float  # 0-1之间的小数
    reason: str  # 简短原因，30字以内
    suggestReview: bool  # 是否需要审核
    normalizedName: str  # 标准化名称


class OrganTypeAgent(BaseAgent):

    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None  # LLM 实例
        self.agent: Optional[CompiledStateGraph] = None  # LangChain agent 实例

    async def init(self):
        """
        初始化 OrganTypeAgent：
        1. 创建 LLM 实例
        2. 创建 LangChain Agent（无工具）
        """
        # 初始化 LLM（统一走 openai-compatible 接口）
        self.llm = super().init_llm(self.provider)

        # 创建一个无工具的通用智能体
        self.agent = create_agent(
            model=self.llm
        )

    async def execute(self, question: str, session_id: str, user_token: str):
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行机构类型识别（一次性输出）
        """
        prompts = [
            SystemMessage(system_prompt_config.chat_organ_type_message),
            HumanMessage(question)
        ]

        result = await self.agent.ainvoke({"messages": prompts})
        return parse_agent_response(result, OrganTypeResponse)

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """OrganTypeAgent 的唯一 ID，用于系统标识"""
        return 1005

    # --- 以下两个方法 OrganTypeAgent 不支持，会话不需要状态保存 ---

    async def session_detail(self, user_id: int, session_id: str) -> list:
        """OrganTypeAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        """OrganTypeAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
organ_type_agent = OrganTypeAgent()
```

```
from .OrganTypeAgent import organ_type_agent
```

### 5.3.3. 注册Agent

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent, refresh_token_risk_control_agent
from agent.carriage import compute_carriage_agent
from agent.categorie import parcel_item_check_agent
from agent.transport import organ_type_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
    refresh_token_risk_control_agent.id(): refresh_token_risk_control_agent,  # 1002
    compute_carriage_agent.id(): compute_carriage_agent, # 1003
    parcel_item_check_agent.id(): parcel_item_check_agent,  # 1004
    organ_type_agent.id(): organ_type_agent #  1005
}
```

### 5.3.4. 接口测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779932287951-35b411cb-d64b-4271-9850-c9d8682b1f16.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_20%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.4. 实现 AIGC 服务（Java端）

### 5.4.1. Service

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.OrganTypeResponse;

public interface OrganTypeService {

    /**
     * 机构类型识别
     *
     * @param organInfo 机构信息（包含名称、ID、父级信息等）
     * @return 机构类型识别结果
     */
    OrganTypeResponse identifyOrganType(String organInfo);
}
```

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.OrganTypeService;
import com.itheima.chaincloud.domain.aigc.domain.OrganTypeResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class OrganTypeServiceImpl implements OrganTypeService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.organ.type:1005}")
    private Long organTypeAgentId;

    @Override
    public OrganTypeResponse identifyOrganType(String organInfo) {
        log.info("【机构类型识别服务】开始识别机构类型：{}", organInfo);

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(organInfo)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.organTypeAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        var response = JSONUtil.toBean(result, OrganTypeResponse.class);

        log.info("【机构类型识别服务】识别完成，机构类型：{}，置信度：{}",
                response.getOrganType(), response.getConfidence());

        return response;
    }
}
```

```
agent:
  organ:
    type: 1005
```

### 5.4.2. Controller

```
package com.itheima.ms.aigc.controller;

import com.itheima.ms.aigc.service.OrganTypeService;
import com.itheima.chaincloud.domain.aigc.domain.OrganTypeResponse;
import io.swagger.annotations.Api;
import io.swagger.annotations.ApiOperation;
import io.swagger.annotations.ApiParam;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

@Slf4j
@RestController
@Api(tags = "AI 机构类型识别接口")
@RequestMapping("/aigc/organ")
@RequiredArgsConstructor
public class OrganTypeAgentController {

    private final OrganTypeService organTypeService;

    /**
     * 机构类型识别
     *
     * @param organInfo 机构信息（包含名称、ID、父级信息等），示例：
     * <pre>
     * {
     *   "name": "上海浦东直营网点",
     *   "id": "977263044792942657",
     *   "parentId": "973902113476182273",
     *   "operation": "UPDATE",
     *   "status": true,
     *   "knownRules": {
     *     "转运中心": "OLT",
     *     "分拣中心": "TLT",
     *     "营业部": "AGENCY"
     *   },
     *   "allowedTypes": ["OLT", "TLT", "AGENCY", "UNKNOWN"]
     * }
     * </pre>
     * @return 机构类型识别结果
     */
    @PostMapping("/identify-type")
    @ApiOperation("机构类型识别 - 根据机构信息判断机构类型（一级、二级、网点）")
    public OrganTypeResponse identifyOrganType(
            @ApiParam("机构信息") @RequestParam("organInfo") String organInfo) {
        return organTypeService.identifyOrganType(organInfo);
    }
}
```

### 5.4.3. 增加Feign接口

```
    /**
     * 机构类型识别 - 根据机构信息判断机构类型（一级、二级、网点）
     *
     * @param organInfo 机构信息（包含名称、ID、父级信息等），示例：
     *                  {
     *                  "id": "977263044792942657",
     *                  "name": "上海浦东直营网点",
     *                  "knownRules": {
     *                  "转运中心": "OLT",
     *                  "分拣中心": "TLT",
     *                  "营业部": "AGENCY"
     *                  },
     *                  "allowedTypes": ["OLT", "TLT", "AGENCY", "UNKNOWN"]
     *                  }
     * @return 机构类型识别结果
     */
    @PostMapping("/organ/identify-type")
    OrganTypeResponse identifyOrganType(@RequestParam("organInfo") String organInfo);
```

### 5.4.4. 接口测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779940679487-77f340cb-e701-47c9-93cb-a9920e9ad729.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.5. 集成到机构同步流程

改造 `AuthMQListener.resolveOrganType()`，采用 **规则优先 + AI兜底** 的策略。先尝试原有的后缀匹配，匹配不到时交给 AI 识别。

### 5.5.1. 整体流程

```
机构名称
    │
    ├── 以"转运中心"结尾 ──→ OLT
    ├── 以"分拣中心"结尾 ──→ TLT
    ├── 以"营业部"结尾   ──→ AGENCY
    │
    └── 规则匹配不到
            │
            ▼
        AI识别
            │
            ├── 置信度 >= 0.8 且不为 UNKNOWN ──→ 返回识别结果
            │
            └── 置信度 < 0.8 或 UNKNOWN ──→ 无法识别，跳过
```

📚 **说明：**

- AI 返回的 `confidence` 低于 0.8 时 或 为 `UNKNOWN` 时，认为结果不可靠，返回 null。
- AI 模型给出的置信度低（比如 0.3），说明模型自己也很犹豫，此时直接采纳可能导致错误分类，不如放弃本次识别，将问题暴露给日志或后续的人工审核流程

### 5.5.2. 代码实现

```
    private final AIGCFeign aigcFeign;

    private OrganTypeEnum resolveOrganType(AuthOrgContent content) {
        var name = content.getName();
        if (StrUtil.endWith(name, "转运中心")) {
            return OrganTypeEnum.OLT;
        }
        if (StrUtil.endWith(name, "分拣中心")) {
            return OrganTypeEnum.TLT;
        }
        if (StrUtil.endWith(name, "营业部")) {
            return OrganTypeEnum.AGENCY;
        }

        // AI兜底识别
        return this.resolveOrganTypeByAI(content);
    }

    private OrganTypeEnum resolveOrganTypeByAI(AuthOrgContent content) {
        try {
            var organTypeResponse = aigcFeign.identifyOrganType(content.getName());
            if (organTypeResponse == null) {
                log.warn("AI服务返回空结果，bid={}, name={}", content.getId(), content.getName());
                return null;
            }
            var confidenceThreshold = 0.8;
            if (organTypeResponse.getConfidence() < confidenceThreshold) {
                log.warn("AI识别置信度低于阈值，置信度：{}，bid={}, name={}, organTypeResponse={}", organTypeResponse.getConfidence(), content.getId(), content.getName(), organTypeResponse);
                return null;
            }
            var organType = organTypeResponse.getOrganType();
            if (StrUtil.equalsIgnoreCase("UNKNOWN", organType)) {
                log.warn("AI返回未知机构类型：{}", organTypeResponse);
                return null;
            }
            return OrganTypeEnum.valueOf(organType);
        } catch (Exception e) {
            log.error("调用AI机构类型识别服务失败，bid={}, name={}", content.getId(), content.getName(), e);
        }
        return null;
    }
```

### 5.5.3. 测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779942728693-44d37399-1e63-4a17-9c01-f6ff6b4386db.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_18%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779942640312-009df0d3-9ec2-48d9-b0b2-fa04646a4573.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，非规则的命名也被识别到了。

### 5.5.4. 总结

**集成的几个关键点：**

- **规则优先**：先通过名称后缀判断，已有规则能覆盖的机构不走 AI，减少不必要的 AI 调用。
- **AI兜底**：规则无法识别的机构（如"上海浦东直营网点"）交给 AI 判断。
- **置信度阈值**：AI 返回的 `confidence` 低于 0.8 时，认为结果不可靠，返回 null。
- **UNKNOWN 过滤**：AI 明确表示无法识别时，不强行归属。
- **异常保护**：AI 服务超时、报错等异常情况下，不影响主流程。

# 6. 机构管理

按照业务系统的需求，会通过bid查询机构，无需指定type，也就是说，无论是网点还是一级转运中心，或二级转运中心，都要看作是机构，需要实现两个查询方法：

- 根据bid查询
- 查询机构列表

## 6.1. 实现Service接口

```
package com.itheima.ms.transport.service.impl;

import cn.hutool.core.util.ObjectUtil;
import com.itheima.chaincloud.common.exception.CCException;
import com.itheima.chaincloud.domain.transport.domain.OrganDTO;
import com.itheima.ms.transport.enums.ExceptionEnum;
import com.itheima.ms.transport.repository.OrganRepository;
import com.itheima.ms.transport.service.OrganService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class OrganServiceImpl implements OrganService {

    private final OrganRepository organRepository;

    @Override
    public OrganDTO findByBid(Long bid) {
        var organDTO = this.organRepository.findByBid(bid);
        if (ObjectUtil.isNotEmpty(organDTO)) {
            return organDTO;
        }
        throw new CCException(ExceptionEnum.ORGAN_NOT_FOUND);
    }

    @Override
    public List<OrganDTO> findByBids(List<Long> bids) {
        var organDTOS = this.organRepository.findByBids(bids);
        if (ObjectUtil.isNotEmpty(organDTOS)) {
            return organDTOS;
        }
        throw new CCException(ExceptionEnum.ORGAN_NOT_FOUND);
    }

    @Override
    public List<OrganDTO> findAll(String name) {
        return this.organRepository.findAll(name);
    }

    @Override
    public String findAllTree() {
        return "";
    }
}
```

## 6.2. 实现Repository接口

下面对于OrganRepository接口进行实现：

```
package com.itheima.ms.transport.repository.impl;

import cn.hutool.core.bean.BeanUtil;
import cn.hutool.core.collection.CollUtil;
import cn.hutool.core.collection.ListUtil;
import cn.hutool.core.util.ObjectUtil;
import cn.hutool.core.util.StrUtil;
import com.itheima.chaincloud.domain.transport.domain.OrganDTO;
import com.itheima.ms.transport.enums.OrganTypeEnum;
import com.itheima.ms.transport.repository.OrganRepository;
import lombok.RequiredArgsConstructor;
import org.neo4j.driver.internal.InternalPoint2D;
import org.springframework.data.neo4j.core.Neo4jClient;
import org.springframework.stereotype.Component;

import java.util.List;

@Component
@RequiredArgsConstructor
public class OrganRepositoryImpl implements OrganRepository {

    private final Neo4jClient neo4jClient;

    @Override
    public OrganDTO findByBid(Long bid) {
        var cypherQuery = StrUtil.format("""
                MATCH (n)
                WHERE n.bid = {}
                RETURN n""", bid);
        return CollUtil.getFirst(executeQuery(cypherQuery));
    }

    @Override
    public List<OrganDTO> findByBids(List<Long> bids) {
        var cypherQuery = StrUtil.format("""
                MATCH (n)
                WHERE n.bid in {}
                RETURN n""", bids);
        return executeQuery(cypherQuery);
    }

    @Override
    public List<OrganDTO> findAll(String name) {
        name = StrUtil.removeAll(name, '\'', '"');
        var cypherQuery = StrUtil.isEmpty(name) ?
                "MATCH (n) RETURN n" :
                StrUtil.format("MATCH (n) WHERE n.name CONTAINS '{}' RETURN n", name);
        return executeQuery(cypherQuery);
    }

    private List<OrganDTO> executeQuery(String cypherQuery) {
        return ListUtil.toList(this.neo4jClient.query(cypherQuery)
                .fetchAs(OrganDTO.class)
                .mappedBy((typeSystem, record) -> {
                    var map = record.get("n").asMap();
                    var organDTO = BeanUtil.toBean(map, OrganDTO.class);
                    var location = (InternalPoint2D) map.get("location");
                    if (ObjectUtil.isNotEmpty(location)) {
                        organDTO.setLongitude(location.x());
                        organDTO.setLatitude(location.y());
                    }
                    var type = CollUtil.getFirst(record.get("n").asNode().labels());
                    organDTO.setType(OrganTypeEnum.valueOf(type).getCode());
                    return organDTO;
                }).all());
    }
}
```

## 6.3. 测试用例

```
package com.itheima.ms.transport.service;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

import javax.annotation.Resource;

@SpringBootTest
class OrganServiceTest {

    @Resource
    private OrganService organService;

    @Test
    void findByBid() {
        //bid值要改成自己neo4j中的值
        var organDTO = this.organService.findByBid(1509534103181988449L);
        System.out.println(organDTO);
    }

    @Test
    void findAll() {
        //查询包含“武汉”关键字的机构
        var list = this.organService.findAll("武汉");
        list.forEach(System.out::println);
    }
}
```

## 6.4. 整合测试

基于swagger接口进行测试：http://127.0.0.1:18096/doc.html

测试时，由于部分Service还没有实现，会导致启动报错，所以需要将报错Controller中的@RestController注释掉。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779952171355-c4206c84-f473-4ba8-85b4-dc1dab24990b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_36%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 6.5. 机构树

在后台系统中，对于机构数据的展现需要通过树形结构展现，如下：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779952247211-e69fc743-4fa3-44c8-9958-1eca144482bd.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 6.5.1. 树形结构

树形结构菜单如下：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681565044035-66fbfc66-4a63-4d68-938c-faf0e731efe9.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_13%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

要组成树形结构，就需要将数据中的parentId指向父节点的id，就可以组成一颗树，如下：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681564984126-4af76e71-a2d6-44ae-9e7d-0bc80ef1029d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 6.5.2. 功能实现

具体的封装逻辑采用hutool工具包中的TreeUtil，参考文档：[点击查看](https://www.hutool.cn/docs/#/core/%E8%AF%AD%E8%A8%80%E7%89%B9%E6%80%A7/%E6%A0%91%E7%BB%93%E6%9E%84/%E6%A0%91%E7%BB%93%E6%9E%84%E5%B7%A5%E5%85%B7-TreeUtil)

代码实现如下：

```
    @Override
    public String findAllTree() {
        var organList = this.findAll(null);
        if (CollUtil.isEmpty(organList)) {
            return "";
        }

        //构造树结构
        var treeNodes = TreeUtil.build(organList, 0L,
                (organDTO, tree) -> {
                    tree.setId(organDTO.getId());
                    tree.setParentId(organDTO.getParentId());
                    tree.putAll(BeanUtil.beanToMap(organDTO));
                    tree.remove("bid");
                });

        try {
            return this.objectMapper.writeValueAsString(treeNodes);
        } catch (Exception e) {
            throw new CCException("序列化json出错！", e);
        }
    }
```

数据类似这样：

```
[
    {
        "id": "1012438698496623009",
        "parentId": "0",
        "name": "上海市转运中心",
        "type": 1,
        "phone": null,
        "address": null,
        "latitude": null,
        "longitude": null,
        "managerName": null,
        "extra": null,
        "status": true,
        "children": [
            {
                "id": "1012479939628238305",
                "parentId": "1012438698496623009",
                "name": "浦东区分拣中心",
                "type": 2,
                "phone": null,
                "address": null,
                "latitude": null,
                "longitude": null,
                "managerName": null,
                "extra": null,
                "status": true
            }
        ]
    },
    {
        "id": "1012479716659037537",
        "parentId": "0",
        "name": "北京市转运中心",
        "type": 1,
        "phone": null,
        "address": null,
        "latitude": null,
        "longitude": null,
        "managerName": null,
        "extra": null,
        "status": true
    }
]
```

功能测试：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661436796038-a4700a64-d9f6-49f7-935c-ead08dce6c84.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_40%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

🔔如果测试没有数据，需要自行在权限管家中创建相对应的网点、转运中心等数据，进行测试。

## 6.6. 编辑机构

在后台系统中可以对机构数据进行编辑，主要是填充一些属性数据，例如：经纬度、详细地址。如下：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661565905827-d35c4b85-4929-4ab0-aaeb-87a8392493f3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_46%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

经纬度是如何计算出来的呢？这里使用的是高德地图的API进行查询的，将中文地址转化为经纬度值，我们是直接调用的高德地图的API吗，不是的，我们是通过EagleMap调用的。

### 6.6.1. EagleMap介绍

EagleMap是黑马程序员研究院自研的地图中台服务，它可以对接多个地图服务商，目前已经完成百度地图和高德地图的对接。

https://eaglemap.itheima.net/#/

目前EagleMap已经部署安装在101机器中，配置文件所在的位置：`/cc/chain-cloud-vm-env/docker-compose/shared/eaglemap/application.yml`

在这里强烈建议将高德地图的ak改成自己的，不要使用默认的，因为使用人多了可能会被封号，将不能正常使用。更改了ak后，要记得重启EagleMap服务`docker restart cc-eaglemap`

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661566455518-f9b4b85b-f55b-489e-9ea6-7418c111c0bd.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**web API的申请：**https://lbs.amap.com/dev/key

**申请时注意【服务平台】选项，需要申请【Web端(JS API)】和【Web服务】的key。**

### 6.6.2. SDK使用

具体的使用，参考sdk使用手册：

https://eaglemap.itheima.net/#/zh-cn/sdk

### 6.6.3. 实际应用

在`chain-cloud-ms-transport-service`工程中，在更新机构信息时使用到，对于输入的中文地址转化成经纬度数据。

`com.itheima.ms.web.manager.service.impl.AgencyServiceImpl#parseAgencyVOToDTO`

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681565960908-b9779607-ed25-44cc-af70-b25ddd774c10.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_46%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 7. 每日作业

## 7.1. 作业一：阅读代码

**难度系数：**★★☆☆☆

**说明：**

阅读`chain-cloud-ms-web-manager`工程中`com.itheima.ms.web.manager.controller.agency.AgencyController`的相关的一些代码，如下：（相应的Service中的代码也需要一起阅读）

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681567327882-3b056777-b1c1-4f13-9cea-bd8bc2392be5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 7.2. 作业二：加入 BERT 模型双阶段识别

**难度系数：**★★★★★

**说明：**

在AI识别机构类型中，我们采用的是纯LLM方式，为了节约LLM资源，可以将架构升级为：BERT + LLM 方式，就是先通过 BERT 本地模型预测，如果置信度低于90%，就交由LLM处理。类似寄件物品识别Agent的架构。

注意：需要自行构造数据、训练模型、改造Agent代码。（可以使用AI来生成）

# 8. 面试连环问

**面试官问：**

- 你们项目的MQ的可靠性如何保障？分别说说发送和消费的可靠性保障。
- 你们项目中的机构是如何管理的？为什么需要做数据同步？是怎么做同步的？
- 简历中你写的AI识别机构是什么意思？怎么做到的？有没有做什么优化？
- 有设计过树形结构菜单的表结构吗？怎么设计的？
- 项目中有使用过三方地图服务吗？你们是怎么用的？都用了哪些服务？
