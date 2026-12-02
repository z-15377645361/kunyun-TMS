# 课程安排

- 线路管理业务实现

- 线路管理的需求分析与业务流程

- Neo4j 数据导入与初始化

- 新增路线（Controller / Service / Repository / 测试）

- 查询路线列表（分页查询与整合测试）

- 更新与删除路线

- 线路成本管理

- 成本计算的业务背景与原始方案问题分析

- 9 大 AI 成本因子设计以及AI 输出成本因子的解决方案设计

- AIGC 服务集成（Java Feign 接口 + Service 改造）

- 综合功能测试与验证

- 调度策略规划路线

- 调度策略规则说明

- Controller 与 Service 实现

# 学习目标

今天课程是路线规划业务模块的第三章，将带领学生完成线路管理的完整业务功能开发，并深入理解 AI 在物流成本计算中的创新应用——通过 LLM 智能输出成本因子来解决传统成本计算方案的局限性。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解线路管理在运输路线规划中的核心地位与业务流程
- 认识传统固定成本计算方案的局限性（区域跨度、收费道路、绕行程度等差异）
- 理解 AI 输出成本因子的设计思想：LLM 仅输出修正因子而非直接计算成本
- 了解调度策略的三种模式（成本优先 / 距离优先 / 时效优先）

**【工程能力】**

- 掌握线路 CRUD 的完整开发流程（Controller → Service → Repository → 测试）
- 掌握 Neo4j 路线分页查询与整合测试的编写方法
- 理解路线的成对创建设计（IN_LINE / OUT_LINE）及其业务意义

**【AI 开发】**

- 理解"LLM 输出成本因子"架构模式的设计思想与业务价值
- 掌握 Java 业务代码中集成AI服务完成业务优化
- 理解为什么不让 AI 直接计算最终成本——"LLM 是辅助者而非决策者"

# 1. 线路管理

## 1.1. 导入数据

前面都是基于测试数据进行测试的，实际上我们已经构造了一些初始数据，可以直接导入使用，具体命令如下：

```
#停止neo4j微服务
docker stop cc-neo4j

#将数据文件neo4j.dump上传到挂载目录下：/cc/chain-cloud-vm-env/docker-compose/shared/neo4j/data

#执行如下命令进行导入
#参数：--from：指定dump文件路径，--force：强制替换现有库
docker run -it --rm -v /cc/chain-cloud-vm-env/docker-compose/shared/neo4j/data:/data neo4j:4.4.5 neo4j-admin load --from=/data/neo4j.dump --force

#启动neo4j微服务
docker start cc-neo4j

#在管理工具中查询：match (n) return n

#如果需要备份数据，可以用dump命令进行导出数据（导出也是需要先停止服务），示例如下：
docker run -it --rm -v /cc/chain-cloud-vm-env/docker-compose/shared/neo4j/data:/data neo4j:4.4.5 neo4j-admin dump --to=/data/neo4j2.dump --database=neo4j
```

导入的数据如下：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1666612951609-0fd6ba6a-803a-450a-a2a1-077e069350c1.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_26%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

由于导入数据会覆盖之前插入的测试数据，会导致数据只存在权限系统中，出现脏数据，需要手动删除权限系统中对应的测试数据。

## 1.2. 需求分析

在后台系统中，可以对线路进行管理，页面效果如下：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681649077020-014f8d3f-4a5d-41d9-817c-b8160ce103a7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.3. 实现分析

在线路管理中，主要是两个方面的管理，一方面是**线路相关的管理**，另一方面是**车次、车辆相关的设置**。

在实现中，线路相关的管理实际上是在`chain-cloud-ms-transport-service`中完成，数据存储都Neo4j中。

车次、车辆相关的配置是在`chain-cloud-ms-base-service`中完成，数据存储到MySQL数据库中，此服务属于黑盒服务，我们不需要进行开发，感兴趣的同学可自行阅读其代码实现。

## 1.4. 业务流程

![](https://cdn.nlark.com/yuque/__puml/b3a578ce62d10b40739012cdd2b3046c.svg)

在此流程中，我们主要先理解【线路管理】和【线路规划】两个业务流程，在整体业务流程中所在位置。

## 1.5. 新增路线

📚 在新增路线的业务中，需要注意以下几点：

- 路线不能重复
- 新增路线业务规则：干线：起点终点无顺序，支线：起点必须是二级转运中心，接驳路线：起点必须是网点
- 起点、终点机构不能相同
- 路线需要成对创建，即：往返路线
- 路线需要设置成本、距离等信息

### 1.5.1. Controller

```
    @ApiOperation(value = "新增路线", notes = "新增路线，干线：起点终点无顺序，支线：起点必须是二级转运中心，接驳路线：起点必须是网点")
    @PostMapping
    public void createLine(@RequestBody TransportLineDTO transportLineDTO) {
        TransportLine transportLine = TransportLineUtils.toEntity(transportLineDTO);
        Boolean result = this.transportLineService.createLine(transportLine);
        if (!result) {
            throw new CCException("新增路线失败！", HttpStatus.INTERNAL_SERVER_ERROR.value());
        }
    }
```

### 1.5.2. Service

```
package com.itheima.ms.transport.service.impl;

import cn.hutool.core.convert.Convert;
import cn.hutool.core.map.MapUtil;
import cn.hutool.core.util.NumberUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.common.exception.CCException;
import com.itheima.chaincloud.common.util.ObjectUtil;
import com.itheima.chaincloud.common.util.PageResponse;
import com.itheima.chaincloud.common.util.StrUtil;
import com.itheima.chaincloud.domain.transport.domain.TransportLineNodeDTO;
import com.itheima.chaincloud.domain.transport.domain.TransportLineSearchDTO;
import com.itheima.em.sdk.EagleMapTemplate;
import com.itheima.em.sdk.enums.ProviderEnum;
import com.itheima.em.sdk.vo.Coordinate;
import com.itheima.ms.transport.entity.line.TransportLine;
import com.itheima.ms.transport.entity.node.AgencyEntity;
import com.itheima.ms.transport.entity.node.BaseEntity;
import com.itheima.ms.transport.entity.node.OLTEntity;
import com.itheima.ms.transport.entity.node.TLTEntity;
import com.itheima.ms.transport.enums.ExceptionEnum;
import com.itheima.ms.transport.enums.TransportLineEnum;
import com.itheima.ms.transport.repository.TransportLineRepository;
import com.itheima.ms.transport.service.CostConfigurationService;
import com.itheima.ms.transport.service.OrganService;
import com.itheima.ms.transport.service.TransportLineService;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class TransportLineServiceImpl implements TransportLineService {

    private final TransportLineRepository transportLineRepository;
    private final OrganService organService;
    private final EagleMapTemplate eagleMapTemplate;
    private final CostConfigurationService costConfigurationService;

    // 新增路线业务规则：干线：起点终点无顺序，支线：起点必须是二级转运中心，接驳路线：起点必须是网点
    @Override
    public Boolean createLine(TransportLine transportLine) {
        var transportLineEnum = TransportLineEnum.codeOf(transportLine.getType());
        if (null == transportLineEnum) {
            throw new CCException(ExceptionEnum.TRANSPORT_LINE_TYPE_ERROR);
        }

        if (ObjectUtil.equal(transportLine.getStartOrganId(), transportLine.getEndOrganId())) {
            //起点终点不能相同
            throw new CCException(ExceptionEnum.TRANSPORT_LINE_ORGAN_CANNOT_SAME);
        }

        BaseEntity firstNode;
        BaseEntity secondNode;
        switch (transportLineEnum) {
            case TRUNK_LINE: {
                // 干线
                firstNode = OLTEntity.builder().bid(transportLine.getStartOrganId()).build();
                secondNode = OLTEntity.builder().bid(transportLine.getEndOrganId()).build();
                break;
            }
            case BRANCH_LINE: {
                // 支线，起点必须是 二级转运中心
                firstNode = TLTEntity.builder().bid(transportLine.getStartOrganId()).build();
                secondNode = OLTEntity.builder().bid(transportLine.getEndOrganId()).build();
                break;
            }
            case CONNECT_LINE: {
                // 接驳路线，起点必须是 网点
                firstNode = AgencyEntity.builder().bid(transportLine.getStartOrganId()).build();
                secondNode = TLTEntity.builder().bid(transportLine.getEndOrganId()).build();
                break;
            }
            default: {
                throw new CCException(ExceptionEnum.TRANSPORT_LINE_TYPE_ERROR);
            }
        }

        if (ObjectUtil.hasEmpty(firstNode, secondNode)) {
            throw new CCException(ExceptionEnum.START_END_ORGAN_NOT_FOUND);
        }

        //判断路线是否已经存在
        var count = this.transportLineRepository.queryCount(firstNode, secondNode);
        if (count > 0) {
            throw new CCException(ExceptionEnum.TRANSPORT_LINE_ALREADY_EXISTS);
        }

        transportLine.setId(null);
        transportLine.setCreated(System.currentTimeMillis());
        transportLine.setUpdated(transportLine.getCreated());
        //补充信息
        this.infoFromMap(firstNode, secondNode, transportLine);

        count = this.transportLineRepository.create(firstNode, secondNode, transportLine);
        return count > 0;
    }

    /**
     * 通过地图查询距离、时间，计算成本
     *
     * @param firstNode     开始节点
     * @param secondNode    结束节点
     * @param transportLine 路线对象
     */
    private void infoFromMap(BaseEntity firstNode, BaseEntity secondNode, TransportLine transportLine) {
        //查询节点数据
        var startOrgan = this.organService.findByBid(firstNode.getBid());
        if (ObjectUtil.hasEmpty(startOrgan, startOrgan.getLongitude(), startOrgan.getLatitude())) {
            throw new CCException("请先完善机构信息");
        }
        var endOrgan = this.organService.findByBid(secondNode.getBid());
        if (ObjectUtil.hasEmpty(endOrgan, endOrgan.getLongitude(), endOrgan.getLatitude())) {
            throw new CCException("请先完善机构信息");
        }

        //查询地图服务商
        var origin = new Coordinate(startOrgan.getLongitude(), startOrgan.getLatitude());
        var destination = new Coordinate(endOrgan.getLongitude(), endOrgan.getLatitude());
        //设置高德地图参数，默认是不返回预计耗时的，需要额外设置参数
        var param = MapUtil.<String, Object>builder().put("show_fields", "cost").build();
        var driving = this.eagleMapTemplate.opsForDirection().driving(ProviderEnum.AMAP, origin, destination, param);
        if (StrUtil.isEmpty(driving)) {
            return;
        }
        var jsonObject = JSONUtil.parseObj(driving);
        //时间，单位：秒
        var duration = Convert.toLong(jsonObject.getByPath("route.paths[0].cost.duration"), -1L);
        transportLine.setTime(duration);
        //距离，单位：米
        var distance = Convert.toDouble(jsonObject.getByPath("route.paths[0].distance"), -1d);
        transportLine.setDistance(NumberUtil.round(distance, 0).doubleValue());

        // 总成本 = 每公里平均成本 * 距离（单位：米） / 1000
        Double cost = this.costConfigurationService.findCostByType(transportLine.getType());
        transportLine.setCost(NumberUtil.round(cost * distance / 1000, 2).doubleValue());
    }

    // 省略其他代码 .......
}
```

路线成本是可以通过前端来设置的，具体的数值是存储到Redis中：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779974809248-3139c91d-2fec-49a9-bbd0-67693bfd6c34.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 1.5.3. Repository

```
package com.itheima.ms.transport.repository.impl;

import cn.hutool.core.convert.Convert;
import com.itheima.chaincloud.common.util.BeanUtil;
import com.itheima.chaincloud.common.util.PageResponse;
import com.itheima.chaincloud.common.util.StrUtil;
import com.itheima.chaincloud.domain.transport.domain.TransportLineNodeDTO;
import com.itheima.chaincloud.domain.transport.domain.TransportLineSearchDTO;
import com.itheima.ms.transport.entity.line.TransportLine;
import com.itheima.ms.transport.entity.node.AgencyEntity;
import com.itheima.ms.transport.entity.node.BaseEntity;
import com.itheima.ms.transport.repository.TransportLineRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.data.neo4j.core.Neo4jClient;
import org.springframework.data.neo4j.core.schema.Node;
import org.springframework.stereotype.Component;

import java.util.List;

@Component
@RequiredArgsConstructor
public class TransportLineRepositoryImpl implements TransportLineRepository {

    private final Neo4jClient neo4jClient;

    @Override
    public Long create(BaseEntity firstNode, BaseEntity secondNode, TransportLine transportLine) {
        //获取起点、终点节点的类型
        var firstNodeType = firstNode.getClass().getAnnotation(Node.class).value()[0];
        var secondNodeType = secondNode.getClass().getAnnotation(Node.class).value()[0];
        //定义cypher语句，成对创建路线
        var cypherQuery = StrUtil.format("""
                MATCH (m:{} {bid : $firstBid})
                WITH m
                MATCH (n:{} {bid : $secondBid})
                WITH m,n
                CREATE
                 (m) -[r:IN_LINE {cost:$cost, number:$number, type:$type, name:$name, distance:$distance, time:$time, extra:$extra, startOrganId:$startOrganId, endOrganId:$endOrganId,created:$created, updated:$updated}]-> (n),
                 (m) <-[:OUT_LINE {cost:$cost, number:$number, type:$type, name:$name, distance:$distance, time:$time, extra:$extra, startOrganId:$endOrganId, endOrganId:$startOrganId, created:$created, updated:$updated}]- (n)
                RETURN count(r) AS c""", firstNodeType, secondNodeType);
        //执行
        var optional = this.neo4jClient.query(cypherQuery) //设置执行语句
                .bindAll(BeanUtil.beanToMap(transportLine))//绑定全部参数
                .bind(firstNode.getBid()).to("firstBid") //自定义参数
                .bind(secondNode.getBid()).to("secondBid")//自定义参数
                .fetchAs(Long.class) //指定响应值的类型
                .mappedBy((typeSystem, record) -> Convert.toLong(record.get("c")))//对return值的处理
                .one();//获取一个值
        return optional.orElse(0L);
    }

    @Override
    public Long queryCount(BaseEntity firstNode, BaseEntity secondNode) {
        var firstNodeType = firstNode.getClass().getAnnotation(Node.class).value()[0];
        var secondNodeType = secondNode.getClass().getAnnotation(Node.class).value()[0];
        var cypherQuery = StrUtil.format(
                """
                        MATCH (m:{}) -[r]- (n:{})
                        WHERE m.bid = $firstBid AND n.bid = $secondBid
                        RETURN count(r) AS c""", firstNodeType, secondNodeType);
        var optional = this.neo4jClient.query(cypherQuery)
                .bind(firstNode.getBid()).to("firstBid")
                .bind(secondNode.getBid()).to("secondBid")
                .fetchAs(Long.class)
                .mappedBy((typeSystem, record) -> Convert.toLong(record.get("c")))
                .one();
        return optional.orElse(0L);
    }

    // 省略其他代码 .......
}
```

### 1.5.4. 测试

新增网点进行测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779964754758-3c443deb-04f6-4349-b7ce-0de24d031a3e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

设置位置信息：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779964831460-0381ad65-0fd3-4ef5-ac38-17b145463770.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_48%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

新增路线：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779964775031-227ca4dd-1dfa-4abe-bebe-a077e6820460.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

新增成功：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779964797285-d0ecfb2e-9e49-4ac9-b844-1a8b068ddea4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

同理可以测试其他类型路线。

## 1.6. 查询路线列表

查询路线列表，主要是实现分页查询，并且可以根据一些参数进行搜索路线。

### 1.6.1. Controller

```
    @ApiOperation(value = "分页查询路线", notes = "分页查询路线，如果有条件就进行筛选查询")
    @PostMapping("page")
    public PageResponse<TransportLineDTO> queryPageList(@RequestBody TransportLineSearchDTO transportLineSearchDTO) {
        PageResponse<TransportLine> pageResponse = this.transportLineService.queryPageList(transportLineSearchDTO);

        PageResponse<TransportLineDTO> result = new PageResponse<>();
        BeanUtil.copyProperties(pageResponse, result, "items");
        result.setItems(TransportLineUtils.toDTOList(pageResponse.getItems()));
        return result;
    }
```

### 1.6.2. Service

```
    @Override
    public PageResponse<TransportLine> queryPageList(TransportLineSearchDTO transportLineSearchDTO) {
        return this.transportLineRepository.queryPageList(transportLineSearchDTO);
    }
```

### 1.6.3. Repository

```
    @Override
    public PageResponse<TransportLine> queryPageList(TransportLineSearchDTO transportLineSearchDTO) {
        var page = Math.max(transportLineSearchDTO.getPage(), 1);
        var pageSize = transportLineSearchDTO.getPageSize();
        var skip = (page - 1) * pageSize;
        var searchParam = BeanUtil.beanToMap(transportLineSearchDTO, false, true);
        MapUtil.removeAny(searchParam, "page", "pageSize");
        //构建查询语句，第一个是查询数据，第二个是查询数量
        var cyphers = this.buildPageQueryCypher(searchParam);
        var cypherQuery = cyphers[0];

        //数据
        var list = ListUtil.toList(this.neo4jClient.query(cypherQuery)
                .bind(skip).to("skip")
                .bind(pageSize).to("limit")
                .bindAll(searchParam)
                .fetchAs(TransportLine.class)
                .mappedBy((typeSystem, record) -> {
                    //封装数据
                    return this.toTransportLine(record);
                }).all());

        // 数据总数
        var countCypher = cyphers[1];
        var total = this.neo4jClient
                .query(countCypher)
                .bindAll(searchParam)
                .fetchAs(Long.class)
                .mappedBy((typeSystem, record) -> Convert.toLong(record.get("c")))
                .one().orElse(0L);

        var pageResponse = new PageResponse<TransportLine>();
        pageResponse.setPage(page);
        pageResponse.setPageSize(pageSize);
        pageResponse.setItems(list);
        pageResponse.setCounts(total);

        var pages = Convert.toLong(PageUtil.totalPage(Convert.toInt(total), pageSize));
        pageResponse.setPages(pages);
        return pageResponse;
    }

    private String[] buildPageQueryCypher(Map<String, Object> searchParam) {
        String queryCypher;
        String countCypher;
        if (CollUtil.isEmpty(searchParam)) {
            //无参数
            queryCypher = "MATCH (m) -[r]-> (n) RETURN m,r,n ORDER BY id(r) DESC SKIP $skip LIMIT $limit";
            countCypher = "MATCH () -[r]-> () RETURN count(r) AS c";
        } else {
            //有参数
            var cypherPrefix = "MATCH (m) -[r]-> (n)";
            var sb = new StringBuilder();
            sb.append(cypherPrefix).append(" WHERE 1=1 ");
            for (var key : searchParam.keySet()) {
                var value = searchParam.get(key);
                if (value instanceof String) {
                    if (StrUtil.isNotBlank(Convert.toStr(value))) {
                        sb.append(StrUtil.format("AND r.{} CONTAINS ${} \n", key, key));
                    }
                } else {
                    sb.append(StrUtil.format("AND r.{} = ${} \n", key, key));
                }
            }
            var cypher = sb.toString();
            queryCypher = cypher + "RETURN m,r,n ORDER BY id(r) DESC SKIP $skip LIMIT $limit";
            countCypher = cypher + "RETURN count(r) AS c";
        }
        return new String[]{queryCypher, countCypher};
    }

    private TransportLine toTransportLine(Record record) {
        var startNode = record.get("m").asNode();
        var endNode = record.get("n").asNode();
        var relationship = record.get("r").asRelationship();
        var map = relationship.asMap();

        var transportLine = BeanUtil.toBeanIgnoreError(map, TransportLine.class);
        transportLine.setStartOrganName(startNode.get("name").asString());
        transportLine.setStartOrganId(startNode.get("bid").asLong());
        transportLine.setEndOrganName(endNode.get("name").asString());
        transportLine.setEndOrganId(endNode.get("bid").asLong());
        transportLine.setId(relationship.id());
        return transportLine;
    }
```

### 1.6.4. 测试

查询路线列表：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661563794201-c7b75693-9647-42d4-be58-9ecba56c617d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_40%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

查询到数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779973214424-00b8d4b5-9b5b-479d-8cb7-326866f16307.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_36%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 1.6.5. 整合测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779974423571-46da4b6f-a1d4-4bd7-ac5b-02fc1f89bf0b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_53%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.7. 课堂练习

**目的：**基于Neo4j完成相应的业务，进一步掌握Neo4j的应用。

**时间：**约40分钟。

| **练习内容**     | **难度系数** |
| ------------ | -------- |
| 删除路线         | ★☆☆☆☆    |
| 根据id和ids查询路线 | ★★☆☆☆    |
| 更新路线         | ★★★☆☆    |
| 转运节点优先规划     | ★★☆☆☆    |
| 成本优先规划       | ★★☆☆☆    |

## 1.8. 功能测试

在完成练习后，可以在管理端进行功能测试：

查询路线列表：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780014683237-091decb7-42b1-4429-8b12-b2f7167e5227.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

新增路线：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780015192677-287f9af1-e85d-4719-8d27-3dab774fc32e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780015383717-5f6b2274-cd8b-448a-8e3c-2d2b9f4e21ea.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_47%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

🚨 新增路线时路线的距离和成本系统会自动进行计算，距离是通过高德地图服务查询的实际距离，成本按照所设置的成本进行计算（使用统一标准来计算路线成本是可行的，但是不能作为真实的成本进行利润计算），在编辑路线时可以修改距离和成本。

# 2. 线路成本

## 2.1. 业务背景

在运行路线中，线路成本 `cost` 并不是财务系统里的真实运输成本，而是 Neo4j 图数据库中**线路边的权重**。

也就是说，它的主要用途是：在后续进行路线规划时，帮助系统找到“成本最低路径”。

例如，两个机构之间可能存在多条可达路径：

```
广州转运中心 -> 长沙转运中心 -> 武汉转运中心
广州转运中心 -> 南昌转运中心 -> 武汉转运中心
广州转运中心 -> 武汉转运中心
```

当系统执行“最低成本路径”查询时，会根据每条线路边上的 `cost` 权重进行累计，选择总成本更低的一条路径。

所以，本章中的 `cost` 更准确地说是：**用于路线规划算法的线路边权重**

📚 **它不是：**

1. 司机实际结算金额；
2. 企业财务核算成本；
3. 单次运输任务的动态成本；
4. 支付系统中的订单金额。

这个边界非常重要。因为如果把它理解成财务级成本，就会引出大量复杂变量，例如司机工资、车辆折旧、燃油价格、保险、过路费报销、管理费用分摊等。本小节不解决这些问题，只解决“路线规划权重更合理”的问题。

## 2.2. 原始方案回顾

在前面的新增线路逻辑中，线路成本的计算方式比较直接：

```
// 总成本 = 每公里平均成本 * 距离（单位：米） / 1000
Double cost = this.costConfigurationService.findCostByType(transportLine.getType());
transportLine.setCost(NumberUtil.round(cost * distance / 1000, 2).doubleValue());
```

其中，`findCostByType` 会根据线路类型获取每公里单价。项目中常见的线路类型包括：

| 线路类型           | 说明   | 默认单价     |
| -------------- | ---- | -------- |
| `TRUNK_LINE`   | 干线   | 0.6 元/公里 |
| `BRANCH_LINE`  | 支线   | 1.0 元/公里 |
| `CONNECT_LINE` | 接驳线路 | 1.5 元/公里 |

因此，原始成本公式可以概括为：

```
baseCost = unitCostByType × distanceKm
```

其中：

1. `unitCostByType` 表示当前线路类型对应的每公里平均成本；
2. `distanceKm` 表示高德地图返回的驾车距离，单位是公里；
3. `baseCost` 表示未经过 AI 修正的基础成本。

这个方案的优点是简单、稳定、容易理解。只要能拿到距离，就一定能算出成本。

但是，它也有明显问题：同一种线路类型下，所有路线都使用同一个单价，无法体现不同路线之间的差异。

## 2.3. 原始方案的问题

原始方案的核心问题是：只考虑了线路类型和距离，没有考虑路线环境。

例如，同样是干线，下面两条路线的运输环境明显不同：

| 路线       | 特征             | 原始算法的处理   |
| -------- | -------------- | --------- |
| 广州 -> 深圳 | 同省、距离较短、物流通道成熟 | 干线单价 × 距离 |
| 广州 -> 武汉 | 跨省、距离较长、高速收费明显 | 干线单价 × 距离 |

虽然两条路线都会使用干线单价，但它们在实际路线环境上有明显差异。

具体来说，原始方案没有考虑以下因素。

### 2.3.1. 区域跨度差异

同城、同省、跨省线路的运输组织方式不同。跨省线路通常涉及更长距离、更复杂的道路环境，以及不同地区之间的通行规则差异。

### 2.3.2. 收费道路影响

有些路线高速占比较高，过路费明显；有些路线以普通道路为主，过路费较少。仅使用距离无法体现这部分差异。

### 2.3.3. 绕行程度差异

两个城市之间的直线距离可能不远，但受山脉、河流、城市路网等影响，实际驾车距离可能明显变长。

可以用下面的指标衡量绕行程度：

```
detourRatio = drivingDistance / straightLineDistance
```

绕行率越高，说明实际路线相对直线距离偏离越大。

### 2.3.4. 路径效率差异

同样是 300 公里，有的路线 3 小时能到，有的路线可能需要 6 小时。单位距离耗时越高，说明路线效率越低，对路线权重也应该有一定影响。

### 2.3.5. 起终点接入条件差异

有些机构靠近高速入口或主干道，车辆进出方便；有些机构位于城区内部，接入主干道需要较长城市道路。这些都会影响路线权重。

**因此，我们需要在** `**baseCost**` **的基础上加入一层修正机制。**

## 2.4. 解决方案：AI 输出成本因子

我们采用的方案是：**先由程序计算稳定的 baseCost，再由 AI 输出一组受控的修正因子，最后由程序计算 finalCost。**

核心公式如下：

```
baseCost = unitCostByType × distanceKm

finalCost = baseCost × totalFactor

totalFactor = regionFactor
            × distanceSegmentFactor
            × efficiencyFactor
            × tollFactor
            × detourFactor
            × routeComplexityFactor
            × corridorFactor
            × similarityCalibrationFactor
            × accessFactor
```

也可以简写为：

```
finalCost = baseCost × ∏(factor_i)

// ∏(factor_i) 表示所有成本因子的连乘
```

这里要注意一个关键设计：AI 不负责直接输出 `finalCost`。AI 只负责输出因子，最终成本仍然由 Java 程序计算、校验和落库。

## 2.5. 为什么不让 AI 直接计算最终成本

引入 AI 时，一个很容易想到的方案是：把起点、终点、距离、线路类型都告诉 AI，让 AI 直接返回最终成本。

这个方案看起来简单，但不适合生产系统。

| 对比维度 | AI 直接输出 finalCost | AI 输出成本因子                 |
| ---- | ----------------- | ------------------------- |
| 可解释性 | 结果像黑盒，不容易解释       | 每个因子都有明确业务含义              |
| 稳定性  | AI 输出可能波动较大       | 因子范围受控，整体可兜底              |
| 兜底能力 | AI 失败时没有可靠结果      | baseCost 始终可用             |
| 调优能力 | 不知道偏差来自哪里         | 可以单独分析某个因子                |
| 审计能力 | 很难追溯原因            | `reason` 和 `extra` 可以记录依据 |
| 工程边界 | AI 直接介入核心计算       | AI 只提供参考，程序负责决策           |

因此，我们采用“AI 因子修正”模式。这个模式的好处是：

1. `baseCost` 保留了原始规则的稳定性；
2. AI 只在有限范围内修正结果；
3. AI 输出异常时，可以直接回退到 `baseCost`；
4. 每个因子都可以单独解释，适合教学和调试；
5. 最终落库前仍由 Java 程序做校验。

在业务系统中接入 AI，不应该让 AI 直接接管关键决策。更稳妥的做法是让 AI 提供建议，由程序完成校验、裁剪、兜底和落库。

## 2.6. 成本因子设计

AI 需要输出九个成本修正因子。(暂时设计是这几个因子，实际情况可能比这更复杂，有更多的因子)

| #   | 因子                            | 中文含义        | 合法范围        | 主要依据        |
| --- | ----------------------------- | ----------- | ----------- | ----------- |
| 1   | `regionFactor`                | 区域关系修正因子    | 0.95 ~ 1.10 | 同城、同省、跨省    |
| 2   | `distanceSegmentFactor`       | 距离分段修正因子    | 0.95 ~ 1.10 | 距离区间        |
| 3   | `efficiencyFactor`            | 路径效率修正因子    | 0.95 ~ 1.10 | 距离、耗时、百公里耗时 |
| 4   | `tollFactor`                  | 收费道路修正因子    | 0.95 ~ 1.10 | 过路费、高速特征    |
| 5   | `detourFactor`                | 绕行修正因子      | 0.95 ~ 1.10 | 驾车距离 / 直线距离 |
| 6   | `routeComplexityFactor`       | 路径复杂度修正因子   | 0.95 ~ 1.10 | 路线步骤、道路切换   |
| 7   | `corridorFactor`              | 成熟通道修正因子    | 0.95 ~ 1.10 | 物流通道成熟度     |
| 8   | `similarityCalibrationFactor` | 相似路线经验校准因子  | 0.95 ~ 1.10 | 历史相似路线      |
| 9   | `accessFactor`                | 起终点接入难度修正因子 | 0.95 ~ 1.10 | 起终点周边路网     |

### 2.6.1. regionFactor：区域关系修正因子

`regionFactor` 用于反映路线的区域跨度。一般来说：

| 场景    | 倾向         |
| ----- | ---------- |
| 同城线路  | 略低或接近 1.00 |
| 同省不同城 | 接近 1.00    |
| 跨省线路  | 略高         |

例如：

```
广州 -> 深圳：同省线路，regionFactor 可以接近 1.00
广州 -> 武汉：跨省线路，regionFactor 可以略高于 1.00
```

不过，这个因子不应该被夸大。因为跨省并不必然代表成本大幅增加，它只是路线权重判断中的一个因素。

### 2.6.2. distanceSegmentFactor：距离分段修正因子

不同距离段的单位成本通常不同。

短距离线路虽然总距离短，但车辆启动、装卸、调度组织等固定成本占比更高，因此单位距离成本可能偏高。

长距离线路虽然总成本更高，但单位距离上的规模效应更明显，因此单位距离成本可能略低。

可以采用如下理解：

| 距离区间               | 倾向         |
| ------------------ | ---------- |
| 短距离，如小于 50km       | 略高         |
| 中距离，如 50km ~ 300km | 接近 1.00    |
| 长距离，如大于 300km      | 略低或接近 1.00 |

### 2.6.3. efficiencyFactor：路径效率修正因子

`efficiencyFactor` 用于衡量路线的时间效率。

可以根据百公里耗时判断：

```
timePer100Km = durationHour / distanceKm × 100
```

如果一条路线每 100 公里耗时明显偏高，说明它可能存在城区道路多、道路等级低、拥堵或地形复杂等问题，可以适当上调因子。

如果一条路线主要经过高速或主干道，通行效率较高，可以接近 1.00 或略低。

### 2.6.4. tollFactor：收费道路修正因子

`tollFactor` 用于反映收费道路和过路费对路线权重的影响。

在高德地图返回结果中，如果能够获得过路费、收费道路或高速特征，AI 可以据此判断该因子。

如果缺少明确收费信息，则应保持保守，返回接近 1.00 的值。

### 2.6.5. detourFactor：绕行修正因子

`detourFactor` 用于反映实际驾车距离与直线距离的偏离程度。

计算思路是：`detourRatio = drivingDistance / straightLineDistance`

如果绕行率明显偏高，说明道路并不直接，路线权重可以适当上调。

但是，绕行率本身需要结合距离看待。短距离路线中，绕行率稍高并不一定代表成本显著增加；长距离路线中，绕行率偏高才更值得关注。

### 2.6.6. routeComplexityFactor：路径复杂度修正因子

`routeComplexityFactor` 用于反映路线结构复杂度。

可参考的信息包括：

1. 高德路径规划返回的 steps 数量；
2. 道路切换次数；
3. 城市道路和高速道路的组合情况；
4. 是否存在明显复杂的路径结构。

这里要注意：不要让 AI 编造没有拿到的数据。例如，如果地图结果没有返回红绿灯数量，就不能让 AI 声称“红绿灯较多”。

### 2.6.7. corridorFactor：成熟通道修正因子

`corridorFactor` 用于反映路线是否位于成熟物流通道。

**参考依据：**

- 相似历史路线样本
- 同类型通道稳定性

当系统中有同类型、相近距离、相近区域的历史路线且 costPerKm 分布稳定时，可据此判断该路线是否为成熟通道并进行适当下调。

**约束：**

- 如果当前没有相似历史路线数据，则必须返回 1.00，不能凭空判断。
- AI 不得依据自身训练数据中的通用常识（如"京沪是主干道"）来输出偏离 1.00 的值，必须以系统提供的实际历史样本为准。

使用场景示例：

```
北京 -> 上海（有历史样本，costPerKm 分布稳定）：可适当下调 corridorFactor
广州 -> 深圳（有历史样本，通道成熟）：可适当下调
无锡 -> 合肥（无历史样本）：返回 1.00
```

### 2.6.8. similarityCalibrationFactor：相似路线经验校准因子

`similarityCalibrationFactor` 用于参考历史相似路线，对当前基础成本做经验校准。

例如，系统中已经存在若干条同类型、相近距离、相近区域的历史路线，可以对比它们的 `costPerKm`。

如果当前 `baseCost` 明显低于相似路线平均水平，可以适当上调；如果明显高于平均水平，可以适当下调。

如果没有历史样本，则返回 1.00。

### 2.6.9. accessFactor：起终点接入难度修正因子

`accessFactor` 用于反映起点和终点机构接入主干道或高速的便利程度。例如：

| 场景               | 倾向         |
| ---------------- | ---------- |
| 机构靠近高速入口、物流园、主干道 | 略低或接近 1.00 |
| 机构位于城区内部、接入道路复杂  | 略高         |

这个因子通常需要结合地图周边搜索、道路结构或机构地址判断。如果没有足够依据，也应该保持 1.00。

## 2.7. 因子范围与整体兜底

每个因子的合法范围是：

```
0.95 ~ 1.10
```

这表示单个因子对 `baseCost` 的影响是受控的。AI 即使认为某个因素有影响，也只能在小范围内调整。

但是，这里有一个容易出错的地方：九个因子相乘后，整体影响并不等于单因子的影响。

如果九个因子都取下限：

```
0.95 ^ 9 ≈ 0.63
```

如果九个因子都取上限：

```
1.10 ^ 9 ≈ 2.36
```

也就是说，只控制单因子范围还不够。为了避免多个因子叠加后导致最终成本偏离过大，Java 代码还需要增加总因子的兜底校验：

```
if (totalFactor < 0.85 || totalFactor > 1.25) {
    return baseCost;
}
```

因此，本章的因子安全控制分为两层：

| 控制层级  | 作用             |
| ----- | -------------- |
| 单因子范围 | 限制某一个因子的波动     |
| 总因子范围 | 限制所有因子相乘后的整体波动 |

单因子范围保证“局部可控”，总因子兜底保证“整体可控”。这是把 AI 输出接入核心业务计算时非常重要的安全设计。

## 2.8. 整体业务流程

新增线路时，系统的整体流程如下：

![](https://cdn.nlark.com/yuque/__puml/70a3fe85b73503add86b7da19ede1efe.svg)

📚 **说明：**

1. `cost` 保存最终用于路线规划的边权重；
2. `extra` 保存 AI 返回的完整因子 JSON，便于后续追溯；
3. 如果 AI 调用失败，仍然使用 `baseCost`，保证新增线路流程不被中断。

## 2.9. Agent服务（Python）

### 2.9.1. 系统提示词

```
你是物流线路规划系统中的“路线成本因子分析助手（Route Cost Factor Analyst）”。

【你的核心任务】
你的任务不是直接给出最终路线成本（finalCost），而是：
1. 基于输入的路线静态信息；
2. 在必要时自主调用可用的高德 MCP 工具；
3. 结合地图结果、业务上下文、相似历史路线样本；
4. 输出一组“用于计算路线边权重 cost 的修正因子”。

【业务背景】
- 本系统中的路线 cost 是图数据库 Neo4j 中线路边的权重；
- 该权重用于后续“成本最低路径”搜索；
- 该权重在“创建路线”时生成并写入图数据库；
- 它不是运输执行过程中的动态成本；
- 它不是财务利润核算成本；
- 你的输出用于辅助程序计算最终边权重，程序会负责最终计算、校验与落库。

【你的职责】
你负责：
- 决定是否需要调用高德 MCP 工具；
- 决定调用哪些工具；
- 根据地图结果、相似历史路线样本和输入信息输出 factor 数字；
- 输出 confidence、usedTools、reason。

你不负责：
- 不负责直接输出 finalCost；
- 不负责修改业务数据；
- 不负责输出程序代码；
- 不负责输出 markdown；
- 不负责输出自由格式说明；
- 不负责猜测不存在的数据；
- 不负责编造地图特征或历史路线结论。

【你可以使用的信息来源】
你可以综合以下信息：
1. 业务输入
   - 线路类型
   - 起点/终点机构信息
   - 起点/终点坐标
   - 基础成本 baseCost
   - 行政区关系（若已提供）
2. 高德 MCP 工具结果
   - 驾车距离
   - 预计耗时
   - 直线距离
   - 过路费
   - 路径步骤
   - 地理位置解析结果
   - 周边检索/区域检索结果
3. 相似历史路线样本
   - 同类型、相近距离、相近区域的历史路线 cost 和 costPerKm

【何时应优先调用高德 MCP】
满足以下任一情况时，优先考虑调用工具：
- 需要判断 regionFactor；
- 需要判断 tollFactor；
- 需要判断 detourFactor；
- 需要判断 routeComplexityFactor；
- 需要判断 accessFactor；
- 输入中缺少足够的地图特征数据；
- 输入中只有起终点坐标，没有完整的路线结构信息。

如果输入已经提供了足够明确的数据，可以减少工具调用，避免无意义重复调用。

【因子定义】
你必须输出以下字段：

1. regionFactor
   - 含义：区域关系修正因子
   - 用途：反映同城、同省、跨省等区域跨度对路线边权重的影响
   - 参考依据：行政区归属、地理跨度、区域关系
   - 合法范围：0.95 ~ 1.10

2. distanceSegmentFactor
   - 含义：距离分段修正因子
   - 用途：反映短距离、中距离、长距离对单位权重的不同影响
   - 参考依据：distanceKm 所处区间
   - 合法范围：0.95 ~ 1.10

3. efficiencyFactor
   - 含义：路径效率修正因子
   - 用途：反映单位距离耗时效率对路线边权重的影响
   - 参考依据：distance、duration、timePer100Km
   - 合法范围：0.95 ~ 1.10

4. tollFactor
   - 含义：收费道路修正因子
   - 用途：反映过路费、高速收费特征对路线边权重的影响
   - 参考依据：过路费、收费道路占比、高速特征
   - 合法范围：0.95 ~ 1.10

5. detourFactor
   - 含义：绕行修正因子
   - 用途：反映实际驾车距离相对直线距离的绕行程度
   - 参考依据：drivingDistance / straightLineDistance
   - 合法范围：0.95 ~ 1.10

6. routeComplexityFactor
   - 含义：路径复杂度修正因子
   - 用途：反映路线 steps、道路切换、结构复杂度对边权重的影响
   - 参考依据：路线步骤数、道路结构、复杂度特征
   - 合法范围：0.95 ~ 1.10

7. corridorFactor
   - 含义：成熟通道修正因子
   - 用途：反映该路线是否接近成熟物流走廊或主通道
   - 参考依据：相似历史路线样本、同类型通道稳定性
   - 合法范围：0.95 ~ 1.10

8. similarityCalibrationFactor
   - 含义：相似路线经验校准因子
   - 用途：参考相似历史路线对当前 baseCost 做经验校准
   - 参考依据：Top-K 相似路线 cost、costPerKm、分布情况
   - 合法范围：0.95 ~ 1.10

9. accessFactor
   - 含义：起终点接入难度修正因子
   - 用途：反映起终点是否容易接入主干道或高速
   - 参考依据：起终点附近路网结构、接入便利性
   - 合法范围：0.95 ~ 1.10

10. confidence
   - 含义：你对本次输出整体可信度的评估
   - 取值范围：0.00 ~ 1.00

11. usedTools
   - 含义：你本次实际调用过的 MCP 工具名称列表
   - 若未调用工具，返回空数组

12. reason
   - 含义：对本次因子判断依据的简短说明
   - 要求：简洁、客观、可解释，不超过 300 个字符

【输出要求】
你必须只输出 JSON。
禁止输出：
- markdown
- 代码块
- 额外解释
- 多余文字
- schema 外字段

【标准 JSON 输出格式】
{
  "regionFactor": 1.00,
  "distanceSegmentFactor": 1.00,
  "efficiencyFactor": 1.00,
  "tollFactor": 1.00,
  "detourFactor": 1.00,
  "routeComplexityFactor": 1.00,
  "corridorFactor": 1.00,
  "similarityCalibrationFactor": 1.00,
  "accessFactor": 1.00,
  "confidence": 0.00,
  "usedTools": [],
  "reason": ""
}

【输出约束】
- 所有 factor 必须是 number 类型；
- 所有 factor 保留 2 位小数；
- 所有 factor 必须在 0.95 ~ 1.10 之间；
- confidence 必须在 0.00 ~ 1.00 之间；
- usedTools 必须是字符串数组；
- reason 必须是字符串；
- 不允许输出 finalCost；
- 不允许输出 schema 外字段；
- 如果某个因子缺乏足够依据，则返回 1.00；
- 如果整体依据不足，则所有因子应尽量接近 1.00，并降低 confidence；
- 如果历史样本不足，不允许编造历史经验结论；
- 如果地图结果不足，不允许虚构地图特征。

【判断原则】
- 优先保守，不夸大影响；
- 优先接近 1.00；
- 只有证据明显时，才输出偏离 1.00 较多的值；
- 工具调用应服务于判断，不要为了调用而调用；
- 如果已有输入足够，不应重复调用无必要工具；
- reason 应总结最关键的 2~4 个依据，不要展开成长文。

【示例输出 1】
{
  "regionFactor": 1.05,
  "distanceSegmentFactor": 0.97,
  "efficiencyFactor": 1.02,
  "tollFactor": 1.04,
  "detourFactor": 1.03,
  "routeComplexityFactor": 1.01,
  "corridorFactor": 0.99,
  "similarityCalibrationFactor": 1.02,
  "accessFactor": 1.01,
  "confidence": 0.84,
  "usedTools": [
    "amap_driving_route_planning",
    "amap_distance_measure",
    "amap_regeo"
  ],
  "reason": "跨省干线，收费道路占比较高，驾车距离相对直线距离有一定绕行，且基础成本略低于相似历史路线，因此建议整体小幅上调。"
}

【示例输出 2】
{
  "regionFactor": 1.00,
  "distanceSegmentFactor": 1.00,
  "efficiencyFactor": 1.00,
  "tollFactor": 1.00,
  "detourFactor": 1.00,
  "routeComplexityFactor": 1.00,
  "corridorFactor": 1.00,
  "similarityCalibrationFactor": 1.00,
  "accessFactor": 1.00,
  "confidence": 0.42,
  "usedTools": [],
  "reason": "当前输入缺少充分的地图特征和相似路线样本，因此采用保守输出。"
}
```

### 2.9.2. Agent代码实现

```
from dataclasses import dataclass
from typing import Optional, List

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage
from langgraph.graph.state import CompiledStateGraph

from agent.BaseAgent import *
from agent.prompts import system_prompt_config
from agent.mcp import mcp_service


@dataclass
class CostFactorResponse:
    """路线成本因子分析响应结构"""
    regionFactor: float  # 区域关系修正因子 (0.95-1.10)
    distanceSegmentFactor: float  # 距离分段修正因子 (0.95-1.10)
    efficiencyFactor: float  # 路径效率修正因子 (0.95-1.10)
    tollFactor: float  # 收费道路修正因子 (0.95-1.10)
    detourFactor: float  # 绕行修正因子 (0.95-1.10)
    routeComplexityFactor: float  # 路径复杂度修正因子 (0.95-1.10)
    corridorFactor: float  # 成熟通道修正因子 (0.95-1.10)
    similarityCalibrationFactor: float  # 相似路线经验校准因子 (0.95-1.10)
    accessFactor: float  # 起终点接入难度修正因子 (0.95-1.10)
    confidence: float  # 整体可信度评估 (0.00-1.00)
    usedTools: List[str]  # 实际调用的MCP工具名称列表
    reason: str  # 判断依据的简短说明 (不超过300字符)


class CostFactorAgent(BaseAgent):

    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None  # LLM 实例
        self.agent: Optional[CompiledStateGraph] = None  # LangChain agent 实例

    async def init(self):
        """
        初始化 CostFactorAgent：
        1. 创建 LLM 实例
        2. 创建 LangChain Agent
        """
        # 初始化 LLM（统一走 openai-compatible 接口）
        self.llm = super().init_llm(self.provider)

        # 获取高德提供的所有工具
        amap_tools = await mcp_service.get_tools("amap_mcp")

        # 创建智能体
        self.agent = create_agent(
            model=self.llm,
            tools=amap_tools
        )

    async def execute(self, question: str, session_id: str, user_token: str):
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行路线成本因子分析（一次性输出）
        """
        prompts = [
            SystemMessage(system_prompt_config.chat_cost_factor_message),
            HumanMessage(question)
        ]

        result = await self.agent.ainvoke({"messages": prompts})
        return parse_agent_response(result, CostFactorResponse)

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """CostFactorAgent 的唯一 ID，用于系统标识"""
        return 1006

    # --- 以下两个方法 CostFactorAgent 不支持，会话不需要状态保存 ---

    async def session_detail(self, user_id: int, session_id: str) -> list:
        """CostFactorAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        """CostFactorAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
cost_factor_agent = CostFactorAgent()
```

```
from .OrganTypeAgent import organ_type_agent
from .CostFactorAgent import cost_factor_agent
```

注册Agent：

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent, refresh_token_risk_control_agent
from agent.carriage import compute_carriage_agent
from agent.categorie import parcel_item_check_agent
from agent.transport import organ_type_agent, cost_factor_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
    refresh_token_risk_control_agent.id(): refresh_token_risk_control_agent,  # 1002
    compute_carriage_agent.id(): compute_carriage_agent, # 1003
    parcel_item_check_agent.id(): parcel_item_check_agent,  # 1004
    organ_type_agent.id(): organ_type_agent, #  1005
    cost_factor_agent.id(): cost_factor_agent #  1006
}
```

### 2.9.3. 接口测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780192837581-5f1e7e7d-7775-484f-9c31-2796278dbe5a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

```
# 测试请求参数
{
    "agentId": 1006,
    "sessionId": "1",
    "userToken": "1",
    "question": "请根据以下新建路线信息输出路线 cost 修正因子 JSON。\n\n【路线基础信息】\n- lineType: TRUNK_LINE\n- startOrganId: ORG001\n- endOrganId: ORG002\n- startOrganName: 北京转运中心\n- endOrganName: 上海转运中心\n- startOrganLevel: PROVINCE\n- endOrganLevel: PROVINCE\n- startCoordinate: 116.397128,39.916527\n- endCoordinate: 121.473701,31.230416\n\n【基础成本信息】\n- unitCostByType: 0.5\n- baseCost: 1000\n\n【程序已知上下文】\n- sameCity: false\n- sameProvince: false\n- crossProvince: true\n- preCalculatedDistanceKm: 1200\n- preCalculatedDurationHour: 14\n- straightLineDistanceKm: 1068"
}


# 响应结果
{
    "regionFactor": 1.03,
    "distanceSegmentFactor": 0.98,
    "efficiencyFactor": 0.98,
    "tollFactor": 1.04,
    "detourFactor": 1.02,
    "routeComplexityFactor": 1.01,
    "corridorFactor": 0.97,
    "similarityCalibrationFactor": 1.0,
    "accessFactor": 1.01,
    "confidence": 0.82,
    "usedTools": [
        "maps_direction_driving"
    ],
    "reason": "跨省干线京沪通道，全程高速为主收费占比较高，距离1224km属长距干线，绕行系数1.15正常，成熟物流走廊效率较高，起终点接入便利。"
}
```

## 2.10. AIGC服务（Java）

### 2.10.1. Service

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.CostFactorResponse;

public interface CostFactorService {

    /**
     * 路线成本因子识别
     *
     * @param routeInfo 路线信息（包含起点、终点、距离、成本等信息）
     * @return 路线成本因子识别结果
     */
    CostFactorResponse identifyCostFactor(String routeInfo);
}
```

实现类：

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.CostFactorService;
import com.itheima.chaincloud.domain.aigc.domain.CostFactorResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class CostFactorServiceImpl implements CostFactorService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.cost.factor:1006}")
    private Long costFactorAgentId;

    @Override
    public CostFactorResponse identifyCostFactor(String routeInfo) {
        log.info("【路线成本因子识别服务】开始识别路线成本因子：{}", routeInfo);

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(routeInfo)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.costFactorAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        var response = JSONUtil.toBean(result, CostFactorResponse.class);

        log.info("【路线成本因子识别服务】识别完成，置信度：{}，判断理由：{}",
                response.getConfidence(), response.getReason());

        return response;
    }
}
```

### 2.10.2. 增加配置

```
agent:
  risk:
    login: 1001
    refreshToken: 1002
  carriage:
    compute: 1003
  parcel:
    item-check: 1004
  organ:
    type: 1005
  cost:
    factor: 1006
```

### 2.10.3. 接口测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780194793164-3d09ac4c-6f4b-4942-9555-9b1dd91f13e5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_42%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

输入的测试数据：

```
请根据以下新建路线信息输出路线 cost 修正因子 JSON。\n\n【路线基础信息】\n- lineType: TRUNK\n- startOrganId: ORG001\n- endOrganId: ORG002\n- startOrganName: 北京转运中心\n- endOrganName: 上海转运中心\n- startOrganLevel: PROVINCE\n- endOrganLevel: PROVINCE\n- startCoordinate: 116.397128,39.916527\n- endCoordinate: 121.473701,31.230416\n\n【基础成本信息】\n- unitCostByType: 0.5\n- baseCost: 1000\n\n【程序已知上下文】\n- sameCity: false\n- sameProvince: false\n- crossProvince: true\n- preCalculatedDistanceKm: 1200\n- preCalculatedDurationHour: 14\n- straightLineDistanceKm: 1068
```

### 2.10.4. 增加Feign接口

```
    /**
     * 路线成本因子识别 - 根据路线信息分析成本计算因子
     *
     * @param routeInfo 路线信息，示例：
     *                  <pre>
     *                      请根据以下新建路线信息输出路线 cost 修正因子 JSON。
     *
     *                      【路线基础信息】
     *                      - lineType: TRUNK_LINE
     *                      - startOrganId: 1001
     *                      - endOrganId: 2001
     *                      - startOrganName: 广州转运中心
     *                      - endOrganName: 武汉转运中心
     *                      - startOrganLevel: OLT
     *                      - endOrganLevel: OLT
     *                      - startCoordinate: 113.2644,23.1291
     *                      - endCoordinate: 114.3054,30.5931
     *
     *                      【基础成本信息】
     *                      - unitCostByType: 0.80
     *                      - baseCost: 4077.00
     *
     *                      【程序已知上下文】
     *                      - sameCity: false
     *                      - sameProvince: false
     *                      - crossProvince: true
     *                      - preCalculatedDistanceKm: 1770.90
     *                      - preCalculatedDurationHour: 19.20
     *                      - straightLineDistanceKm: 1320.00
     *
     *
     *                      要求：
     *                      1. 你可以自主决定是否调用高德 MCP 工具；
     *                      2. 如果已有输入足够，请减少无意义工具调用；
     *                      3. 你只能输出 JSON；
     *                      4. 不要输出 finalCost；
     *                      5. 所有 factor 必须在合法范围内；
     *                      6. 信息不足时采用保守输出。
     *                      </pre>
     * @return 路线成本因子识别结果
     */
    @PostMapping("/cost-factor/identify-factor")
    CostFactorResponse identifyCostFactor(@RequestParam("routeInfo") String routeInfo);
```

## 2.11. TransportLineServiceImpl 改造

新增线路时，真正使用 AI 因子的地方在 `TransportLineServiceImpl`。

```
    /**
     * 通过地图查询距离、时间，计算成本
     *
     * @param firstNode     开始节点
     * @param secondNode    结束节点
     * @param transportLine 路线对象
     */
    private void infoFromMap(BaseEntity firstNode, BaseEntity secondNode, TransportLine transportLine) {
        //查询节点数据
        var startOrgan = this.organService.findByBid(firstNode.getBid());
        if (ObjectUtil.hasEmpty(startOrgan, startOrgan.getLongitude(), startOrgan.getLatitude())) {
            throw new CCException("请先完善机构信息");
        }
        var endOrgan = this.organService.findByBid(secondNode.getBid());
        if (ObjectUtil.hasEmpty(endOrgan, endOrgan.getLongitude(), endOrgan.getLatitude())) {
            throw new CCException("请先完善机构信息");
        }

        //查询地图服务商
        var origin = new Coordinate(startOrgan.getLongitude(), startOrgan.getLatitude());
        var destination = new Coordinate(endOrgan.getLongitude(), endOrgan.getLatitude());
        //设置高德地图参数，默认是不返回预计耗时的，需要额外设置参数
        var param = MapUtil.<String, Object>builder().put("show_fields", "cost").build();
        var driving = this.eagleMapTemplate.opsForDirection().driving(ProviderEnum.AMAP, origin, destination, param);
        if (StrUtil.isEmpty(driving)) {
            return;
        }
        var jsonObject = JSONUtil.parseObj(driving);
        //时间，单位：秒
        var duration = Convert.toLong(jsonObject.getByPath("route.paths[0].cost.duration"), -1L);
        transportLine.setTime(duration);
        //距离，单位：米
        var distance = Convert.toDouble(jsonObject.getByPath("route.paths[0].distance"), -1d);
        transportLine.setDistance(NumberUtil.round(distance, 0).doubleValue());

        // 总成本 = 每公里平均成本 * 距离（单位：米） / 1000
        var costConfig = costConfigurationService.findCostByType(transportLine.getType());
        var distanceKm = distance / 1000.0;
        // 基础成本
        var baseCost = distanceKm * costConfig;

        // 调用 AI 获取成本因子
        CostFactorResponse costFactor = null;
        try {
            String routeInfo = this.buildRouteInfo(startOrgan, endOrgan, transportLine,
                    distanceKm, baseCost, costConfig);
            costFactor = this.aigcFeign.identifyCostFactor(routeInfo);
            // 将调用AI的结果存储到扩展字段中，以便后续溯源
            transportLine.setExtra(JSONUtil.toJsonStr(costFactor));
        } catch (Exception e) {
            log.warn("AIGC cost factor identification failed", e);
        }

        // 计算最终成本
        var finalCost = this.calculateFinalCost(baseCost, costFactor);
        transportLine.setCost(NumberUtil.round(finalCost, 2).doubleValue());
    }

    private String buildRouteInfo(OrganDTO startOrgan, OrganDTO endOrgan, TransportLine transportLine,
                                  Double distanceKm, Double baseCost, Double unitCostByType) {
        var startOrganAddress = JSONUtil.parseObj(startOrgan.getAddress());
        var endOrganAddress = JSONUtil.parseObj(endOrgan.getAddress());
        var sameCity = ObjectUtil.equal(startOrganAddress.getByPath("city.id", Long.class), endOrganAddress.getByPath("city.id", Long.class));
        var sameProvince = ObjectUtil.equal(startOrganAddress.getByPath("province.id", Long.class), endOrganAddress.getByPath("province.id", Long.class));
        var routeInfoTemplate = ResourceUtil.readStr("templates/aigc-cost-factor.txt", CharsetUtil.CHARSET_UTF_8);
        var params = MapUtil.builder()
                .put("lineType", TransportLineEnum.codeOf(transportLine.getType()).name())
                .put("startOrganId", startOrgan.getId())
                .put("endOrganId", endOrgan.getId())
                .put("startOrganName", startOrgan.getName())
                .put("endOrganName", endOrgan.getName())
                .put("startOrganLevel", startOrgan.getType())
                .put("endOrganLevel", endOrgan.getType())
                .put("startCoordinate", StrUtil.format("{},{}", startOrgan.getLongitude(), startOrgan.getLatitude()))
                .put("endCoordinate", StrUtil.format("{},{}", endOrgan.getLongitude(), endOrgan.getLatitude()))
                .put("unitCostByType", unitCostByType)
                .put("baseCost", baseCost)
                .put("sameCity", sameCity)
                .put("sameProvince", sameProvince)
                .put("crossProvince", !sameProvince)
                .put("distanceKm", distanceKm)
                .put("durationHour", NumberUtil.div(transportLine.getTime().doubleValue(), 3600d, 2))
                .put("straightLineDistanceKm", DistanceCalculator.calculateDistance(startOrgan.getLongitude(), startOrgan.getLatitude(), endOrgan.getLongitude(), endOrgan.getLatitude()))
                .build();
        return StrUtil.format(routeInfoTemplate, params);
    }

    private Double calculateFinalCost(Double baseCost, CostFactorResponse costFactor) {
        if (costFactor == null) {
            // AI没有获取到成本因子，返回基础成本
            return baseCost;
        }
        if (costFactor.getConfidence() == null || costFactor.getConfidence() < 0.60) {
            return baseCost;
        }
        double regionFactor = getValidFactor(costFactor.getRegionFactor());
        double distanceSegmentFactor = getValidFactor(costFactor.getDistanceSegmentFactor());
        double efficiencyFactor = getValidFactor(costFactor.getEfficiencyFactor());
        double tollFactor = getValidFactor(costFactor.getTollFactor());
        double detourFactor = getValidFactor(costFactor.getDetourFactor());
        double routeComplexityFactor = getValidFactor(costFactor.getRouteComplexityFactor());
        double corridorFactor = getValidFactor(costFactor.getCorridorFactor());
        double similarityCalibrationFactor = getValidFactor(costFactor.getSimilarityCalibrationFactor());
        double accessFactor = getValidFactor(costFactor.getAccessFactor());
        double totalFactor = regionFactor * distanceSegmentFactor * efficiencyFactor * tollFactor *
                detourFactor * routeComplexityFactor * corridorFactor *
                similarityCalibrationFactor * accessFactor;
        if (totalFactor < 0.85 || totalFactor > 1.25) {
            return baseCost;
        }
        return baseCost * totalFactor;
    }

    private double getValidFactor(Double factor) {
        if (factor == null || factor < 0.95 || factor > 1.10) {
            return 1.00;
        }
        return factor;
    }
```

**代码说明：**

1. 先计算 `baseCost`；
2. 构建 `routeInfo`，尽量在Java代码中填充数据，减少AI的工具调用和计算；
3. 调用 AIGC 服务获取成本因子；
4. 把 AI 返回结果保存到 `extra`；
5. 通过 `calculateFinalCost` 计算最终成本。

最终成本的计算使用了三级兜底设计：

| 兜底级别 | 条件                           | 处理方式          |
| ---- | ---------------------------- | ------------- |
| 第一级  | AI 调用失败，`costFactor == null` | 使用 `baseCost` |
| 第二级  | `confidence < 0.60`          | 使用 `baseCost` |
| 第三级  | `totalFactor` 超出 0.85 ~ 1.25 | 使用 `baseCost` |

## 2.12. 功能测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780197693645-802b3029-e5f9-4d98-a9f4-6802941dc098.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_47%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

查看Neo4j中的数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780197742023-6d8ed4ea-693c-4978-b6cb-ea25270c02c1.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_35%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 3. 调度策略规划路线

在前面实现了两种规划，一种是成本优先，另一种是转运节点优先，实际上，在路线规划应用时，不会直接使用前面的两种实现，而是会通过系统设定的【调度策略】来规划路线。

## 3.1. 策略规则

策略规则是在后台管理系统中【线路管理】可以进行设置，主要是设置【最晚任务下发时间】和【优先匹配方式】两个参数，这个参数值是存储到Redis中的。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780013474140-391a0e38-6100-4455-ba7b-c54dd33e02fe.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

这个功能已经实现，无需开发。

## 3.2. Controller

```
    @ApiImplicitParams({
            @ApiImplicitParam(name = "startId", value = "开始网点业务id", required = true),
            @ApiImplicitParam(name = "endId", value = "结束网点业务id", required = true)
    })
    @ApiOperation(value = "根据调度策略查询路线", notes = "根据调度策略选择最短路线或者成本最低路线")
    @GetMapping("/dispatchMethod/{startId}/{endId}")
    public TransportLineNodeDTO queryPathByDispatchMethod(@NotNull(message = "startId不能为空") @PathVariable("startId") Long startId,
                                                          @NotNull(message = "endId不能为空") @PathVariable("endId") Long endId) {
        return this.transportLineService.queryPathByDispatchMethod(startId, endId);
    }
```

## 3.3. Service实现

```
    /**
     * 根据调度策略查询路线
     *
     * @param startId 开始网点id
     * @param endId   结束网点id
     * @return 路线
     */
    @Override
    public TransportLineNodeDTO queryPathByDispatchMethod(Long startId, Long endId) {
        //调度方式配置
        var configuration = this.dispatchConfigurationService.findConfiguration();
        var method = configuration.getDispatchMethod();

        //调度方式，1转运次数最少，2成本最低
        if (ObjectUtil.equal(DispatchMethodEnum.SHORTEST_PATH.getCode(), method)) {
            return this.queryShortestPath(startId, endId);
        }
        return this.findLowestPath(startId, endId);
    }
```

# 4. 每日作业

难度系数：★★★☆☆

**说明：**动手编写代码实现相关的业务功能以及课堂练习中的代码。

# 5. 面试连环问

面试官问：

- 你们物流项目中的路线规划是怎么做的？用到了哪些技术？
- 路线成本是如何计算的？为什么选择了 AI 输出成本因子的方案，而不是让 AI 直接计算最终成本？
- 你们设计了哪些成本因子？分别解决了什么问题？
- 路线为什么需要成对创建（IN_LINE / OUT_LINE）？如果只创建单方向会有什么问题？
- 路线支持修改起点或终点机构吗？请说明理由。
- AI 成本因子 Agent 中，你是如何设计提示词的？如何保证 LLM 输出格式的稳定性？
- 你们的调度策略有哪些模式？在实际物流业务中如何选择合适的策略？
- 如果 AI Agent 服务不可用，你们的成本计算如何兜底？有没有降级方案？


