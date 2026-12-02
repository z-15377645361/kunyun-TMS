# 课程安排

- 路线规划业务需求分析
- Neo4j快速入门
- Cypher查询语言实战
- Spring Data Neo4j开发实战

# 课程目标

进入路线规划业务模块的第一章，今天的内容为后续机构管理和路线管理微服务做技术准备。通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解运输路线场景下图数据库相比关系型数据库的核心优势
- 掌握图数据库的四大核心概念：节点、关系、属性、标签
- 理解shortestPath路线最短与cost成本最低两种路径策略的差异

**【Cypher开发】**

- 掌握Cypher创建/查询/更新/删除等基本操作
- 掌握关系深度查询（[*..10]）与shortestPath最短路径函数
- 能够编写Cypher完成UNWIND+sum的聚合成本计算

**【SDN开发】**

- 掌握@Node + Neo4jRepository的实体映射与CRUD开发
- 掌握Spring Data方法命名规则（findByBid/deleteByBid等）
- 掌握Neo4jClient执行自定义Cypher与结果映射
- 掌握最短路径查询的完整代码实现

**【实战延伸】**

- 能够独立完成OLT/TLT Repository的扩展开发
- 能够基于Neo4jClient实现成本优先路线查询
- 能够回答Neo4j/SDN相关的面试问题

# 1. 需求分析

首先想个问题，用户小王在智链云途用户端下了个订单，是从上海发往北京的包裹，智链云途接收这个单子后，是如何进行运输的呢？是直接开一辆车去送吗？还是需要中转？需要中转多少次呢？怎么样的中转成本是最低的？

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660818375310-17900f1a-aa55-47e5-b38d-835c23ed5841.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_18%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.1. 路线分析

假设智链云途系统有这些运输路线数据：

| **编号** | **名称**   | **起点**   | **终点**   |
| ------ | -------- | -------- | -------- |
| 1001   | 迪士尼到浦东转运 | 迪士尼营业部   | 浦东新区转运中心 |
| 1002   | 浦东到上海转运  | 浦东新区转运中心 | 上海转运中心   |
| 1003   | 闵行到上海转运  | 闵行区转运中心  | 上海转运中心   |
| 1004   | 莘庄到闵行转运  | 莘庄营业部    | 闵行区转运中心  |
| 1005   | 京沪线      | 上海转运中心   | 北京转运中心   |
| 1006   | 沪杭线      | 上海转运中心   | 杭州转运中心   |
| 1007   | 北京到昌平    | 北京转运中心   | 昌平区转运中心  |
| 1008   | 昌平到金燕龙   | 昌平区转运中心  | 金燕龙营业部   |
| 1009   | 昌平到回龙观   | 昌平区转运中心  | 回龙观营业部   |
| 1010   | 北京到海淀    | 北京转运中心   | 海淀区转运中心  |
| 1011   | 杭州到北京    | 杭州转运中心   | 北京转运中心   |
| ……     | ……       | ……       | ……       |

按照上面的订单，是由【上海浦东迪士尼】发往【北京昌平金燕龙】，有直达的路线吗？其实是没有的，实际上很少会有【网点↔网点】的直达路线的，这样成本太高了，所以完成一次运输都是通过各个【转运】完成的。

如果参考上面的路线数据，可以找出两条转运路线：

**路线1：**迪士尼营业部 -> 浦东新区转运中心 -> 上海转运中心 -> 北京转运中心 -> 昌平区转运中心 -> 金燕龙营业部

**路线2：**迪士尼营业部 -> 浦东新区转运中心 -> 上海转运中心 -> 杭州转运中心 -> 北京转运中心 -> 昌平区转运中心 -> 金燕龙营业部

你找的路线结果是这样的吗？你是如何找出的？

## 1.2. 问题分析

如果我们基于上面的数据表进行查找路线时，基本上都是一条一条的数据过，看是否能够【链接】起来，直到目的地。

这样的查找有什么问题吗？

想象一下，如果这个表的数据变得很大的时候呢？比如说，有100、1000、10000、……条数据的时候，查找会非常慢，而且我们编写代码也会非常的复杂。

显然，这个并不是好的解决方案。有没有什么好的解决方案呢？

## 1.3. 问题解决

如果将上述的路线数据把表格的形式转化成图的形式，看是否能够解决问题：

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1660828070275-9d586bb1-9668-476e-8ff1-ef9d4635b1bb.jpeg)

可以看出，如果将表格的数据用图形的方式展现出来的话，就很容易能找到两条运输路线。

路线1：迪士尼营业部 -> 浦东新区转运中心 -> 上海转运中心 -> 北京转运中心 -> 昌平区转运中心 -> 金燕龙营业部

路线2：迪士尼营业部-> 浦东新区转运中心 -> 上海转运中心 -> 杭州转运中心 -> 北京转运中心 -> 昌平区转运中心 -> 金燕龙营业部

想一想，哪条路线好一些呢？显然，路线1要优于路线2，因为路线1比路线2的转运次数更少一些。

可见，使用图形的方式要比表格的方式展现更清晰一些，就是所谓的“一图胜千言万语”，这就给我们解决问题带来了新的思路，如果数据能够按照图形的方式存储，那么对于运输路线的计算就会更高效一些。

有没有一种技术是以“图”的方式存储数据呢？ 答案是有的，那就是图数据库。

## 1.4. 方案分析

根据上面的需求，我们需要选择一种能够高效处理"关系"和"路径"的数据存储方案。传统的方案对比：

| 方案                  | 优势            | 劣势               |
| ------------------- | ------------- | ---------------- |
| 关系型数据库（MySQL）       | 技术成熟，生态完善     | 递归查询复杂，多表JOIN性能差 |
| 搜索引擎（Elasticsearch） | 全文搜索能力强       | 不适合关系遍历          |
| 图数据库（Neo4j）         | 关系查询高效，路径算法内置 | 技术相对较新           |

📚 **为什么选择Neo4j？**

- 运输路线本质上是图结构：网点、转运中心是节点，运输线路是关系
- 路线规划的核心是路径查找（最短路径、最低成本路径）
- Neo4j内置了 shortestPath、Dijkstra 等图算法
- Cypher 查询语言对路径查询表达力极强，比 SQL 递归 CTE 简洁得多

# 2. Neo4j快速入门

## 2.1. 什么是Neo4j？

Neo4j是用Java实现的开源NoSQL图数据库。从2003年开始开发，2007年正式发布第一版，其源码托管于GitHub。Neo4j作为图数据库中的代表产品，已经在众多的行业项目中进行了应用，如：网络管理、软件分析、组织和项目管理、社交项目等方面。

官网：

[https://neo4j.com/](https://neo4j.com/)

Neo4j实现了专业数据库级别的图数据模型的存储，提供了完整的数据库特性，包括ACID事务的支持、集群的支持、备份和故障转移等。

Neo4j提供了申明式的查询语言Cypher，它类似于关系型数据库中的SQL语言，其具有表现力丰富、使用简单、查询效率高、高扩展性等特点。

它存储的数据大致是这样的：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660904126024-6f3a7a06-f6ff-4ffe-aaed-3e9afe9623b9.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

其中，紫色圆圈是【人】数据，橙色圆圈是【电影】数据，表示人与电影之间参演或导演的数据关系。

## 2.2. 版本说明

Neo4j有两个不同的版本，分别是：

- 社区版（Community Edition）
- 具备了基本功能的版本，功能较为完整，没有提供企业服务。
- 企业版（Enterprise Edition）
- 企业版相对于社区版而言，增加了一些功能，如：集群、高级监控、高级缓存、在线备份等功能。

**建议：**开发环境使用社区版，生产环境使用企业版。

**说明：**企业版从3.2版本开始支持集群，无地理位置限制并且可以做到事务的ACID特性。

Neo4j企业·参考：http://neo4j.com.cn/topic/59b0a3f59fe13f5e0a2212b2

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779802212129-4261b306-191e-4bf1-bbe4-744fd1270edb.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.3. 部署安装

Neo4j支持众多平台的部署安装，如：Windows、Mac、Linux等系统。Neo4j是基于Java平台的，所以部署安装前先保证已经安装了Java虚拟机。

在智链云途项目中，我们采用docker的方式进行安装。安装命令如下：

```
# 在虚拟机中，已经部署好了neo4j，无需再部署

# 下面的命令，仅做学习参考
docker run \
-d \
--restart=always \
--name neo4j \
-p 7474:7474 \
-p 7687:7687 \
-v neo4j:/data \
neo4j:4.4.5

# 7474是web管理工具的端口，7687是neo4j协议端口进行数据通信
```

打开浏览器，输入地址：http://neo4j.chain-cloud.com/browser/

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779802486019-04631b9f-0a78-4572-9d2c-6f857b37e775.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

首次登录需要重置密码，改成：neo4j123

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660906927712-11d47f58-d3b5-4058-bdb7-637bf691625e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

登录成功后可以看到如下界面：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660907356412-40d39816-350a-42dd-bf60-af8b29efcb6b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.4. Neo4j web 工具介绍

Neo4j提供了web工具，可以对Neo4j进行CRUD的操作。

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660982870569-fcc0b789-c17e-4edd-bd88-07db70f7a492.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.5. 体验Neo4j

下面我们通过官方提供的电影数据体验下Neo4j：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660984116801-7299bd8e-0afa-466c-8ae1-01361663f5f1.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "点击【Open guide】")

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660984488731-3d094f48-6897-4b39-8828-a7777d44ce1b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "示例中包含：加载数据、创建索引、查询等")

### 2.5.1. 加载数据

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660984595476-9d7508cc-5d95-45aa-aaa0-1b1d5e038793.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

创建数据语句会自动写入到Cypher语句输入框中，点击运行：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660985034328-ee1b703f-5ffe-4971-98c0-e30b6a64a1fc.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_31%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

创建成功：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660985281324-6e7d0174-a4c3-4773-b41f-ed65a8e908ff.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 2.5.2. 查询数据

查询【Tom Hanks】参演了哪些电影：

```
MATCH (tom:Person {name: "Tom Hanks"})-[:ACTED_IN]->(tomHanksMovies) RETURN tom,tomHanksMovies
```

查询结果：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660988085362-92b10aa3-68d2-483c-8871-7aca9806c582.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.6. 数据结构

Neo4j中采用节点、属性、关系、标签来存储数据。如下：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1660988085362-92b10aa3-68d2-483c-8871-7aca9806c582.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

- 节点
  - 存储实体数据，在上图中，演员、电影都是节点。
  - 可以理解为关系型数据库中的表。
- 关系
  - 存储节点之间的关系。
  - 关系只能有一个类型，必须有开始节点和结束节点以及指向。
  - 关系可以自我循环引用，但是两头永远不能为空。
- 属性
  - 节点和关系都可以有属性，它是由键值对组成的。
  - 节点的属性可以理解为关系型数据库中的字段。
  - 关系中的属性进一步的明确了关系。
- 标签
  - 标签是对节点的分类，这样使得构建Neo4j数据模型更加简单。
  - 在上面的电影案例中，Movie、Person就是标签。

# 3. Cypher入门

Cypher是Neo4j的查询语言，类似于关系型数据库中的SQL，一些关键词来源于SQL，比如：CREATE、WHERE、RETURN等。下面我们一起学习Cypher的基本语句。

Cypher语句的关键字对大小写不敏感。

## 3.1. 创建数据

在Neo4j中使用CREATE命令来创建节点、关系、属性数据。语法如下：

```
//查询所有数据
MATCH (n) RETURN n
//删除所有节点和关系，慎用！
MATCH (n) DETACH DELETE n

CREATE (n {name: $value}) RETURN n   //创建节点,该节点具备name属性，n为该节点的变量,创建完成后返回该节点
CREATE (n:$Tag {name: $value}) //创建节点，指定标签
CREATE (n)-[r:KNOWS]->(m)  //创建n指向m的关系，并且指定关系类型为：KNOWS

//示例
CREATE (n {name:'迪士尼营业部'})
CREATE (n:AGENCY {name:'航头营业部'})

//创建浦东新区转运中心、上海转运中心节点，并且创建关系为：IN_LINE，创建完成后返回节点和关系
//TLT -> Two Level Transport（二级转运中心）
//OLT -> One Level Transport（一级转运中心）
CREATE (n:TLT {name:'浦东新区转运中心'}) -[r:IN_LINE]-> (m:OLT {name:'上海转运中心'}) RETURN n,r,m

//关系也是可以反向，并且可以为关系中指定属性
CREATE (n:TLT {name:'浦东新区转运中心'}) <-[r:OUT_LINE]- (m:OLT {name:'上海转运中心'}) RETURN n,r,m
```

## 3.2. 查询数据

Cypher查询语法如下：

```
[MATCH WHERE]  //条件查询
[WITH [ORDER BY] [SKIP] [LIMIT]] //查询的结果以管道的形式传递给下面的语句，聚合查询必须使用WITH
RETURN [ORDER BY] [SKIP] [LIMIT] //返回、排序、跳过、返回个数
```

### 3.2.1. 构造数据

```
CREATE (北京市转运中心:OLT {bid: 8001, name: "北京市转运中心", address: "北京市转运中心", location : point({latitude:39.904179, longitude:116.407387})})
CREATE (上海市转运中心:OLT {bid: 8002, name: "上海市转运中心", address: "上海市转运中心", location : point({latitude:31.230525, longitude:121.473667})})
CREATE (南京市转运中心:OLT {bid: 8003, name: "南京市转运中心", address: "南京市转运中心", location : point({latitude:32.059344, longitude:118.796624})})
CREATE (太原市转运中心:OLT {bid: 8004, name: "太原市转运中心", address: "太原市转运中心", location : point({latitude:37.870451, longitude:112.549656})})
CREATE (郑州市转运中心:OLT {bid: 8005, name: "郑州市转运中心", address: "郑州市转运中心", location : point({latitude:34.745551, longitude:113.624321})})

CREATE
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

CREATE (昌平区转运中心:TLT {bid: 90001, name: "昌平区转运中心", address: "昌平区转运中心", location : point({latitude:40.220952, longitude:116.231034})})
CREATE (北京市昌平区新龙城:AGENCY {bid: 100260, name: "北京市昌平区新龙城", address: "龙跃苑四区3号楼底商", phone : "010-53049073,010-53576707", location : point({latitude:40.07544443596149, longitude:116.3470535709328})})
CREATE
    (北京市昌平区新龙城)-[:IN_LINE {cost:189.7}]->(昌平区转运中心),
    (北京市昌平区新龙城)<-[:OUT_LINE {cost:189.7}]-(昌平区转运中心)
CREATE (北京市昌平区定泗路:AGENCY {bid: 100280, name: "北京市昌平区定泗路", address: "北七家镇定泗路苍龙街交叉口", phone : "010-86392987", location : point({latitude:40.11765281246394, longitude:116.37212849638287})})
CREATE
    (北京市昌平区定泗路)-[:IN_LINE {cost:166.2}]->(昌平区转运中心),
    (北京市昌平区定泗路)<-[:OUT_LINE {cost:166.2}]-(昌平区转运中心)
CREATE (海淀区转运中心:TLT {bid: 90002, name: "海淀区转运中心", address: "海淀区转运中心", location : point({latitude:39.959893, longitude:116.2977})})
CREATE (北京市海淀区小营:AGENCY {bid: 100347, name: "北京市海淀区小营", address: "北京市昌平区回龙观街道金燕龙大厦停车场", phone : "010-86483817,010-86483817,010-86483817", location : point({latitude:40.06177798692319, longitude:116.32706587559049})})
CREATE
    (北京市海淀区小营)-[:IN_LINE {cost:116.1}]->(海淀区转运中心),
    (北京市海淀区小营)<-[:OUT_LINE {cost:116.1}]-(海淀区转运中心)
CREATE (北京市海淀区万泉河:AGENCY {bid: 100227, name: "北京市海淀区万泉河", address: "北京市海淀区四季青镇杏石口路47号院", phone : "18521852356", location : point({latitude:39.94882822425318, longitude:116.25707017441161})})
CREATE
    (北京市海淀区万泉河)-[:IN_LINE {cost:36.8}]->(海淀区转运中心),
    (北京市海淀区万泉河)<-[:OUT_LINE {cost:36.8}]-(海淀区转运中心)
CREATE
    (昌平区转运中心)-[:IN_LINE {cost:383.3}]->(北京市转运中心),
    (昌平区转运中心)<-[:OUT_LINE {cost:383.3}]-(北京市转运中心),
    (海淀区转运中心)-[:IN_LINE {cost:112.3}]->(北京市转运中心),
    (海淀区转运中心)<-[:OUT_LINE {cost:112.3}]-(北京市转运中心)
CREATE (浦东新区转运中心:TLT {bid: 90003, name: "浦东新区转运中心", address: "浦东新区转运中心", location : point({latitude:31.221461, longitude:121.544346})})
CREATE (上海市浦东新区南汇:AGENCY {bid: 210057, name: "上海市浦东新区南汇", address: "园春路8号", phone : "18821179169", location : point({latitude:31.035240152911637, longitude:121.73459966751048})})
CREATE
    (上海市浦东新区南汇)-[:IN_LINE {cost:275.4}]->(浦东新区转运中心),
    (上海市浦东新区南汇)<-[:OUT_LINE {cost:275.4}]-(浦东新区转运中心)
CREATE (上海市浦东新区周浦:AGENCY {bid: 210127, name: "上海市浦东新区周浦", address: "川周公路3278-8号", phone : "021-68060322", location : point({latitude:31.132409729356993, longitude:121.59815370294322})})
CREATE
    (上海市浦东新区周浦)-[:IN_LINE {cost:111.6}]->(浦东新区转运中心),
    (上海市浦东新区周浦)<-[:OUT_LINE {cost:111.6}]-(浦东新区转运中心)
CREATE (奉贤区转运中心:TLT {bid: 90004, name: "奉贤区转运中心", address: "奉贤区转运中心", location : point({latitude:30.918406, longitude:121.473945})})
CREATE (上海市奉贤区东部:AGENCY {bid: 210017, name: "上海市奉贤区东部", address: "上海市奉贤区洪庙镇洪兰路351", phone : "021-57171717", location : point({latitude:30.917752751719863, longitude:121.67587819184698})})
CREATE
    (上海市奉贤区东部)-[:IN_LINE {cost:192.9}]->(奉贤区转运中心),
    (上海市奉贤区东部)<-[:OUT_LINE {cost:192.9}]-(奉贤区转运中心)
CREATE (上海市奉贤区青村:AGENCY {bid: 210442, name: "上海市奉贤区青村", address: "姚家村1127号", phone : "021-57566663,021-57566606", location : point({latitude:30.916946897994983, longitude:121.57954144207972})})
CREATE
    (上海市奉贤区青村)-[:IN_LINE {cost:100.9}]->(奉贤区转运中心),
    (上海市奉贤区青村)<-[:OUT_LINE {cost:100.9}]-(奉贤区转运中心)
CREATE
    (浦东新区转运中心)-[:IN_LINE {cost:68.0}]->(上海市转运中心),
    (浦东新区转运中心)<-[:OUT_LINE {cost:68.0}]-(上海市转运中心),
    (奉贤区转运中心)-[:IN_LINE {cost:347.4}]->(上海市转运中心),
    (奉贤区转运中心)<-[:OUT_LINE {cost:347.4}]-(上海市转运中心)
CREATE (玄武区转运中心:TLT {bid: 90004, name: "玄武区转运中心" , location : point({latitude:32.048644, longitude:118.797779})})
CREATE (江苏省南京市玄武区紫金墨香苑:AGENCY {bid: 25073, name: "江苏省南京市玄武区紫金墨香苑", address: "栖霞区燕尧路100号", phone : "025-58765331,025-83241955,025-83241881", location : point({latitude:32.117016089520305, longitude:118.86319310255513})})
CREATE
    (江苏省南京市玄武区紫金墨香苑)-[:IN_LINE {cost:98.0}]->(玄武区转运中心),
    (江苏省南京市玄武区紫金墨香苑)<-[:OUT_LINE {cost:98.0}]-(玄武区转运中心)
CREATE (江苏省南京市玄武区长江路:AGENCY {bid: 25023, name: "江苏省南京市玄武区长江路", address: "观音阁10号", phone : "18521133265,18695799166", location : point({latitude:32.04803554410631, longitude:118.79190455263355})})
CREATE
    (江苏省南京市玄武区长江路)-[:IN_LINE {cost:5.6}]->(玄武区转运中心),
    (江苏省南京市玄武区长江路)<-[:OUT_LINE {cost:5.6}]-(玄武区转运中心)
CREATE
    (玄武区转运中心)-[:IN_LINE {cost:12.0}]->(南京市转运中心),
    (玄武区转运中心)<-[:OUT_LINE {cost:12.0}]-(南京市转运中心)

CREATE (小店区转运中心:TLT {bid: 90005, name: "小店区转运中心" , location : point({latitude:37.736865, longitude:112.565524})})
CREATE (山西省太原市青龙:AGENCY {bid: 351068, name: "山西省太原市青龙", address: "长治路33号经典家园停车场内13号商铺", phone : "0351-2025888", location : point({latitude:37.83589608758359, longitude:112.56059258109424})})
CREATE
    (山西省太原市青龙)-[:IN_LINE {cost:110.3}]->(小店区转运中心),
    (山西省太原市青龙)<-[:OUT_LINE {cost:110.3}]-(小店区转运中心)
CREATE (山西省太原市长风街:AGENCY {bid: 351045, name: "山西省太原市长风街", address: "平阳路104号省农机公司院内", phone : "18636100730", location : point({latitude:37.809964384001226, longitude:112.55299317699505})})
CREATE
    (山西省太原市长风街)-[:IN_LINE {cost:82.1}]->(小店区转运中心),
    (山西省太原市长风街)<-[:OUT_LINE {cost:82.1}]-(小店区转运中心)
CREATE
    (小店区转运中心)-[:IN_LINE {cost:149.4}]->(太原市转运中心),
    (小店区转运中心)<-[:OUT_LINE {cost:149.4}]-(太原市转运中心)

CREATE (中原区转运中心:TLT {bid: 90006, name: "中原区转运中心" , location : point({latitude:34.74828, longitude:113.612966})})
CREATE (河南省郑州市郑上路:AGENCY {bid: 371067, name: "河南省郑州市郑上路", address: "中原西路西四环西北角", phone : "0371-55116757,0371-68014786", location : point({latitude:34.74753024533005, longitude:113.57428550005442})})
CREATE
    (河南省郑州市郑上路)-[:IN_LINE {cost:35.4}]->(中原区转运中心),
    (河南省郑州市郑上路)<-[:OUT_LINE {cost:35.4}]-(中原区转运中心)
CREATE (河南省郑州市颍河路:AGENCY {bid: 371086, name: "河南省郑州市颍河路", address: "航海西路与西三环交叉口向南300米路西中贸商务", phone : "19139415556", location : point({latitude:34.71593280680163, longitude:113.60398506929064})})
CREATE
    (河南省郑州市颍河路)-[:IN_LINE {cost:36.9}]->(中原区转运中心),
    (河南省郑州市颍河路)<-[:OUT_LINE {cost:36.9}]-(中原区转运中心)
CREATE
    (中原区转运中心)-[:IN_LINE {cost:11.5}]->(郑州市转运中心),
    (中原区转运中心)<-[:OUT_LINE {cost:11.5}]-(郑州市转运中心)
```

### 3.2.2. 基本查询

```
MATCH (n) RETURN n  //查询所有的数据，数据量大是勿用
MATCH (n:AGENCY) RETURN n  //查询所有的网点（AGENCY）
MATCH (n:OLT {name: "北京市转运中心"}) -- (m) RETURN n,m //查询所有与“北京市转运中心”有关系的节点
MATCH (n:OLT {name:"北京市转运中心"}) --> (m:OLT) RETURN n,m //查询所有"北京市转运中心"关联的一级转运中心
MATCH (n:OLT {name:"北京市转运中心"}) -[r:IN_LINE]- (m) RETURN n,r,m //可以指定关系标签查询
MATCH p = (n:OLT {name:"北京市转运中心"}) --> (m:OLT) RETURN p //将查询赋值与变量
//通过 type()函数查询关系类型
MATCH (n:OLT {name:"北京市转运中心"}) -[r]-> (m:OLT {name:"南京市转运中心"}) RETURN type(r)
```

### 3.2.3. 关系深度查询

可以指定关系的深度进行查询，语法格式：`-[:TYPE*minHops..maxHops]->`

**六度分隔（Six Degrees of Separation）理论。**

1967年，哈佛大学的心理学教授Stanley Milgram（1933~1984）想要描绘一个连结人与社区的人际连系网。做过一次连锁信实验，结果发现了“六度分隔”现象。简单地说：“你和任何一个陌生人之间所间隔的人不会超过六个，也就是说，最多通过六个人你就能够认识任何一个陌生人。”

```
//查询【北京市转运中心】关系中深度为1~2层关系的节点
MATCH (n:OLT {name:"北京市转运中心"}) -[*1..2]->(m) RETURN *
//也可以这样
MATCH (n:OLT {name:"北京市转运中心"}) -[*..2]->(m) RETURN *
//也可以通过变量的方式查询
MATCH path = (n:OLT {name:"北京市转运中心"}) -[*..2]->(m)
RETURN path

//查询关系，relationships()获取结果中的关系，WITH向后传递数据
MATCH path = (n:OLT {name:"北京市转运中心"}) -[*..2]->(m)
WITH n,m, relationships(path) AS r
RETURN r

//查询两个网点之间所有的路线，最大深度为6，可以查询到2条路线
MATCH path = (n:AGENCY) -[*..6]->(m:AGENCY)
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
RETURN path

//查询两个网点之间最短路径，查询深度最大为10
MATCH path = shortestPath((n:AGENCY) -[*..10]->(m:AGENCY))
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
RETURN path

//查询两个网点之间所有的路线中成本最低的路线，最大深度为10（如果成本相同，转运节点最少）
MATCH path = (n:AGENCY) -[*..10]->(m:AGENCY)
WHERE n.name = "北京市昌平区定泗路" AND m.name = "上海市浦东新区南汇"
UNWIND relationships(path) AS r
WITH sum(r.cost) AS cost, path
RETURN path ORDER BY cost ASC, LENGTH(path) ASC LIMIT 1

//UNWIND是将列表数据展开操作
//sum()是聚合统计函数，类似还有：avg()、max()、min()等
```

### 3.2.4. 分页查询

```
//分页查询网点，按照bid正序排序，每页查询2条数据，第一页
MATCH (n:AGENCY) 
RETURN n ORDER BY n.bid ASC SKIP 0 LIMIT 2

//第二页
MATCH (n:AGENCY) 
RETURN n ORDER BY n.bid ASC SKIP 2 LIMIT 2

//……
```

## 3.3. 更新数据

更新数据是使用SET语句进行标签、属性的更新。SET操作是幂等性的。

```
// 更新/设置 属性
MATCH (n:AGENCY {name:"北京市昌平区新龙城"})
SET n.address = "龙跃苑四区3号楼底商101号"
RETURN n

//通过remove移除属性
MATCH (n:AGENCY {name:"北京市昌平区新龙城"}) REMOVE n.address RETURN n

//没有address属性的增加属性
MATCH (n:AGENCY) WHERE n.address IS NULL SET n.address = "暂无地址" RETURN n
```

## 3.4. 删除数据

删除数据通过DELETE、DETACH DELETE完成。其中DELETE不能删除有关系的节点，删除关系就需要DETACH DELETE了。

```
//删除节点
MATCH (n:AGENCY {name:"航头营业部"}) DELETE n
//有关系的节点是不能直接删除的
MATCH (n:AGENCY {name:"北京市昌平区新龙城"}) DELETE n
//删除节点和关系
MATCH (n:AGENCY {name:"北京市昌平区新龙城"}) DETACH DELETE n

//删除所有节点和关系，慎用！
MATCH (n) DETACH DELETE n
```

## 3.5. 索引

在Neo4j中同样也支持索引，对字段做索引可以提升查询速度。

```
//创建索引语法：
//OPTIONS子句指定索引提供程序和配置。
CREATE [TEXT] INDEX [index_name] [IF NOT EXISTS]
FOR (n:LabelName)
ON (n.propertyName)
[OPTIONS "{" option: value[, ...] "}"]

//示例：
CREATE TEXT INDEX agency_index_bid IF NOT EXISTS FOR (n:AGENCY) ON (n.bid)

//删除索引语法：
DROP INDEX index_name

//示例：
DROP INDEX agency_index_bid
```

# 4. SDN快速入门

`Spring Data Neo4j`简称`SDN`，是`Spring`对`Neo4j`数据库操作的封装，其底层基于`neo4j-java-driver`实现。

https://spring.io/projects/spring-data-neo4j

我们使用的版本为：6.2.3，官方文档：

https://docs.spring.io/spring-data/neo4j/docs/6.2.3/reference/html/

下面我们将基于项目中的运输路线业务进行学习，例如：

【迪士尼营业部】-> 【浦东区转运中心】 -> 【上海转运中心】 -> 【北京转运中心】-> 【昌平区转运中心】-> 【金燕龙营业部】

## 4.1. 拉取项目代码

从git仓库拉取代码，地址：https://gitee.com/itheima-chain-cloud/chain-cloud-sdn.git

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779853438482-acf52a2b-7fb6-49d5-9802-f3eec292f39a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.2. 代码结构说明

```
chain-cloud-sdn/
├── pom.xml                           # Maven依赖（spring-boot-starter-data-neo4j）
├── src/main/java/com/itheima/sdn/
│   ├── SDNApplication.java           # 启动类
│   ├── entity/node/                  # 节点实体
│   │   ├── BaseEntity.java           #   抽象基类
│   │   ├── AgencyEntity.java         #   网点（@Node("AGENCY")）
│   │   ├── OLTEntity.java            #   一级转运中心（@Node("OLT")）
│   │   ├── TLTEntity.java            #   二级转运中心（@Node("TLT")）
│   │   └── TransportLine.java        #   路线POJO
│   ├── enums/
│   │   └── OrganTypeEnum.java        # 机构类型枚举
│   ├── dto/
│   │   ├── OrganDTO.java             # 机构传输对象
│   │   └── TransportLineNodeDTO.java # 路线结果对象
│   └── repository/
│       ├── AgencyRepository.java     # 网点CRUD
│       ├── OLTRepository.java        # 一级转运CRUD
│       ├── TLTRepository.java        # 二级转运CRUD
│       ├── TransportLineRepository.java        # 路线查询接口
│       └── impl/TransportLineRepositoryImpl.java # 自定义Cypher实现
├── src/main/resources/
│   └── application.yml               # Neo4j连接配置
└── src/test/java/com/itheima/sdn/repository/
    ├── AgencyRepositoryTest.java          # 网点CRUD测试
    └── TransportLineRepositoryTest.java   # 最短路径测试
```

**核心依赖说明（pom.xml）：**

| 依赖                               | 作用                                   |
| -------------------------------- | ------------------------------------ |
| `spring-boot-starter-data-neo4j` | SDN核心，提供Neo4jRepository、Neo4jClient等 |
| `lombok`                         | 自动生成getter/setter/builder            |
| `hutool-all`                     | 工具库，用于Bean转换、数值计算等                   |

**Neo4j连接配置（application.yml）：**

```
spring:
  data:
    neo4j:
      database: neo4j        # 数据库名
  neo4j:
    authentication:
      username: neo4j
      password: neo4j123
    uri: neo4j://192.168.150.101:7687   # Bolt协议地址
logging:
  level:
    org.springframework.data.neo4j: debug  # 打印SDN生成的Cypher
```

## 4.3. 代码讲解

### 4.3.1. 启动类

`SDNApplication.java` — 标准 Spring Boot 启动类。`@SpringBootApplication` 会自动扫描 `@Node` 实体、`Neo4jRepository` 接口等。

### 4.3.2. 实体设计

实体层是整个SDN的核心，它决定了数据在Neo4j中如何存储。

**BaseEntity — 抽象基类**

关键注解：

- `@Id @GeneratedValue` — Neo4j自动生成内部ID
- `Point location` — Spring Data的地理坐标类型，`x=经度, y=纬度`

```
public abstract class BaseEntity {
    @Id @GeneratedValue private Long id;     // Neo4j内部ID
    private Long bid;                         // 业务ID（应用层使用）
    private String name;
    private String phone;
    private String address;
    private Point location;                   // 地理坐标
    public abstract OrganTypeEnum getAgencyType();
}
```

**三种节点实体**

| 类              | @Node标签  | 含义          | 图例角色 |
| -------------- | -------- | ----------- | ---- |
| `AgencyEntity` | `AGENCY` | 网点（营业部）     | 叶子节点 |
| `TLTEntity`    | `TLT`    | 二级转运中心（区级）  | 中间节点 |
| `OLTEntity`    | `OLT`    | 一级转运中心（城市级） | 中间节点 |

三者标签不同，但属性结构完全相同，体现了Neo4j中 **同构节点、不同标签** 的建模思想。

**TransportLine — 路线（关系概念模型）**

注意：这个类 **没有** `@Node` **注解**。它只是一个纯 POJO，用于在代码中表达"路线"这个概念。实际的路线数据和成本（cost）是直接存储在 Neo4j 的 `[:TRANSPORT_LINE]` 关系上的。

**思考：为什么不用** `@Relationship` **注解？**

因为运输路线关系需要做复杂的路径查询（最短路径、成本最优路径），用 `@Relationship` 只能做简单的关联查询，无法使用 `shortestPath()` 等图算法。所以项目选择用 `Neo4jClient` 直接执行 Cypher，更加灵活。

### 4.3.3. DTO（数据传输对象）

**OrganDTO** — `@Alias("bid")` 将 Neo4j 返回的 `bid` 属性映射到 `id` 字段。`latitude/longitude` 从 `Point` 中拆分出来，方便 JSON 序列化。

**TransportLineNodeDTO** — 包含 `nodeList`（路径上的机构列表）和 `cost`（总成本）。

### 4.3.4. Repository（CRUD操作）

**Neo4jRepository** 的继承关系：

```
Neo4jRepository<T, ID>
  └── AgencyRepository extends Neo4jRepository<AgencyEntity, Long>
  └── OLTRepository extends Neo4jRepository<OLTEntity, Long>
  └── TLTRepository extends Neo4jRepository<TLTEntity, Long>
```

每个 Repository 都继承了以下方法（无需实现）：

- `save(entity)` — 创建/更新节点
- `findById(id)` — 按内部ID查询
- `findAll()` — 查询所有
- `findAll(Pageable)` — 分页查询
- `delete(entity)` — 删除
- `count()` — 计数

自定义方法：

- `findByBid(bid)` — Spring Data 自动解析为 `MATCH (n:AGENCY) WHERE n.bid = $bid RETURN n`
- `deleteByBid(bid)` — 同上，解析为 DELETE

### 4.3.5. Spring Data 方法命名规则

SDN 支持根据方法名自动生成 Cypher，常用规则如下：

| 关键字            | 示例                                         | Cypher语句片断                           |
| -------------- | ------------------------------------------ | ------------------------------------ |
| After          | findByLaunchDateAfter(Date date)           | n.launchDate > date                  |
| Before         | findByLaunchDateBefore(Date date)          | n.launchDate < date                  |
| Containing     | findByNameContaining(String name)          | n.name CONTAINS name                 |
| In             | findByNameIn(Iterable names)               | n.name IN names                      |
| Between        | findByScoreBetween(double min, double max) | n.score >= min AND n.score <= max    |
| StartingWith   | findByNameStartingWith(String prefix)      | n.name STARTS WITH prefix            |
| EndingWith     | findByNameEndingWith(String suffix)        | n.name ENDS WITH suffix              |
| Exists         | findByNameExists()                         | EXISTS(n.name)                       |
| True / False   | findByActivatedIsTrue()                    | n.activated = true / false           |
| Is             | findByNameIs(String name)                  | n.name = name                        |
| NotNull / Null | findByNameNotNull()                        | n.name IS NOT NULL / IS NULL         |
| GreaterThan    | findByScoreGreaterThan(double score)       | n.score > score                      |
| LessThan       | findByScoreLessThan(double score)          | n.score < score                      |
| Like           | findByNameLike(String pattern)             | n.name =~ pattern                    |
| Near           | findByLocationNear(Distance d, Point p)    | distance(point(n), point({...})) < d |
| And / Or       | findByNameAndAge(String name, int age)     | n.name = name AND n.age = age        |

这些规则适用于所有 Neo4jRepository。

### 4.3.6. 复杂查询（最短路径）

**TransportLineRepositoryImpl** 是项目中最核心的类，展示了如何使用 `Neo4jClient` 执行自定义 Cypher。

执行流程分解：

```
  Cypher语句构造
  ──────────────
  MATCH path = shortestPath((start:AGENCY) -[*..10]-> (end:AGENCY))
  WHERE start.bid = $startId AND end.bid = $endId
  RETURN path

  └─ shortestPath()  ── Neo4j内置函数，按"跳数最少"查找路径
  └─ [*..10]         ── 关系类型不限，深度1~10层
  └─ $startId/$endId ── 参数化查询，防止Cypher注入

  结果映射流程
  ──────────
  record.get(0)          → PathValue
  path.nodes()           → 提取路径上所有节点
    ├─ node.asMap()      → 转为Map
    ├─ BeanUtil转OrganDTO
    ├─ labels()取标签    → 识别机构类型（AGENCY/OLT/TLT）
    └─ location拆经纬度  → Point → lat/lng
  path.relationships()   → 提取路径上所有关系
    └─ cost求和          → 计算总运输成本
```

## 4.4. 运行测试

### 4.4.1. 网点基本CRUD

右键运行 `AgencyRepositoryTest`，依次理解每个测试：

| 测试方法              | 验证内容    | 对应Cypher                                                       |
| ----------------- | ------- | -------------------------------------------------------------- |
| `testFindByBid`   | 按业务ID查询 | `MATCH (n:AGENCY) WHERE n.bid=9001 RETURN n`                   |
| `testSave`        | 创建新节点   | `CREATE (n:AGENCY {bid:9001, name:"测试节点", ...})`               |
| `testUpdate`      | 更新节点属性  | `MATCH (n) WHERE n.bid=9001 SET n.name="新名称"`                  |
| `testDeleteByBid` | 按业务ID删除 | `MATCH (n) WHERE n.bid=9001 DELETE n`                          |
| `testFindAll`     | 查询全部    | `MATCH (n:AGENCY) RETURN n`                                    |
| `testPage`        | 分页+排序   | `MATCH (n:AGENCY) RETURN n ORDER BY n.bid DESC SKIP 2 LIMIT 2` |

观察控制台日志中的 DEBUG 输出，可以看到 SDN 自动生成的 Cypher 语句。

### 4.4.2. 最短路径测试

右键运行 `TransportLineRepositoryTest.findShortestPath`，结果为：

```
TransportLineNodeDTO(
  nodeList=[
    OrganDTO(id=100280, name=北京市昌平区定泗路, type=3, ...),
    OrganDTO(id=90001, name=昌平区转运中心, type=2, ...),
    OrganDTO(id=8001, name=北京市转运中心, type=1, ...),
    OrganDTO(id=8002, name=上海市转运中心, type=1, ...),
    OrganDTO(id=90003, name=浦东新区转运中心, type=2, ...),
    OrganDTO(id=210057, name=上海市浦东新区南汇, type=3, ...)
  ],
  cost=11577.8
)
```

这条路径说明：从 **北京昌平定泗路网点** → 经昌平转运中心 → 北京转运中心 → 上海转运中心 → 浦东转运中心 → **上海浦东南汇网点**，总运输成本为 11577.8。

## 4.5. 补充测试用例

为了加深理解，我们在测试类中补充以下测试：

### 4.5.1. 一级转运中心测试

```
package com.itheima.sdn.repository;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

import javax.annotation.Resource;

@SpringBootTest
class OLTRepositoryTest {

    @Resource
    private OLTRepository oltRepository;

    @Test
    public void testFindByBid() {
        // 查询北京的OLT
        var olt = this.oltRepository.findByBid(8001L);
        System.out.println(olt);
    }

    @Test
    public void testFindAll() {
        // 查询所有一级转运中心
        var list = this.oltRepository.findAll();
        list.forEach(System.out::println);
    }

    @Test
    public void testFindByNameContaining() {
        // 需求：查询名称中包含"北京"的OLT
        // 学生自行实现
    }
}
```

### 4.5.2. 自定义Cypher查询测试

在 `AgencyRepositoryTest` 中增加使用 `Neo4jClient` 直接执行Cypher的测试：

```
@Resource
private Neo4jClient neo4jClient;

@Test
public void testCustomQuery() {
    // 使用Neo4jClient直接执行Cypher，查询所有网点名称
    var names = this.neo4jClient.query("MATCH (n:AGENCY) RETURN n.name AS name ORDER BY n.name")
            .fetchAs(String.class)
            .mappedBy((typeSystem, record) -> record.get("name").asString())
            .all();
    names.forEach(System.out::println);
}

@Test
public void testCountByType() {
    // 统计每种类型的节点数量
    var result = this.neo4jClient.query(
            "MATCH (n) RETURN labels(n)[0] AS type, count(n) AS cnt ORDER BY cnt DESC")
            .fetchAs(String.class)
            .mappedBy((typeSystem, record) ->
                record.get("type").asString() + " = " + record.get("cnt").asLong())
            .all();
    result.forEach(System.out::println);
    // 预期输出类似：
    // AGENCY = 14
    // TLT = 6
    // OLT = 5
}
```

## 4.6. 代码知识点总结

| 知识点       | 代码位置                                       | 说明                             |
| --------- | ------------------------------------------ | ------------------------------ |
| 节点映射      | `@Node("AGENCY")` 标注在实体类上                  | 告诉SDN该Java类对应Neo4j中哪个标签        |
| ID生成      | `@Id @GeneratedValue`                      | Neo4j自动生成Long类型内部ID            |
| 地理坐标      | `Point location`                           | Spring Data类型，x=经度, y=纬度       |
| 方法命名查询    | `findByBid(Long bid)`                      | SDN自动解析方法名生成Cypher             |
| 继承CRUD    | `extends Neo4jRepository<T, ID>`           | 自动获得save/findAll/delete/count等 |
| 分页排序      | `PageRequest.of(page, size, Sort.by(...))` | 与Spring Data JPA完全一致           |
| 自定义Cypher | `Neo4jClient.query(cypher)`                | 执行任意Cypher，需手动mappedBy映射结果     |
| 参数绑定      | `.bind(value).to("paramName")`             | 使用$paramName引用，防注入             |
| 最短路径      | `shortestPath()`                           | Neo4j内置，按跳数最少查找                |
| 路径解析      | `Path.nodes()` / `Path.relationships()`    | 提取路径中的节点和关系                    |
| 标签识别      | `node.labels()`                            | 获取节点的标签列表，取第一个                 |
| 数据转换      | `BeanUtil.toBeanIgnoreError()`             | Hutool工具，将Map转为DTO             |

# 5. 每日作业

## 5.1. 作业一：**理解Spring Data方法命名规则**

**难度系数：**★☆☆☆☆

**说明：**在 `OLTRepository` 中添加以下方法，不需要写实现，SDN会自动生成：

- 按名称模糊查询
- 按地址精确查询
- 统计某个名称的节点数

然后在 `OLTRepositoryTest` 中编写测试用例验证。

## 5.2. 作业二：**实现成本优先的路线查询**

**难度系数：**★★☆☆☆

**说明：**

目前 `findShortestPath()` 使用 `shortestPath()` 查找 **跳数最少** 的路线。实际业务中往往更关心 **成本最低** 的路线。

请在 `TransportLineRepository` 中新增方法，实现成本最低路径查询：

**步骤：**

1. 在 `TransportLineRepository` 接口中新增 `findCheapestPath()` 方法
2. 在 `TransportLineRepositoryImpl` 中实现
3. 编写测试验证

```
MATCH path = (start:AGENCY) -[*..10]-> (end:AGENCY)
WHERE start.bid = $startId AND end.bid = $endId
UNWIND relationships(path) AS r
WITH sum(r.cost) AS totalCost, path
RETURN path, totalCost
ORDER BY totalCost ASC, LENGTH(path) ASC
LIMIT 1
```

❓**思考：** 对比 `shortestPath()` 和成本查询的结果，两种策略各有什么优缺点？在实际物流业务中应该如何选择？

# 6. 面试连环问

**面试官问：**

- 你所做的物流项目中，运输路线错综复杂，你们如何进行计算路线的？是距离优先还是成本优先？
- 为什么选择使用Neo4j图数据库存储路线？
- 路线运输模型在Neo4j中是如何设计的？
- 在Neo4j中如何设置关系的查询深度？
- 在SDN中如何自定义Cypher查询？可以直接定义JPA方法，为什么还要自定义查询？
