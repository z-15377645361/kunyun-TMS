# Neo4j / Cypher 核心语法

---

# 1. 数据库（Database）

先分清：**Database（库）** 和 **图里的节点/关系** 不是一层概念。

- 一个 Neo4j 实例里可以有多个 **database**
- **一个 database 里是一整张图**（节点 + 关系都在这个库中）
- Browser 里执行的 Cypher，默认打在**当前选中的库**上；不是“自动选某个业务子图”

## 1.1. 默认有哪些库

| 库名       | 作用                                         |
| -------- | ------------------------------------------ |
| `neo4j`  | 默认**业务库**。讲义、本资料、本地 `cc-neo4j` 导入的运输数据都在这里 |
| `system` | **系统库**，管用户、角色、库元数据等。不要往这里写业务节点            |

## 1.2. 查询数据库

### 语法结构

```text
SHOW DATABASES
SHOW DATABASE 库名
SHOW DEFAULT DATABASE
```

| 语句                      | 含义          | 对比 MySQL            |
| ----------------------- | ----------- | ------------------- |
| `SHOW DATABASES`        | 列出实例中全部库及状态 | ≈ `SHOW DATABASES;` |
| `SHOW DATABASE 库名`      | 查看某一个库的详情   | ≈ 查单个 schema 信息     |
| `SHOW DEFAULT DATABASE` | 查看默认业务库是谁   | 无直接对应；多指默认连上的库      |

### 示例 1：查全部库

```cypher
SHOW DATABASES
```

逐词解释：

| 单词          | 解释          |
| ----------- | ----------- |
| `SHOW`      | 查询/展示元数据    |
| `DATABASES` | 所有 database |

结果里常见列：`name`（库名）、`currentStatus`（如 `online`）、`default`（是否默认库）、`home`（当前用户 home 库）等。

### 示例 2：查指定库

```cypher
SHOW DATABASE neo4j
```

逐词解释：

| 单词              | 解释                     |
| --------------- | ---------------------- |
| `SHOW DATABASE` | 查单个库（注意是单数 `DATABASE`） |
| `neo4j`         | 要查看的库名                 |

### 示例 3：查默认库

```cypher
SHOW DEFAULT DATABASE
```

逐词解释：确认默认业务库名称；课上一般是 `neo4j`。

## 1.3. 带冒号和不带冒号的区别（重要）

Neo4j Browser 输入框里能跑两类东西，**绝不能混**：

| 类型             | 要不要冒号       | 是什么                            | 例子                                                    |
| -------------- | ----------- | ------------------------------ | ----------------------------------------------------- |
| **Cypher**     | **不加** `:`  | 图查询/写库语言，发给 Neo4j 服务器执行        | `SHOW DATABASES`、`USE neo4j`、`MATCH ...`、`CREATE ...` |
| **Browser 命令** | **必须加** `:` | 只作用于网页客户端（切库、清屏、帮助等），不是 Cypher | `:use neo4j`、`:clear`、`:help`                         |

对照记忆：

```text
SHOW DATABASES      ✅ Cypher，查有哪些库
:SHOW DATABASES     ❌ 错误（不要给 Cypher 加冒号）

:use neo4j          ✅ Browser 命令，切换当前编辑器绑定的库
USE neo4j           ✅ Cypher，在查询里指定后续语句落在哪个库
use neo4j           ❌ 关键字一般应大写习惯写成 USE；且这不是 :use
```

说明：

- **查库、建库、增删改查图数据** → 一律走 Cypher，**前面不加冒号**
- **只想在 Browser 里切换当前库** → 可用顶部下拉框，或输入 **`:use 库名`**
- MySQL 客户端没有这套“冒号命令”；这里的 `:use` 更像客户端自己的快捷指令

## 1.4. 切换 / 指定当前库

### 语法结构

```text
// 方式一：Browser 命令（有冒号）——只改客户端当前库
:use 库名

// 方式二：Cypher（无冒号）——在本段查询中指定库
USE 库名
后续 Cypher...

// 方式三：Browser 顶部 Database 下拉框（最省事）
```

### 示例

```cypher
USE neo4j
MATCH (n)
RETURN count(n) AS total
```

逐词解释：

| 单词          | 解释                          | 对比 MySQL                |
| ----------- | --------------------------- | ----------------------- |
| `USE`       | Cypher：指定后面语句落在哪个库（**无冒号**） | ≈ `USE dbname;`         |
| `neo4j`     | 库名，默认业务库                    | 像 MySQL 里的某个 database 名 |
| `MATCH (n)` | 匹配**当前库**全部节点               | ≈ 全库统计，无“表”概念           |
| `count(n)`  | 统计节点个数                      | ≈ `COUNT(*)`            |

若用 Browser 命令切换，则单独执行（注意有冒号）：

```text
:use neo4j
```

说明：选错库会像“没数据”。课内请始终确认当前库是 `neo4j`。

## 1.5. 创建 / 删除库

### 语法结构

```text
CREATE DATABASE 库名 [IF NOT EXISTS]
DROP DATABASE 库名 [IF EXISTS]
```

### 示例

```cypher
CREATE DATABASE transport IF NOT EXISTS
```

逐词解释：

| 单词                | 解释          | 对比 MySQL                |
| ----------------- | ----------- | ----------------------- |
| `CREATE DATABASE` | 新建一个空业务库    | ≈ `CREATE DATABASE ...` |
| `transport`       | 新库名         | 自定义                     |
| `IF NOT EXISTS`   | 已存在则跳过，避免报错 | MySQL 同名子句              |

```cypher
DROP DATABASE transport IF EXISTS
```

| 单词              | 解释              | 对比 MySQL              |
| --------------- | --------------- | --------------------- |
| `DROP DATABASE` | 删除整个库（库内图数据一起没） | ≈ `DROP DATABASE ...` |
| `IF EXISTS`     | 不存在则跳过          | MySQL 同名子句            |

说明：

- 多库在 **Enterprise** 更完整；**Community** 课上环境通常就用默认 `neo4j`
- 建库一般需要管理员权限
- 本课程**没有**另建库；运输图全部在 `neo4j`

## 1.6. 多业务时怎么隔离（了解）

同一库里可以放多种业务数据，靠 **标签 / 属性** 区分查询范围，例如 `MATCH (n:AGENCY)`。

企业若有多套独立业务图，常见做法：

| 方式         | 做法                                |
| ---------- | --------------------------------- |
| 同库区分       | 不同标签、或 `biz` / `tenantId` 属性      |
| 多 database | `CREATE DATABASE xxx` 后 `USE xxx` |
| 多实例        | 多个 Neo4j 容器/集群，物理隔离               |

课内结论：**讲义 + 本地导入 = 默认库 `neo4j` 一张图**；用标签（`OLT`/`TLT`/`AGENCY`）圈业务范围，而不是先选“图名”。

---

# 2. 图模型四要素

Neo4j 用 **节点、标签、关系、属性** 存图。示例链路：

`新龙城营业部 → 昌平区转运中心 → 北京市转运中心`

| 颜色  | 要素  | 图中是什么                          |
| --- | --- | ------------------------------ |
| 蓝色  | 节点  | 圆圈实体                           |
| 绿色  | 标签  | 分类徽章（`AGENCY` / `TLT` / `OLT`） |
| 红色  | 关系  | 有向连线（`IN_LINE` / `OUT_LINE`）   |
| 橙色  | 属性  | 键值对（`bid`、`name`、`cost`…）      |

![](https://2026-bucket.oss-cn-wuhan-lr.aliyuncs.com/marktext/2026/11/14/20261114043408446_d0a7a2e674b14139a1e1d9d5b37a1ea7.svg)

## 2.1. 节点

### 语法结构

```text
(变量名)
(变量名:标签)
(变量名:标签 {属性名: 属性值, ...})
()
```

| 符号      | 含义                   |
| ------- | -------------------- |
| `()`    | 表示一个节点               |
| 变量名     | 给节点起名，后面用 `变量.属性` 取值 |
| `:标签`   | 节点类型（分类）             |
| `{...}` | 属性 Map（键值对）          |

### 示例

![](https://2026-bucket.oss-cn-wuhan-lr.aliyuncs.com/marktext/2026/11/14/20261114043410033_74a7fed016784ca2b58a231edf6d06bf.svg)

```cypher
(n)
(n:AGENCY)
(n:AGENCY {name: "航头营业部"})
```

逐词解释：

| 写法                | 解释                    |
| ----------------- | --------------------- |
| `(n)`             | 圆括号=节点；`n`=变量名，匹配任意节点 |
| `(n:AGENCY)`      | `:` 后面是标签；只要营业部       |
| `{name: "航头营业部"}` | 属性过滤：`name` 键等于该字符串   |

## 2.2. 标签

### 语法结构

```text
:标签名
```

写在节点里：`(变量:标签名)`。课程三类标签：

| 标签       | 单词含义                | 业务含义   |
| -------- | ------------------- | ------ |
| `AGENCY` | 机构/网点               | 营业部    |
| `TLT`    | Two Level Transport | 二级转运中心 |
| `OLT`    | One Level Transport | 一级转运中心 |

### 示例

![](https://2026-bucket.oss-cn-wuhan-lr.aliyuncs.com/marktext/2026/11/14/20261114043411462_4cf0a296c6dd44ebb2a714ed9ff44d89.svg)

```cypher
MATCH (n:AGENCY) RETURN n
```

逐词解释：

| 单词           | 解释                         |
| ------------ | -------------------------- |
| `MATCH`      | 按模式匹配（查找）                  |
| `(n:AGENCY)` | 找带 `AGENCY` 标签的节点，绑到变量 `n` |
| `RETURN`     | 返回结果                       |
| `n`          | 返回整个节点                     |

## 2.3. 关系

### 语法结构

```text
-[变量:关系类型]->
<-[变量:关系类型]-
-[:关系类型 {属性名: 值}]->
```

| 符号          | 含义                |
| ----------- | ----------------- |
| `-[]-`      | 关系（中间方括号）         |
| `->` / `<-` | 方向（创建时必须有方向）      |
| `:关系类型`     | 关系种类，如 `IN_LINE`  |
| 变量          | 可选；有了才能写 `r.cost` |

课程关系类型：`IN_LINE`（入线/去程）、`OUT_LINE`（出线/回程）。

### 示例

![](https://2026-bucket.oss-cn-wuhan-lr.aliyuncs.com/marktext/2026/11/14/20261114043412853_4a02efee36594900a5c14922271b4253.svg)

```cypher
-[r:IN_LINE]->
<-[r:OUT_LINE]-
-[:IN_LINE {cost: 189.7}]->
```

逐词解释：

| 写法                | 解释                  |
| ----------------- | ------------------- |
| `-[r:IN_LINE]->`  | 从左到右；`r`=关系变量；类型=入线 |
| `<-[r:OUT_LINE]-` | 从右到左；类型=出线          |
| `{cost: 189.7}`   | 关系属性：这段成本为 189.7    |

说明：上面是**模式片段**，要放进完整的 `MATCH` / `CREATE` 才可执行。

## 2.4. 属性

### 语法结构

```text
节点或关系变量.属性名
{属性名: 值, 属性名2: 值2}
```

### 示例

![](https://2026-bucket.oss-cn-wuhan-lr.aliyuncs.com/marktext/2026/11/14/20261114043414277_10e7e966046f4d0d8295fe74b434edbb.svg)

```cypher
MATCH (a:AGENCY)-[r:IN_LINE]->(t:TLT)
RETURN a.name, r.cost, t.name
```

逐词解释：

| 单词/写法            | 解释                  |
| ---------------- | ------------------- |
| `MATCH`          | 查找                  |
| `(a:AGENCY)`     | 起点：营业部，变量 `a`       |
| `-[r:IN_LINE]->` | 中间：入线关系，变量 `r`      |
| `(t:TLT)`        | 终点：二级转运，变量 `t`      |
| `RETURN`         | 投影输出                |
| `a.name`         | 取节点 `a` 的 `name` 属性 |
| `r.cost`         | 取关系 `r` 的 `cost` 属性 |
| `t.name`         | 取节点 `t` 的 `name` 属性 |

---

# 3. 读查询骨架

### 语法结构

```text
MATCH  模式
WHERE  条件
WITH   中间结果          ← 可多次；聚合后再过滤必须用 WITH
RETURN 投影
ORDER BY 排序字段
SKIP 跳过条数
LIMIT 返回条数
```

| 关键字        | 作用（类比 SQL）            |
| ---------- | --------------------- |
| `MATCH`    | 找图上的模式（≈ FROM / JOIN） |
| `WHERE`    | 过滤条件                  |
| `WITH`     | 把结果管道传给下一阶段（聚合常用）     |
| `RETURN`   | 返回（≈ SELECT）          |
| `ORDER BY` | 排序                    |
| `SKIP`     | 跳过前 N 条（≈ OFFSET）     |
| `LIMIT`    | 最多返回 N 条              |

---

# 4. CREATE（增）

### 语法结构

```text
CREATE (变量:标签 {属性...})
CREATE (变量1:标签1)-[关系变量:关系类型]->(变量2:标签2)
CREATE (...), (...), (...)-[:TYPE]->(...)     ← 同一语句内多个模式用逗号 
```

| 关键字      | 含义             |
| -------- | -------------- |
| `CREATE` | 创建（节点 / 关系）    |
| `( )`    | 节点             |
| `-[]->`  | 有向关系           |
| `RETURN` | 可选；把刚创建的东西查出来看 |

### 示例 1：创建节点

```cypher
CREATE (n:AGENCY {name: "航头营业部"})
RETURN n
```

逐词解释：

| 单词/写法             | 解释                |
| ----------------- | ----------------- |
| `CREATE`          | 执行创建              |
| `(n:AGENCY ...)`  | 新建一个营业部节点，变量名 `n` |
| `{name: "航头营业部"}` | 设置属性 `name`       |
| `RETURN n`        | 把新节点返回到结果区        |

注意：多次执行会重复创建多个同名节点。

### 示例 2：创建节点 + 关系

```cypher
CREATE (n:TLT {name: "浦东新区转运中心"})-[r:IN_LINE]->(m:OLT {name: "上海转运中心"})
RETURN n, r, m
```

逐词解释：

| 单词/写法            | 解释                       |
| ---------------- | ------------------------ |
| `(n:TLT {...})`  | 创建二级转运，变量 `n`            |
| `-[r:IN_LINE]->` | 创建入线关系，变量 `r`，方向：`n → m` |
| `(m:OLT {...})`  | 创建一级转运，变量 `m`            |
| `RETURN n, r, m` | 返回两个节点和一条关系              |

### 示例 3：反向关系

```cypher
CREATE (n:TLT {name: "浦东新区转运中心"})<-[r:OUT_LINE]-(m:OLT {name: "上海转运中心"})
RETURN n, r, m
```

逐词解释：

| 写法                | 解释                 |
| ----------------- | ------------------ |
| `<-[r:OUT_LINE]-` | 箭头在左：实际方向是 `m → n` |
| `OUT_LINE`        | 出线/回程类型            |

---

# 5. 添加测试数据

后面路径查询（定泗路 → 南汇等）都依赖这套数据。库选 `**neo4j**`。

## 5.1. 数据长什么样

```text
AGENCY（营业部）
   ↓ IN_LINE / ↑ OUT_LINE
TLT（二级转运中心）
   ↓ IN_LINE / ↑ OUT_LINE
OLT（一级转运中心） ←→ OLT（城市间干线）
```

覆盖：北京、上海、南京、太原、郑州。验收路径：

`北京市昌平区定泗路 → … → 上海市浦东新区南汇`

## 5.2. 执行前（可选清空）

```cypher
MATCH (n) DETACH DELETE n
```

逐词解释：`MATCH (n)` 匹配全部节点；`DETACH DELETE` 先删关系再删节点。

## 5.3. 构造脚本

说明：

- `(变量名:标签 {属性})`：变量名便于**同一条语句内**连线
- **同一批节点和关系写在同一条 `CREATE`（逗号连接）**；分次 Run 关系句会新建空节点
- 片区脚本用 `MATCH` 先拿到已有 `OLT`，再 `CREATE` 本片区数据

### 5.3.1. 一级转运中心 + 干线

```cypher
CREATE
  (北京市转运中心:OLT {bid: 8001, name: "北京市转运中心", address: "北京市转运中心", location: point({latitude:39.904179, longitude:116.407387})}),
  (上海市转运中心:OLT {bid: 8002, name: "上海市转运中心", address: "上海市转运中心", location: point({latitude:31.230525, longitude:121.473667})}),
  (南京市转运中心:OLT {bid: 8003, name: "南京市转运中心", address: "南京市转运中心", location: point({latitude:32.059344, longitude:118.796624})}),
  (太原市转运中心:OLT {bid: 8004, name: "太原市转运中心", address: "太原市转运中心", location: point({latitude:37.870451, longitude:112.549656})}),
  (郑州市转运中心:OLT {bid: 8005, name: "郑州市转运中心", address: "郑州市转运中心", location: point({latitude:34.745551, longitude:113.624321})}),
  (北京市转运中心)-[:IN_LINE {cost:10684.9}]->(上海市转运中心),
  (北京市转运中心)<-[:OUT_LINE {cost:10684.9}]-(上海市转运中心),
  (北京市转运中心)-[:IN_LINE {cost:8993.1}]->(南京市转运中心),
  (北京市转运中心)<-[:OUT_LINE {cost:8993.1}]-(南京市转运中心),
  (南京市转运中心)-[:IN_LINE {cost:2699.4}]->(上海市转运中心),
  (南京市转运中心)<-[:OUT_LINE {cost:2699.4}]-(上海市转运中心),
  (太原市转运中心)-[:IN_LINE {cost:3609.7}]->(郑州市转运中心),
  (太原市转运中心)<-[:OUT_LINE {cost:3609.7}]-(郑州市转运中心),
  (郑州市转运中心)-[:IN_LINE {cost:5659.7}]->(南京市转运中心),
  (郑州市转运中心)<-[:OUT_LINE {cost:5659.7}]-(南京市转运中心)
```

逐词解释（抽一句说明）：

| 写法                             | 解释          |
| ------------------------------ | ----------- |
| `北京市转运中心`                      | 变量名（同语句内引用） |
| `:OLT`                         | 一级转运标签      |
| `bid` / `name` / `address`     | 业务属性        |
| `point({latitude, longitude})` | 地理坐标函数      |
| `-[:IN_LINE {cost:...}]->`     | 去程边 + 成本    |
| `<-[:OUT_LINE {cost:...}]-`    | 回程边 + 成本    |

### 5.3.2. 北京片区

```cypher
MATCH (北京市转运中心:OLT {bid: 8001})
CREATE
  (昌平区转运中心:TLT {bid: 90001, name: "昌平区转运中心", address: "昌平区转运中心", location: point({latitude:40.220952, longitude:116.231034})}),
  (北京市昌平区新龙城:AGENCY {bid: 100260, name: "北京市昌平区新龙城", address: "龙跃苑四区3号楼底商", phone: "010-53049073,010-53576707", location: point({latitude:40.07544443596149, longitude:116.3470535709328})}),
  (北京市昌平区定泗路:AGENCY {bid: 100280, name: "北京市昌平区定泗路", address: "北七家镇定泗路苍龙街交叉口", phone: "010-86392987", location: point({latitude:40.11765281246394, longitude:116.37212849638287})}),
  (海淀区转运中心:TLT {bid: 90002, name: "海淀区转运中心", address: "海淀区转运中心", location: point({latitude:39.959893, longitude:116.2977})}),
  (北京市海淀区小营:AGENCY {bid: 100347, name: "北京市海淀区小营", address: "北京市昌平区回龙观街道金燕龙大厦停车场", phone: "010-86483817,010-86483817,010-86483817", location: point({latitude:40.06177798692319, longitude:116.32706587559049})}),
  (北京市海淀区万泉河:AGENCY {bid: 100227, name: "北京市海淀区万泉河", address: "北京市海淀区四季青镇杏石口路47号院", phone: "18521852356", location: point({latitude:39.94882822425318, longitude:116.25707017441161})}),
  (北京市昌平区新龙城)-[:IN_LINE {cost:189.7}]->(昌平区转运中心),
  (北京市昌平区新龙城)<-[:OUT_LINE {cost:189.7}]-(昌平区转运中心),
  (北京市昌平区定泗路)-[:IN_LINE {cost:166.2}]->(昌平区转运中心),
  (北京市昌平区定泗路)<-[:OUT_LINE {cost:166.2}]-(昌平区转运中心),
  (北京市海淀区小营)-[:IN_LINE {cost:116.1}]->(海淀区转运中心),
  (北京市海淀区小营)<-[:OUT_LINE {cost:116.1}]-(海淀区转运中心),
  (北京市海淀区万泉河)-[:IN_LINE {cost:36.8}]->(海淀区转运中心),
  (北京市海淀区万泉河)<-[:OUT_LINE {cost:36.8}]-(海淀区转运中心),
  (昌平区转运中心)-[:IN_LINE {cost:383.3}]->(北京市转运中心),
  (昌平区转运中心)<-[:OUT_LINE {cost:383.3}]-(北京市转运中心),
  (海淀区转运中心)-[:IN_LINE {cost:112.3}]->(北京市转运中心),
  (海淀区转运中心)<-[:OUT_LINE {cost:112.3}]-(北京市转运中心)
```

逐词解释：`MATCH ... {bid:8001}` 先找到已有北京一级转运；后面 `CREATE` 把网点/二级转运挂上去。`定泗路` 是路径示例起点。

### 5.3.3. 上海片区

```cypher
MATCH (上海市转运中心:OLT {bid: 8002})
CREATE
  (浦东新区转运中心:TLT {bid: 90003, name: "浦东新区转运中心", address: "浦东新区转运中心", location: point({latitude:31.221461, longitude:121.544346})}),
  (上海市浦东新区南汇:AGENCY {bid: 210057, name: "上海市浦东新区南汇", address: "园春路8号", phone: "18821179169", location: point({latitude:31.035240152911637, longitude:121.73459966751048})}),
  (上海市浦东新区周浦:AGENCY {bid: 210127, name: "上海市浦东新区周浦", address: "川周公路3278-8号", phone: "021-68060322", location: point({latitude:31.132409729356993, longitude:121.59815370294322})}),
  (奉贤区转运中心:TLT {bid: 90004, name: "奉贤区转运中心", address: "奉贤区转运中心", location: point({latitude:30.918406, longitude:121.473945})}),
  (上海市奉贤区东部:AGENCY {bid: 210017, name: "上海市奉贤区东部", address: "上海市奉贤区洪庙镇洪兰路351", phone: "021-57171717", location: point({latitude:30.917752751719863, longitude:121.67587819184698})}),
  (上海市奉贤区青村:AGENCY {bid: 210442, name: "上海市奉贤区青村", address: "姚家村1127号", phone: "021-57566663,021-57566606", location: point({latitude:30.916946897994983, longitude:121.57954144207972})}),
  (上海市浦东新区南汇)-[:IN_LINE {cost:275.4}]->(浦东新区转运中心),
  (上海市浦东新区南汇)<-[:OUT_LINE {cost:275.4}]-(浦东新区转运中心),
  (上海市浦东新区周浦)-[:IN_LINE {cost:111.6}]->(浦东新区转运中心),
  (上海市浦东新区周浦)<-[:OUT_LINE {cost:111.6}]-(浦东新区转运中心),
  (上海市奉贤区东部)-[:IN_LINE {cost:192.9}]->(奉贤区转运中心),
  (上海市奉贤区东部)<-[:OUT_LINE {cost:192.9}]-(奉贤区转运中心),
  (上海市奉贤区青村)-[:IN_LINE {cost:100.9}]->(奉贤区转运中心),
  (上海市奉贤区青村)<-[:OUT_LINE {cost:100.9}]-(奉贤区转运中心),
  (浦东新区转运中心)-[:IN_LINE {cost:68.0}]->(上海市转运中心),
  (浦东新区转运中心)<-[:OUT_LINE {cost:68.0}]-(上海市转运中心),
  (奉贤区转运中心)-[:IN_LINE {cost:347.4}]->(上海市转运中心),
  (奉贤区转运中心)<-[:OUT_LINE {cost:347.4}]-(上海市转运中心)
```

说明：`南汇` 是路径示例终点。奉贤与玄武 `bid` 均为 `90004`，靠 `name` 区分。

### 5.3.4. 南京片区

```cypher
MATCH (南京市转运中心:OLT {bid: 8003})
CREATE
  (玄武区转运中心:TLT {bid: 90004, name: "玄武区转运中心", location: point({latitude:32.048644, longitude:118.797779})}),
  (江苏省南京市玄武区紫金墨香苑:AGENCY {bid: 25073, name: "江苏省南京市玄武区紫金墨香苑", address: "栖霞区燕尧路100号", phone: "025-58765331,025-83241955,025-83241881", location: point({latitude:32.117016089520305, longitude:118.86319310255513})}),
  (江苏省南京市玄武区长江路:AGENCY {bid: 25023, name: "江苏省南京市玄武区长江路", address: "观音阁10号", phone: "18521133265,18695799166", location: point({latitude:32.04803554410631, longitude:118.79190455263355})}),
  (江苏省南京市玄武区紫金墨香苑)-[:IN_LINE {cost:98.0}]->(玄武区转运中心),
  (江苏省南京市玄武区紫金墨香苑)<-[:OUT_LINE {cost:98.0}]-(玄武区转运中心),
  (江苏省南京市玄武区长江路)-[:IN_LINE {cost:5.6}]->(玄武区转运中心),
  (江苏省南京市玄武区长江路)<-[:OUT_LINE {cost:5.6}]-(玄武区转运中心),
  (玄武区转运中心)-[:IN_LINE {cost:12.0}]->(南京市转运中心),
  (玄武区转运中心)<-[:OUT_LINE {cost:12.0}]-(南京市转运中心)
```

### 5.3.5. 太原片区

```cypher
MATCH (太原市转运中心:OLT {bid: 8004})
CREATE
  (小店区转运中心:TLT {bid: 90005, name: "小店区转运中心", location: point({latitude:37.736865, longitude:112.565524})}),
  (山西省太原市青龙:AGENCY {bid: 351068, name: "山西省太原市青龙", address: "长治路33号经典家园停车场内13号商铺", phone: "0351-2025888", location: point({latitude:37.83589608758359, longitude:112.56059258109424})}),
  (山西省太原市长风街:AGENCY {bid: 351045, name: "山西省太原市长风街", address: "平阳路104号省农机公司院内", phone: "18636100730", location: point({latitude:37.809964384001226, longitude:112.55299317699505})}),
  (山西省太原市青龙)-[:IN_LINE {cost:110.3}]->(小店区转运中心),
  (山西省太原市青龙)<-[:OUT_LINE {cost:110.3}]-(小店区转运中心),
  (山西省太原市长风街)-[:IN_LINE {cost:82.1}]->(小店区转运中心),
  (山西省太原市长风街)<-[:OUT_LINE {cost:82.1}]-(小店区转运中心),
  (小店区转运中心)-[:IN_LINE {cost:149.4}]->(太原市转运中心),
  (小店区转运中心)<-[:OUT_LINE {cost:149.4}]-(太原市转运中心)
```

### 5.3.6. 郑州片区

```cypher
MATCH (郑州市转运中心:OLT {bid: 8005})
CREATE
  (中原区转运中心:TLT {bid: 90006, name: "中原区转运中心", location: point({latitude:34.74828, longitude:113.612966})}),
  (河南省郑州市郑上路:AGENCY {bid: 371067, name: "河南省郑州市郑上路", address: "中原西路西四环西北角", phone: "0371-55116757,0371-68014786", location: point({latitude:34.74753024533005, longitude:113.57428550005442})}),
  (河南省郑州市颍河路:AGENCY {bid: 371086, name: "河南省郑州市颍河路", address: "航海西路与西三环交叉口向南300米路西中贸商务", phone: "19139415556", location: point({latitude:34.71593280680163, longitude:113.60398506929064})}),
  (河南省郑州市郑上路)-[:IN_LINE {cost:35.4}]->(中原区转运中心),
  (河南省郑州市郑上路)<-[:OUT_LINE {cost:35.4}]-(中原区转运中心),
  (河南省郑州市颍河路)-[:IN_LINE {cost:36.9}]->(中原区转运中心),
  (河南省郑州市颍河路)<-[:OUT_LINE {cost:36.9}]-(中原区转运中心),
  (中原区转运中心)-[:IN_LINE {cost:11.5}]->(郑州市转运中心),
  (中原区转运中心)<-[:OUT_LINE {cost:11.5}]-(郑州市转运中心)
```

## 5.4. 验收

```cypher
MATCH (n)
RETURN labels(n)[0] AS label, count(*) AS cnt
ORDER BY label
```

逐词解释：`labels(n)` 取标签列表；`[0]` 取第一个；`count(*)` 计数；`AS label` 起别名。

预期：`AGENCY` 14、`OLT` 5、`TLT` 7。

```cypher
MATCH path = (n:AGENCY)-[*..10]->(m:AGENCY)
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
RETURN count(path) AS pathCnt
```

说明：`pathCnt > 0` 表示跨城链路已通，可练第 7 节路径语法。

---

# 6. MATCH / WHERE / RETURN（查）

### 语法结构

```text
MATCH 模式
WHERE 条件表达式
RETURN 投影列表
[ORDER BY 字段 ASC|DESC]
[SKIP 整数]
[LIMIT 整数]
```

## 6.1. 基本查询

### 示例 1

```cypher
MATCH (n:AGENCY) RETURN n
```

| 单词           | 解释      |
| ------------ | ------- |
| `MATCH`      | 匹配查找    |
| `(n:AGENCY)` | 所有营业部节点 |
| `RETURN n`   | 返回节点本身  |

### 示例 2

```cypher
MATCH (n:OLT {name: "北京市转运中心"})-->(m:OLT)
RETURN n, m
```

| 写法                      | 解释            |
| ----------------------- | ------------- |
| `(n:OLT {name: "..."})` | 起点：名叫北京的一级转运  |
| `-->`                   | 出边一跳（不限定关系类型） |
| `(m:OLT)`               | 终点也必须是一级转运    |
| `RETURN n, m`           | 返回两端节点        |

### 示例 3

```cypher
MATCH (n:OLT {name: "北京市转运中心"})-[r:IN_LINE]->(m)
RETURN n, r, m
```

| 写法               | 解释                             |
| ---------------- | ------------------------------ |
| `-[r:IN_LINE]->` | 只走入线；`r` 可取 `r.cost`、`type(r)` |
| `(m)`            | 终点不限标签                         |

### 示例 4：路径变量

```cypher
MATCH p = (n:OLT {name: "北京市转运中心"})-->(m:OLT)
RETURN p
```

| 写法         | 解释                   |
| ---------- | -------------------- |
| `p =`      | 把整条路径赋给变量 `p`        |
| `RETURN p` | Browser 画链路图，而不只是两端点 |

## 6.2. WHERE 条件

### 语法结构

```text
WHERE 表达式 [AND|OR|NOT 表达式...]
```

常用：`=`、`>`、`CONTAINS`、`IS NULL`、`AND`。

### 示例

```cypher
MATCH (n:AGENCY)
WHERE n.name = "北京市昌平区定泗路"
RETURN n
```

| 单词            | 解释                 |
| ------------- | ------------------ |
| `WHERE`       | 过滤子句               |
| `n.name`      | 节点 `n` 的 `name` 属性 |
| `=`           | 等于                 |
| `"北京市昌平区定泗路"` | 字符串字面量             |

说明：简单等值也可写进模式 `(n:AGENCY {name: "..."})`；复杂条件放 `WHERE`。

## 6.3. 分页

### 语法结构

```text
RETURN ...
ORDER BY 字段 ASC|DESC
SKIP 跳过条数
LIMIT 每页条数
```

### 示例

```cypher
MATCH (n:AGENCY)
RETURN n
ORDER BY n.bid ASC
SKIP 0 LIMIT 2
```

| 单词         | 解释             |
| ---------- | -------------- |
| `ORDER BY` | 排序             |
| `n.bid`    | 按业务 id         |
| `ASC`      | 升序（`DESC` 为降序） |
| `SKIP 0`   | 跳过 0 条（第 1 页）  |
| `LIMIT 2`  | 最多 2 条         |

第 2 页：`SKIP 2 LIMIT 2`。分页务必带稳定排序键。

---

# 7. 路径查询（核心）

普通 `MATCH` 查的是「某个节点是谁」；**路径查询**查的是「从 A 到 B 怎么走」——把起点、中转点、终点以及中间的运输关系串成一整条链路（`path`）。  
本节验收主线：`北京市昌平区定泗路 → … → 上海市浦东新区南汇`。注意：**跳数最少 ≠ 成本最低**，两种策略都要会。

## 7.1. 变长深度

### 语法结构

```text
-[*]->              任意跳（慎用）
-[*2]->             恰好 2 跳
-[*1..2]->          1～2 跳
-[*..6]->           最多 6 跳
```

`*` = 变长；`a..b` = 跳数范围。

### 示例 1

```cypher
MATCH (n:OLT {name: "北京市转运中心"})-[*1..2]->(m)
RETURN n, m
```

![](https://2026-bucket.oss-cn-wuhan-lr.aliyuncs.com/marktext/2026/11/14/20261114153901093_812e7863e5a641d0bbc21d4fd77776fc.svg)

- 流程说明：从蓝色起点 `n`（北京市转运中心）沿出边走；绿色是 **1 跳** 能到的 `m`，橙色是再走一跳后的 **2 跳** `m`
- 可以看出：`[*1..2]` 不是只找邻居，而是把 1～2 跳范围内所有可达节点都当作结果返回

| 写法           | 解释           |
| ------------ | ------------ |
| `-[*1..2]->` | 沿出边走 1 到 2 跳 |
| `(m)`        | 到达的任意节点      |

### 示例 2

```cypher
MATCH path = (n:AGENCY)-[*..6]->(m:AGENCY)
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
RETURN path
```

| 写法                          | 解释          |
| --------------------------- | ----------- |
| `path =`                    | 绑定整条路径      |
| `(n:AGENCY)` / `(m:AGENCY)` | 两端都是营业部     |
| `-[*..6]->`                 | 最多 6 跳      |
| `WHERE ... AND ...`         | 限定起点名、终点名   |
| `RETURN path`               | 返回全部符合条件的路径 |

## 7.2. WITH 管道

### 语法结构

```text
MATCH ...
WITH 变量列表 [AS 别名] [, 聚合函数 ...]
RETURN ...
```

| 关键字    | 含义                                |
| ------ | --------------------------------- |
| `WITH` | 把当前结果传给下一阶段；未列出的变量后面不能用           |
| `AS`   | 起别名                               |
| 聚合函数   | 如 `sum()`、`count()`，常和 `WITH` 一起用 |

### 示例

```cypher
MATCH path = (n:OLT {name: "北京市转运中心"})-[*..2]->(m)
WITH n, m, relationships(path) AS r
RETURN r
```

| 写法                    | 解释            |
| --------------------- | ------------- |
| `relationships(path)` | 函数：取出路径上的关系列表 |
| `AS r`                | 列表起别名 `r`     |
| `WITH n, m, ...`      | 只保留这些符号给后面用   |
| `RETURN r`            | 只返回关系列表       |

## 7.3. 跳数最短 shortestPath

### 语法结构

```text
MATCH path = shortestPath( (起点)-[*..上限]->(终点) )
WHERE ...
RETURN path
```

| 单词             | 含义             |
| -------------- | -------------- |
| `shortestPath` | 内置函数：跳数最少的一条路径 |
| `[*..10]`      | 搜索深度上限         |

注意：按**跳数**，不是按 `cost`。

### 示例

```cypher
MATCH path = shortestPath((n:AGENCY)-[*..10]->(m:AGENCY))
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
RETURN path
```

| 写法                                   | 解释              |
| ------------------------------------ | --------------- |
| `shortestPath((...)-[*..10]->(...))` | 在 10 跳内找最短（最少边） |
| `WHERE`                              | 锁定起点、终点网点名      |
| `RETURN path`                        | 返回那一条最短路径       |

## 7.4. 成本最低（UNWIND + sum）

### 语法结构

```text
MATCH path = (起点)-[*..上限]->(终点)
WHERE ...
UNWIND relationships(path) AS r
WITH sum(r.cost) AS cost, path
RETURN path
ORDER BY cost ASC, length(path) ASC
LIMIT 1
```

| 单词                     | 含义         |
| ---------------------- | ---------- |
| `UNWIND`               | 把列表拆成多行    |
| `relationships(path)`  | 路径上的关系列表   |
| `sum(r.cost)`          | 对关系成本求和    |
| `length(path)`         | 路径跳数（边的条数） |
| `ORDER BY ... LIMIT 1` | 排序后取最优一条   |

### 示例

```cypher
MATCH path = (n:AGENCY)-[*..10]->(m:AGENCY)
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
UNWIND relationships(path) AS r
WITH sum(r.cost) AS cost, path
RETURN path
ORDER BY cost ASC, length(path) ASC
LIMIT 1
```

逐词/逐步解释：

1. `MATCH path = ...-[*..10]->...`：找出深度 ≤10 的候选路径
2. `WHERE`：锁定定泗路 → 南汇
3. `UNWIND relationships(path) AS r`：把每条路径的边拆开，一行一条边
4. `WITH sum(r.cost) AS cost, path`：按路径把边成本加总，得到 `cost`
5. `ORDER BY cost ASC, length(path) ASC`：先比成本，再比跳数
6. `LIMIT 1`：只留最优一条

---

# 8. SET / REMOVE（改）

### 语法结构

```text
MATCH 要改的节点或关系
SET  变量.属性 = 值 [, ...]
SET  变量:新标签
REMOVE 变量.属性
REMOVE 变量:标签
RETURN ...
```

| 关键字      | 含义                |
| -------- | ----------------- |
| `SET`    | 设置/覆盖属性，或加标签      |
| `REMOVE` | 删除属性或标签           |
| 幂等       | 相同 `SET` 执行多次结果一样 |

### 示例 1：改属性

```cypher
MATCH (n:AGENCY {name: "北京市昌平区新龙城"})
SET n.address = "龙跃苑四区3号楼底商101号"
RETURN n
```

| 单词                  | 解释               |
| ------------------- | ---------------- |
| `MATCH ...`         | 先找到目标节点          |
| `SET`               | 赋值               |
| `n.address = "..."` | 写/改 `address` 属性 |
| `RETURN n`          | 看改后结果            |

### 示例 2：删属性

```cypher
MATCH (n:AGENCY {name: "北京市昌平区新龙城"})
REMOVE n.address
RETURN n
```

| 单词          | 解释            |
| ----------- | ------------- |
| `REMOVE`    | 移除            |
| `n.address` | 删掉该属性（不是改成空串） |

### 示例 3：补空值

```cypher
MATCH (n:AGENCY)
WHERE n.address IS NULL
SET n.address = "暂无地址"
RETURN n
```

| 写法                       | 解释       |
| ------------------------ | -------- |
| `IS NULL`                | 属性不存在或为空 |
| `SET n.address = "暂无地址"` | 批量补默认值   |

---

# 9. DELETE（删）

### 语法结构

```text
MATCH ...
DELETE 变量              ← 删节点（无关系时）或删关系
DETACH DELETE 变量       ← 先删关系，再删节点
```

| 关键字             | 含义            |
| --------------- | ------------- |
| `DELETE`        | 删除；节点若仍有关系会报错 |
| `DETACH DELETE` | 连带删除该节点上的全部关系 |

### 示例 1

```cypher
MATCH (n:AGENCY {name: "航头营业部"})
DELETE n
```

| 单词         | 解释            |
| ---------- | ------------- |
| `DELETE n` | 删除该节点（要求没有关系） |

### 示例 2

```cypher
MATCH (n:AGENCY {name: "北京市昌平区新龙城"})
DETACH DELETE n
```

| 单词         | 解释    |
| ---------- | ----- |
| `DETACH`   | 先断开关系 |
| `DELETE n` | 再删节点  |

### 示例 3（慎用）

```cypher
MATCH (n) DETACH DELETE n
```

解释：匹配全部节点并清空当前库。

---

# 10. 索引

### 语法结构

```text
CREATE [TEXT] INDEX 索引名 [IF NOT EXISTS]
FOR (n:标签名)
ON (n.属性名)

DROP INDEX 索引名
```

| 单词              | 含义        |
| --------------- | --------- |
| `CREATE INDEX`  | 建索引       |
| `TEXT`          | 文本类索引（可选） |
| `IF NOT EXISTS` | 已存在则跳过    |
| `FOR (n:标签)`    | 作用在哪个标签   |
| `ON (n.属性)`     | 作用在哪个属性   |
| `DROP INDEX`    | 删索引       |

### 示例

```cypher
CREATE TEXT INDEX agency_index_bid IF NOT EXISTS
FOR (n:AGENCY) ON (n.bid)
```

| 写法                 | 解释          |
| ------------------ | ----------- |
| `agency_index_bid` | 索引名字（自定义）   |
| `FOR (n:AGENCY)`   | 针对营业部       |
| `ON (n.bid)`       | 针对 `bid` 字段 |

```cypher
DROP INDEX agency_index_bid
```

解释：按名字删除该索引。

---
