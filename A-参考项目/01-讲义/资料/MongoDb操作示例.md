# MongoDB 操作示例（摘自 day08）

对齐课程环境：**`cc-mongodb` → 镜像 `mongo:4.4`（实测 `v4.4.11`）**。  
全文只写 **mongo Shell 命令**（容器内是 legacy `mongo`，不是 `mongosh`）。

```bash
docker exec -it cc-mongodb /bin/bash
mongo -u "cc" -p "123321" --authenticationDatabase "admin"
```

Studio 3T：`mongodb://cc:123321@192.168.150.101:27017/admin`

**体例：** 每节「语法 → 特点 → 示例」。示例内用 `//` 解释每一行在干什么。  
讲义出现过的写法都保留；4.4 更推荐的写法会注明。

| 讲义写法 | 4.4 推荐 | 说明 |
| --- | --- | --- |
| `insert` / `save` | `insertOne` / `insertMany` | `save` 已废弃，勿新写 |
| `update` | `updateOne` / `updateMany` / `replaceOne` | 旧 `update` 默认只改 1 条 |
| `remove` | `deleteOne` / `deleteMany` | 讲义已提示官方推荐 delete* |
| `find().count()` | `countDocuments()` | 旧 count 不推荐 |

---

# 1. 基本概念（对照 SQL）

| SQL | MongoDB | 说明 |
| --- | --- | --- |
| database | database | 数据库 |
| table | collection | 集合 |
| row | document | 文档（BSON，类似 JSON） |
| column | field | 字段 |
| index | index | 索引 |
| primary key | `_id` | 默认 `ObjectId` |

说明：普通查询 **没有 SQL 式 JOIN**；多表关联要用聚合 `$lookup`（入门阶段可不展开）。

---

# 2. 库 / 集合

**语法：**

```text
show dbs
use <库名>
show tables
show collections
db.<集合>.drop()
db.dropDatabase()
```

**特点：**

- `use` 只切换当前库；**有写入后**才真正出现在 `show dbs`
- `show tables` 与 `show collections` 同义
- 删库前必须先 `use` 到目标库

**示例：**

```javascript
show dbs                          // 列出当前实例里已有的库
use testdb                        // 切换到 testdb（此时库可能还不存在）
db.user.insert({id:1, name:'zhangsan'})  // 首次写入 → 自动创建库和集合
show dbs                          // 此时应能看到 testdb
show tables                       // 查看集合（旧别名）
show collections                  // 查看集合（推荐）
db.user.drop()                    // 删除 user 集合，成功返回 true
use testdb                        // 删库前先切到目标库
db.dropDatabase()                 // 删除当前库 testdb
```

---

# 3. 新增

**语法：**

```javascript
db.<集合>.insert(<document>)                 // 讲义
db.<集合>.save(<document>)                   // 讲义（已废弃）
db.<集合>.insertOne(<document>)              // 4.4 推荐
db.<集合>.insertMany([ <document>, ... ])    // 4.4 推荐
```

**特点：**

- 存储结构为 **BSON**（Binary JSON）
- 默认生成 `_id`（`ObjectId`，自动建索引），也可自定义
- `ObjectId` 12 字节：时间戳 + 机器标识 + 进程号 + 计数器
- **不要再用 `save()`**

**示例：**

```javascript
// 讲义写法：插入一条文档
db.user.insert({id:1, username:'zhangsan', age:20})

// 推荐：插入一条
db.user.insertOne({id:2, username:'lisi', age:25})

// 推荐：一次插入多条
db.user.insertMany([
  {id:3, username:'wangwu', age:22},
  {id:4, username:'zhaoliu', age:22}
])

db.user.find()   // 查看刚才插入的全部文档（含自动生成的 _id）
```

---

# 4. 更新

**语法：**

```javascript
// 讲义语义（注意：第三参必须是对象 {}，不是数组 []）
db.<集合>.update(
  <query>,
  <update>,
  {
    upsert: <boolean>,
    multi: <boolean>,
    writeConcern: <document>
  }
)

// 4.4 推荐
db.<集合>.updateOne(<query>, { $set: { <字段>: <值> } }, { upsert: <boolean> })
db.<集合>.updateMany(<query>, { $set: { <字段>: <值> } })
db.<集合>.replaceOne(<query>, <完整文档>)
```

**特点：**

- `query`：条件（≈ SQL WHERE）
- `update`：常用 `$set`；**不要**直接写 `{age:25}`，否则整文档替换、其它字段丢失
- `upsert`：无匹配是否插入，默认 `false`
- `multi`：是否更新多条，默认 `false`（只改第 1 条）
- 更新不存在的字段 → 新增该字段

**示例：**

```javascript
// 只改 age，其它字段保留（正确）
db.user.update({id:1}, {$set:{age:22}})

// 不用 $set：整篇换成只有 age，username 等会丢（错误示范）
db.user.update({id:1}, {age:25})

// 字段 sex 原本没有 → 会新增该字段
db.user.update({id:2}, {$set:{sex:1}})

// 条件匹配不到任何人 → 默认什么也不插
db.user.update({id:3}, {$set:{sex:1}})

// 第三参 true = upsert：没有就插入一条
db.user.update({id:3}, {$set:{sex:1}}, true)

// 4.4 推荐：改一条
db.user.updateOne({id:1}, {$set:{age:22}})

// 4.4 推荐：改所有 age>=20 的文档
db.user.updateMany({age:{$gte:20}}, {$set:{vip:true}})

// 4.4 推荐：upsert 写法
db.user.updateOne({id:9}, {$set:{sex:1}}, {upsert:true})
```

---

# 5. 删除

**语法：**

```javascript
// 讲义
db.<集合>.remove(
  <query>,
  {
    justOne: <boolean>,
    writeConcern: <document>
  }
)

// 讲义已推荐 / 4.4 推荐
db.<集合>.deleteOne(<query>)
db.<集合>.deleteMany(<query>)
```

**特点：**

- `justOne:true` → 只删 1 条；默认删全部匹配
- `remove({})` / `deleteMany({})` → 清空集合
- 新代码优先 `deleteOne` / `deleteMany`

**示例：**

```javascript
db.user.remove({age:25})       // 删掉所有 age=25 的文档
db.user.remove({age:22}, true) // justOne：只删匹配到的第 1 条
db.user.remove({})             // 清空集合（集合还在，数据没了）

db.user.deleteOne({id:1})      // 推荐：按条件删 1 条
db.user.deleteMany({})         // 推荐：清空集合
```

---

# 6. 查询

**语法：**

```javascript
db.<集合>.find([query], [fields])
db.<集合>.find().pretty()
db.<集合>.find().limit(n).skip(m)
db.<集合>.find().sort({ <字段>: 1 | -1 })
db.<集合>.countDocuments(<query>)   // 4.4 推荐
db.<集合>.find().count()            // 讲义写法，不推荐
```

**特点：**

- `query` 可选；`fields` 投影（要哪些字段）
- 多条件并列 = AND；`$or` = OR
- `sort`：`1` 正序，`-1` 倒序

**条件对照（讲义）：**

| 操作 | 格式 | 约等于 SQL |
| --- | --- | --- |
| 等于 | `{key:value}` | `=` |
| 小于 | `{key:{$lt:v}}` | `<` |
| 小于或等于 | `{key:{$lte:v}}` | `<=` |
| 大于 | `{key:{$gt:v}}` | `>` |
| 大于或等于 | `{key:{$gte:v}}` | `>=` |
| 不等于 | `{key:{$ne:v}}` | `!=` |

**示例：**

```javascript
// 准备测试数据
db.user.insert({id:1, username:'zhangsan', age:20})
db.user.insert({id:2, username:'lisi', age:21})
db.user.insert({id:3, username:'wangwu', age:22})
db.user.insert({id:4, username:'zhaoliu', age:22})

db.user.find()                              // 查全部
db.user.find({}, {id:1, username:1})        // 投影：只要 id、username（默认还带 _id）
db.user.find().count()                      // 讲义计数（不推荐）
db.user.countDocuments({})                  // 推荐计数
db.user.find({id:1})                        // 等值：id=1
db.user.find({age:{$lte:21}})               // age <= 21
db.user.find({age:{$lte:21}, id:{$gte:2}})  // AND：两个条件同时成立
db.user.find({$or:[{id:1},{id:2}]})         // OR：id=1 或 id=2
db.user.find().limit(2).skip(1)             // 分页：跳过 1 条，再取 2 条
db.user.find().sort({id:-1})                // 按 id 倒序（-1 倒序，1 正序）
```

---

# 7. 索引

讲义列出的索引类型：

| 类型 | 说明 | 课程要求 |
| --- | --- | --- |
| 单字段 Single Field | 单字段升/降序 | **必会** |
| 复合 Compound | 多字段，注意顺序与方向 | 了解 |
| 多键 Multikey | 数组字段每个元素 | 了解 |
| 全文 Text | 字符串；中文分词弱，常用 ES | 了解 |
| **地理空间 Geospatial** | `2dsphere`（球面）/ `2d`（平面） | **`2dsphere` 必会** |
| 哈希 Hashed | 只支持等值，不支持范围 | 了解 |

## 7.1. 单字段索引

**语法：**

```javascript
db.<集合>.createIndex({ "<字段名>": <排序方式> })   // 1 升序，-1 降序
db.<集合>.getIndexes()
db.<集合>.totalIndexSize()
db.<集合>.dropIndex("<索引名>")
db.<集合>.dropIndexes()
```

**特点：**

- `dropIndexes()` 删除除 `_id` 外的索引
- `totalIndexSize()` 单位：字节

**示例：**

```javascript
db.user.createIndex({"username":1})   // 给 username 建升序索引
db.user.insert({id:1, username:'zhangsan', age:20})
db.user.insert({id:2, username:'lisi', age:22})
db.user.getIndexes()                  // 查看当前集合有哪些索引
db.user.totalIndexSize()              // 索引占用多少字节
db.user.dropIndex("username_1")       // 按索引名删除（默认名 username_1）
db.user.dropIndexes()                 // 删掉除 _id 外的全部索引
```

## 7.2. 地理空间索引（2dsphere）

见下一节「地理空间查询」——索引是 geo 查询的前置条件，与查询算子放在一起讲。

---

# 8. 地理空间查询（Geo）

作业范围场景：范围是 **Polygon**，下单位置是 **Point**，靠 **`2dsphere` + geo 算子** 做匹配 / 附近查询。

坐标约定：**`[longitude, latitude]`（经度在前，纬度在后）**。

## 8.1. GeoJSON 类型（讲义）

| 类型 | 含义 | coordinates 要求 |
| --- | --- | --- |
| Point | 坐标点 | 单个位置 |
| MultiPoint | 多个点 | 位置数组 |
| LineString | 线 | ≥2 个位置 |
| MultiLineString | 多线 | LineString 数组 |
| **Polygon** | **多边形** | LinearRing 数组；**必须闭环**（首尾相同） |
| MultiPolygon | 多个多边形 | Polygon 数组 |
| GeometryCollection | 几何集合 | geometries 集合 |

课程重点：**Point**、**Polygon**。

## 8.2. 创建 2dsphere 索引

**语法：**

```javascript
db.<集合>.createIndex({ "<字段名>": "2dsphere" })
```

**特点：**

- `2dsphere`：球面（课程用）；`2d`：平面
- geo 查询（`$geoIntersects` / `$near` 等）**必须先建**对应字段的 `2dsphere`
- Polygon 的 `coordinates` 形如：`[ [ [x,y], [x,y], ..., 回到起点 ] ]`

**示例：**

```javascript
db.user.createIndex({"loc":"2dsphere"})  // loc 字段按球面地理索引

// Point：北京海淀附近（讲义入门工程坐标）
db.user.insert({
  id:3, username:'wangwu', age:21,
  loc:{ type:"Point", coordinates:[116.343847, 40.060539] }
})
// Point：上海浦东附近（讲义入门工程坐标）
db.user.insert({
  id:4, username:'zhaoliu', age:23,
  loc:{ type:"Point", coordinates:[121.612112, 31.034633] }
})

db.scope.createIndex({"polygon":"2dsphere"})
```

## 8.3. `$geoIntersects`（geo 相交查询）

**语法：**

```javascript
{
  <地理字段>: {
    $geoIntersects: {
      $geometry: {
        type: "Point" | "Polygon" | ...,
        coordinates: ...
      }
    }
  }
}
```

**特点：**

- 属于 **地理空间查询** 算子（不是普通条件查询）
- `$geometry` 指定参与相交的几何
- 用途 ①：点是否落在多边形内（下单点 → 作业范围）
- 用途 ②：多边形与多边形是否相交（相邻范围）
- 字段须有 `2dsphere` 索引

坐标来源：day08 相邻网点单测 / 项目落库样例（北京昌平一带真实 WGS84）。

**示例（点落在作业范围内）：**

```javascript
// 昌平「当前网点」作业范围（覆盖测试点 116.005, 40.005）
db.scope.insert({
  bid: 1001,
  name: "昌平区某营业部",
  type: 1,
  polygon: {
    type: "Polygon",
    coordinates: [[
      [116.000, 40.000],
      [116.010, 40.000],
      [116.010, 40.010],
      [116.000, 40.010],
      [116.000, 40.000]
    ]]
  }
})

// 与上一范围有重叠的相邻营业部（day08 相交用例）
db.scope.insert({
  bid: 1002,
  name: "昌平区相邻营业部",
  type: 1,
  polygon: {
    type: "Polygon",
    coordinates: [[
      [116.008, 40.002],
      [116.018, 40.002],
      [116.018, 40.012],
      [116.008, 40.012],
      [116.008, 40.002]
    ]]
  }
})

// 用户下单点：116.005, 40.005 → 落在 bid=1001 内（也可能与 1002 相交区域有关）
db.scope.find({
  polygon: {
    $geoIntersects: {
      $geometry: { type: "Point", coordinates: [116.005, 40.005] }
    }
  }
})

// 定泗路网点附近坐标（Neo4j 讲义：定泗路约 116.372, 40.118）
// 若不在上面两个小矩形内，结果为空——说明必须用真实作业范围数据
db.scope.find({
  polygon: {
    $geoIntersects: {
      $geometry: { type: "Point", coordinates: [116.372128, 40.117652] }
    }
  }
})
```

**示例（业务集合：机构 type=1）：**

```javascript
// 查：哪些机构作业范围盖住了坐标 116.005, 40.005（day08 单测点）
db.cc_service_scope.find({
  type: 1,   // 1=机构，2=快递员
  polygon: {
    $geoIntersects: {
      $geometry: { type: "Point", coordinates: [116.005, 40.005] }
    }
  }
})
```

**示例（多边形相交 / 相邻范围）：**

```javascript
// 用「当前网点」多边形，找与它相交的其它机构（排除自身 bid=1001）
db.cc_service_scope.find({
  type: 1,
  bid: { $nin: [ NumberLong("1001") ] },
  polygon: {
    $geoIntersects: {
      $geometry: {
        type: "Polygon",
        coordinates: [[
          [116.000, 40.000],
          [116.010, 40.000],
          [116.010, 40.010],
          [116.000, 40.010],
          [116.000, 40.000]
        ]]
      }
    }
  }
})
```

## 8.4. `$near` / `$nearSphere`（geo 按距离排序）

**语法：**

```javascript
// $near（课程主用）
{
  <地理字段>: {
    $near: {
      $geometry: { type: "Point", coordinates: [116.372128, 40.117652] },
      $maxDistance: 20000,  // GeoJSON 场景：米
      $minDistance: 0      // 可选：至少多远
    }
  }
}

// $nearSphere（GeoJSON 写法）
{
  <地理字段>: {
    $nearSphere: {
      $geometry: { type: "Point", coordinates: [116.372128, 40.117652] },
      $maxDistance: 20000,
      $minDistance: 0
    }
  }
}
```

**特点：**

- 属于 **地理空间查询** 算子
- 结果按距离由近到远排序
- **结果里没有距离字段**（要距离用聚合 `$geoNear`）
- GeoJSON 场景必须使用 `2dsphere` 索引
- 不能用在 `$or` / `$nor` 等复杂嵌套里（限制较多）
- 查询点必须是 **Point**；若文档字段是 **Polygon**，MongoDB 按该几何的 **质心（centroid）** 算距离（4.4 实测可用）
- 相邻网点数量不够时，常用 `$near` 做距离兜底

**示例：**

```javascript
// 以「北京市昌平区定泗路」网点坐标为中心（Neo4j 讲义数据），20km 内机构范围
db.cc_service_scope.find({
  type: 1,
  polygon: {
    $near: {
      $geometry: {
        type: "Point",
        coordinates: [116.37212849638287, 40.11765281246394]
      },
      $maxDistance: 20000   // 单位：米
    }
  }
}).limit(10)
```

**`$nearSphere` 与 `$near` 的区别：**

| | `$near` | `$nearSphere` |
| --- | --- | --- |
| GeoJSON + `2dsphere` | `$maxDistance` 单位是 **米** | `$maxDistance` 单位也是 **米** |
| legacy 坐标 + `2d` | 平面距离（单位随坐标） | `$maxDistance` 单位是 **弧度** |
| 课程建议 | 作业范围附近查询用 **`$near` + GeoJSON** | 与 `$near`+GeoJSON 能力接近，了解即可 |

## 8.5. 作业范围文档形态

说明：集合名以实际库为准（Spring 默认可能是类名派生；此处用讲义业务语义名 `cc_service_scope` 示意）。

```javascript
{
  bid: NumberLong("1024985257948084801"),  // 业务 id（机构或快递员）
  type: 1,                                 // 1 机构 / 2 快递员
  polygon: {
    type: "Polygon",
    coordinates: [[
      [122.96927881262751, 41.39438679629472],
      [123.44644736077568, 41.38665139838808],
      [122.96581950956487, 41.01847565352673],
      [122.52095703387289, 41.20845227421997],
      [122.4770626998801, 41.41191028775983],
      [122.96927881262751, 41.39438679629472]  // 回到起点，闭环
    ]]
  },
  created: NumberLong("1780303295830"),
  updated: NumberLong("1780303295830")
}
```

```javascript
db.cc_service_scope.createIndex({polygon:"2dsphere"})  // 业务字段 polygon 建地理索引
db.cc_service_scope.findOne({bid: NumberLong("1024985257948084801"), type:1})  // 按 bid+type 查一条
db.cc_service_scope.deleteOne({_id: ObjectId("6a1d45bf452abc5e9a7888b2")})     // 按 _id 删
db.cc_service_scope.deleteMany({bid: NumberLong("1024985257948084801"), type:1}) // 按业务键删
```

---

# 9. 速查表

| 需求 | 讲义 / 推荐写法 |
| --- | --- |
| 切库 | `use 库名` |
| 插 | `insert` / `insertOne` / `insertMany` |
| 改字段 | `update` + `$set` 或 `updateOne` |
| 删 | `remove` / `deleteOne` / `deleteMany` |
| 查 | `find` / `pretty` / `skip` / `limit` / `sort` |
| 计数 | `find().count()`（旧）/ `countDocuments()`（荐） |
| 单字段索引 | `createIndex({字段:1})` |
| 地理索引 | `createIndex({字段:"2dsphere"})` |
| geo 相交 | `$geoIntersects` + `$geometry` |
| geo 附近 | `$near` + `$maxDistance`（米） |

主讲义：`day08-AI集成：作业范围微服务.md`。
