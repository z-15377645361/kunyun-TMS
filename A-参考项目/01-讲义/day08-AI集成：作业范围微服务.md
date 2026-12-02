# 课程安排

- MongoDB快速入门
- Spring Data MongoDB入门
- 分析作业范围功能需求
- 实现机构与快递员的作业范围
- AI智能推荐最优网点

# 学习目标

今天课程将带领学生进入作业范围微服务的新模块，从技术储备（MongoDB + Spring Data MongoDB）入手，逐步深入到作业范围的业务功能实现，并引入 AI 智能体（LangGraph）实现基于地址的网点智能推荐。课程覆盖了新数据库技术的快速入门、业务功能的全流程开发，以及 AI 工作流引擎在生产环境中的落地实践。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解快递员取件/派件业务中作业范围的核心作用
- 认识 MongoDB 在存储地理空间数据方面相比 MySQL 的核心优势
- 理解 GeoJSON 数据格式（Point、Polygon）在作业范围建模中的应用
- 理解"LLM + LangGraph 工作流"相比传统规则引擎的适用场景与优势

**【工程能力】**

- 掌握 MongoDB 的 Docker 部署、Shell 基本操作与 CRUD 开发
- 掌握 Spring Data MongoDB 的 Repository 继承、实体映射与地理位置查询
- 能够基于 2dsphere 索引实现高效的地理位置范围匹配
- 掌握作业范围管理功能的完整开发流程（Controller → Service → Repository → 测试）

**【AI 开发】**

- 理解 LangGraph 有向图工作流的编排思想与 5 步节点设计
- 掌握 LLM + Tool 模式在地址分析、网点评分、报告生成等环节的落地方法
- 理解"确定性计算+LLM推理"的分工原则：位置查询与评分用确定逻辑，地址分析与推荐理由由 LLM 完成
- 掌握 Java 端集成 AI Agent 的标准流程（Feign → AIGC Service → Controller 暴露接口）

**【实战延伸】**

- 能够独立阅读下单时确定网点/快递员的业务流程源码
- 能够从接口响应速度角度思考 AI 推荐流程的性能优化方案
- 能够回答 MongoDB、GeoJSON、AI 网点推荐相关的面试问题

# 1. 背景说明

在用户端下单后，快递员需要上门取件，问题来了，哪个快递员上门呢？

这时候，就需要通过用户的寄件地址找到对应服务范围的快递员，为快递员分配取件任务，快递员上门取件，同样，派件是类似的道理。

所以，就需要设定每个快递员或机构的作业范围，而范围是一组经纬度数据，如果存储到MySQL中，并不能很好通过范围查询，在这里我们给出的技术解决方案是，通过MongoDB存储作业范围数据，MongoDB对于地理空间索引有很好的支持。因此，我们需要对MongoDB做入门的学习。

# 2. MongoDB快速入门

作业范围是一组经纬度围成的多边形，MySQL 不擅长「点是否在多边形内」这类空间查询，所以用 **MongoDB + `2dsphere`**。  
本节先把 Shell 操作跑通；完整命令手册见：`资料/MongoDb操作示例.md`（环境：`mongo:4.4` / 实测 `v4.4.11`）。

## 2.1. MongoDB简介

![](https://cdn.nlark.com/yuque/0/2022/svg/27683667/1663075345721-5773cbfa-8294-4c79-a869-7efb121c6b92.svg)

- 基于分布式文件存储的文档数据库（C++），数据格式为 **BSON**（类似 JSON）
- 介于关系型与非关系型之间：灵活文档 + 强大查询 / 索引
- 普通查询没有 SQL 式 JOIN；多表可用聚合 `$lookup`（入门先不展开）

官网：https://www.mongodb.com

## 2.2. 部署安装

推荐 Docker 部署。**101 虚拟机已装好，一般不用再装。**

**语法：**

```bash
docker run -d \
  --name cc-mongodb \
  -p 27017:27017 \
  --restart=always \
  -v mongodb:/data/db \
  -e MONGO_INITDB_ROOT_USERNAME=cc \
  -e MONGO_INITDB_ROOT_PASSWORD=123321 \
  mongo:4.4
```

**特点：**

- 镜像标签 `mongo:4.4`，课程环境实测常见为 `4.4.11`
- 容器内仍是 legacy **`mongo`** 客户端（不是 `mongosh`）

**示例：**

```bash
docker exec -it cc-mongodb /bin/bash
mongo -u "cc" -p "123321" --authenticationDatabase "admin"
show dbs
```

## 2.3. 基本概念

| SQL | MongoDB | 说明 |
| --- | --- | --- |
| database | database | 数据库 |
| table | collection | 集合 |
| row | document | 文档 |
| column | field | 字段 |
| index | index | 索引 |
| primary key | `_id` | 默认自动生成 `ObjectId` |

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663122725512-37729247-c1a4-4a3f-a5df-e48a6c7b4993.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.4. 基本操作

操作体例统一为：**语法 → 特点 → 示例**。  
讲义常见旧写法在 4.4 仍可跑；新代码优先右侧：

| 讲义写法 | 4.4 推荐 |
| --- | --- |
| `insert` / `save` | `insertOne` / `insertMany`（`save` 已废弃） |
| `update` | `updateOne` / `updateMany` |
| `remove` | `deleteOne` / `deleteMany` |
| `find().count()` | `countDocuments()` |

### 2.4.1. 库 / 集合

**语法：**

```text
show dbs
use <库名>
show collections
db.<集合>.drop()
db.dropDatabase()
```

**特点：**

- `use` 只切换；**有写入后**才真正出现在 `show dbs`
- `show tables` 与 `show collections` 同义

**示例：**

```javascript
show dbs
use testdb
db.user.insert({id:1, name:'zhangsan'})
show collections
db.user.drop()
db.dropDatabase()
```

### 2.4.2. 新增

**语法：**

```javascript
db.<集合>.insert(<document>)              // 讲义
db.<集合>.insertOne(<document>)           // 推荐
db.<集合>.insertMany([ <document>, ... ]) // 推荐
```

**特点：**

- 文档为 BSON；默认生成 `_id`（`ObjectId`）
- **不要再用 `save()`**

**示例：**

```javascript
db.user.insert({id:1, username:'zhangsan', age:20})
db.user.insertOne({id:2, username:'lisi', age:25})
db.user.find()
```

### 2.4.3. 更新

**语法：**

```javascript
// 第三参必须是对象 {}（不是数组 []）
db.<集合>.update(<query>, <update>, { upsert:<boolean>, multi:<boolean> })
db.<集合>.updateOne(<query>, { $set: { <字段>: <值> } }, { upsert:<boolean> })
db.<集合>.updateMany(<query>, { $set: { <字段>: <值> } })
```

**特点：**

- 改字段用 `$set`；直接 `{age:25}` 会整文档替换，其它字段丢失
- `upsert:true`：无匹配则插入；`multi:true`：更新多条

**示例：**

```javascript
db.user.update({id:1}, {$set:{age:22}})
db.user.update({id:1}, {age:25})                 // 危险：其它字段会丢
db.user.update({id:3}, {$set:{sex:1}}, true)     // upsert
db.user.updateOne({id:1}, {$set:{age:22}})
```

### 2.4.4. 删除

**语法：**

```javascript
db.<集合>.remove(<query>, { justOne:<boolean> })
db.<集合>.deleteOne(<query>)
db.<集合>.deleteMany(<query>)
```

**特点：**

- `justOne:true` 只删 1 条；`remove({})` / `deleteMany({})` 清空集合
- 新代码优先 `deleteOne` / `deleteMany`

**示例：**

```javascript
db.user.remove({age:25})
db.user.remove({age:22}, true)
db.user.deleteOne({id:1})
db.user.deleteMany({})
```

### 2.4.5. 查询

**语法：**

```javascript
db.<集合>.find([query], [fields])
db.<集合>.find().pretty()
db.<集合>.find().skip(n).limit(m).sort({ <字段>: 1|-1 })
db.<集合>.countDocuments(<query>)
```

**特点：**

- 多条件并列 = AND；`$or` = OR
- 比较符：`$lt` / `$lte` / `$gt` / `$gte` / `$ne`

| 操作 | 格式 | 约等于 SQL |
| --- | --- | --- |
| 等于 | `{key:value}` | `=` |
| 小于 / 小于等于 | `{key:{$lt:v}}` / `{key:{$lte:v}}` | `<` / `<=` |
| 大于 / 大于等于 | `{key:{$gt:v}}` / `{key:{$gte:v}}` | `>` / `>=` |
| 不等于 | `{key:{$ne:v}}` | `!=` |

**示例：**

```javascript
db.user.insert({id:1, username:'zhangsan', age:20})
db.user.insert({id:2, username:'lisi', age:21})
db.user.insert({id:3, username:'wangwu', age:22})
db.user.insert({id:4, username:'zhaoliu', age:22})

db.user.find()
db.user.find({}, {id:1, username:1})
db.user.find({age:{$lte:21}, id:{$gte:2}})
db.user.find({$or:[{id:1},{id:2}]})
db.user.find().limit(2).skip(1)
db.user.find().sort({id:-1})
```

## 2.5. 索引

没有索引时，查询往往要扫全集合。课程重点：**单字段索引**、**`2dsphere` 地理索引**。

| 类型 | 说明 | 课程要求 |
| --- | --- | --- |
| 单字段 | `{字段:1\|-1}` | **必会** |
| 复合 / 多键 / 全文 / 哈希 | 了解即可 | 了解 |
| 地理空间 | `2dsphere`（球面）/ `2d`（平面） | **`2dsphere` 必会** |

### 2.5.1. 单字段索引

**语法：**

```javascript
db.<集合>.createIndex({ "<字段>": 1 })
db.<集合>.getIndexes()
db.<集合>.totalIndexSize()
db.<集合>.dropIndex("<索引名>")
db.<集合>.dropIndexes()
```

**特点：**

- `1` 升序，`-1` 降序
- `dropIndexes()` 保留 `_id` 索引

**示例：**

```javascript
db.user.createIndex({"username":1})
db.user.getIndexes()
db.user.dropIndex("username_1")
```

## 2.6. 地理空间查询（Geo）

作业范围 = **Polygon**，下单位置 = **Point**，坐标顺序：**`[经度, 纬度]`**。

### 2.6.1. GeoJSON 与 2dsphere

课程常用：**Point**、**Polygon**（多边形须闭环，首尾坐标相同）。

**语法：**

```javascript
db.<集合>.createIndex({ "<字段>": "2dsphere" })
```

**特点：**

- `$geoIntersects` / `$near` 等 geo 查询要求字段有 `2dsphere`
- Polygon 的 `coordinates` 形如：`[[[x,y],[x,y],...,回到起点]]`

**示例：**

```javascript
db.user.createIndex({"loc":"2dsphere"})
// 北京海淀附近 / 上海浦东附近（入门工程真实坐标）
db.user.insert({
  id:3, username:'wangwu', age:21,
  loc:{ type:"Point", coordinates:[116.343847, 40.060539] }
})
db.user.insert({
  id:4, username:'zhaoliu', age:23,
  loc:{ type:"Point", coordinates:[121.612112, 31.034633] }
})

db.scope.createIndex({"polygon":"2dsphere"})
```

### 2.6.2. `$geoIntersects`（点是否在作业范围内）

**语法：**

```javascript
{
  <地理字段>: {
    $geoIntersects: {
      $geometry: { type: "Point", coordinates: [lng, lat] }
    }
  }
}
```

**特点：**

- 属于 **地理空间查询**（不是普通条件查询）
- 也支持多边形与多边形相交（相邻范围场景）
- 示例坐标取自 day08 相邻网点单测（北京昌平一带 WGS84）

**示例：**

```javascript
// 昌平某营业部范围（覆盖单测点 116.005, 40.005）
db.scope.insert({
  bid: 1001, name: "昌平区某营业部", type: 1,
  polygon: {
    type: "Polygon",
    coordinates: [[[116.000,40.000],[116.010,40.000],[116.010,40.010],[116.000,40.010],[116.000,40.000]]]
  }
})
// 与上范围有重叠的相邻营业部
db.scope.insert({
  bid: 1002, name: "昌平区相邻营业部", type: 1,
  polygon: {
    type: "Polygon",
    coordinates: [[[116.008,40.002],[116.018,40.002],[116.018,40.012],[116.008,40.012],[116.008,40.002]]]
  }
})

// 用户下单点 → 命中覆盖该点的作业范围
db.scope.find({
  polygon: {
    $geoIntersects: {
      $geometry: { type: "Point", coordinates: [116.005, 40.005] }
    }
  }
})
```

![](https://cdn.nlark.com/yuque/0/2023/jpeg/27683667/1681722048921-d3664e14-eb39-4e72-be66-2f6a3a7d979c.jpeg)

- 流程说明：示意图表达「点落在哪个多边形内就命中谁」；课堂跟练请用上面昌平真实经纬度，不要再用 `0,0` / `3,3` 这种平面示意坐标

📚 `$near`（定泗路 `116.372,40.118` 等）与完整 geo 命令见 `资料/MongoDb操作示例.md` 第 8 节。

## 2.7. UI客户端工具

命令行不方便时，可用 **Studio 3T**（免费版够用）。

官网：https://studio3t.com/  
下载：https://studio3t.com/download/ （或用课前资料安装包）

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663150840273-d1af66b5-5d12-4b90-a758-aed609a5ba82.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1663151373366-a8bdc5d5-460b-4173-87d4-d8c1dd528429.jpeg?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_26%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663151303212-fb974ec2-bb23-42cf-9bc8-5912666b9d8f.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

连接串：

```text
mongodb://cc:123321@192.168.150.101:27017/admin
```

格式：`mongodb://[username:password@]host[:port]/[authdb]`

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780217040121-afe7019a-0781-4df4-abfc-c6e574e55d1e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663151564305-cc1b4099-81d2-4408-93d0-618a7c699672.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

查看数据 / 索引 / JSON：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663151606075-bf237799-d615-45d2-8a84-8c3114ea941d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_50%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663151764882-11096f41-d664-462d-9ab9-bcceaa217dfa.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_41%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663151651622-f9d5ec11-d1e9-4ada-adb6-4df9d44422ec.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

其他功能后续使用中逐步熟悉。

# 3. Spring Data MongoDB

`spring-data`对`MongoDB`做了支持，使用`spring-data-mongodb`可以简化`MongoDB`的操作。

https://spring.io/projects/spring-data-mongodb

## 3.1. 拉取工程

从git仓库拉取示例代码工程，地址：https://gitee.com/itheima-chain-cloud/chain-cloud-mongodb.git

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780277002091-ec0792a2-2954-4e7c-bf5c-2f5b59afd7ae.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_16%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 3.2. 代码结构

代码结构如下：

```
chain-cloud-mongodb/
├── pom.xml                          # Maven 构建文件（spring-boot-starter-data-mongodb, lombok, hutool）
├── src/
│   ├── main/
│   │   ├── java/com/itheima/mongo/
│   │   │   ├── MongoApplication.java        # 启动类 (@SpringBootApplication)
│   │   │   ├── entity/
│   │   │   │   ├── Person.java              # 实体：mongodb 文档（cc_person 表），含地理索引 (GeoJsonPoint)
│   │   │   │   └── Address.java             # 实体：嵌套子文档（cc_address 表）
│   │   │   └── service/
│   │   │       └── PersonService.java       # 接口：定义 CRUD（增删改查、分页）
│   │   └── resources/
│   │       └── application.yml              # 配置：MongoDB 连接（192.168.150.101:27017, 库 cc, 用户 cc）
│   └── test/java/com/itheima/mongo/service/
│       └── PersonServiceTest.java           # 单元测试：测试 CRUD 各方法
└── target/                                  # Maven 编译输出
```

📚 **说明**

- **实体设计**：`**Person**` 包含 `**ObjectId**` 主键、`**name**`（带索引）、`**age**`、`**location**`（2D 球面地理空间索引）、嵌套的 `**Address**` 对象
- **Service 接口** 定义了 5 个方法：`**savePerson**`、`**update**`、`**queryPersonListByName**`、`**queryPersonPageList**`、`**deleteById**`
- **接口实现缺失**：`**PersonService**` 仅有接口，**缺少实现类**（应使用 `**MongoTemplate**` 或 `**MongoRepository**`），这是一个未完成的部分

## 3.3. 编写Service实现类

```
package com.itheima.mongo.service.impl;

import com.itheima.mongo.entity.Person;
import com.itheima.mongo.service.PersonService;
import lombok.RequiredArgsConstructor;
import org.bson.types.ObjectId;
import org.springframework.data.domain.PageRequest;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.data.mongodb.core.query.Update;
import org.springframework.stereotype.Service;

import java.util.List;

@Service
@RequiredArgsConstructor
public class PersonServiceImpl implements PersonService {

    private final MongoTemplate mongoTemplate;

    @Override
    public void savePerson(Person person) {
        this.mongoTemplate.save(person);
    }

    @Override
    public void update(Person person) {
        //条件
        var query = Query.query(Criteria.where("id").is(person.getId()));

        //更新的数据
        var update = Update.update("age", person.getAge())
                .set("name", person.getName())
                .set("location", person.getLocation())
                .set("address", person.getAddress());

        //更新数据
        this.mongoTemplate.updateFirst(query, update, Person.class);
    }

    @Override
    public List<Person> queryPersonListByName(String name) {
        var query = Query.query(Criteria.where("name").is(name)); //构造查询条件
        return this.mongoTemplate.find(query, Person.class);
    }

    @Override
    public List<Person> queryPersonPageList(int page, int pageSize) {
        var pageRequest = PageRequest.of(page - 1, pageSize);
        var query = new Query().with(pageRequest);
        return this.mongoTemplate.find(query, Person.class);
    }

    @Override
    public void deleteById(String id) {
        var query = Query.query(Criteria.where("id").is(new ObjectId(id)));
        this.mongoTemplate.remove(query, Person.class);
    }
}
```

## 3.4. 测试

基于测试用例进行测试：`src/test/java/com/itheima/mongo/service/PersonServiceTest.java`

数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780277357774-a66b20c9-5f9e-4350-848e-2d4e1bb64454.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_16%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 4. 作业范围微服务

## 4.1. 需求分析

在项目中，会有两个作业范围，分别是**机构作业范围**和**快递员作业范围**，这两个作业范围的逻辑是一致的，就是在地图中进行画出范围，就是其作业范围。

### 4.1.1. 机构作业范围

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780277715054-128880b0-263d-471e-bb32-9fbbecf61ecb.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

📚 **绘制地图方法：**

点击或拖动鼠标绘制作业范围，右击鼠标结束图形绘制，图形不可有交叉点。完成绘制后，点击提交按钮保存。每个机构仅可支持绘制一个作业范围

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1789285418008-15edc2dd-a20b-4dba-83ae-dbb41676b7a8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_25%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**百度地图报错说明：**由于默认使用的百度地图apikey需要做商业授权，所以需要将项目中地图key改成自己的。

第一步，申请百度地图apikey，注册账号 -> 实名认证 -> 创建应用（浏览器端）-> 得到自己的key

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1789285602692-f45a9566-0875-4d16-9101-9085fe797802.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_47%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1789285645155-f064fe0c-6752-461a-831a-cded4e731086.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_47%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1789285702400-1985d27f-2594-4132-be3e-09b2f2798752.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_43%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

第二步，在虚拟机中，`/cc/chain-cloud-vm-env/docker-compose/shared/nginx/admin-web/` 目录下的`0.js（1 处）` 和 `app.js（2 处）` 文件，将原来的key替换成你自己的key。例如：![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1789285841643-8ade815a-abbb-412e-9a68-1b1d5e60f217.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_43%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**提示：第二步操作可以自己手动操作，也可以让AI来操作。**

### 4.1.2. 快递员作业范围

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780277986150-de61505c-6c45-44bb-876f-47b42dd11cf8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780278306469-5d5cca20-435f-4aec-8d6b-3701b82c8194.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.2. 实现分析

对于作业范围是一个由多个坐标点组成的多边形，并且必须是闭合的多边形，这个就比较适合用MongoDB来存储。

现在想一个实际需求，用户小王下了订单，如何找到属于该服务范围内的快递员呢？这个就需要使用MongoDB的`$geoIntersects`查询操作，其原理就是查找小王的位置坐标点与哪个多边形有交叉，这个就是为其服务的快递员。

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663211895037-3ce231d3-d58d-421d-a282-900c245248fe.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_40%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.3. 代码结构

```
chain-cloud-ms-service-scope-service/
├── pom.xml
└── src/
    ├── main/java/com/itheima/
    │   ├── ServiceScopeApplication.java       # 启动类
    │   └── ms/scope/
    │       ├── controller/ScopeController.java # REST 控制器
    │       ├── service/
    │       │   ├── ScopeService.java           # 服务接口
    │       │   └── impl/ScopeServiceImpl.java  # 服务实现
    │       ├── entity/ServiceScopeEntity.java  # MongoDB 实体
    │       ├── enums/ServiceTypeEnum.java      # 类型枚举
    │       └── util/EntityUtils.java           # DTO/Entity 转换
    └── test/java/.../ScopeServiceTest.java    # 单元测试
```

## 4.4. 实现接口

下面对Service中的基本方法进行实现：

```
package com.itheima.ms.scope.service.impl;

import com.itheima.em.sdk.EagleMapTemplate;
import com.itheima.em.sdk.enums.ProviderEnum;
import com.itheima.ms.scope.entity.ServiceScopeEntity;
import com.itheima.ms.scope.enums.ServiceTypeEnum;
import com.itheima.ms.scope.service.ScopeService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.bson.types.ObjectId;
import org.springframework.data.mongodb.core.MongoTemplate;
import org.springframework.data.mongodb.core.geo.GeoJsonPoint;
import org.springframework.data.mongodb.core.geo.GeoJsonPolygon;
import org.springframework.data.mongodb.core.query.Criteria;
import org.springframework.data.mongodb.core.query.Query;
import org.springframework.stereotype.Service;

import java.util.List;

@Slf4j
@Service
@RequiredArgsConstructor
public class ScopeServiceImpl implements ScopeService {

    private final MongoTemplate mongoTemplate;
    private final EagleMapTemplate eagleMapTemplate;

    @Override
    public Boolean saveOrUpdate(Long bid, ServiceTypeEnum type, GeoJsonPolygon polygon) {
        var query = Query.query(Criteria.where("bid").is(bid).and("type").is(type.getCode())); //构造查询条件
        var serviceScopeEntity = this.mongoTemplate.findOne(query, ServiceScopeEntity.class);
        if (null == serviceScopeEntity) {
            //新增
            serviceScopeEntity = new ServiceScopeEntity();
            serviceScopeEntity.setBid(bid);
            serviceScopeEntity.setType(type.getCode());
            serviceScopeEntity.setPolygon(polygon);
            serviceScopeEntity.setCreated(System.currentTimeMillis());
            serviceScopeEntity.setUpdated(serviceScopeEntity.getCreated());
        } else {
            //更新
            serviceScopeEntity.setPolygon(polygon);
            serviceScopeEntity.setUpdated(System.currentTimeMillis());
        }

        try {
            this.mongoTemplate.save(serviceScopeEntity);
            return true;
        } catch (Exception e) {
            log.error("新增/更新服务范围数据失败！ bid = {}, type = {}, points = {}", bid, type, polygon.getPoints(), e);
        }
        return false;
    }

    @Override
    public Boolean delete(String id) {
        var query = Query.query(Criteria.where("id").is(new ObjectId(id))); //构造查询条件
        return this.mongoTemplate.remove(query, ServiceScopeEntity.class).getDeletedCount() > 0;
    }

    @Override
    public Boolean delete(Long bid, ServiceTypeEnum type) {
        var query = Query.query(Criteria.where("bid").is(bid).and("type").is(type.getCode())); //构造查询条件
        return this.mongoTemplate.remove(query, ServiceScopeEntity.class).getDeletedCount() > 0;
    }

    @Override
    public ServiceScopeEntity queryById(String id) {
        return this.mongoTemplate.findById(new ObjectId(id), ServiceScopeEntity.class);
    }

    @Override
    public ServiceScopeEntity queryByBidAndType(Long bid, ServiceTypeEnum type) {
        var query = Query.query(Criteria.where("bid").is(bid).and("type").is(type.getCode())); //构造查询条件
        return this.mongoTemplate.findOne(query, ServiceScopeEntity.class);
    }

    @Override
    public List<ServiceScopeEntity> queryListByPoint(ServiceTypeEnum type, GeoJsonPoint point) {
        var query = Query.query(Criteria.where("polygon")
                .intersects(point)
                .and("type").is(type.getCode()));
        return this.mongoTemplate.find(query, ServiceScopeEntity.class);
    }

    @Override
    public List<ServiceScopeEntity> queryListByPoint(ServiceTypeEnum type, String address) {
        //根据详细地址查询坐标
        var geoResult = this.eagleMapTemplate.opsForBase().geoCode(ProviderEnum.AMAP, address, null);
        var coordinate = geoResult.getLocation();
        return this.queryListByPoint(type, new GeoJsonPoint(coordinate.getLongitude(), coordinate.getLatitude()));
    }

    @Override
    public List<ServiceScopeEntity> queryAdjacentScopes(Double longitude, Double latitude, ServiceTypeEnum type, Integer limit) {
        return null;
    }
}
```

## 4.5. 单元测试

基于测试用例进行测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780281730787-246e28f3-104b-4c88-8025-9653fafb8d34.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.6. 接口测试

从课前资料中找到`cc_scope.sql`文件，导入到`cc_scope`库中，这个数据是和Neo4j中的网点对应的作业范围的测试数据。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780319489985-0a3a9c95-302b-40ee-bf53-23bb5dd94930.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_36%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

通过接口测试：http://localhost:18089/doc.html

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780319745645-a0d137cc-2855-4f6e-81f3-85597a888264.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_38%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.7. 相邻网点查询

### 4.7.1. 为什么需要查询相邻网点

在物流系统中，根据用户提供的经纬度，可以先判断该位置落在哪个网点的服务范围内。通常情况下，这个网点可以作为候选服务网点。

但是，**“在服务范围内”并不一定代表它就是最合适的网点**。实际业务中还要考虑很多因素，例如：

- 当前网点是否任务过多、运力紧张；
- 相邻网点是否距离更近、路径更顺；
- 当前网点是否临时不可用；
- AI 调度或智能推荐时，需要多个候选网点参与综合评分。

因此，系统不仅要找到“当前位置属于哪个服务范围”，还需要进一步找到这个服务范围周边的相邻网点。这样后续可以结合距离、负载、时效、成本等因素，从多个候选网点中选择更合适的服务网点。

### 4.7.2. queryAdjacentScopes方法

方法定义：

```
    /**
     * 查询给定坐标点所在服务范围的相邻网点
     *
     * @param longitude  经度
     * @param latitude   纬度
     * @param type       类型
     * @param limit      返回结果数量限制
     * @return 相邻网点服务范围数据列表
     */
    List<ServiceScopeEntity> queryAdjacentScopes(Double longitude, Double latitude, ServiceTypeEnum type, Integer limit);
```

`queryAdjacentScopes` 方法的作用是给定一个经纬度坐标，先找到该坐标所在的服务范围，再查询这个服务范围附近或相邻的其他网点服务范围。

方法参数含义如下：

- `longitude`：经度；
- `latitude`：纬度；
- `type`：服务范围类型，例如机构、快递员等；
- `limit`：最多返回多少个相邻网点，如果没有传入或传入值小于等于 0，则默认返回 10 个。

方法返回值是 `List<ServiceScopeEntity>`，表示查询到的相邻网点服务范围列表。

### 4.7.3. 实现步骤

**第一步：**根据传入的位置查询所在的服务范围，如果没有找到，说明无法继续判断相邻网点，直接返回空列表。

**第二步：**查询相交的服务范围，根据查询到的多边形，再查询与它相交的其他服务范围（排除当前坐标已经命中的服务范围，避免把当前网点本身返回）。

**第三步：**数量不足时，查询附近 20 公里内的服务范围进行补充。

### 4.7.4. 代码实现

```
    @Override
    public List<ServiceScopeEntity> queryAdjacentScopes(Double longitude, Double latitude, ServiceTypeEnum type, Integer limit) {
        if(ObjectUtil.hasEmpty(longitude, latitude, type)){
            return List.of();
        }

        if (limit == null || limit <= 0) {
            // 默认限制数量为10
            limit = 10;
        }

        // 1. 将经纬度封装为 GeoJSON 点。
        // MongoDB 的 2dsphere 索引要求坐标顺序为：[经度, 纬度]，GeoJsonPoint 的构造参数也是这个顺序。
        var point = new GeoJsonPoint(longitude, latitude);

        // 2. 先查询“当前坐标点落在哪些服务范围内”。
        // 如果坐标点不属于任何服务范围，就无法判断它所在范围的相邻范围，因此直接返回空列表。
        var containingScopes = this.queryListByPoint(type, point);

        if (containingScopes.isEmpty()) {
            // 如果没有找到包含该点的服务范围，返回空列表
            return containingScopes;
        }

        // 3. 收集当前命中的服务范围 bid，后续查询相邻/附近范围时排除自身，避免把当前网点也返回给调用方。
        // 注意：一个点理论上可能落入多个重叠服务范围，因此这里不能只排除第一个范围。
        var excludeBids = CollStreamUtil.toList(containingScopes, ServiceScopeEntity::getBid);

        // 4. 优先查找与当前服务范围多边形相交的范围。
        // 这类范围通常可以理解为“边界相邻或区域有重叠”，比单纯按距离查找更贴近“相邻网点”的业务语义。
        var result = new ArrayList<ServiceScopeEntity>();
        var addedIds = new HashSet<ObjectId>();
        for (var currentScope : containingScopes) {
            if (currentScope.getPolygon() == null || result.size() >= limit) {
                continue;
            }

            var query = new Query();
            var criteria = Criteria.where("type").is(type.getCode()).and("bid").nin(excludeBids);

            // 使用 geoIntersects 查询与当前多边形相交的范围（直接相邻）。
            // 如果当前点落入多个服务范围，需要逐个服务范围查询，避免只取第一个导致漏数据。
            var geoCriteria = Criteria.where("polygon").intersects(currentScope.getPolygon());
            criteria.andOperator(geoCriteria);

            query.addCriteria(criteria);
            query.limit(limit - result.size());

            var adjacentByIntersection = this.mongoTemplate.find(query, ServiceScopeEntity.class);
            for (var adjacent : adjacentByIntersection) {
                if (adjacent.getId() != null && addedIds.add(adjacent.getId())) {
                    result.add(adjacent);
                }
                if (result.size() >= limit) {
                    break;
                }
            }
        }

        // 5. 如果直接相交的范围不足 limit，再用 geoNear 按距离补足。
        // geoNear 是兜底策略：它可以找到附近但不一定与当前服务范围边界相交的服务范围。
        if (result.size() < limit) {
            var nearbyQuery = Query.query(Criteria.where("type").is(type.getCode()).and("bid").nin(excludeBids));

            Distance distance = new Distance(20, Metrics.KILOMETERS);
            // 由于 geoNear 返回结果中可能包含已经通过相交查询得到的数据，这里适当多查一些，给去重留出空间。
            var nearQuery = NearQuery.near(point).maxDistance(distance).query(nearbyQuery).limit(limit * 2);
            var nearbyScopes = this.mongoTemplate.geoNear(nearQuery, ServiceScopeEntity.class);

            // 合并结果并去重：同一个 Mongo 文档只保留一次，直到达到调用方要求的 limit。
            for (var content : nearbyScopes.getContent()) {
                var nearby = content.getContent();
                if (nearby.getId() != null && addedIds.add(nearby.getId())) {
                    result.add(nearby);
                }

                if (result.size() >= limit) {
                    break;
                }
            }
        }

        return result;
    }
```

### 4.7.5. 单元测试

测试代码：

```
    /**
     * 单元测试专用 bid，使用较大的固定值，避免和真实业务数据冲突。
     */
    private static final Long TEST_CURRENT_BID = 990001L;
    private static final Long TEST_INTERSECT_BID = 990002L;
    private static final Long TEST_NEAR_BID = 990003L;
    private static final Long TEST_FAR_BID = 990004L;
    private static final List<Long> TEST_BIDS = Arrays.asList(
            TEST_CURRENT_BID,
            TEST_INTERSECT_BID,
            TEST_NEAR_BID,
            TEST_FAR_BID
    );

    private void prepareAdjacentScopesTestData() {
        // 每次测试前先清理旧数据，避免上一次测试失败后遗留数据影响本次结果。
        cleanAdjacentScopesTestData();

        // 当前坐标所在的服务范围：测试点 116.005, 40.005 落在这个多边形内。
        this.scopeService.saveOrUpdate(TEST_CURRENT_BID, ServiceTypeEnum.ORGAN, polygon(
                new Point(116.000, 40.000),
                new Point(116.010, 40.000),
                new Point(116.010, 40.010),
                new Point(116.000, 40.010),
                new Point(116.000, 40.000)
        ));

        // 与当前服务范围存在重叠区域，用于测试 geoIntersects 查询出的“相交网点”。
        this.scopeService.saveOrUpdate(TEST_INTERSECT_BID, ServiceTypeEnum.ORGAN, polygon(
                new Point(116.008, 40.002),
                new Point(116.018, 40.002),
                new Point(116.018, 40.012),
                new Point(116.008, 40.012),
                new Point(116.008, 40.002)
        ));

        // 与当前服务范围不相交，但距离较近，用于测试 geoNear 兜底补充出的“附近网点”。
        this.scopeService.saveOrUpdate(TEST_NEAR_BID, ServiceTypeEnum.ORGAN, polygon(
                new Point(116.025, 40.000),
                new Point(116.035, 40.000),
                new Point(116.035, 40.010),
                new Point(116.025, 40.010),
                new Point(116.025, 40.000)
        ));

        // 距离较远，超过方法中 20 公里的兜底搜索范围，用于验证远距离网点不会被返回。
        this.scopeService.saveOrUpdate(TEST_FAR_BID, ServiceTypeEnum.ORGAN, polygon(
                new Point(116.500, 40.000),
                new Point(116.510, 40.000),
                new Point(116.510, 40.010),
                new Point(116.500, 40.010),
                new Point(116.500, 40.000)
        ));
    }

    private GeoJsonPolygon polygon(Point... points) {
        return new GeoJsonPolygon(Arrays.asList(points));
    }

    private void cleanAdjacentScopesTestData() {
        Query query = Query.query(Criteria.where("bid").in(TEST_BIDS)
                .and("type").is(ServiceTypeEnum.ORGAN.getCode()));
        this.mongoTemplate.remove(query, ServiceScopeEntity.class);
    }

    @Test
    void queryAdjacentScopesShouldReturnIntersectAndNearbyScopes() {
        try {
            prepareAdjacentScopesTestData();

            List<ServiceScopeEntity> adjacentScopes = this.scopeService.queryAdjacentScopes(
                    116.005, 40.005, ServiceTypeEnum.ORGAN, 3);

            Set<Long> resultBids = adjacentScopes.stream()
                    .map(ServiceScopeEntity::getBid)
                    .collect(Collectors.toSet());

            // 当前网点本身不应该出现在相邻网点结果中。
            Assertions.assertFalse(resultBids.contains(TEST_CURRENT_BID));

            // 与当前服务范围相交的网点应该优先被查询出来。
            Assertions.assertTrue(resultBids.contains(TEST_INTERSECT_BID));

            // 相交网点数量不足 limit 时，附近但不相交的网点会通过 geoNear 兜底补充进来。
            Assertions.assertTrue(resultBids.contains(TEST_NEAR_BID));

            // 远距离网点不在 20 公里范围内，不应该被返回。
            Assertions.assertFalse(resultBids.contains(TEST_FAR_BID));
        } finally {
            cleanAdjacentScopesTestData();
        }
    }

    @Test
    void queryAdjacentScopesShouldLimitResultSize() {
        try {
            prepareAdjacentScopesTestData();

            List<ServiceScopeEntity> adjacentScopes = this.scopeService.queryAdjacentScopes(
                    116.005, 40.005, ServiceTypeEnum.ORGAN, 1);
            // 限制返回数量为 1，结果集大小应严格等于 1。
            Assertions.assertEquals(1, adjacentScopes.size());
            // 返回的相邻网点不应包含当前网点自身。
            Assertions.assertNotEquals(TEST_CURRENT_BID, adjacentScopes.get(0).getBid());
        } finally {
            cleanAdjacentScopesTestData();
        }
    }
```

## 4.8. 整合测试

启动相关的服务进行功能测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780303317728-676783cb-4658-4e85-a5bc-80bfe6c84127.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_48%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

对应的数据：

```
{
    "_id" : ObjectId("6a1d45bf452abc5e9a7888b2"),
    "bid" : NumberLong(1024985257948084801),
    "type" : NumberInt(1),
    "polygon" : {
        "type" : "Polygon",
        "coordinates" : [
            [
                [
                    122.96927881262751,
                    41.39438679629472
                ],
                [
                    123.44644736077568,
                    41.38665139838808
                ],
                [
                    122.96581950956487,
                    41.01847565352673
                ],
                [
                    122.52095703387289,
                    41.20845227421997
                ],
                [
                    122.4770626998801,
                    41.41191028775983
                ],
                [
                    122.96927881262751,
                    41.39438679629472
                ]
            ]
        ]
    },
    "created" : NumberLong(1780303295830),
    "updated" : NumberLong(1780303295830),
    "_class" : "com.itheima.ms.scope.entity.ServiceScopeEntity"
}
```

# 5. AI智能推荐最优网点

## 5.1. 为什么需要AI推荐

前面我们实现了通过坐标查询服务范围内的网点：获取用户地址的经纬度，再用 MongoDB 的 `$geoIntersects` 找到覆盖该坐标的服务多边形，得到网点列表。

这种做法有个局限：**它只回答了"哪些网点能服务这个地址"，但没有回答"哪个网点最适合服务这个地址"。**

举个例子：用户地址被三个网点的服务范围同时覆盖，A 网点距离 500 米但负载已满，B 网点距离 3 公里且负载正常，C 网点距离 1 公里但已经停运。传统方法只能返回三个都符合条件的结果，无法区分优劣。

AI 的作用就是**综合多个维度**（距离、负载、运营状态、服务质量等），从候选网点中推荐最优的那一个：

```
传统方法：  坐标 → 查服务范围 → 符合条件的网点列表
AI方法：    坐标 → 查服务范围 → 候选网点 → 综合评分 → 最优推荐
```

## 5.2. 系统设计

### 5.2.1. 为什么不直接让大模型回答

同学们可能会想：推荐流程这么复杂，为什么不直接把地址发给大模型，让它告诉我推荐哪个网点？

假设我们直接用 prompt 让大模型推荐：

```
用户地址：北京市昌平区金燕龙办公楼
请推荐一个最合适的物流网点，并给出理由。
```

大模型的回复看起来可能很合理，但存在几个致命问题：

| 问题        | 说明                                 |
| --------- | ---------------------------------- |
| **幻觉**    | 大模型可能编造网点名称、距离、坐标，因为它"认为"某个网点应该在那里 |
| **无实时数据** | 大模型不知道某网点今天是否停运、负载是否已满、近期 SLA 表现如何 |
| **不可审计**  | 推荐结果无法追溯——选了哪个、为什么选、依据了什么数据        |
| **结果不稳定** | 同样的地址问两次可能得到不同答案，业务上无法接受           |
| **成本浪费**  | 查询数据库、做数学计算这类确定性操作，用大模型既贵又没必要      |

### 5.2.2. 设计原则：LLM 只做 LLM 擅长的事

大模型真正的强项是**自然语言理解与生成**，而不是查数据库、做计算、执行规则。所以设计原则是：

**用代码处理确定性逻辑，用 LLM 处理模糊和语言相关的逻辑。**

按这个原则，把推荐任务拆解成 5 个步骤：

| 步骤       | 做什么          | 执行者          | 原因                                    |
| -------- | ------------ | ------------ | ------------------------------------- |
| ① 地址分析   | 地址纠错、补全、获取坐标 | LLM + 高德 MCP | 地址可能有错别字、简称，需要语义理解；坐标通过地图 API 获取，防止幻觉 |
| ② 候选网点召回 | 查哪些网点覆盖该坐标   | 代码调用 Java 服务 | MongoDB 地理查询，确定性操作                    |
| ③ 网点信息补全 | 查机构名称、算驾车距离  | LLM + 高德 MCP | 需要协调多个工具查询并整合结果                       |
| ④ 规则评分推荐 | 打分、排序、选出最优   | 代码（规则引擎）     | 数学计算，用 LLM 反而引入不确定性                   |
| ⑤ 推荐理由生成 | 把决策结果写成自然语言  | LLM          | 结构化数据转自然语言，这正是 LLM 的强项                |

其中第①③⑤步涉及 LLM，第②④步完全由代码执行。

### 5.2.3. 完整流程

基于上面的分析，完整流图程如下：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780321077213-9f7dac07-b62a-4832-8be1-ee4bf177e689.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

整个流程的核心思路：**位置查询、评分计算等确定性操作交给代码，地址理解和理由生成等需要语言能力的工作交给 LLM**。两者各司其职，既发挥了 AI 的语言优势，又保证了结果稳定可审计。

### 5.2.4. 技术选型

基于上述的流程图，很显然，使用`LangGraph`比较合适，可以把每一个节点看作是`LangGraph`图的节点，`LangGraph`图设计如下：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780321661881-b31e5d67-c153-49e8-9777-c7aadc34a9a4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.3. Agent代码实现

对于服务范围Agent的实现，我们采用AI生成代码方式来操作，讲义中不提供具体的代码，只提供分析和提示词参考。

最终的代码结构如下：（参考）

```
agent/service_scope/
├── __init__.py
├── ServiceScopeAgent.py              # 服务范围推荐智能体 (ID: 1007)
└── graph/
    ├── __init__.py
    ├── GraphState.py                  # 图状态定义
    ├── GraphRouters.py                # 图路由
    ├── RecommendationGraphBuilder.py  # 图构建器
    ├── recommendation_graph.png       # 图结构示意图
    ├── domain/
    │   ├── __init__.py
    │   ├── enums.py                   # 枚举定义
    │   ├── models.py                  # 领域模型
    │   ├── ReasonCodes.py             # 原因码
    │   └── StationScoreCalculator.py  # 站点评分计算
    └── nodes/
        ├── __init__.py
        ├── BaseGraphNode.py                # 图节点基类
        ├── AddressAnalyzerAgentNode.py     # 地址分析节点
        ├── CandidateStationFetcherNode.py  # 候选网点召回节点
        ├── ReasonGeneratorNode.py          # 推荐理由生成节点
        ├── StationFactEnricherNode.py      # 网点信息补全节点
        └── StationRecommenderNode.py       # 规则评分推荐节点
```

完整代码实现可参考`master`分支的代码。

### 5.3.1. 实现需求（接口服务）

```
输入：
{
    "question": "上海航都路",
    "sessionId": "1",
    "userToken": "1",
    "agentId": 1007
}

输出：
{
    "request_id": "1",
    "recommended_station": {
        "station_id": "1024981239465110017",
        "station_name": "浦东新区营业部"
    },
    "candidate_stations": [
        {
            "station_id": "1024981239465110017",
            "station_name": "浦东新区营业部",
            "score": 75
        }
    ],
    "decision_confidence": 0.7,
    "manual_review": false,
    "reason_codes": [
        "IN_SERVICE_RANGE",
        "BETTER_LOAD_STATUS"
    ],
    "recommendation_text": "推荐您使用浦东新区营业部。该网点位于您的服务范围内，当前运营状态正常，负载情况良好，可提供标准快递服务。根据定位信息，您的地址上海市浦东新区航都路距离该网点约73.2公里，预计路线时间约62分钟。网点服务时效良好，可为您提供正常的快递收发服务。",
    "risk_summary": "地址识别存在一定风险。原始地址仅包含路名'航都路'，缺少门牌号、小区名称或具体参照物，地址粒度较粗，定位精度较低。地图工具返回的是道路中心点坐标，定位范围较大，无法确认具体收发件位置。建议提供更详细的地址信息以确保准确配送。",
    "reasons": [
        "网点位于您的服务范围内，可提供标准快递服务",
        "网点当前运营状态正常，负载情况良好",
        "预计路线时间约62分钟，时效符合标准快递要求",
        "地址识别置信度为中等，定位精度较低，建议提供更详细地址"
    ],
    "errors": []
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780372691167-9dbe210b-ee2a-4ccd-87d1-1ad59dc52dc0.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 5.3.2. ServiceScopeTools

Agent所需要的2个工具，分别是：ServiceScopeTools.py 和 TransportTools.py 提供出来。

```
from langchain.tools import tool

from config import logger, config_manager
from tools.result import ServiceScopeDTO
from util import HttpClientUtil, JsonUtil
from util.NacosServiceSelector import NacosServiceSelector

"""服务范围查询工具 - 提供基于位置的查询服务范围的 LangChain 工具"""


def _query_service_scope_data(url: str, tool_name: str, params: dict):
    """
    通用的服务范围查询数据请求方法

    Args:
        url: 请求 URL
        tool_name: 工具名称（用于日志）
        params: 请求参数

    Returns:
        JSON 序列化的服务范围查询结果
    """

    # 使用 NacosServiceSelector 选择服务实例并构建 URL
    server_name = config_manager.get("cc.services.service-scope")
    full_url = NacosServiceSelector.get_url(server_name, url)
    if not full_url:
        return None

    # 发起 HTTP GET 请求查询服务范围
    response_data = HttpClientUtil.get(full_url, "", params)

    logger.debug("【Tool】 %s url=%s, params=%s, response_data=%s", tool_name, full_url, params, response_data)

    if not response_data:
        logger.error(f"Failed to query service scope from {full_url}")
        return None

    # 转换为 ServiceScopeDTO 对象列表
    service_scope_list = []
    if isinstance(response_data, list):
        for item in response_data:
            service_scope_info = JsonUtil.to_obj(item, ServiceScopeDTO)
            service_scope_list.append(service_scope_info)

    # 将结果序列化 json，返回给大模型
    return service_scope_list


def query_service_scope_list(type: int, longitude: float, latitude: float):
    """
    根据位置信息查询服务范围

    Args:
        type: 类型，1-机构，2-快递员 (必填)
        longitude: 经度 (必填)
        latitude: 纬度 (必填)

    Returns:
        ServiceScopeDTO 列表。字段：
        - bid: 业务id，可以是机构或快递员
        - type: 类型，1-机构，2-快递员
        - polygon: 多边形坐标点列表，至少3个坐标点，首尾坐标必须相同
        - created: 创建时间
        - updated: 更新时间
    """

    # 构建请求参数
    params = {
        "type": type,
        "longitude": longitude,
        "latitude": latitude
    }

    url = "/scopes/location"
    return _query_service_scope_data(url, "query_service_scope_list", params)

def query_adjacent_service_scope_list(type: int, longitude: float, latitude: float, limit: int = 10):
    """
    根据位置信息查询服务范围

    Args:
        type: 类型，1-机构，2-快递员 (必填)
        longitude: 经度 (必填)
        latitude: 纬度 (必填)
        limit: 数量，默认：10

    Returns:
        ServiceScopeDTO 列表。字段：
        - bid: 业务id，可以是机构或快递员
        - type: 类型，1-机构，2-快递员
        - polygon: 多边形坐标点列表，至少3个坐标点，首尾坐标必须相同
        - created: 创建时间
        - updated: 更新时间
    """

    # 构建请求参数
    params = {
        "type": type,
        "longitude": longitude,
        "latitude": latitude,
        "limit": limit
    }

    url = "/scopes/adjacent"
    return _query_service_scope_data(url, "query_adjacent_service_scope_list", params)

@tool
def query_service_scope_tool(type: int, longitude: float, latitude: float):
    """
    根据位置信息查询服务范围

    Args:
        type: 类型，1-机构，2-快递员 (必填)
        longitude: 经度 (必填)
        latitude: 纬度 (必填)

    Returns:
        JSON 字符串，包含服务范围查询结果列表。每个结果包含以下字段：
        - bid: 业务id，可以是机构或快递员
        - type: 类型，1-机构，2-快递员
        - polygon: 多边形坐标点列表，至少3个坐标点，首尾坐标必须相同
        - created: 创建时间
        - updated: 更新时间
    """

    return JsonUtil.to_str(query_service_scope_list(type, longitude, latitude))

# if __name__ == "__main__":
#     # 测试服务范围查询
#     result = query_service_scope_by_location(type=1, longitude=121.612519, latitude=31.034925)
#     print(result)
```

```
from .AreaTools import *
from .CarriageTools import *
from .ServiceScopeTools import *
```

```
from dataclasses import dataclass
from typing import Optional, List
from datetime import datetime


@dataclass
class Coordinate:
    """坐标点数据传输对象"""
    latitude: Optional[float] = None
    longitude: Optional[float] = None


@dataclass
class ServiceScopeDTO:
    """服务范围数据传输对象，用于服务范围查询响应"""
    # 业务id，可以是机构或快递员
    bid: Optional[int] = None
    # 类型，1-机构，2-快递员
    type: Optional[int] = None
    # 多边形坐标点，至少3个坐标点，首尾坐标必须相同
    polygon: Optional[List[Coordinate]] = None
    # 创建时间
    created: Optional[datetime] = None
    # 更新时间
    updated: Optional[datetime] = None
```

```
from .AreaInfo import AreaInfo
from .CarriageDTO import CarriageDTO
from .ServiceScopeDTO import ServiceScopeDTO
```

### 5.3.3. TransportTools

```
import random

from langchain.tools import tool

from tools.result import OrganInfo
from config import config_manager, logger
from util import HttpClientUtil, JsonUtil
from util.NacosServiceSelector import NacosServiceSelector


"""运输机构信息查询工具 - 提供按ID查询机构数据的 LangChain 工具"""


def _query_organ_data(url: str, tool_name: str):
    """
    通用的机构数据查询方法

    Args:
        url: 请求 URL
        tool_name: 工具名称（用于日志）

    Returns:
        JSON 序列化的机构信息
    """

    # 使用 NacosServiceSelector 选择服务实例并构建 URL
    full_url = NacosServiceSelector.get_url(config_manager.get("cc.services.transport"), url)
    if not full_url:
        return None

    # 发起 HTTP GET 请求获取机构数据
    response_data = HttpClientUtil.get(full_url, "")

    logger.debug("【Tool】 %s url=%s, data=%s", tool_name, full_url, response_data)

    if not response_data:
        logger.error(f"Failed to fetch organ data from {full_url}")
        return None

    # 转换为 OrganInfo 对象
    organ_info = JsonUtil.to_obj(response_data, OrganInfo)

    # 将结果序列化 json，返回给大模型
    return JsonUtil.to_str(organ_info)


@tool
def query_organ_by_id(organ_id):
    """
    根据机构ID查询机构详细信息

    Args:
        organ_id : 机构ID

    Returns:
        JSON 字符串，包含机构信息。机构对象包含以下字段：
        - id: 机构ID
        - name: 机构名称
        - type: 机构类型
        - phone: 联系电话
        - address: 地址信息(JSON格式)，包含省、市、区县信息和详细地址
        - latitude: 纬度
        - longitude: 经度
        - parentId: 父级机构ID
        - managerName: 负责人姓名
        - extra: 扩展信息
        - status: 状态（true表示启用，false表示禁用）
    """
    url = f"/organs/{organ_id}"
    return _query_organ_data(url, "query_organ_by_id")


if __name__ == "__main__":
    print(_query_organ_data(f"/organs/1024981295454874273", "query_organ_by_id"))
```

```
from .AreaTools import *
from .CarriageTools import *
from .ServiceScopeTools import *
from .TransportTools import *
```

```
from dataclasses import dataclass
from typing import Optional


@dataclass
class OrganInfo:
    """机构信息实体，对应组织数据定义"""
    # 机构ID
    id: Optional[str] = None
    # 机构名称
    name: Optional[str] = None
    # 机构类型
    type: Optional[int] = None
    # 联系电话
    phone: Optional[str] = None
    # 地址信息(JSON格式)
    address: Optional[str] = None
    # 纬度
    latitude: Optional[float] = None
    # 经度
    longitude: Optional[float] = None
    # 父级机构ID
    parentId: Optional[str] = None
    # 负责人姓名
    managerName: Optional[str] = None
    # 扩展信息
    extra: Optional[str] = None
    # 状态
    status: Optional[bool] = None
```

```
from .AreaInfo import AreaInfo
from .CarriageDTO import CarriageDTO
from .ServiceScopeDTO import ServiceScopeDTO
from .OrganInfo import OrganInfo
```

### 5.3.4. 领域模型层 (Domain)

参考提示词：

```
你需要为基于LangGraph的推荐工作流创建**领域模型层**。输出目录为`agent/service_scope/graph/domain/`。

## 项目背景

- Python 3.11 + LangGraph 1.1.3 + LangChain 1.2.13
- 全程使用 Async/await（LangGraph 节点为异步）
- 所有模型使用 pydantic BaseModel 或带 Field() 的 dataclass
- 图状态（GraphState）在工作流中携带所有中间和最终数据
- 工作流中有两次 LLM 调用：地址分析 + 原因生成
- 每次 LLM 调用使用 LangChain 的 `with_structured_output` 配合 Pydantic 响应模型

---

### `enums.py`

使用 `enum.StrEnum` 或 `enum.IntEnum` 定义以下枚举：

| Enum Name | Values | Description |
|-----------|--------|-------------|
| `StationType` | ORGANIZATION=1, COURIER=2 | 站点类型：机构/快递员 |
| `DecisionLevel` | HIGH=0.8, MEDIUM=0.6, LOW=0.0 | 决策置信度阈值 |
| `ServiceMatchType` | DIRECT=1, ADJACENT=2 | 服务范围匹配类型：直接覆盖/相邻覆盖 |

### `models.py`

定义以下 Pydantic 模型：

| Model Name | Key Fields | Purpose |
|------------|-----------|---------|
| `AddressInfo` | raw_address (str), parsed_province/city/district/street (Optional[str]), longitude/latitude (Optional[float]), geo_confidence/coordinate_precision (Optional[str]) | 地址解析结果，包含经纬度坐标 |
| `StationInfo` | bid (int), type (StationType), name (str), address (str), longitude/latitude (float), load_status (int), match_type (ServiceMatchType), distance (Optional[float]) | 单个站点的完整信息 |
| `StationScore` | bid (int), total_score (float), dimension_scores (dict[str, float]), reasons (list[str]) | 站点各维度评分结果 |
| `CandidateStation` | station (StationInfo), score (StationScore) | 候选站点及其评分 |
| `GraphDecision` | recommended_station (CandidateStation), candidate_stations (list[CandidateStation]), decision_confidence (float), manual_review (bool), reason_codes (list[str]), recommendation_text (str), risk_summary (str), reasons (list[str]), errors (list[str]) | LangGraph 最终决策输出 |

### `ReasonCodes.py`

定义 `ReasonCode(StrEnum)`，枚举值：
- `IN_SERVICE_RANGE` — 地址位于该站点的服务范围内
- `ADJACENT_SERVICE_RANGE` — 地址位于相邻站点的服务范围内
- `HIGH_SCORE` — 综合评分最高
- `BETTER_LOAD_STATUS` — 站点负载状态更优
- `CLOSEST_DISTANCE` — 距离客户最近
- `SIMILAR_SERVICE_QUALITY` — 服务质量相当，距离更优
- `MANUAL_REVIEW_REQUIRED` — 低置信度，需人工审核
- `ADDRESS_UNCERTAIN` — 地址解析不精确
- `NO_SERVICE_COVERAGE` — 无直接服务覆盖

### `StationScoreCalculator.py`

将评分逻辑实现为纯函数类，包含 `calculate(station: StationInfo) -> StationScore` 方法。

**评分规则**：

| Dimension | Condition | Score Range |
|-----------|-----------|-------------|
| 服务范围匹配 (SERVICE_MATCH) | 直接覆盖→40分; 相邻覆盖→25分; 无覆盖→0分 | 0-40 |
| 距离远近 (DISTANCE) | ≤1km→20分; ≤3km→15分; ≤5km→10分; >5km→5分 | 5-20 |
| 负载状态 (LOAD_STATUS) | 低(≤30)→25分; 中(31-70)→15分; 高(>70)→5分 | 5-25 |
| 服务质量 (SERVICE_QUALITY) | 优质→15分; 普通→10分; 基础→5分 | 5-15 |

总分 = 所有维度得分之和（最高100分）。

**决策置信度映射**：≥80 → 高(0.8+), ≥60 → 中(0.6+), <60 → 低(<0.6, 触发人工审核)

**人工审核条件**（满足任一）：
1. 总分 < 60
2. 地址 geo_confidence 为"low" 且 match_type 为 ADJACENT

### `__init__.py`

从以上文件导出所有类。

---

## 重要约束

1. 输出完整、可直接运行的代码，包含所有 import
2. 代码使用英文，业务逻辑允许使用中文注释
3. 使用 Pydantic v2 风格（`from pydantic import BaseModel, Field`）
4. 对于 GraphState 嵌套模型，使用 `Field(default_factory=dict/list)` 避免可变默认值问题
5. 所有 LLM 响应模型必须包含中文描述的 `Field(description=...)`，以便 LLM 理解期望的输出
6. 除标准库 + pydantic + typing 外，不要添加任何外部包依赖
```

### 5.3.5. 节点 + LangGraph 工作流

参考提示词：

```
你正在为物流服务范围Agent构建基于LangGraph的推荐工作流。完成图结构、节点和路由器的实现。

项目基础路径：`agent/service_scope/graph/`

## GraphState 模型结构（来自 `domain/` 包）

GraphState 是一个 `TypedDict`，包含以下字段（均为可选且有默认值）：

| Field | Type | Default Factory | Purpose |
|-------|------|----------------|---------|
| `address_info` | `Optional[AddressInfo]` | None | 地址解析结果（经纬度） |
| `raw_address` | `str` | "" | 原始地址输入 |
| `station_type` | `StationType` | ORGANIZATION | 查询的站点类型 |
| `service_scopes` | `list[StationInfo]` | list | 直接覆盖范围的站点列表 |
| `adjacent_scopes` | `list[StationInfo]` | list | 相邻覆盖范围的站点列表 |
| `candidates` | `list[CandidateStation]` | list | 候选站点（含评分） |
| `scored_candidates` | `list[CandidateStation]` | list | 已评分的候选站点 |
| `decision` | `Optional[GraphDecision]` | None | 最终决策输出 |
| `errors` | `list[str]` | list | 执行过程中的错误消息 |

## 节点规格（共5个节点）

### 节点 1: AddressAnalysisNode
- **文件**：`nodes/AddressAnalysisNode.py`
- **读写**：读取 `raw_address`，写入 `address_info`, `errors`
- **使用 LLM**：是，使用 `create_react_agent`，配合高德 MCP 工具 `maps_geo` 进行地理编码
- **系统提示**：`system_prompt_config.chat_address_analysis_message`
- **结果解析**：`parse_agent_response()`，解析为 AddressInfo
- **签名**：`async def process(state: GraphState) -> dict`

### 节点 2: ServiceScopeQueryNode
- **文件**：`nodes/ServiceScopeQueryNode.py`
- **读写**：读取 `address_info`，写入 `service_scopes`, `adjacent_scopes`, `errors`
- **使用 LLM**：否
- **行为**：
  1. 有有效坐标时，调用 `query_service_scope_list(longitude, latitude, station_type)` 获取直接覆盖站点
  2. 调用 `query_adjacent_service_scope_list(...)` 获取相邻站点
  3. 映射为 `StationInfo` 对象，对相邻站点调用 `query_organ_by_id(bid)` 补充信息
- **工具**：见 `tools/ServiceScopeTools.py` 和 `tools/TransportTools.py`
- **签名**：`async def process(state: GraphState) -> dict`

### 节点 3: StationScorerNode
- **文件**：`nodes/StationScorerNode.py`
- **读写**：读取 `service_scopes`, `adjacent_scopes`, `address_info`，写入 `candidates`
- **使用 LLM**：否
- **行为**：合并直接+相邻站点，调用 `StationScoreCalculator().calculate(station)` 评分，包装为 `CandidateStation`，按总分降序排序
- **签名**：`async def process(state: GraphState) -> dict`

### 节点 4: StationRecommenderNode
- **文件**：`nodes/StationRecommenderNode.py`
- **读写**：读取 `candidates`, `address_info`，写入 `scored_candidates`, `decision`
- **使用 LLM**：是（用于推理 + 原因代码生成）
- **行为**：
  1. 构建事实提示（地址、候选站点及评分详情），使用 `create_react_agent`，系统提示来自 `system_prompt_config.chat_station_fact_message`
  2. LLM 输出结构化响应：recommended_bid, decision_confidence, manual_review, reason_codes, recommendation_text, risk_summary
  3. 传递评分规则和原因代码给 LLM 供推理
  4. 检查人工审核条件覆盖决策
- **签名**：`async def process(state: GraphState) -> dict`

### 节点 5: ReportGenerationNode
- **文件**：`nodes/ReportGenerationNode.py`
- **读写**：读取 `decision`, `candidates`, `address_info`，更新 `decision.recommendation_text`, `decision.risk_summary`
- **使用 LLM**：是，使用 `create_react_agent`，系统提示来自 `system_prompt_config.chat_reason_generation_message`
- **行为**：生成精炼的、人类可读的中文推荐报告
- **签名**：`async def process(state: GraphState) -> dict`

## 文件：`GraphState.py`

参考上文的 GraphState 字段表定义 `TypedDict`，从 `domain.models` 和 `domain.enums` 导入类型。

## 文件：`GraphRouters.py`

定义条件路由函数：

1. `route_after_address_analysis(state)`：有有效坐标→`"query_service_scopes"`，否则→`"error_handler"`（添加错误并路由到报告生成）
2. `route_after_scoring(state)`：有候选→`"recommend_station"`，否则→`"no_candidates"`（设置无覆盖决策）
3. `route_after_recommendation(state)`：始终→`"generate_report"`

## 文件：`RecommendationGraphBuilder.py`

`RecommendationGraphBuilder.build() -> CompiledStateGraph`：
- 创建 `StateGraph(GraphState)`
- 添加5个节点，设置入口为 `"address_analysis"`
- 边：address_analysis → (条件) → service_scope_query/error → station_scorer → (条件) → station_recommender/no_candidates → report_generation
- 节点名称：`"address_analysis"`, `"service_scope_query"`, `"station_scorer"`, `"station_recommender"`, `"report_generation"`

## 文件：`nodes/__init__.py`

导出5个节点类。

---

## 重要约束

1. 输出完整、可直接运行的代码，包含所有 import
2. 代码使用英文，业务逻辑描述允许使用中文注释
3. 所有节点 process 方法使用 `async`
4. 所有 LLM 调用使用 `create_react_agent` 配合 `response_format` 实现结构化输出
5. 导入模式：
   - `from langgraph.graph import StateGraph, START, END`
   - `from langchain.agents import create_react_agent`
   - `from agent.mcp import mcp_service`
   - `from agent.prompts import system_prompt_config`
   - `from agent.BaseAgent import parse_agent_response`
6. GraphBuilder 入口点应可复用（在 agent 初始化时调用一次）
7. 节点类通过构造函数接受依赖（tools, llm, calculator 等）
```

### 5.3.6. Agent 主类与注册

参考提示词：

```
你需要创建 ServiceScopeAgent 类，该类包装 LangGraph 推荐工作流，并将其注册到 Agent 系统中。

参考 `agent/transport/CostFactorAgent.py` 的实现模式（继承 BaseAgent，init_llm -> init -> execute_one_shot 流程）。

## 需要创建的内容

### 文件 1：`agent/service_scope/ServiceScopeAgent.py`

创建 `ServiceScopeAgent(BaseAgent)`：

- **Agent ID**: 1007
- **`is_streaming()`**：返回 `False`
- **`__init__`**：存储 `provider`，初始化 `self.graph: Optional[CompiledStateGraph] = None`
- **`async init()`**：
  1. `super().init_llm(self.provider)`
  2. `amap_tools = await mcp_service.get_tools("amap_mcp")`
  3. `self.graph = RecommendationGraphBuilder.build()`
  4. 存储 `amap_tools` 和 `self.llm` 供节点使用
- **`async execute_one_shot(question, session_id, user_token)`**：
  1. `question` 是原始地址字符串
  2. 构建初始 GraphState：`{"raw_address": question, "station_type": StationType.ORGANIZATION}`
  3. 调用图：`result = await self.graph.ainvoke(initial_state)`
  4. 从结果中提取 `decision`，转换为 JSON 可序列化字典（参考 CostFactorAgent 的返回模式，使用 `JsonUtil.to_str()`）
  5. 返回结构包含：requestId, recommendedStation, candidateStations, decisionConfidence, manualReview, reasonCodes, recommendationText, riskSummary, reasons, errors
  6. 用 try/except 包裹，异常时返回错误结构
- **`session_detail` 和 `delete_session`**：抛出 `NotImplementedError`
- 创建**全局实例**：`service_scope_agent = ServiceScopeAgent()`

### 文件 2：`agent/service_scope/__init__.py`

```python
from .ServiceScopeAgent import service_scope_agent
```

### 文件 3：更新 `agent/Agents.py`

添加导入和注册：`service_scope_agent.id(): service_scope_agent  # 1007`

### 文件 4：更新 `common/Common.py`

无需修改。`application.yml` 中的 prompt 配置（address-analysis、station-fact、reason-generation）已在 `SystemPromptConfig.py` 中定义为对应常量。

---

## 重要约束

1. 输出完整、可直接运行的代码文件，包含所有 import
2. 遵循与 CostFactorAgent 完全相同的模式
3. `execute_one_shot` 返回值必须为 JSON 字符串
4. JSON 结构必须符合 Java 端 `ServiceScopeResponse.java` 的期望
5. 处理边界情况：无候选站点时仍返回有效响应，包含空候选列表和适当原因代码
6. 包含 try/except 错误处理
```

## 5.4. Java集成

参考提示词：

```
你需要为服务范围推荐功能创建 Java 端集成，将 `ScopeController` 端点通过 Feign 连接到 Python Agent Server。

## 现有参考类（直接查看对应文件）

- `AgentServerClient.java` — Feign 客户端，已存在 `/chat` 接口（见 `chain-cloud-ms-aigc-service/.../feign/AgentServerClient.java`）
- `ChatRequestDTO.java` — 请求 DTO（含 question/sessionId/userToken/agentId）
- `ServiceScopeResponse.java` — 响应 DTO（见 `chain-cloud-ms-domain/.../domain/ServiceScopeResponse.java`）
- `CostFactorServiceImpl.java` — 参考实现模式（见 `chain-cloud-ms-aigc-service/.../service/impl/CostFactorServiceImpl.java`）
- `ScopeController.java` — 待实现的端点（见 `chain-cloud-ms-service-scope-service/.../controller/ScopeController.java`），已有 `recommendAgency` 方法骨架

## 实现方案

按以下步骤创建，遵循与 CostFactorServiceImpl 相同的模式：

### 步骤 1：在 aigc 模块创建 `ServiceScopeService` 接口和实现
- 接口：`com.itheima.ms.aigc.service.ServiceScopeService`，方法 `recommendAgency(String address)`
- 实现：类似 `CostFactorServiceImpl`，注入 `AgentServerClient`，agentId=1007 从 `application.yml` 读取

### 步骤 2：在 aigc 模块创建 `ServiceScopeAgentController`
- `@RequestMapping("/aigc/scope")`，`@GetMapping("/recommend")`，调用 `serviceScopeService.recommendAgency(address)`

### 步骤 3：在 api 模块暴露 Feign 接口（或复用现有 `AIGCFeign`）
- `@FeignClient("chain-cloud-ms-aigc-service")`，`@GetMapping("/aigc/scope/recommend")`

### 步骤 4：实现 `ScopeController.recommendAgency`
- 注入 `AIGCScopeFeign`，调用 `feign.recommend(address)`，返回 `ResponseEntity.ok(response)`

### 步骤 5：更新 aigc 的 `application.yml`
```yaml
agent:
  service:
    scope: 1007
```

## 重要约束

1. 输出完整的 Java 文件，包含正确的包声明和导入
2. 使用 Lombok（@Data, @Builder, @RequiredArgsConstructor, @Slf4j）
3. 使用 `com.alibaba.fastjson.JSON.parseObject` 进行 JSON 反序列化
4. 添加适当的 Swagger 注解（@Api, @ApiOperation）
5. 遵循与 `CostFactorServiceImpl` / `RiskControlController` 完全相同的模式
6. agentId 值应来自 `application.yml` 配置，而非硬编码
7. 添加适当的空值检查和错误处理
```

测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780373887944-e96775ba-aabe-4a0c-baaa-7fab8420c129.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_38%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 6. 每日作业

## 6.1. 作业一：阅读代码

**难度系数：**★★☆☆☆

**描述：**阅读订单微服务中的下单时定位起点、终点机构的逻辑。

**提示：**关键代码在 `com.itheima.ms.oms.service.impl.OrderServiceImpl#getAgencyId`

## 6.2. 作业二：优化智能体推荐网点性能

**难度系数：**★★★★☆

**描述：**在前面实现【AI智能推荐最优网点】功能中，经过测试会发现，请求过程是非常慢的，我们希望对这个接口进行性能的优化，提升接口的响应。方案自定，基于AI实现。

# 7. 面试连环问

**面试官问：**

- MongoDB存储的数据结构与MySQL存储的数据结构有什么区别？
- 为什么会使用到MongoDB？MongoDB中如何存储坐标位置数据？如何实现附近的人查询？
- 用户下单后如何确定为其服务的快递员？如何确定起点、终点的机构？
- 作业范围如果不使用MongoDB，还可以使用其他技术实现吗？
- 你简历中写的智能推荐网点是什么意思？怎么实现的？“智能”体现在哪里？有做什么优化吗？
