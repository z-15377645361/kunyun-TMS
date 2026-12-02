# 课程安排

- 了解运输任务延误预测的业务背景
- 设计调度决策记录的特征与MongoDB数据模型
- 实现基于业务规则的模拟训练数据生成器
- 掌握XGBoost模型训练特征预处理与预测器封装
- 实现TransportTaskDispatchAgent智能体
- Java端集成AI延误预测服务
- 实现模型训练闭环（RabbitMQ + MongoDB 数据回流）
- 真实数据训练与模型切换

# 学习目标

今天课程将带领学生深入智能调度的第四个模块——运输任务延误预测。课程从规则调度的不足切入，引入AI预测辅助决策的理念，通过XGBoost训练延误预测模型并封装为轻量Agent，最终构建"预测 → 执行 → 反馈 → 再训练"的模型训练闭环。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解"规则调度 + AI预测"的协作模式：规则负责能不能装，AI负责会不会延误
- 认识10个调度特征（装载率、跳单数、剩余高优比例等）的业务含义
- 理解模型训练闭环的核心价值：用真实业务数据持续优化预测准确率

**【模型训练】**

- 掌握基于业务规则 + Sigmoid概率转换的模拟训练数据生成方法
- 能够使用XGBoost训练二分类延误预测模型，理解StandardScaler的作用
- 掌握模型持久化（pickle）与ModelManager + PredictService预测器封装

**【AI开发】**

- 理解无需LLM的轻量Agent开发模式（纯模型预测Agent）
- 掌握将XGBoost预测器封装为TransportTaskDispatchAgent的完整流程
- 了解不同置信度等级的划分逻辑与业务建议

**【Java集成】**

- 掌握在AIGC微服务中新增Feign接口对接AI预测服务的完整流程
- 理解DispatchJob中集成AI预测的调用时机与特征构造方式

**【训练闭环】**

- 理解RabbitMQ（CREATE/COMPLETE消息）在模型训练闭环中的作用
- 掌握MongoDB训练数据生命周期管理（mock → real切换）
- 掌握DispatchTrainConsumer消息幂等处理与真实数据再训练流程

# 1. 运输任务延误预测

## 1.1. 背景说明

前面我们已经学习过，用户下单后会生成订单，快递员取件后会生成运单，运单进入运输网络后，需要按照起始网点和目的网点进行合并。对于同一条线路上的运单，系统会将它们放入 Redis 队列中，等待车辆计划来消费。

当车辆计划到达调度中心时，系统要做的事情就是：

- 找到这辆车要跑的线路
- 从该线路对应的运单队列中取出一批运单
- 判断这些运单是否能够装入车辆
- 生成运输任务
- 后续由作业服务创建运输任务记录，再由司机完成运输

在传统系统中，这个过程通常通过规则完成。例如：

- 按优先级从高到低取运单
- 判断重量不能超过车辆最大载重
- 判断体积不能超过车辆最大容积
- 如果某个大单装不下，就跳过它，继续看后面的订单
- 如果车辆接近满载，就停止继续扫描

这种方案的优点是非常明确的：稳定、可解释、风险低。

📚 但是它也有不足。规则系统只知道"当前能不能装"，却很难判断"这次调度最终会不会延误"。

举个例子：

- 车辆装载率很高，看起来利用率很好，但可能因为订单数量太多导致装卸时间变长
- 跳过了多个大单，看起来车辆正常发出，但线路上可能积压了高优先级运单
- 车辆没有满载，看起来效率不高，但可能是为了保证时效而提前发车
- 当前线路剩余订单很多，即使本车按时发出，也可能导致后续车辆调度压力变大

这些问题很难只靠一两个固定规则判断，它们更像是一个基于历史经验的预测问题：**在过去类似的调度情况下，最终运输任务有没有延误？**

这个问题就可以通过引入AI技术来预测解决。

## 1.2. 需求分析

我们不是"让 AI 直接分配车辆和运单"，而是围绕运输任务调度做两件事情：

- **在线预测：**在 Java 调度服务生成运输任务时，调用 AI Agent，对本次调度结果进行延误风险预测
- **离线训练：**将每一次调度的特征和最终运输结果保存下来，作为后续训练 XGBoost 模型的数据

也就是说，系统每调度一次，就要记录一次"当时是怎么调度的"；运输任务完成后，再回填"最终有没有延误"。

这样就可以得到一条完整训练样本：

输入 X：调度当时的特征  

- 车辆重量使用率  
- 车辆体积使用率  
- 已分配订单数量  
- 平均订单重量  
- 最大订单重量占比  
- 被跳过订单数量  
- 剩余订单数量  
- 剩余高优先级订单比例  
- 调度轮次  

输出 y：真实业务结果  

- 运输任务最终是否延误

📚 有了大量这样的样本之后，模型就可以学习：

- 什么样的调度结果更容易延误
- 哪些特征对延误影响更大
- 当前调度结果的风险高不高

因此，我们真正要解决的问题是：如何把一次业务调度行为，沉淀成机器学习模型可以训练的数据，并在后续业务中反过来进行预测。

## 1.3. 整体业务流程

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780823364173-381c1a5a-6f0b-400c-8520-9eb8f82ad749.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**流程说明：**

- 调度服务执行规则调度，并生成当前任务的调度特征。
- 调度特征一方面发送给训练链路，记录本次决策的特征数据；另一方面调用 Agent 进行在线预测，判断任务是否存在延误风险。
- 调度系统根据预测结果创建运输任务，由作业服务进行保存和执行。
- 司机完成运输任务后，系统根据实际执行情况判断是否发生延误。
- 系统将任务的真实结果发送回训练链路，并更新对应的决策记录。
- 随着数据不断积累，系统使用历史特征和真实结果训练 XGBoost 模型。
- 训练后的模型重新部署到在线预测服务，为后续调度提供更准确的延误预测能力。

## 1.4. 为什么不让 AI 直接调度？

很多人会问：既然引入了 AI，为什么不直接让 AI 决定订单该分配给哪辆车？

原因在于运输调度是一个强约束场景，需要严格遵守容量、资源占用、任务唯一性和并发控制等业务规则。这些规则必须保证绝对正确，而 AI 模型并不适合直接承担此类确定性决策。

因此系统采用了**“规则调度 + AI预测”**的设计：

- 规则引擎负责执行调度逻辑，保证业务规则和流程稳定运行；
- AI 模型负责预测任务的延误风险，为调度提供决策参考。

这种方式有三个优势：

1. **稳定可靠：**即使 AI 服务异常，核心调度流程仍可正常运行。
2. **职责清晰：**Java 服务负责业务规则，AI 服务负责模型预测。
3. **便于演进：**先从预测和观察开始，后续再逐步扩展到策略优化和自动化决策。

所以，当前阶段 AI 的定位是辅助决策，而不是直接控制调度。它负责告诉系统“哪些任务可能延误”，而最终的调度执行仍由规则系统完成。

# 2. 模型训练

## 2.1. 特征设计

特征不是随便选的，而是从业务经验中提炼出来的。10 个特征分为三类：

**第一类：车辆利用率特征**

| 特征                | 含义      | 范围     |
| ----------------- | ------- | ------ |
| `usedWeightRatio` | 已使用重量比例 | [0, 1] |
| `usedVolumeRatio` | 已使用体积比例 | [0, 1] |

描述车辆是否接近满载。太低说明效率不高，太高可能装卸压力大。

---

**第二类：订单组合特征**

| 特征                    | 含义       |
| --------------------- | -------- |
| `orderCount`          | 已分配订单数量  |
| `avgWeight`           | 平均订单重量   |
| `stdWeight`           | 订单重量标准差  |
| `maxOrderWeightRatio` | 最大订单重量占比 |

同样 80% 装载率，10 个小单和 1 个大单对运输、装卸的影响完全不同。

---

**第三类：调度过程特征**

| 特征                           | 含义          |
| ---------------------------- | ----------- |
| `skippedOrderCount`          | 被跳过订单数（装不下） |
| `remainingOrderCount`        | 剩余未分配订单数    |
| `remainingHighPriorityRatio` | 剩余高优先级订单比例  |
| `rounds`                     | 调度循环轮次      |

跳过订单多→队列中有不少不合适的订单；剩余订单多→线路压力大；轮次多→调度复杂度高。

## 2.2. 数据模型

```
"""
调度决策记录数据模型

该模型对应MongoDB中的dispatch_decision_record集合
"""

from datetime import datetime
from typing import Optional, Dict, Any
from dataclasses import dataclass, field
from bson import ObjectId


@dataclass
class TruckInfo:
    """车辆信息"""
    maxWeight: float
    maxVolume: float


@dataclass
class Features:
    """调度特征数据"""
    usedWeightRatio: float
    usedVolumeRatio: float
    orderCount: int
    avgWeight: float
    stdWeight: float
    maxOrderWeightRatio: float
    skippedOrderCount: int
    remainingOrderCount: int
    remainingHighPriorityRatio: float
    rounds: int


@dataclass
class Result:
    """调度结果"""
    isFullLoaded: bool = False
    isDelayed: Optional[bool] = None
    manualAdjusted: Optional[bool] = None


@dataclass
class DispatchDecisionRecord:
    """
    调度决策记录数据模型

    该模型用于存储调度决策的完整信息，包括：
    - 车辆信息
    - 调度特征
    - 调度结果
    - 时间戳
    """

    dispatchDecisionId: str
    """调度决策唯一ID"""

    truck: TruckInfo
    """车辆信息"""

    features: Features
    """调度特征数据"""

    result: Result = field(default_factory=Result)
    """调度结果"""

    status: str = "PENDING"
    """状态：PENDING(待完成) 或 COMPLETED(已完成)"""

    createdAt: datetime = field(default_factory=datetime.utcnow)
    """创建时间"""

    updatedAt: datetime = field(default_factory=datetime.utcnow)
    """更新时间"""

    _id: Optional[ObjectId] = None
    """MongoDB文档ID"""

    def to_dict(self) -> Dict[str, Any]:
        """
        转换为字典格式，用于MongoDB存储

        Returns:
            Dict[str, Any]: 字典格式的记录数据
        """
        data = {
            "dispatchDecisionId": self.dispatchDecisionId,
            "truck": {
                "maxWeight": self.truck.maxWeight,
                "maxVolume": self.truck.maxVolume
            },
            "features": {
                "usedWeightRatio": self.features.usedWeightRatio,
                "usedVolumeRatio": self.features.usedVolumeRatio,
                "orderCount": self.features.orderCount,
                "avgWeight": self.features.avgWeight,
                "stdWeight": self.features.stdWeight,
                "maxOrderWeightRatio": self.features.maxOrderWeightRatio,
                "skippedOrderCount": self.features.skippedOrderCount,
                "remainingOrderCount": self.features.remainingOrderCount,
                "remainingHighPriorityRatio": self.features.remainingHighPriorityRatio,
                "rounds": self.features.rounds
            },
            "result": {
                "isFullLoaded": self.result.isFullLoaded,
                "isDelayed": self.result.isDelayed,
                "manualAdjusted": self.result.manualAdjusted
            },
            "status": self.status,
            "createdAt": self.createdAt,
            "updatedAt": self.updatedAt
        }

        if self._id:
            data["_id"] = self._id

        return data

    @classmethod
    def from_dict(cls, data: Dict[str, Any]) -> 'DispatchDecisionRecord':
        """
        从字典数据创建DispatchDecisionRecord实例

        Args:
            data (Dict[str, Any]): 字典格式的记录数据

        Returns:
            DispatchDecisionRecord: 数据模型实例
        """
        record = cls(
            dispatchDecisionId=data["dispatchDecisionId"],
            truck=TruckInfo(
                maxWeight=data["truck"]["maxWeight"],
                maxVolume=data["truck"]["maxVolume"]
            ),
            features=Features(
                usedWeightRatio=data["features"]["usedWeightRatio"],
                usedVolumeRatio=data["features"]["usedVolumeRatio"],
                orderCount=data["features"]["orderCount"],
                avgWeight=data["features"]["avgWeight"],
                stdWeight=data["features"]["stdWeight"],
                maxOrderWeightRatio=data["features"]["maxOrderWeightRatio"],
                skippedOrderCount=data["features"]["skippedOrderCount"],
                remainingOrderCount=data["features"]["remainingOrderCount"],
                remainingHighPriorityRatio=data["features"]["remainingHighPriorityRatio"],
                rounds=data["features"]["rounds"]
            ),
            result=Result(
                isFullLoaded=data["result"]["isFullLoaded"],
                isDelayed=data["result"].get("isDelayed"),
                manualAdjusted=data["result"].get("manualAdjusted")
            ),
            status=data["status"],
            createdAt=data["createdAt"],
            updatedAt=data["updatedAt"]
        )

        if "_id" in data:
            record._id = data["_id"]

        return record

    @classmethod
    def from_create_message(cls, message_data: Dict[str, Any]) -> 'DispatchDecisionRecord':
        """
        从CREATE消息创建记录

        Args:
            message_data (Dict[str, Any]): CREATE消息数据

        Returns:
            DispatchDecisionRecord: 数据模型实例
        """
        # 将时间戳转换为datetime对象
        created_at = datetime.utcfromtimestamp(message_data["createdAt"] / 1000)
        updated_at = datetime.utcfromtimestamp(message_data["updatedAt"] / 1000)

        return cls(
            dispatchDecisionId=message_data["dispatchDecisionId"],
            truck=TruckInfo(
                maxWeight=message_data["truck"]["maxWeight"],
                maxVolume=message_data["truck"]["maxVolume"]
            ),
            features=Features(
                usedWeightRatio=message_data["features"]["usedWeightRatio"],
                usedVolumeRatio=message_data["features"]["usedVolumeRatio"],
                orderCount=message_data["features"]["orderCount"],
                avgWeight=message_data["features"]["avgWeight"],
                stdWeight=message_data["features"]["stdWeight"],
                maxOrderWeightRatio=message_data["features"]["maxOrderWeightRatio"],
                skippedOrderCount=message_data["features"]["skippedOrderCount"],
                remainingOrderCount=message_data["features"]["remainingOrderCount"],
                remainingHighPriorityRatio=message_data["features"]["remainingHighPriorityRatio"],
                rounds=message_data["features"]["rounds"]
            ),
            result=Result(
                isFullLoaded=message_data["result"]["isFullLoaded"]
            ),
            status=message_data["status"],
            createdAt=created_at,
            updatedAt=updated_at
        )

    def update_from_complete_message(self, message_data: Dict[str, Any]) -> None:
        """
        使用COMPLETE消息更新记录

        Args:
            message_data (Dict[str, Any]): COMPLETE消息数据
        """
        self.result.isDelayed = message_data["isDelayed"]
        self.result.manualAdjusted = message_data["manualAdjusted"]
        self.status = "COMPLETED"
        self.updatedAt = datetime.utcnow()
```

```
from .dispatch_decision_record import *
```

## 2.3. 模拟数据

由于我们现在还没有生产环境的数据，所以先生成一些模拟数据来训练模型和业务代码开发，在后面，我们再使用真实的数据。

### 2.3.1. MongoDB操作层

由于数据是存储到MongoDB中的，所以，需要在Python中对MongoDB进行连接操作。训练完成后，修改 `application.yml` 中的模型模式配置：

```
ai:
  dispatch:
    model:
      enabled: true
      mode: real  # 从 mock 切换为 real
      path:
        mock: agent/dispatch/transport_task/models/mock_model.pkl
        real: agent/dispatch/transport_task/models/real_model.pkl
```

重启Agent服务后，`ModelManager` 会自动加载 `real_model.pkl`，后续预测将使用真实数据训练的模型。

```
mongo:
  uri: mongodb://cc:123321@192.168.150.101:27017
  database:
    ccAi: cc_ai
  collection:
    dispatchDecisionRecord: dispatch_decision_record
    dispatchDecisionRecordMock: dispatch_decision_record_mock
```

| **配置项**                                     | **说明**                                                          |
| ------------------------------------------- | --------------------------------------------------------------- |
| `**uri**`                                   | 连接地址，用户 `**cc**`，密码 `**123321**`，主机 `**192.168.150.101:27017**` |
| `**database.ccAi**`                         | 数据库名 `**cc_ai**`，专门存放AI模块相关数据                                   |
| `**collection.dispatchDecisionRecord**`     | 真实数据存储的表名                                                       |
| `**collection.dispatchDecisionRecordMock**` | 模拟数据存储的表名                                                       |

```
"""
调度决策记录数据访问层

负责与MongoDB的dispatch_decision_record集合进行交互
"""

from typing import Optional, List
from datetime import datetime

from pymongo import MongoClient, ASCENDING
from pymongo.errors import DuplicateKeyError
from bson import ObjectId

from config import config_manager, logger
from agent.dispatch.transport_task.model import DispatchDecisionRecord


class DispatchDecisionRepository:
    """
    调度决策记录数据访问对象

    提供MongoDB的增删改查操作，确保数据访问的幂等性
    """

    def __init__(self):
        """
        初始化MongoDB连接
        """
        # 从配置管理器获取MongoDB配置
        mongo_uri = config_manager.get("mongo.uri")
        database_name = config_manager.get("mongo.database.ccAi")
        collection_name = config_manager.get("mongo.collection.dispatchDecisionRecord")

        if not mongo_uri:
            raise ValueError("MongoDB URI 配置缺失")
        if not database_name:
            raise ValueError("MongoDB 数据库名配置缺失")
        if not collection_name:
            raise ValueError("MongoDB 集合名配置缺失")

        try:
            # 创建MongoDB客户端连接
            self.client = MongoClient(mongo_uri)
            self.database = self.client[database_name]
            self.collection = self.database[collection_name]

            # 创建唯一索引，确保dispatchDecisionId的唯一性
            self._create_indexes()

            logger.info(f"成功连接到MongoDB: {database_name}.{collection_name}")

        except Exception as e:
            logger.error(f"连接MongoDB失败: {e}")
            raise

    def _create_indexes(self):
        """
        创建必要的索引
        """
        try:
            # 创建dispatchDecisionId的唯一索引
            self.collection.create_index(
                [("dispatchDecisionId", ASCENDING)],
                unique=True,
                name="dispatch_decision_id_unique"
            )

            # 创建createdAt索引，用于查询优化
            self.collection.create_index(
                [("createdAt", ASCENDING)],
                name="created_at_index"
            )

            # 创建status索引，用于状态查询
            self.collection.create_index(
                [("status", ASCENDING)],
                name="status_index"
            )

            logger.info("MongoDB索引创建成功")

        except Exception as e:
            logger.warning(f"创建MongoDB索引时出现警告: {e}")

    def insert_record(self, record: DispatchDecisionRecord) -> bool:
        """
        插入新的调度决策记录（幂等操作）

        Args:
            record (DispatchDecisionRecord): 要插入的记录

        Returns:
            bool: 插入成功返回True，记录已存在返回False

        Raises:
            Exception: 其他数据库错误
        """
        try:
            # 转换为字典格式
            data = record.to_dict()

            # 插入记录
            result = self.collection.insert_one(data)

            if result.inserted_id:
                record._id = result.inserted_id
                logger.info(f"成功插入记录: {record.dispatchDecisionId}")
                return True
            else:
                logger.warning(f"插入记录失败: {record.dispatchDecisionId}")
                return False

        except DuplicateKeyError:
            # 记录已存在，幂等处理
            logger.info(f"记录已存在，跳过插入: {record.dispatchDecisionId}")
            return False

        except Exception as e:
            logger.error(f"插入记录时发生错误: {record.dispatchDecisionId}, 错误: {e}")
            raise

    def update_record_by_complete(self, dispatch_decision_id: str, is_delayed: bool, manual_adjusted: bool) -> bool:
        """
        根据COMPLETE消息更新记录

        Args:
            dispatch_decision_id (str): 调度决策ID
            is_delayed (bool): 是否延迟
            manual_adjusted (bool): 是否手动调整

        Returns:
            bool: 更新成功返回True，记录不存在返回False
        """
        try:
            # 构建更新数据
            update_data = {
                "$set": {
                    "result.isDelayed": is_delayed,
                    "result.manualAdjusted": manual_adjusted,
                    "status": "COMPLETED",
                    "updatedAt": datetime.utcnow()
                }
            }

            # 执行更新操作
            result = self.collection.update_one(
                {"dispatchDecisionId": dispatch_decision_id},
                update_data
            )

            if result.matched_count > 0:
                logger.info(f"成功更新记录: {dispatch_decision_id}")
                return True
            else:
                logger.warning(f"记录不存在，无法更新: {dispatch_decision_id}")
                return False

        except Exception as e:
            logger.error(f"更新记录时发生错误: {dispatch_decision_id}, 错误: {e}")
            raise

    def find_by_dispatch_decision_id(self, dispatch_decision_id: str) -> Optional[DispatchDecisionRecord]:
        """
        根据调度决策ID查找记录

        Args:
            dispatch_decision_id (str): 调度决策ID

        Returns:
            Optional[DispatchDecisionRecord]: 找到的记录，不存在返回None
        """
        try:
            data = self.collection.find_one({"dispatchDecisionId": dispatch_decision_id})

            if data:
                return DispatchDecisionRecord.from_dict(data)
            else:
                return None

        except Exception as e:
            logger.error(f"查找记录时发生错误: {dispatch_decision_id}, 错误: {e}")
            raise

    def find_by_status(self, status: str, limit: int = 1000) -> List[DispatchDecisionRecord]:
        """
        根据状态查找记录

        Args:
            status (str): 状态值
            limit (int): 返回记录数量限制

        Returns:
            List[DispatchDecisionRecord]: 记录列表
        """
        try:
            cursor = self.collection.find({"status": status}).limit(limit)
            records = []

            for data in cursor:
                records.append(DispatchDecisionRecord.from_dict(data))

            return records

        except Exception as e:
            logger.error(f"根据状态查找记录时发生错误: {status}, 错误: {e}")
            raise

    def find_completed_records(self, start_date: Optional[datetime] = None,
                             end_date: Optional[datetime] = None,
                             limit: int = 1000) -> List[DispatchDecisionRecord]:
        """
        查找已完成的记录，用于模型训练

        Args:
            start_date (Optional[datetime]): 开始时间
            end_date (Optional[datetime]): 结束时间
            limit (int): 返回记录数量限制

        Returns:
            List[DispatchDecisionRecord]: 已完成的记录列表
        """
        try:
            # 构建查询条件
            query = {"status": "COMPLETED"}

            # 添加时间范围过滤
            if start_date or end_date:
                time_query = {}
                if start_date:
                    time_query["$gte"] = start_date
                if end_date:
                    time_query["$lte"] = end_date

                if time_query:
                    query["createdAt"] = time_query

            cursor = self.collection.find(query).limit(limit)
            records = []

            for data in cursor:
                records.append(DispatchDecisionRecord.from_dict(data))

            logger.info(f"找到 {len(records)} 条已完成记录")
            return records

        except Exception as e:
            logger.error(f"查找已完成记录时发生错误: {e}")
            raise

    def get_statistics(self) -> dict:
        """
        获取集合统计信息

        Returns:
            dict: 统计信息
        """
        try:
            total_count = self.collection.count_documents({})
            pending_count = self.collection.count_documents({"status": "PENDING"})
            completed_count = self.collection.count_documents({"status": "COMPLETED"})

            return {
                "total": total_count,
                "pending": pending_count,
                "completed": completed_count
            }

        except Exception as e:
            logger.error(f"获取统计信息时发生错误: {e}")
            raise

    def close(self):
        """
        关闭MongoDB连接
        """
        try:
            if hasattr(self, 'client') and self.client:
                self.client.close()
                logger.info("MongoDB连接已关闭")
        except Exception as e:
            logger.error(f"关闭MongoDB连接时发生错误: {e}")


# 创建全局仓库实例
dispatch_decision_repository = DispatchDecisionRepository()
```

```
from .DispatchDecisionRepository import dispatch_decision_repository
```

📚**代码说明：**

该持久层是 Python 端与 MongoDB 交互的核心，围绕 dispatchDecisionId 提供三个关键能力：

- 初始化与索引（`__init__`、`_create_indexes`）  
  唯一索引的意义：MQ 消息可能重复投递，没有唯一约束时同一条调度决策会被重复保存，导致训练数据冗余。
- CREATE：插入 PENDING 记录（`insert_record`）
- COMPLETE：回填真实标签（`update_record_by_complete`）
- 模型训练数据读取（`find_completed_records`）

### 2.3.2. 生成模拟数据

```
"""
模拟数据生成器

根据业务规则自动生成调度训练数据，并写入MongoDB的dispatch_decision_record_mock集合
"""

import random
from datetime import datetime, timedelta

import sys
import os
sys.path.append(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(__file__))))))

from config import config_manager, logger
from agent.dispatch.transport_task.model import DispatchDecisionRecord, TruckInfo, Features, Result
from agent.dispatch.transport_task.repository import dispatch_decision_repository


class MockDataGenerator:
    """
    模拟数据生成器

    根据业务规则生成符合真实分布的调度训练数据
    """

    def __init__(self):
        """
        初始化生成器
        """
        self.mock_collection_name = config_manager.get("mongo.collection.dispatchDecisionRecordMock")
        if not self.mock_collection_name:
            raise ValueError("MongoDB Mock集合名配置缺失")

        logger.info(f"模拟数据将写入集合: {self.mock_collection_name}")

    def _calculate_delay_probability(self, features: Features) -> float:
        """
        根据业务规则计算延误概率（优化版本）

        业务规则：
        - 高装载率 + 高优先级剩余订单 → 高延误概率
        - 低装载率 + 无跳单 + 低优先级 → 低延误概率
        - 增加极端情况的概率差异，提高模型置信度

        Args:
            features (Features): 调度特征

        Returns:
            float: 延误概率 (0-1)
        """
        # 判断极端情况，直接返回高/低概率

        # 高延误风险情况：高装载率 + 高优先级剩余 + 多跳单
        if (features.usedWeightRatio > 0.85 and
            features.remainingHighPriorityRatio > 0.4 and
            features.skippedOrderCount > 3):
            return 0.9

        # 高延误风险情况：多轮次 + 多剩余订单
        if features.rounds > 4 and features.remainingOrderCount > 8:
            return 0.85

        # 低延误风险情况：低装载率 + 无跳单 + 少剩余
        if (features.usedWeightRatio < 0.4 and
            features.skippedOrderCount == 0 and
            features.remainingOrderCount <= 2):
            return 0.1

        # 低延误风险情况：首次配送 + 低优先级
        if features.rounds == 1 and features.remainingHighPriorityRatio < 0.1:
            return 0.15

        # 中等风险情况：使用加权计算
        base_prob = 0.4  # 降低基础延误概率，平衡数据分布

        # 装载率影响：装载率越高，延误概率越高（与之前逻辑相反，更符合实际）
        weight_factor = features.usedWeightRatio * 0.3

        # 跳单影响：跳单越多，延误概率越高
        skip_factor = min(features.skippedOrderCount / 8, 1.0) * 0.25

        # 剩余高优先级影响：剩余高优先级越多，延误概率越高
        priority_factor = features.remainingHighPriorityRatio * 0.25

        # 剩余订单数量影响：剩余越多，延误概率越高
        remaining_factor = min(features.remainingOrderCount / 12, 1.0) * 0.15

        # 轮次影响：轮次越多，延误概率越高
        rounds_factor = min(features.rounds / 6, 1.0) * 0.15

        # 综合计算延误概率
        delay_prob = (base_prob + weight_factor + skip_factor +
                     priority_factor + remaining_factor + rounds_factor)

        # 限制在合理范围内
        return max(0.1, min(0.9, delay_prob))

    def _generate_mock_features(self, truck: TruckInfo) -> Features:
        """
        生成模拟特征数据（优化版本，增加特征间一致性）

        确保特征间的业务逻辑一致性：
        - 重量装载率和体积装载率应该正相关
        - 订单数量和平均重量决定总重量
        - 最大订单重量占比 = 最大单票重量 / 车辆最大载重，与Java侧语义一致

        Args:
            truck: 车辆信息，用于计算maxOrderWeightRatio

        Returns:
            Features: 模拟特征对象
        """
        # 生成基础参数
        order_count = random.randint(5, 30)
        avg_weight = random.uniform(50, 200)

        # 计算总重量相关的装载率（保持一致性）
        base_weight_ratio = random.uniform(0.3, 0.95)
        base_volume_ratio = base_weight_ratio * random.uniform(0.7, 1.3)  # 体积率与重量率相关但有波动

        used_weight_ratio = min(1.0, base_weight_ratio)
        used_volume_ratio = min(0.95, max(0.1, base_volume_ratio))

        # 标准差与平均重量相关
        std_weight = avg_weight * random.uniform(0.1, 0.4)

        # 最大订单重量占比 = 最大单票重量 / 车辆最大载重（与Java侧语义一致）
        max_order_weight = avg_weight * random.uniform(1.5, 3.0)  # 最大订单是平均的1.5-3倍
        max_order_weight_ratio = min(0.4, max_order_weight / truck.maxWeight)

        # 其他特征
        skipped_order_count = random.randint(0, min(8, order_count // 3))
        remaining_order_count = random.randint(0, 15)
        remaining_high_priority_ratio = random.uniform(0, 0.6)
        rounds = random.randint(1, 5)

        # 增加一些极端情况的样本
        if random.random() < 0.1:  # 10%概率生成极端高延误风险样本
            used_weight_ratio = random.uniform(0.85, 0.98)
            used_volume_ratio = random.uniform(0.8, 0.95)
            remaining_high_priority_ratio = random.uniform(0.4, 0.7)
            skipped_order_count = random.randint(4, 8)
            rounds = random.randint(4, 6)
            remaining_order_count = random.randint(8, 15)
        elif random.random() < 0.1:  # 10%概率生成极端低延误风险样本
            used_weight_ratio = random.uniform(0.2, 0.4)
            used_volume_ratio = random.uniform(0.15, 0.35)
            remaining_high_priority_ratio = random.uniform(0, 0.1)
            skipped_order_count = 0
            rounds = 1
            remaining_order_count = random.randint(0, 2)

        return Features(
            usedWeightRatio=used_weight_ratio,
            usedVolumeRatio=used_volume_ratio,
            orderCount=order_count,
            avgWeight=avg_weight,
            stdWeight=std_weight,
            maxOrderWeightRatio=max_order_weight_ratio,
            skippedOrderCount=skipped_order_count,
            remainingOrderCount=remaining_order_count,
            remainingHighPriorityRatio=remaining_high_priority_ratio,
            rounds=rounds
        )

    def _generate_mock_result(self, features: Features) -> Result:
        """
        根据特征生成模拟结果

        Args:
            features (Features): 调度特征

        Returns:
            Result: 模拟结果对象
        """
        # 计算延误概率
        delay_prob = self._calculate_delay_probability(features)

        # 根据概率决定是否延误
        is_delayed = random.random() < delay_prob

        # 手动调整概率（一般较少）
        manual_adjusted = random.random() < 0.1

        # 装载完成概率与装载率相关
        is_full_loaded = features.usedWeightRatio > 0.7

        return Result(
            isFullLoaded=is_full_loaded,
            isDelayed=is_delayed,
            manualAdjusted=manual_adjusted
        )

    def _generate_single_record(self, index: int) -> DispatchDecisionRecord:
        """
        生成单条模拟记录

        Args:
            index (int): 记录索引

        Returns:
            DispatchDecisionRecord: 模拟记录
        """
        # 生成唯一ID
        dispatch_decision_id = f"mock_{index:08d}_{int(datetime.now().timestamp())}"

        # 生成车辆信息
        truck = TruckInfo(
            maxWeight=random.uniform(5000, 15000),
            maxVolume=random.uniform(5, 15)
        )

        # 生成特征
        features = self._generate_mock_features(truck)

        # 生成结果
        result = self._generate_mock_result(features)

        # 生成时间戳
        created_at = datetime.now() - timedelta(days=random.randint(0, 30))
        updated_at = created_at + timedelta(minutes=random.randint(10, 120))

        return DispatchDecisionRecord(
            dispatchDecisionId=dispatch_decision_id,
            truck=truck,
            features=features,
            result=result,
            status="COMPLETED",
            createdAt=created_at,
            updatedAt=updated_at
        )

    def generate_mock_data(self, count: int = 1000) -> int:
        """
        生成指定数量的模拟数据

        Args:
            count (int): 生成数量

        Returns:
            int: 成功生成的记录数量
        """
        logger.info(f"开始生成 {count} 条模拟数据...")

        success_count = 0
        batch_size = 100

        try:
            # 切换到mock集合
            original_collection = dispatch_decision_repository.collection
            mock_database = dispatch_decision_repository.client[
                config_manager.get("mongo.database.ccAi")
            ]
            mock_collection = mock_database[self.mock_collection_name]
            dispatch_decision_repository.collection = mock_collection

            # 创建索引
            mock_collection.create_index([("dispatchDecisionId", 1)], unique=True)

            for i in range(0, count, batch_size):
                batch_count = min(batch_size, count - i)
                batch_records = []

                # 生成一批记录
                for j in range(batch_count):
                    try:
                        record = self._generate_single_record(i + j)
                        batch_records.append(record.to_dict())
                    except Exception as e:
                        logger.error(f"生成单条记录失败 (index={i+j}): {e}")
                        continue

                # 批量插入
                if batch_records:
                    try:
                        result = mock_collection.insert_many(batch_records, ordered=False)
                        success_count += len(result.inserted_ids)
                        logger.info(f"已生成 {success_count}/{count} 条记录")
                    except Exception as e:
                        # 处理重复键等错误
                        for record_data in batch_records:
                            try:
                                mock_collection.insert_one(record_data)
                                success_count += 1
                            except Exception as single_error:
                                logger.warning(f"插入单条记录失败: {single_error}")

            logger.info(f"模拟数据生成完成，成功插入 {success_count} 条记录")

        except Exception as e:
            logger.error(f"生成模拟数据时发生错误: {e}")
        finally:
            # 恢复原始集合
            dispatch_decision_repository.collection = original_collection

        return success_count

    def clear_mock_data(self) -> int:
        """
        清除所有模拟数据

        Returns:
            int: 删除的记录数量
        """
        try:
            # 切换到mock集合
            mock_database = dispatch_decision_repository.client[
                config_manager.get("mongo.database.ccAi")
            ]
            mock_collection = mock_database[self.mock_collection_name]

            # 删除所有数据
            result = mock_collection.delete_many({})
            logger.info(f"已清除 {result.deleted_count} 条模拟数据")

            return result.deleted_count

        except Exception as e:
            logger.error(f"清除模拟数据时发生错误: {e}")
            return 0


def generate_mock_dataset(count: int = 1000):
    """
    生成模拟数据集的便捷函数

    Args:
        count (int): 生成数量
    """
    generator = MockDataGenerator()
    return generator.generate_mock_data(count)


def clear_mock_dataset():
    """
    清除模拟数据集的便捷函数
    """
    generator = MockDataGenerator()
    return generator.clear_mock_data()


if __name__ == "__main__":
    # 生成10000条模拟数据
    generator = MockDataGenerator()
    success_count = generator.generate_mock_data(10000)

    logger.info(f"模拟数据生成完成，共生成 {success_count} 条记录")
```

查看数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780837978779-d930b416-5227-4e21-a612-b1b17ef7d32e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

生成的数据如下：

```
{
    "_id" : ObjectId("6a256e14cd1077beaaadff37"),
    "dispatchDecisionId" : "mock_00000000_1780837908",
    "truck" : {
        "maxWeight" : 14778.109323958275,
        "maxVolume" : 8.70543607858486
    },
    "features" : {
        "usedWeightRatio" : 0.34136050262008644,
        "usedVolumeRatio" : 0.3772598989489801,
        "orderCount" : NumberInt(6),
        "avgWeight" : 79.83716506295583,
        "stdWeight" : 20.215879674516398,
        "maxOrderWeightRatio" : 0.11826776403836926,
        "skippedOrderCount" : NumberInt(2),
        "remainingOrderCount" : NumberInt(0),
        "remainingHighPriorityRatio" : 0.1742132633950472,
        "rounds" : NumberInt(5)
    },
    "result" : {
        "isFullLoaded" : false,
        "isDelayed" : true,
        "manualAdjusted" : false
    },
    "status" : "COMPLETED",
    "createdAt" : ISODate("2026-05-21T21:11:48.472+0000"),
    "updatedAt" : ISODate("2026-05-21T21:48:48.472+0000")
}
```

## 2.4. 模型训练

模型训练脚本支持了mock数据和真实数据，通过配置文件可以指定模型存储的位置：

```
ai:
  dispatch: # AI 调度模型配置
    model:
      enabled: true
      mode: mock  # mock/real
      path:
        mock: agent/dispatch/transport_task/models/mock_model.pkl
        real: agent/dispatch/transport_task/models/real_model.pkl
```

完整训练代码：

```
"""
XGBoost 模型训练器

职责：
    - 从 MongoDB 读取调度决策记录（真实数据 or 模拟数据）
    - 对特征进行预处理与标准化
    - 训练 XGBoost 二分类模型（预测是否延误）
    - 将模型与 Scaler 一起持久化，供推理阶段使用
"""
import os
import pickle
from datetime import datetime
from typing import Dict, Optional, Tuple

import pandas as pd
import xgboost as xgb
from sklearn.metrics import (
    accuracy_score,
    f1_score,
    precision_score,
    recall_score,
    roc_auc_score,
)
from sklearn.model_selection import train_test_split
from sklearn.preprocessing import StandardScaler

from config import config_manager, logger
from agent.dispatch.transport_task.repository import dispatch_decision_repository
from util import get_project_root

# ---------------------------------------------------------------------------
# 常量
# ---------------------------------------------------------------------------

# 参与训练的特征列（与 MongoDB 文档中的字段名保持一致）
FEATURE_COLUMNS: list[str] = [
    "usedWeightRatio",
    "usedVolumeRatio",
    "orderCount",
    "avgWeight",
    "stdWeight",
    "maxOrderWeightRatio",
    "skippedOrderCount",
    "remainingOrderCount",
    "remainingHighPriorityRatio",
    "rounds",
]

# 预测目标列
TARGET_COLUMN: str = "isDelayed"

# XGBoost 默认超参数
# 注意：early_stopping_rounds 在 XGBoost >= 1.6 后必须在构造函数中指定，
#       不再作为 fit() 的参数传入。
DEFAULT_MODEL_PARAMS: Dict = {
    "objective": "binary:logistic",
    "eval_metric": "logloss",
    "max_depth": 8,              # 增加深度以提高模型表达能力
    "learning_rate": 0.05,       # 降低学习率，增加稳定性
    "n_estimators": 300,         # 进一步增加树的数量
    "subsample": 0.8,
    "colsample_bytree": 0.8,
    "random_state": 42,
    "early_stopping_rounds": 15, # 增加早停轮次
    "min_child_weight": 1,       # 降低最小叶子权重
    "gamma": 0.1,               # 添加gamma参数增加正则化
}


# ---------------------------------------------------------------------------
# 主类
# ---------------------------------------------------------------------------


class XGBoostTrainer:
    """
    XGBoost 模型训练器

    完整训练流程：
        1. 从 MongoDB 拉取已完成的调度记录
        2. 特征预处理（缺失值填充 + StandardScaler 标准化）
        3. 划分训练集 / 测试集并训练模型
        4. 在测试集上打印评估指标
        5. 将 (model, scaler) 一同序列化保存，确保推理时输入分布一致
    """

    def __init__(self, model_params: Optional[Dict] = None) -> None:
        """
        初始化训练器。

        Args:
            model_params: 自定义 XGBoost 超参数字典；若为 None 则使用默认值。
        """
        self.feature_columns = FEATURE_COLUMNS
        self.target_column = TARGET_COLUMN
        # 允许外部传入超参数，便于调参实验
        self.model_params = model_params if model_params is not None else DEFAULT_MODEL_PARAMS.copy()

        logger.info("XGBoostTrainer 初始化完成，特征列数：%d", len(self.feature_columns))

    # ------------------------------------------------------------------
    # 私有方法
    # ------------------------------------------------------------------

    def _get_data_from_mongodb(
        self,
        use_mock_data: bool = False,
        start_date: Optional[datetime] = None,
        end_date: Optional[datetime] = None,
        limit: int = 10_000,
    ) -> pd.DataFrame:
        """
        从 MongoDB 拉取调度决策记录并转换为 DataFrame。

        使用 mock 数据时，会临时将 repository 的 collection 切换到模拟集合，
        并在 finally 块中无论是否异常都恢复原始集合，避免全局状态污染。

        Args:
            use_mock_data: True 时读取模拟集合，False 时读取真实集合。
            start_date:    数据筛选起始时间（None 表示不限）。
            end_date:      数据筛选结束时间（None 表示不限）。
            limit:         最多返回的记录条数。

        Returns:
            包含特征列与目标列的 DataFrame；若无数据则返回空 DataFrame。
        """
        # 保存原始集合引用，用于 finally 恢复
        original_collection = dispatch_decision_repository.collection

        try:
            if use_mock_data:
                # 临时切换到模拟集合
                mock_db = dispatch_decision_repository.client[
                    config_manager.get("mongo.database.ccAi")
                ]
                dispatch_decision_repository.collection = mock_db[
                    config_manager.get("mongo.collection.dispatchDecisionRecordMock")
                ]
                logger.info("已切换至模拟数据集合")
            else:
                logger.info("使用真实数据集合")

            records = dispatch_decision_repository.find_completed_records(
                start_date, end_date, limit
            )

            if not records:
                logger.warning("MongoDB 中未找到符合条件的记录")
                return pd.DataFrame()

            # 将每条记录展平为字典，再批量构建 DataFrame（比逐行 append 高效）
            data_list = [
                {
                    # ---- 特征 ----
                    "usedWeightRatio":           record.features.usedWeightRatio,
                    "usedVolumeRatio":           record.features.usedVolumeRatio,
                    "orderCount":                record.features.orderCount,
                    "avgWeight":                 record.features.avgWeight,
                    "stdWeight":                 record.features.stdWeight,
                    "maxOrderWeightRatio":       record.features.maxOrderWeightRatio,
                    "skippedOrderCount":         record.features.skippedOrderCount,
                    "remainingOrderCount":       record.features.remainingOrderCount,
                    "remainingHighPriorityRatio": record.features.remainingHighPriorityRatio,
                    "rounds":                    record.features.rounds,
                    # ---- 标签及辅助字段 ----
                    "isDelayed":      record.result.isDelayed,
                    "manualAdjusted": record.result.manualAdjusted,
                    "isFullLoaded":   record.result.isFullLoaded,
                }
                for record in records
            ]

            df = pd.DataFrame(data_list)
            logger.info("成功获取 %d 条训练记录", len(df))
            return df

        except Exception as exc:
            logger.error("从 MongoDB 获取数据时发生异常：%s", exc, exc_info=True)
            return pd.DataFrame()

        finally:
            # 无论是否异常，都恢复原始集合，防止全局状态污染
            dispatch_decision_repository.collection = original_collection

    def _prepare_features(
        self, df: pd.DataFrame
    ) -> Tuple[pd.DataFrame, pd.Series, StandardScaler]:
        """
        特征预处理：缺失值填充 → StandardScaler 标准化。

        注意：返回已 fit 的 scaler，调用方需将其与模型一起保存，
        以保证推理阶段与训练阶段的数据分布完全一致。

        Args:
            df: 原始 DataFrame，需包含 feature_columns 和 target_column。

        Returns:
            X_scaled: 标准化后的特征矩阵。
            y:        目标向量（0/1）。
            scaler:   已 fit 的 StandardScaler 实例。

        Raises:
            ValueError: 数据中缺少必要的列时抛出。
            Exception:  其他预处理异常。
        """
        # 校验必要列是否存在
        missing_cols = set(self.feature_columns + [self.target_column]) - set(df.columns)
        if missing_cols:
            raise ValueError(f"DataFrame 缺少以下必要列：{missing_cols}")

        delay_count = int(df[self.target_column].sum())
        normal_count = len(df) - delay_count
        logger.info(
            "数据概览 — 总量：%d，延误：%d，正常：%d，延误率：%.2f%%",
            len(df), delay_count, normal_count,
            delay_count / len(df) * 100,
        )

        try:
            X = df[self.feature_columns].copy()
            y = df[self.target_column].copy()

            # 用各列均值填充缺失值（简单可靠，适合数值型特征）
            X.fillna(X.mean(numeric_only=True), inplace=True)

            # fit_transform 并保留列名与索引，便于后续特征重要性分析
            scaler = StandardScaler()
            X_scaled = pd.DataFrame(
                scaler.fit_transform(X),
                columns=X.columns,
                index=X.index,
            )

            logger.info("特征预处理完成")
            return X_scaled, y, scaler

        except Exception as exc:
            logger.error("特征预处理时发生异常：%s", exc, exc_info=True)
            raise

    def _train_model(
        self,
        X: pd.DataFrame,
        y: pd.Series,
    ) -> xgb.XGBClassifier:
        """
        划分数据集并训练 XGBoost 模型，训练完成后在测试集上打印评估指标。

        Args:
            X: 标准化后的特征矩阵。
            y: 目标向量。

        Returns:
            训练完成的 XGBClassifier 实例。

        Raises:
            Exception: 训练过程中的任何异常。
        """
        try:
            # stratify=y 保证训练集与测试集中正负样本比例一致
            X_train, X_test, y_train, y_test = train_test_split(
                X, y, test_size=0.2, random_state=42, stratify=y
            )
            logger.info("训练集：%d 条，测试集：%d 条", len(X_train), len(X_test))

            model = xgb.XGBClassifier(**self.model_params)

            # eval_set 用于 early stopping 监控（early_stopping_rounds 已在构造函数中指定）
            # verbose=False 避免每轮日志刷屏
            model.fit(
                X_train, y_train,
                eval_set=[(X_test, y_test)],
                verbose=False,
            )

            # ---------- 评估 ----------
            y_pred = model.predict(X_test)
            y_prob = model.predict_proba(X_test)[:, 1]

            metrics: Dict[str, float] = {
                "accuracy":  accuracy_score(y_test, y_pred),
                "precision": precision_score(y_test, y_pred, zero_division=0),
                "recall":    recall_score(y_test, y_pred, zero_division=0),
                "f1":        f1_score(y_test, y_pred, zero_division=0),
                "auc":       roc_auc_score(y_test, y_prob),
            }
            logger.info(
                "测试集评估 — 准确率：%.4f，精确率：%.4f，召回率：%.4f，F1：%.4f，AUC：%.4f",
                metrics["accuracy"], metrics["precision"],
                metrics["recall"],   metrics["f1"], metrics["auc"],
            )

            return model

        except Exception as exc:
            logger.error("模型训练时发生异常：%s", exc, exc_info=True)
            raise

    def _save_artifact(
        self,
        model: xgb.XGBClassifier,
        scaler: StandardScaler,
        model_path: str,
    ) -> bool:
        """
        将 model 与 scaler 打包序列化保存到同一文件。

        两者必须同时保存：推理时需要用同一个 scaler 对输入做归一化，
        才能保证输入分布与训练时一致，避免预测偏差。

        保存格式（pickle dict）：
            {
                "model":  XGBClassifier,
                "scaler": StandardScaler,
                "feature_columns": List[str],   # 用于推理时校验输入列
                "saved_at": str,                # 保存时间戳，便于追溯
            }

        Args:
            model:      训练完成的 XGBClassifier。
            scaler:     与模型配套的 StandardScaler。
            model_path: 目标文件路径（含文件名）。

        Returns:
            True 表示保存成功，False 表示失败。
        """
        try:
            os.makedirs(os.path.dirname(model_path), exist_ok=True)

            artifact = {
                "model":           model,
                "scaler":          scaler,
                "feature_columns": self.feature_columns,
                "saved_at":        datetime.now().isoformat(),
            }

            with open(model_path, "wb") as fp:
                pickle.dump(artifact, fp)

            logger.info("模型 artifact（model + scaler）已保存至：%s", model_path)
            return True

        except Exception as exc:
            logger.error("保存模型时发生异常：%s", exc, exc_info=True)
            return False

    # ------------------------------------------------------------------
    # 公开方法
    # ------------------------------------------------------------------

    def train_and_save(
        self,
        use_mock_data: bool = False,
        model_path: Optional[str] = None,
        start_date: Optional[datetime] = None,
        end_date: Optional[datetime] = None,
        limit: int = 10_000,
    ) -> bool:
        """
        完整训练流程入口：数据获取 → 特征预处理 → 模型训练 → 持久化保存。

        Args:
            use_mock_data: True 时使用模拟集合，False 时使用真实集合。
            model_path:    模型文件保存路径；若为 None 则从配置读取。
            start_date:    数据筛选起始时间。
            end_date:      数据筛选结束时间。
            limit:         最多拉取的记录条数。

        Returns:
            True 表示训练与保存均成功，False 表示任意步骤失败。
        """
        logger.info("========== 开始训练 XGBoost 模型（%s）==========",
                    "mock 数据" if use_mock_data else "真实数据")
        try:
            # 1. 获取数据
            df = self._get_data_from_mongodb(use_mock_data, start_date, end_date, limit)
            if df.empty:
                logger.error("训练数据为空，终止训练")
                return False

            # 2. 特征预处理（同时返回 scaler，避免推理时数据分布不一致）
            X, y, scaler = self._prepare_features(df)

            # 3. 训练模型
            model = self._train_model(X, y)

            # 4. 确定保存路径
            if model_path is None:
                config_key = (
                    "ai.dispatch.model.path.mock" if use_mock_data
                    else "ai.dispatch.model.path.real"
                )
                model_path = get_project_root() / config_manager.get(config_key)

            if not model_path:
                logger.error("模型保存路径未配置（config key: %s）", config_key)
                return False

            # 5. 保存 model + scaler
            success = self._save_artifact(model, scaler, model_path)
            if success:
                logger.info("========== 模型训练完成 ==========")
            return success

        except Exception as exc:
            logger.error("训练流程中发生未预期异常：%s", exc, exc_info=True)
            return False


# ---------------------------------------------------------------------------
# 便捷函数
# ---------------------------------------------------------------------------


def train_mock_model() -> bool:
    """使用模拟数据训练并保存模型。"""
    return XGBoostTrainer().train_and_save(use_mock_data=True)


def train_real_model() -> bool:
    """使用真实数据训练并保存模型。"""
    return XGBoostTrainer().train_and_save(use_mock_data=False)


# ---------------------------------------------------------------------------
# 脚本入口
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    trainer = XGBoostTrainer()

    logger.info("开始训练模拟数据模型...")
    ok = trainer.train_and_save(use_mock_data=True, limit=20000)
    logger.info("模拟模型训练%s", "成功" if ok else "失败")
```

```
"""
训练模块初始化
"""

__all__ = ['generate_mock_data', 'train_xgboost']
```

运行训练脚本，会有类似下面的输出：

```
2026-06-07 21:17:07,580 - chain-cloud-agent-server - INFO - 模型加载成功
2026-06-07 21:17:08,019 - chain-cloud-agent-server - INFO - MongoDB索引创建成功
2026-06-07 21:17:08,019 - chain-cloud-agent-server - INFO - 成功连接到MongoDB: cc_ai.dispatch_decision_record
2026-06-07 21:17:08,019 - chain-cloud-agent-server - INFO - XGBoostTrainer 初始化完成，特征列数：10
2026-06-07 21:17:08,020 - chain-cloud-agent-server - INFO - 开始训练模拟数据模型...
2026-06-07 21:17:08,020 - chain-cloud-agent-server - INFO - ========== 开始训练 XGBoost 模型（mock 数据）==========
2026-06-07 21:17:08,020 - chain-cloud-agent-server - INFO - 已切换至模拟数据集合
2026-06-07 21:17:08,219 - chain-cloud-agent-server - INFO - 找到 10000 条已完成记录
2026-06-07 21:17:08,265 - chain-cloud-agent-server - INFO - 成功获取 10000 条训练记录
2026-06-07 21:17:08,281 - chain-cloud-agent-server - INFO - 数据概览 — 总量：10000，延误：7695，正常：2305，延误率：76.95%
2026-06-07 21:17:08,296 - chain-cloud-agent-server - INFO - 特征预处理完成
2026-06-07 21:17:08,305 - chain-cloud-agent-server - INFO - 训练集：8000 条，测试集：2000 条
2026-06-07 21:17:08,498 - chain-cloud-agent-server - INFO - 测试集评估 — 准确率：0.8565，精确率：0.8610，召回率：0.9701，F1：0.9123，AUC：0.7603
2026-06-07 21:17:08,502 - chain-cloud-agent-server - INFO - 模型 artifact（model + scaler）已保存至：F:\code\chain-cloud-project\chain-cloud-agent-server\agent\dispatch\transport_task\models\mock_model.pkl
2026-06-07 21:17:08,503 - chain-cloud-agent-server - INFO - ========== 模型训练完成 ==========
2026-06-07 21:17:08,504 - chain-cloud-agent-server - INFO - 模拟模型训练成功
```

从训练结果来看，延误率比较高，这个是与模拟生成的数据有关。

## 2.5. 预测封装

### 2.5.1. 模型管理器

首先需要编写模型管理器，用于模型的管理和加载。

```
"""
模型管理器 (model_manager.py)

职责：
    - 根据配置动态加载和切换 XGBoost 预测模型
    - 提供线程安全的模型状态管理
    - 推理前自动应用与训练配套的 StandardScaler，保证数据分布一致

pickle artifact 格式（由 train_xgboost.py 写入）：
    {
        "model":           XGBClassifier,    # 训练好的分类模型
        "scaler":          StandardScaler,   # 与模型配套的特征标准化器
        "feature_columns": List[str],        # 训练时的特征顺序，用于推理校验
        "saved_at":        str,              # 保存时间戳，便于追溯版本
    }

⚠️  推理时必须先用 scaler 对原始特征做 transform，再送入模型，
    否则输入分布与训练时不一致，预测结果将不可信。
"""

import os
import pickle
import threading
from dataclasses import dataclass, field
from typing import List, Optional

import numpy as np
import pandas as pd
import xgboost as xgb
from sklearn.preprocessing import StandardScaler

from config import config_manager, logger
from util import get_project_root


# ---------------------------------------------------------------------------
# 常量
# ---------------------------------------------------------------------------

# 合法的模型模式
VALID_MODES = frozenset({"mock", "real"})

# 支持的文件格式（按加载方式分类）
_PICKLE_EXTENSIONS = frozenset({".pkl", ".pickle"})
_NATIVE_EXTENSIONS = frozenset({".json", ".ubj"})

# 默认特征维度（从配置读取，兜底值与训练脚本保持一致）
EXPECTED_FEATURE_COUNT: int = config_manager.get(
    "ai.dispatch.model.feature_count", 10
)


# ---------------------------------------------------------------------------
# 内部数据类：加载产物
# ---------------------------------------------------------------------------

@dataclass
class _ModelArtifact:
    """
    pickle 文件中的完整加载产物。

    model 和 scaler 必须成对使用：
        scaler 在训练时 fit，推理时必须用同一个 scaler 做 transform，
        才能保证输入分布与训练阶段一致。
    """
    model: xgb.XGBClassifier
    scaler: Optional[StandardScaler] = None
    feature_columns: List[str] = field(default_factory=list)
    saved_at: str = ""


# ---------------------------------------------------------------------------
# ModelManager
# ---------------------------------------------------------------------------

class ModelManager:
    """
    XGBoost 模型管理器（线程安全单例）

    加载流程：
        1. 从磁盘读取 pickle artifact（model + scaler + feature_columns）
        2. 将 model / scaler / feature_columns 分别存入实例属性

    推理流程（predict）：
        1. 校验特征格式与维度
        2. 若存在 scaler，先做 transform（与训练阶段对齐）
        3. 调用 model.predict / predict_proba，返回结构化结果

    典型用法：
        from model_manager import model_manager

        if model_manager.load_model():
            result = model_manager.predict(features)
    """

    # ------------------------------------------------------------------
    # 初始化
    # ------------------------------------------------------------------

    def __init__(self) -> None:
        # 核心推理对象
        self._model: Optional[xgb.XGBClassifier] = None
        self._scaler: Optional[StandardScaler] = None     # 必须与 model 配套使用
        self._feature_columns: List[str] = []             # 训练时的特征顺序

        # 状态标志
        self._current_mode: Optional[str] = None
        self._model_loaded: bool = False
        self._lock = threading.Lock()                     # 保护多线程下的状态一致性

        # 从配置读取
        self._model_enabled: bool = config_manager.get("ai.dispatch.model.enabled", False)
        self._default_mode: str = config_manager.get("ai.dispatch.model.mode", "mock")
        self._model_paths: dict = {
            "mock": config_manager.get("ai.dispatch.model.path.mock"),
            "real": config_manager.get("ai.dispatch.model.path.real"),
        }

        logger.info(
            "ModelManager 初始化完成 | enabled=%s | default_mode=%s",
            self._model_enabled, self._default_mode,
        )

    # ------------------------------------------------------------------
    # 私有方法：路径解析
    # ------------------------------------------------------------------

    def _get_model_path(self, mode: str) -> Optional[str]:
        """
        根据模式返回对应的模型文件路径。

        将相对路径转换为基于项目根目录的绝对路径，确保无论从哪个目录
        执行代码都能正确找到模型文件。

        Args:
            mode: 模型模式，合法值见 VALID_MODES。

        Returns:
            模型文件的绝对路径；模式非法时返回 None。
        """
        if mode not in VALID_MODES:
            logger.error("非法模型模式: %r，合法值: %s", mode, VALID_MODES)
            return None

        relative_path = self._model_paths.get(mode)
        if not relative_path:
            return None

        return get_project_root() / relative_path

    # ------------------------------------------------------------------
    # 私有方法：文件加载
    # ------------------------------------------------------------------

    def _load_artifact_from_file(self, model_path: str) -> Optional[_ModelArtifact]:
        """
        从磁盘加载完整的模型 artifact（model + scaler + 元信息）。

        根据文件扩展名自动选择加载方式：
            - .pkl / .pickle : pickle 格式，解析 artifact dict
            - .json / .ubj   : XGBoost 原生格式，仅包含 model（无 scaler）

        Args:
            model_path: 模型文件路径。

        Returns:
            _ModelArtifact 实例；加载失败时返回 None。
        """
        if not os.path.exists(model_path):
            logger.error("模型文件不存在: %s", model_path)
            return None

        ext = os.path.splitext(model_path)[-1].lower()

        try:
            # ── pickle 格式 ──────────────────────────────────────────────
            if ext in _PICKLE_EXTENSIONS:
                with open(model_path, "rb") as fp:
                    raw = pickle.load(fp)

                return self._parse_pickle_artifact(raw, model_path)

            # ── XGBoost 原生格式 ──────────────────────────────────────────
            elif ext in _NATIVE_EXTENSIONS:
                model = xgb.XGBClassifier()
                model.load_model(model_path)
                # 原生格式不携带 scaler，推理时输入需已经过标准化
                logger.info("已加载 XGBoost 原生格式模型（不含 scaler）: %s", model_path)
                return _ModelArtifact(model=model)

            # ── 不支持的格式 ──────────────────────────────────────────────
            else:
                logger.error(
                    "不支持的模型文件格式: %r，支持: %s",
                    ext, _PICKLE_EXTENSIONS | _NATIVE_EXTENSIONS,
                )
                return None

        except Exception:
            logger.exception("加载模型文件时发生异常: %s", model_path)
            return None

    def _parse_pickle_artifact(
        self, raw: object, model_path: str
    ) -> Optional[_ModelArtifact]:
        """
        解析 pickle.load() 的返回值，提取 model / scaler / feature_columns。

        兼容两种保存格式：
            格式 A（当前标准，由 train_xgboost.py 写入）：
                dict，含 "model"、"scaler"、"feature_columns"、"saved_at" 键

            格式 B（旧版兼容）：
                直接保存 XGBClassifier 对象（无 scaler）

        Args:
            raw:        pickle.load() 的原始返回值。
            model_path: 模型文件路径（仅用于日志）。

        Returns:
            _ModelArtifact；无法解析时返回 None。
        """
        # ── 格式 B：直接是模型对象（旧版） ──────────────────────────────
        if isinstance(raw, xgb.XGBClassifier):
            logger.warning(
                "pickle 文件为旧版格式（仅含 model，无 scaler），"
                "推理时将跳过特征标准化，可能影响预测精度: %s",
                model_path,
            )
            return _ModelArtifact(model=raw)

        # ── 格式 A：标准 dict artifact ────────────────────────────────────
        if isinstance(raw, dict):
            logger.debug("pickle 文件为 dict，键列表: %s", list(raw.keys()))

            model = raw.get("model")
            if not isinstance(model, xgb.XGBClassifier):
                logger.error(
                    "pickle dict 中 'model' 字段类型错误: 期望 XGBClassifier，"
                    "实际 %s。文件: %s\n键及值类型: %s",
                    type(model).__name__,
                    model_path,
                    {k: type(v).__name__ for k, v in raw.items()},
                )
                return None

            scaler = raw.get("scaler")
            if not isinstance(scaler, StandardScaler):
                # scaler 缺失不阻断加载，但必须告警，因为这会导致预测偏差
                logger.warning(
                    "pickle dict 中未找到有效的 StandardScaler（实际: %s），"
                    "推理时将跳过特征标准化，可能导致预测偏差: %s",
                    type(scaler).__name__, model_path,
                )
                scaler = None

            feature_columns: List[str] = raw.get("feature_columns", [])
            saved_at: str = raw.get("saved_at", "")

            logger.info(
                "模型 artifact 解析完成 | scaler=%s | feature_columns=%d 个 | saved_at=%s",
                "✓" if scaler else "✗（缺失）",
                len(feature_columns),
                saved_at or "未记录",
            )
            return _ModelArtifact(
                model=model,
                scaler=scaler,
                feature_columns=feature_columns,
                saved_at=saved_at,
            )

        # ── 无法识别的类型 ────────────────────────────────────────────────
        logger.error(
            "pickle 文件内容类型无法识别: %s，期望 XGBClassifier 或 dict。文件: %s",
            type(raw).__name__, model_path,
        )
        return None

    # ------------------------------------------------------------------
    # 公开方法：模型生命周期
    # ------------------------------------------------------------------

    def load_model(self, mode: Optional[str] = None) -> bool:
        """
        加载指定模式的模型 artifact（线程安全）。

        若目标模式与当前已加载模式相同则直接返回 True（幂等）。
        加载成功后会同时更新 _model / _scaler / _feature_columns。

        Args:
            mode: 目标模式（"mock" / "real"）；None 时使用配置默认值。

        Returns:
            True 表示加载成功，False 表示失败。
        """
        if not self._model_enabled:
            logger.warning("模型功能未启用，跳过加载")
            return False

        target_mode = mode or self._default_mode

        with self._lock:
            # 幂等：已是目标模式且已加载则直接返回
            if self._current_mode == target_mode and self._model_loaded:
                logger.debug("模型已处于 %r 模式，无需重新加载", target_mode)
                return True

            model_path = self._get_model_path(target_mode)
            if not model_path:
                return False

            artifact = self._load_artifact_from_file(model_path)
            if artifact is None:
                return False

            # 原子更新状态（全部在锁内完成，保证可见性）
            self._model = artifact.model
            self._scaler = artifact.scaler
            self._feature_columns = artifact.feature_columns
            self._current_mode = target_mode
            self._model_loaded = True

        logger.info("模型切换完成 → %r 模式", target_mode)
        return True

    def switch_model(self, mode: str) -> bool:
        """
        切换模型模式（load_model 的语义化封装）。

        Args:
            mode: 目标模式（"mock" / "real"）。

        Returns:
            True 表示切换成功，False 表示失败。
        """
        logger.info("切换模型 → %r 模式", mode)
        return self.load_model(mode)

    def unload_model(self) -> None:
        """
        卸载当前模型并释放内存（线程安全）。

        可在需要强制重新加载或节省内存时调用。
        """
        with self._lock:
            self._model = None
            self._scaler = None
            self._feature_columns = []
            self._current_mode = None
            self._model_loaded = False
        logger.info("模型已卸载")

    # ------------------------------------------------------------------
    # 公开方法：状态查询
    # ------------------------------------------------------------------

    def is_model_ready(self) -> bool:
        """
        检查模型是否已就绪（启用 + 已加载 + 实例非空）。

        Returns:
            就绪返回 True，否则返回 False。
        """
        return (
            self._model_enabled
            and self._model_loaded
            and self._model is not None
        )

    def get_current_mode(self) -> Optional[str]:
        """
        返回当前已加载模型的模式名称。

        Returns:
            当前模式字符串；模型未加载时返回 None。
        """
        return self._current_mode if self._model_loaded else None

    def get_model_info(self) -> dict:
        """
        返回模型管理器的完整状态快照，用于监控或诊断。

        Returns:
            dict，包含：
                enabled        : 模型功能是否启用
                loaded         : 模型是否已加载到内存
                current_mode   : 当前模式（未加载时为 None）
                scaler_loaded  : scaler 是否已加载（True 才会做标准化）
                feature_columns: 当前模型的特征列（空列表表示未加载或旧版格式）
                paths          : 各模式对应的文件路径
                files_exist    : 各模式对应文件是否实际存在于磁盘
        """
        return {
            "enabled":         self._model_enabled,
            "loaded":          self._model_loaded,
            "current_mode":    self._current_mode,
            "scaler_loaded":   self._scaler is not None,
            "feature_columns": self._feature_columns,
            "paths":           dict(self._model_paths),
            "files_exist": {
                mode: bool(path and os.path.exists(path))
                for mode, path in self._model_paths.items()
            },
        }

    # ------------------------------------------------------------------
    # 公开方法：特征校验与预测
    # ------------------------------------------------------------------

    def validate_features(self, features: list) -> bool:
        """
        校验输入特征的格式和维度是否符合模型要求。

        校验规则（按顺序）：
            1. 必须是 list 类型
            2. 长度必须等于 feature_columns 长度（或 EXPECTED_FEATURE_COUNT）
            3. 每个元素必须是 int 或 float，且不含 NaN / Inf

        Args:
            features: 待校验的特征列表。

        Returns:
            校验通过返回 True，否则返回 False。
        """
        if not isinstance(features, list):
            logger.error("特征数据类型错误: 期望 list，实际 %s", type(features).__name__)
            return False

        expected = len(self._feature_columns) if self._feature_columns else EXPECTED_FEATURE_COUNT
        if len(features) != expected:
            logger.error("特征维度不匹配: 期望 %d，实际 %d", expected, len(features))
            return False

        for idx, val in enumerate(features):
            if not isinstance(val, (int, float)):
                logger.error(
                    "特征[%d] 类型错误: 期望 int/float，实际 %s",
                    idx, type(val).__name__,
                )
                return False
            if np.isnan(val) or np.isinf(val):
                logger.error("特征[%d] 含非法值（NaN 或 Inf）: %s", idx, val)
                return False

        return True

    def predict(self, features: list) -> Optional[dict]:
        """
        使用当前已加载模型对输入特征进行分类预测。

        推理流程：
            1. 检查模型就绪状态
            2. 校验特征格式与维度
            3. 若存在 scaler，先做 transform（与训练时对齐）  ← 关键步骤
            4. 调用 model.predict / predict_proba
            5. 返回结构化预测结果

        Args:
            features: 原始（未标准化）特征列表，顺序需与训练时 FEATURE_COLUMNS 一致。

        Returns:
            预测结果字典，包含：
                prediction       (bool) : True 表示"预测为延误"
                prediction_label (str)  : "delayed" / "not_delayed"
                probability      (dict) : 各类别置信度
                    - not_delayed (float)
                    - delayed     (float)
                confidence       (float): 最高类别的置信度
                scaler_applied   (bool) : 本次推理是否应用了 scaler
                model_mode       (str)  : 当前使用的模型模式
            失败时返回 None。
        """
        if not self.is_model_ready():
            logger.error("模型未就绪，无法执行预测")
            return None

        if not self.validate_features(features):
            return None

        try:
            # 用 DataFrame 包裹特征，列名与训练时 scaler.fit 的 DataFrame 保持一致，
            # 避免 sklearn 发出 "X does not have valid feature names" UserWarning。
            # 若 feature_columns 未记录（旧版模型），则退化为 numpy array。
            if self._feature_columns:
                X = pd.DataFrame([features], columns=self._feature_columns)
            else:
                X = np.array([features], dtype=float)  # shape: (1, n_features)

            # ── 关键：推理前应用 scaler，与训练阶段对齐 ──────────────────
            # scaler 在训练时用全量训练集 fit，推理时必须用同一个实例 transform，
            # 否则特征数值范围与训练时不一致，模型预测会产生系统性偏差。
            scaler_applied = False
            if self._scaler is not None:
                X = self._scaler.transform(X)
                scaler_applied = True
            else:
                logger.warning("scaler 未加载，本次推理跳过特征标准化（可能影响预测精度）")

            prediction: int = int(self._model.predict(X)[0])
            proba: np.ndarray = self._model.predict_proba(X)[0]

            result = {
                "prediction":       bool(prediction),
                "prediction_label": "delayed" if prediction else "not_delayed",
                "probability": {
                    "not_delayed": float(proba[0]),
                    "delayed":     float(proba[1]),
                },
                "confidence":     float(proba.max()),
                "scaler_applied": scaler_applied,
                "model_mode":     self._current_mode,
            }

            logger.info(
                "预测完成 | label=%s | confidence=%.4f | scaler=%s | mode=%s",
                result["prediction_label"],
                result["confidence"],
                "✓" if scaler_applied else "✗",
                self._current_mode,
            )
            return result

        except Exception:
            logger.exception("模型推理时发生异常")
            return None


# ---------------------------------------------------------------------------
# 全局单例
# ---------------------------------------------------------------------------

# 模块级单例，供其他模块直接 import 使用：
#   from model_manager import model_manager
model_manager = ModelManager()
model_manager.load_model()

# ---------------------------------------------------------------------------
# 本地测试入口
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    # 打印初始状态
    logger.info("模型信息: %s", model_manager.get_model_info())

    # 尝试加载默认模型
    if model_manager.load_model():
        logger.info(
            "加载成功 | mode=%s | scaler=%s",
            model_manager.get_current_mode(),
            "✓" if model_manager._scaler else "✗（缺失）",
        )

        # 构造测试特征（原始值，predict 内部会自动 scaler.transform）
        test_features = [0.1 * i for i in range(EXPECTED_FEATURE_COUNT)]
        result = model_manager.predict(test_features)
        logger.info("预测结果: %s", result)
    else:
        logger.error("模型加载失败，请检查配置和文件路径")
```

```
from .ModelManager import model_manager, VALID_MODES
```

### 2.5.2. 封装预测服务

```
"""
预测服务 (predict_service.py)

职责：
    - 对外提供调度延误预测 API，屏蔽底层 ModelManager 的实现细节
    - 负责业务层特征校验（类型、值域）
    - 提供单条预测、批量预测、模型状态查询、模式切换等功能

与 ModelManager 的分工：
    - PredictService : 业务语义校验（字段存在性、值域合法性）、响应格式封装
    - ModelManager   : 特征维度校验、scaler 标准化、模型推理
"""

from datetime import datetime, timezone
from typing import Any, Dict, List, Optional

from config import logger
from agent.dispatch.transport_task.service import VALID_MODES, model_manager


# ---------------------------------------------------------------------------
# 特征元信息
# ---------------------------------------------------------------------------

# 特征名称列表（顺序与训练时 FEATURE_COLUMNS 保持严格一致）
# ⚠️ 此处为唯一数据源，ModelManager 的 feature_columns 在加载 artifact 后
#    也来自同一训练脚本，两者应保持同步。
FEATURE_NAMES: List[str] = [
    "usedWeightRatio",
    "usedVolumeRatio",
    "orderCount",
    "avgWeight",
    "stdWeight",
    "maxOrderWeightRatio",
    "skippedOrderCount",
    "remainingOrderCount",
    "remainingHighPriorityRatio",
    "rounds",
]

# 特征值域约束：key 为特征名，value 为 (min, max) 闭区间
# 仅对有明确业务约束的特征配置，其余特征只做类型校验
_FEATURE_RANGE: Dict[str, tuple] = {
    "usedWeightRatio":            (0.0, 1.0),
    "usedVolumeRatio":            (0.0, 1.0),
    "remainingHighPriorityRatio": (0.0, 1.0),
    "maxOrderWeightRatio":        (0.0, 1.0),
    # 计数类特征：非负整数（上界不限）
    "orderCount":            (0, float("inf")),
    "skippedOrderCount":     (0, float("inf")),
    "remainingOrderCount":   (0, float("inf")),
    "rounds":                (0, float("inf")),
}


# ---------------------------------------------------------------------------
# 工具函数
# ---------------------------------------------------------------------------

def _utc_now_iso() -> str:
    """返回当前 UTC 时间的 ISO 8601 字符串（含时区信息）。"""
    return datetime.now(timezone.utc).isoformat()


def _error_response(error: str, **extra) -> Dict[str, Any]:
    """
    构造统一的失败响应。

    Args:
        error: 错误描述信息。
        **extra: 需要附加到响应中的其他字段。

    Returns:
        包含 success=False 和 error 字段的字典。
    """
    return {"success": False, "error": error, **extra}


# ---------------------------------------------------------------------------
# PredictService
# ---------------------------------------------------------------------------

class PredictService:
    """
    调度延误预测服务。

    提供从"原始特征字典"到"结构化预测结果"的完整业务流程封装：
        输入 Dict[str, float]  →  业务校验  →  特征向量  →  模型推理  →  结构化响应

    典型用法：
        from predict_service import predict_service

        result = predict_service.predict_delay({
            "usedWeightRatio": 0.85,
            "orderCount": 15,
            ...
        })
    """

    # ------------------------------------------------------------------
    # 初始化
    # ------------------------------------------------------------------

    def __init__(self) -> None:
        self.feature_names: List[str] = FEATURE_NAMES
        logger.info("PredictService 初始化完成，特征列数: %d", len(self.feature_names))

    # ------------------------------------------------------------------
    # 私有方法：业务层特征校验
    # ------------------------------------------------------------------

    def _validate_features(self, features: Dict[str, Any]) -> Optional[str]:
        """
        业务层特征校验（字段存在性 + 类型 + 值域）。

        与 ModelManager.validate_features 的分工：
            - 本方法：接收 dict，校验业务语义（哪些字段必须有、值域是否合理）
            - ModelManager：接收 list，校验维度与数值合法性（NaN/Inf）

        Args:
            features: 原始特征字典。

        Returns:
            校验通过返回 None；失败返回描述错误原因的字符串。
        """
        # 1. 必需字段存在性检查
        missing = [f for f in self.feature_names if f not in features]
        if missing:
            return f"缺少必需特征: {missing}"

        # 2. 类型 + 值域检查
        for name, value in features.items():
            if name not in self.feature_names:
                continue  # 忽略多余字段，不作强制拦截

            if not isinstance(value, (int, float)):
                return f"特征 {name!r} 类型错误: 期望 int/float，实际 {type(value).__name__}"

            if name in _FEATURE_RANGE:
                lo, hi = _FEATURE_RANGE[name]
                if not (lo <= value <= hi):
                    return f"特征 {name!r} 值 {value} 超出合法范围 [{lo}, {hi}]"

        return None

    def _build_feature_vector(self, features: Dict[str, Any]) -> List[float]:
        """
        将特征字典按 FEATURE_NAMES 顺序转换为特征向量。

        严格按照 feature_names 的顺序提取，确保与训练时列顺序一致。
        调用前应已通过 _validate_features 校验。

        Args:
            features: 已通过业务校验的特征字典。

        Returns:
            有序特征值列表。
        """
        return [float(features[name]) for name in self.feature_names]

    # ------------------------------------------------------------------
    # 公开方法：单条预测
    # ------------------------------------------------------------------

    def predict_delay(self, features: Dict[str, Any]) -> Dict[str, Any]:
        """
        对单条调度特征进行延误预测。

        Args:
            features: 调度特征字典，必须包含 FEATURE_NAMES 中的所有键。

        Returns:
            响应字典，包含：
                success    (bool): 是否成功
                error      (str | None): 错误描述，成功时为 None
                prediction (dict | None): 模型预测结果（见 ModelManager.predict）
                timestamp  (str): UTC 时间戳（ISO 8601）
        """
        # 1. 业务层特征校验
        error_msg = self._validate_features(features)
        if error_msg:
            logger.warning("特征校验未通过: %s", error_msg)
            return _error_response(error_msg, prediction=None)

        # 2. 构造特征向量（顺序严格对齐训练时的列顺序）
        feature_vector = self._build_feature_vector(features)

        # 3. 调用模型推理（ModelManager 内部负责 scaler transform）
        prediction_result = model_manager.predict(feature_vector)
        if prediction_result is None:
            return _error_response("模型预测失败，请检查模型是否已加载", prediction=None)

        logger.info(
            "单条预测完成 | label=%s | confidence=%.4f",
            prediction_result.get("prediction_label"),
            prediction_result.get("confidence", 0),
        )
        return {
            "success":    True,
            "error":      None,
            "prediction": prediction_result,
            "timestamp":  _utc_now_iso(),
        }

    # ------------------------------------------------------------------
    # 公开方法：批量预测
    # ------------------------------------------------------------------

    def batch_predict_delay(
        self, features_list: List[Dict[str, Any]]
    ) -> Dict[str, Any]:
        """
        对多条调度特征进行批量延误预测。

        单条失败不影响其他条目，失败条目的 prediction 字段为 None。

        Args:
            features_list: 特征字典列表，每个元素格式同 predict_delay 的入参。

        Returns:
            响应字典，包含：
                success       (bool): 整体流程是否成功（列表非空即 True）
                error         (str | None): 整体错误描述
                predictions   (list): 每条记录的预测结果列表
                summary       (dict): 统计摘要（total / success_count / error_count）
                timestamp     (str): UTC 时间戳（ISO 8601）
        """
        if not features_list:
            return _error_response("特征列表为空", predictions=[])

        results: List[Dict[str, Any]] = []
        success_count = 0

        for idx, features in enumerate(features_list):
            try:
                result = self.predict_delay(features)
                results.append(result)
                if result["success"]:
                    success_count += 1
            except Exception:
                # 单条异常不中断整批，记录日志后继续
                logger.exception("批量预测第 %d 条记录时发生异常", idx)
                results.append(_error_response("处理时发生未预期异常", prediction=None))

        error_count = len(features_list) - success_count
        logger.info(
            "批量预测完成 | 总计 %d 条 | 成功 %d | 失败 %d",
            len(features_list), success_count, error_count,
        )
        return {
            "success":     True,
            "error":       None,
            "predictions": results,
            "summary": {
                "total":         len(features_list),
                "success_count": success_count,
                "error_count":   error_count,
            },
            "timestamp": _utc_now_iso(),
        }

    # ------------------------------------------------------------------
    # 公开方法：模型管理
    # ------------------------------------------------------------------

    def get_model_status(self) -> Dict[str, Any]:
        """
        获取当前模型的状态快照。

        Returns:
            响应字典，包含：
                success       (bool)
                model_status  (dict): 来自 ModelManager.get_model_info()
                feature_names (list): 本服务使用的特征列表
                timestamp     (str)
        """
        try:
            return {
                "success":       True,
                "error":         None,
                "model_status":  model_manager.get_model_info(),
                "feature_names": self.feature_names,
                "timestamp":     _utc_now_iso(),
            }
        except Exception:
            logger.exception("获取模型状态时发生异常")
            return _error_response("获取模型状态异常", model_status=None)

    def switch_model_mode(self, mode: str) -> Dict[str, Any]:
        """
        切换模型模式（mock ↔ real）。

        Args:
            mode: 目标模式，合法值见 ModelManager.VALID_MODES（"mock" / "real"）。

        Returns:
            响应字典，包含：
                success      (bool)
                error        (str | None)
                message      (str): 成功描述
                current_mode (str): 切换后的实际模式
                timestamp    (str)
        """
        # 复用 ModelManager 的 VALID_MODES，避免在两处维护合法值列表
        if mode not in VALID_MODES:
            return _error_response(
                f"无效的模型模式: {mode!r}，合法值: {VALID_MODES}",
                current_mode=model_manager.get_current_mode(),
            )

        try:
            success = model_manager.switch_model(mode)
            if success:
                logger.info("模型模式切换成功 → %r", mode)
                return {
                    "success":      True,
                    "error":        None,
                    "message":      f"已切换至 {mode!r} 模式",
                    "current_mode": mode,
                    "timestamp":    _utc_now_iso(),
                }
            return _error_response(
                f"切换至 {mode!r} 模式失败，请检查模型文件是否存在",
                current_mode=model_manager.get_current_mode(),
            )
        except Exception:
            logger.exception("切换模型模式时发生异常")
            return _error_response(
                "切换模型模式时发生异常",
                current_mode=model_manager.get_current_mode(),
            )


# ---------------------------------------------------------------------------
# 全局单例
# ---------------------------------------------------------------------------

# 模块级单例，供其他模块直接 import 使用：
#   from predict_service import predict_service
predict_service = PredictService()


# ---------------------------------------------------------------------------
# 本地测试入口
# ---------------------------------------------------------------------------

if __name__ == "__main__":
    # 打印模型状态
    logger.info("模型状态: %s", predict_service.get_model_status())

    # 单条预测测试
    test_features = {
        "usedWeightRatio":            0.85,
        "usedVolumeRatio":            0.75,
        "orderCount":                 15,
        "avgWeight":                  128.5,
        "stdWeight":                  36.2,
        "maxOrderWeightRatio":        0.15,
        "skippedOrderCount":          2,
        "remainingOrderCount":        5,
        "remainingHighPriorityRatio": 0.25,
        "rounds":                     3,
    }
    result = predict_service.predict_delay(test_features)
    logger.info("单条预测结果: %s", result)

    # 批量预测测试
    batch_result = predict_service.batch_predict_delay([test_features, test_features])
    logger.info(
        "批量预测摘要: %s", batch_result.get("summary")
    )
```

```
from .ModelManager import model_manager, VALID_MODES
from .PredictService import predict_service
```

### 2.5.3. 测试

运行 `PredictService.py`：

```
2026-06-07 21:40:09,738 - chain-cloud-agent-server - INFO - ModelManager 初始化完成 | enabled=True | default_mode=mock
2026-06-07 21:40:09,743 - chain-cloud-agent-server - DEBUG - pickle 文件为 dict，键列表: ['model', 'scaler', 'feature_columns', 'saved_at']
2026-06-07 21:40:09,743 - chain-cloud-agent-server - INFO - 模型 artifact 解析完成 | scaler=✓ | feature_columns=10 个 | saved_at=2026-06-07T21:17:08.499319
2026-06-07 21:40:09,743 - chain-cloud-agent-server - INFO - 模型切换完成 → 'mock' 模式
2026-06-07 21:40:09,744 - chain-cloud-agent-server - INFO - PredictService 初始化完成，特征列数: 10
2026-06-07 21:40:09,744 - chain-cloud-agent-server - INFO - 模型状态: {'success': True, 'error': None, 'model_status': {'enabled': True, 'loaded': True, 'current_mode': 'mock', 'scaler_loaded': True, 'feature_columns': ['usedWeightRatio', 'usedVolumeRatio', 'orderCount', 'avgWeight', 'stdWeight', 'maxOrderWeightRatio', 'skippedOrderCount', 'remainingOrderCount', 'remainingHighPriorityRatio', 'rounds'], 'paths': {'mock': 'agent/dispatch/transport_task/models/mock_model.pkl', 'real': 'agent/dispatch/transport_task/models/real_model.pkl'}, 'files_exist': {'mock': False, 'real': False}}, 'feature_names': ['usedWeightRatio', 'usedVolumeRatio', 'orderCount', 'avgWeight', 'stdWeight', 'maxOrderWeightRatio', 'skippedOrderCount', 'remainingOrderCount', 'remainingHighPriorityRatio', 'rounds'], 'timestamp': '2026-06-07T13:40:09.744251+00:00'}
2026-06-07 21:40:09,748 - chain-cloud-agent-server - INFO - 预测完成 | label=delayed | confidence=0.8543 | scaler=✓ | mode=mock
2026-06-07 21:40:09,748 - chain-cloud-agent-server - INFO - 单条预测完成 | label=delayed | confidence=0.8543
2026-06-07 21:40:09,748 - chain-cloud-agent-server - INFO - 单条预测结果: {'success': True, 'error': None, 'prediction': {'prediction': True, 'prediction_label': 'delayed', 'probability': {'not_delayed': 0.14566820859909058, 'delayed': 0.8543317914009094}, 'confidence': 0.8543317914009094, 'scaler_applied': True, 'model_mode': 'mock'}, 'timestamp': '2026-06-07T13:40:09.748250+00:00'}
2026-06-07 21:40:09,751 - chain-cloud-agent-server - INFO - 预测完成 | label=delayed | confidence=0.8543 | scaler=✓ | mode=mock
2026-06-07 21:40:09,751 - chain-cloud-agent-server - INFO - 单条预测完成 | label=delayed | confidence=0.8543
2026-06-07 21:40:09,753 - chain-cloud-agent-server - INFO - 预测完成 | label=delayed | confidence=0.8543 | scaler=✓ | mode=mock
2026-06-07 21:40:09,753 - chain-cloud-agent-server - INFO - 单条预测完成 | label=delayed | confidence=0.8543
2026-06-07 21:40:09,753 - chain-cloud-agent-server - INFO - 批量预测完成 | 总计 2 条 | 成功 2 | 失败 0
2026-06-07 21:40:09,754 - chain-cloud-agent-server - INFO - 批量预测摘要: {'total': 2, 'success_count': 2, 'error_count': 0}
```

# 3. 实现Agent

下面我们将基于前面封装的预测服务实现Agent，编号为：1010，该智能体，无需对接LLM。

## 3.1. 完整代码

```
from dataclasses import dataclass
from typing import Optional, Dict, Any

from agent.BaseAgent import *
from agent.dispatch.transport_task.service.PredictService import predict_service
from util import JsonUtil

@dataclass
class TransportTaskDispatchResponse:
    """运输任务调度响应结构"""
    prediction_label: str
    confidence: float
    reason: str


class TransportTaskDispatchAgent(BaseAgent):

    def __init__(self):
        # 不需要provider参数，因为不调用LLM
        self.predict_service = predict_service  # 预测服务实例

    async def init(self):
        """
        初始化 TransportTaskDispatchAgent：
        该类不调用LLM，只需要确保预测服务已加载
        """
        # 不需要初始化LLM，预测服务已在模块导入时初始化
        pass

    async def execute(self, question: str, session_id: str, user_token: str):
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行运输任务调度决策（一次性输出）

        Args:
            question: 包含运输任务数据的JSON字符串
            session_id: 会话ID
            user_token: 用户令牌

        Returns:
            TransportTaskDispatchResponse对象，包含预测标签、置信度和原因
        """
        try:
            # 解析输入数据
            data = JsonUtil.to_obj(question)

            # 使用预测服务的predict_delay方法获取预测结果
            prediction_result = self.predict_service.predict_delay(data)

            if not prediction_result.get("success", False):
                error_msg = prediction_result.get("error", "未知错误")
                return TransportTaskDispatchResponse(
                    prediction_label="error",
                    confidence=0.0,
                    reason=f"预测失败: {error_msg}"
                )

            # 提取预测结果
            prediction = prediction_result.get("prediction", {})
            prediction_label = prediction.get("prediction_label", "unknown")
            confidence = round(prediction.get("confidence", 0.0), 4)

            # 置信度等级划分和业务建议
            confidence_level = self._get_confidence_level(confidence)
            reason = self._generate_reason(prediction_label, confidence, confidence_level)

            # 构造响应对象
            response = TransportTaskDispatchResponse(
                prediction_label=prediction_label,
                confidence=confidence,
                reason=reason
            )

            return response

        except Exception as e:
            # 错误处理
            error_response = TransportTaskDispatchResponse(
                prediction_label="error",
                confidence=0.0,
                reason=f"预测计算失败: {str(e)}"
            )
            return error_response

    def _get_confidence_level(self, confidence: float) -> str:
        """
        根据置信度值返回置信度等级

        Args:
            confidence: 置信度值 (0-1)

        Returns:
            置信度等级描述
        """
        if confidence >= 0.9:
            return "极高"
        elif confidence >= 0.8:
            return "高"
        elif confidence >= 0.7:
            return "中等"
        elif confidence >= 0.6:
            return "较低"
        else:
            return "低"

    def _generate_reason(self, prediction_label: str, confidence: float, confidence_level: str) -> str:
        """
        根据预测结果和置信度生成详细的业务建议

        Args:
            prediction_label: 预测标签
            confidence: 置信度值
            confidence_level: 置信度等级

        Returns:
            详细的业务建议说明
        """
        if prediction_label == "delayed":
            if confidence >= 0.8:
                # 高置信度延误预测
                return f"预测结果为延误 (置信度: {confidence:.4f}, {confidence_level}置信度)。建议立即调整调度策略：考虑重新分配订单、增加配送资源或优化路线规划。"
            elif confidence >= 0.6:
                # 中等置信度延误预测
                return f"预测结果为延误 (置信度: {confidence:.4f}, {confidence_level}置信度)。建议密切关注并准备应急预案，可考虑部分调度优化。"
            else:
                # 低置信度延误预测
                return f"预测结果为延误 (置信度: {confidence:.4f}, {confidence_level}置信度)。数据存在不确定性，建议人工复核输入数据的合理性。"

        elif prediction_label == "not_delayed":
            if confidence >= 0.8:
                # 高置信度正常预测
                return f"预测结果为正常 (置信度: {confidence:.4f}, {confidence_level}置信度)。当前调度计划可行，可保持现有策略。"
            elif confidence >= 0.6:
                # 中等置信度正常预测
                return f"预测结果为正常 (置信度: {confidence:.4f}, {confidence_level}置信度)。当前调度计划基本可行，建议持续监控。"
            else:
                # 低置信度正常预测
                return f"预测结果为正常 (置信度: {confidence:.4f}, {confidence_level}置信度)。预测可靠性较低，建议检查数据质量或人工复核。"

        else:
            # 未知预测结果
            return f"预测结果为 {prediction_label} (置信度: {confidence:.4f}, {confidence_level}置信度)。建议检查输入数据和模型状态。"

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """TransportTaskDispatchAgent 的唯一 ID，用于系统标识"""
        return 1010

    # --- 以下两个方法 TransportTaskDispatchAgent 不支持，会话不需要状态保存 ---

    async def session_detail(self, user_id: int, session_id: str) -> list:
        """TransportTaskDispatchAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        """TransportTaskDispatchAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
transport_task_dispatch_agent = TransportTaskDispatchAgent()
```

```
from .CourierDispatchAgent import courier_dispatch_agent
from .TransportOrderDispatchAgent import transport_order_dispatch_agent
from .TransportTaskDispatchAgent import transport_task_dispatch_agent
```

## 3.2. 注册Agent

```
##### 省略其他代码....

from agent.dispatch import courier_dispatch_agent, transport_order_dispatch_agent, transport_task_dispatch_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    ##### 省略其他代码....

    transport_task_dispatch_agent.id(): transport_task_dispatch_agent,  # 1010
}
```

## 3.3. 接口测试

```
# 场景一：低延误风险（正常调度）
{
    "question": "{\"usedWeightRatio\":0.35,\"usedVolumeRatio\":0.28,\"orderCount\":6,\"avgWeight\":62.3,\"stdWeight\":12.1,\"maxOrderWeightRatio\":0.08,\"skippedOrderCount\":0,\"remainingOrderCount\":2,\"remainingHighPriorityRatio\":0.05,\"rounds\":1}",
    "sessionId": "1",
    "userToken": "1",
    "agentId": 1010
}

# 场景二：高延误风险（满载+多跳单+高优积压）
{
    "question": "{\"usedWeightRatio\":0.92,\"usedVolumeRatio\":0.88,\"orderCount\":24,\"avgWeight\":156.7,\"stdWeight\":48.3,\"maxOrderWeightRatio\":0.28,\"skippedOrderCount\":5,\"remainingOrderCount\":12,\"remainingHighPriorityRatio\":0.55,\"rounds\":4}",
    "sessionId": "1",
    "userToken": "1",
    "agentId": 1010
}

# 场景三：边缘值（中等风险，测试校验边界）
{
    "question": "{\"usedWeightRatio\":0.78,\"usedVolumeRatio\":0.65,\"orderCount\":15,\"avgWeight\":128.5,\"stdWeight\":36.2,\"maxOrderWeightRatio\":0.15,\"skippedOrderCount\":2,\"remainingOrderCount\":5,\"remainingHighPriorityRatio\":0.25,\"rounds\":3}",
    "sessionId": "1",
    "userToken": "1",
    "agentId": 1010
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780840770352-23b5acde-6511-4d74-b807-27d8fcd50709.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_13%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780840809954-64d14b1e-fc25-42a2-b4e0-6329dcf6ac32.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 4. 对接业务系统（Java）

## 4.1. AIGC服务

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.TransportTaskDispatchResponse;

/**
 * 运输订单任务预测服务
 */
public interface TransportTaskDispatchService {

    /**
     * 运输订单任务预测
     *
     * @param question 任务预测问题内容（JSON格式的运输订单信息）
     * @return 任务预测结果（包含预测标签、置信度和原因）
     */
    TransportTaskDispatchResponse transportOrderTask(String question);
}
```

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.TransportTaskDispatchService;
import com.itheima.chaincloud.domain.aigc.domain.TransportTaskDispatchResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class TransportTaskDispatchServiceImpl implements TransportTaskDispatchService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.transport-task.dispatch:1010}")
    private Long transportTaskAgentId;

    @Override
    public TransportTaskDispatchResponse transportOrderTask(String question) {
        log.info("开始进行运输任务预测，问题内容: {}", question);

        try {
            // 构建ChatRequestDTO，使用配置值
            ChatRequestDTO chatRequestDTO = ChatRequestDTO.builder()
                    .question(question)
                    .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                    .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                    .agentId(transportTaskAgentId)
                    .build();

            // 调用AI Agent服务进行任务预测
            String response = agentServerClient.chat(chatRequestDTO);
            log.info("AI Agent服务返回结果: {}", response);

            // 解析返回的JSON结果
            var result = JSONUtil.toBean(response, TransportTaskDispatchResponse.class);

            log.info("运输任务预测完成，结果: {}", result);
            return result;

        } catch (Exception e) {
            log.error("运输任务预测失败", e);
            // 返回默认的失败结果
            return TransportTaskDispatchResponse.builder()
                    .prediction_label("error")
                    .confidence(0.0)
                    .reason("任务预测服务暂时不可用，请稍后重试")
                    .build();
        }
    }
}
```

```
package com.itheima.ms.aigc.controller;

import com.itheima.ms.aigc.service.TransportTaskDispatchService;
import com.itheima.chaincloud.domain.aigc.domain.TransportTaskDispatchResponse;
import io.swagger.annotations.Api;
import io.swagger.annotations.ApiOperation;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

@Slf4j
@RestController
@Api(tags = "AI 运输任务预测接口")
@RequestMapping("/aigc/transport-task-dispatch")
@RequiredArgsConstructor
public class TransportTaskDispatchController {

    private final TransportTaskDispatchService transportOrderTaskService;

    /**
     * 运输任务预测
     *
     * @param question 任务预测问题内容（JSON格式的运输信息）
     *                示例：
     *                {
     *                  "usedWeightRatio": 0.75,
     *                  "usedVolumeRatio": 0.70,
     *                  "orderCount": 15,
     *                  "avgWeight": 120.0,
     *                  "stdWeight": 30.0,
     *                  "maxOrderWeightRatio": 0.2,
     *                  "skippedOrderCount": 2,
     *                  "remainingOrderCount": 5,
     *                  "remainingHighPriorityRatio": 0.3,
     *                  "rounds": 2
     *                }
     * @return 任务预测结果（包含预测标签、置信度和原因）
     */
    @PostMapping("/chat")
    @ApiOperation("运输任务预测 - 根据运输信息进行延误预测和建议")
    public TransportTaskDispatchResponse transportTaskDispatch(@RequestBody String question) {
        return transportOrderTaskService.transportOrderTask(question);
    }
}
```

接口测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780879243748-86b230a1-a28b-410b-8160-2d328f496340.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.2. 增加Feign接口

```
    /**
     * 运输任务预测
     *
     * @param question 任务预测问题内容（JSON格式的运输信息）
     *                 示例：
     *                 {
     *                 "usedWeightRatio": 0.75,
     *                 "usedVolumeRatio": 0.70,
     *                 "orderCount": 15,
     *                 "avgWeight": 120.0,
     *                 "stdWeight": 30.0,
     *                 "maxOrderWeightRatio": 0.2,
     *                 "skippedOrderCount": 2,
     *                 "remainingOrderCount": 5,
     *                 "remainingHighPriorityRatio": 0.3,
     *                 "rounds": 2
     *                 }
     * @return 任务预测结果（包含预测标签、置信度和原因）
     */
    @PostMapping("/transport-task-dispatch/chat")
    TransportTaskDispatchResponse transportTaskDispatch(@RequestBody String question);
```

## 4.3. 调度中心对接

```
package com.itheima.ms.dispatch.job;

import cn.hutool.core.util.IdUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.aigc.AIGCFeign;
import com.itheima.chaincloud.domain.base.truck.TruckDTO;
import com.itheima.ms.dispatch.dto.DispatchMsgDTO;
import com.itheima.ms.dispatch.ml.model.DispatchDecisionRecord;
import com.itheima.ms.dispatch.ml.model.DispatchResult;
import com.itheima.ms.dispatch.ml.model.FeatureSnapshot;
import com.itheima.ms.dispatch.ml.model.TruckInfo;
import com.itheima.ms.dispatch.ml.model.enums.DispatchStatus;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;

/* ---- 其余导入忽略（CollUtil, RedissonClient, XXL-Job, Redis, 等） ---- */

/**
 * 调度运输任务
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class DispatchJob {

    /* ---- 其他字段忽略 ---- */

    private final AIGCFeign aigcFeign;

    /**
     * XXL-Job入口
     */
    @XxlJob("transportTask")
    public void transportTask() {
        /* ... 忽略：分片索引、拉取车辆计划、数据校验 ... */

        for (var truckPlanDto : truckPlanList) {

            /* ---- 其他代码忽略 ---- */

            // ===== 核心代码 =====
            try {
                // 构建调度决策记录
                var dispatchDecisionRecord = this.buildDecisionRecord(truckPlanDto.getTruckDTO(), dispatchContext);

                // 基于AI进行对此次调度结果的预测，目前仅打印日志，不做调度的干预
                var features = dispatchDecisionRecord.getFeatures();
                var response = this.aigcFeign.transportTaskDispatch(JSONUtil.toJsonStr(features));
                log.info("调度预测 - 车辆: {}, 路线: {}-{}, AI预测: {}",truckPlanDto.getTruckId(), startOrganId, endOrganId, response);
            } catch (Exception e) {
                log.warn("运单任务延迟预测数据异常.", e);
            }

            // 这里不做空判断，也就是没有运单，也要生成运输任务
            // 生成运输任务
            this.createTransportTask(truckPlanDto, startOrganId, endOrganId, dispatchContext.getSelectedOrders());
        }
         /* ---- 其他代码忽略 ---- */
    }

    /**
     * 构建调度决策记录（用于机器学习模型训练和决策分析）
     * <p>
     * 该方法创建一个完整的调度决策记录，包含：
     * 1. 车辆基本信息（载重、容积等）
     * 2. 调度特征数据（装载率、订单数量等）
     * 3. 调度结果（是否满载等）
     * 4. 决策状态和时间戳
     *
     * @param truck   车辆信息，包含载重、容积等基础属性
     * @param context 调度上下文，包含已选择的订单、跳过的订单数量等调度过程信息
     * @return DispatchDecisionRecord 完整的调度决策记录，用于后续的机器学习模型训练和决策分析
     */
    private DispatchDecisionRecord buildDecisionRecord(TruckDTO truck, DispatchContext context) {
        var record = new DispatchDecisionRecord();

        // 生成唯一的调度决策ID
        record.setDispatchDecisionId(IdUtil.simpleUUID());

        // 构建车辆信息（注意单位转换：吨->千克）
        var truckInfo = TruckInfo.builder()
                .maxWeight(truck.getAllowableLoad().doubleValue() * 1000)
                .maxVolume(truck.getAllowableVolume().doubleValue())
                .build();
        record.setTruck(truckInfo);

        // 构建特征快照（装载率、订单统计等关键特征）
        record.setFeatures(this.buildFeatures(truck, context));

        // 计算实际装载重量
        double usedWeight = context.getSelectedOrders()
                .stream().mapToDouble(DispatchMsgDTO::getTotalWeight).sum();

        // 判断是否达到满载标准（装载率>85%视为满载）
        var result = DispatchResult.builder()
                .isFullLoaded(usedWeight / truckInfo.getMaxWeight() > 0.85)
                .build();

        record.setResult(result);

        // 设置初始状态为待处理
        record.setStatus(DispatchStatus.PENDING);

        // 设置创建时间戳
        record.setCreatedAt(LocalDateTime.now());
        record.setUpdatedAt(LocalDateTime.now());

        return record;
    }

    /**
     * 构建调度特征快照（机器学习模型输入特征）
     * <p>
     * 该方法从调度结果中提取关键特征，用于：
     * 1. 机器学习模型训练和预测
     * 2. 调度效果评估和优化
     * 3. 决策质量分析
     * <p>
     * 特征包括：
     * - 装载特征：重量/体积利用率
     * - 订单特征：数量、平均重量、最大订单占比
     * - 调度过程特征：跳过订单数、剩余订单数、调度轮次
     *
     * @param truck   车辆信息，用于计算最大载重和容积
     * @param context 调度上下文，包含调度过程中的各种统计数据
     * @return FeatureSnapshot 特征快照，包含所有用于机器学习模型的特征数据
     */
    private FeatureSnapshot buildFeatures(TruckDTO truck, DispatchContext context) {
        var feature = new FeatureSnapshot();

        var orders = context.getSelectedOrders();

        // 计算总体装载情况
        double totalWeight = orders.stream().mapToDouble(DispatchMsgDTO::getTotalWeight).sum();
        double totalVolume = orders.stream().mapToDouble(DispatchMsgDTO::getTotalVolume).sum();

        // 车辆最大承载能力（注意单位转换：吨->千克）
        double maxWeight = truck.getAllowableLoad().doubleValue() * 1000;
        double maxVolume = truck.getAllowableVolume().doubleValue();

        // 装载率特征（核心指标，反映车辆利用率）
        feature.setUsedWeightRatio(totalWeight / maxWeight);
        feature.setUsedVolumeRatio(totalVolume / maxVolume);

        // 订单数量特征
        feature.setOrderCount(orders.size());

        // 订单重量统计特征
        feature.setAvgWeight(orders.stream().mapToDouble(DispatchMsgDTO::getTotalWeight).average().orElse(0));

        // 重量标准差（预留字段，可用于分析订单重量分布）
        feature.setStdWeight(0.0); // 可后续优化

        // 最大订单重量占比（反映是否有超大订单影响调度）
        var maxOrderWeightRatio = orders.stream().mapToDouble(DispatchMsgDTO::getTotalWeight).max().orElse(0) / maxWeight;
        feature.setMaxOrderWeightRatio(maxOrderWeightRatio);

        // 调度过程特征
        feature.setSkippedOrderCount(context.getSkippedCount()); // 因容量不足跳过的订单数
        feature.setRemainingOrderCount(context.getRemainingCount()); // 队列中剩余订单数
        feature.setRemainingHighPriorityRatio(context.getRemainingHighPriorityRatio()); // 剩余高优先级订单比例
        feature.setRounds(context.getRounds()); // 调度轮次（反映调度效率）

        return feature;
    }
}
```

# 5. 模型训练闭环

## 5.1. 问题分析

前面我们基于模拟数据完成了模型训练和业务对接，但此时的系统只有一个方向：业务系统向Agent请求预测，**而真实运输的结果却无法回流**。没有真实数据的反馈，**模型就无法进化**。接下来，我们要解决的核心问题就是：将真实的业务数据回传给Agent服务，形成"`预测→执行→反馈→训练→预测`"的完整闭环。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780889087055-816f6830-cfdd-415e-8e2d-280ab28df5ef.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**核心问题**：

1. 调度时产生的**特征数据**（装载率、订单数等）没有保存到训练数据库
2. 运输完成后产生的**真实结果**（是否延误、是否人工调整）没有回传给Agent服务
3. 模型只能使用模拟数据训练，无法从真实业务中学习

## 5.2. 模型训练闭环的目标

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780889356246-10521f81-47fb-4208-8664-14f2e364d812.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**说明：**

Java调度服务在预测时将特征数据发送给Agent服务保存。当运输任务完成后，实际执行结果再回传给Agent服务，与原始预测数据关联。通过持续积累这些真实样本，最终使用真实业务数据训练XGBoost模型，实现预测能力的持续优化。

## 5.3. 整体架构设计

模型训练闭环涉及 **3个微服务 + 1个Agent服务**，通过 **RabbitMQ** 进行异步通信：

| 服务      | 模块                                | 职责                    |
| ------- | --------------------------------- | --------------------- |
| 调度服务    | `chain-cloud-ms-dispatch-service` | 调度时构建决策记录，发送CREATE消息  |
| 作业服务    | `chain-cloud-ms-work-service`     | 运输完成后发送COMPLETE消息     |
| Agent服务 | `chain-cloud-agent-server`        | 消费MQ消息，存储/更新训练数据      |
| 消息队列    | RabbitMQ                          | 异步传递CREATE和COMPLETE消息 |

### 5.3.1. RabbitMQ消息设计

| 消息类型     | Exchange                 | RoutingKey | 消息体                                                     | 触发时机    |
| -------- | ------------------------ | ---------- | ------------------------------------------------------- | ------- |
| CREATE   | `cc.exchange.topic.aigc` | `CREATE`   | 完整决策记录JSON                                              | 调度完成时   |
| COMPLETE | `cc.exchange.topic.aigc` | `COMPLETE` | `{dispatchDecisionId, isDelayed, manualAdjusted, date}` | 运输任务完成时 |

### 5.3.2. MongoDB数据生命周期

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780889985245-78d04e32-522d-42c6-8b83-ed2b3bfa6078.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.4. 调度服务：发送CREATE消息

### 5.4.1. 发送CREATE消息到MQ

```
    /**
     * 发送训练数据到AIGC
     */
    private void sendTrainData(DispatchDecisionRecord record) {
        var msg = JSONUtil.toJsonStr(record);
        this.mqFeign.sendMsg(Constants.MQ.Exchanges.AIGC, Constants.MQ.RoutingKeys.CREATE, msg);
    }
```

在生成了调度决策记录后，就发送消息：

```
            try {
                // 构建调度决策记录
                var dispatchDecisionRecord = this.buildDecisionRecord(truckPlanDto.getTruckDTO(), dispatchContext);
                // 发送训练数据到MQ
                this.sendTrainData(dispatchDecisionRecord);

                // 基于AI进行对此次调度结果的预测，目前仅打印日志，不做调度的干预
                var features = dispatchDecisionRecord.getFeatures();
                var response = this.aigcFeign.transportTaskDispatch(JSONUtil.toJsonStr(features));
                log.info("调度预测 - 车辆: {}, 路线: {}-{}, AI预测: {}",truckPlanDto.getTruckId(), startOrganId, endOrganId, response);
            } catch (Exception e) {
                log.warn("运单任务延迟预测数据异常.", e);
            }
```

### 5.4.2. 传递决策记录id

决策记录数据需要和运输任务关联起来，否则，司机在完成运输后，无法修改训练数据中的状态，因为找不到对应的数据了。

所以，创建运输任务时需要携带dispatchDecisionId：

```
// 省略其他代码 .....

public class DispatchJob {

    // 省略其他代码 .....

    /**
     * XXL-Job入口
     * <p>
     * 分片广播模式：
     * 每个执行器只处理一部分车辆，避免重复调度
     */
    @XxlJob("transportTask")
    public void transportTask() {
        // 省略其他代码 .....

        // 默认决策记录id为空
        String dispatchDecisionId = StrUtil.EMPTY;
        try {
            // 构建调度决策记录
            var dispatchDecisionRecord = this.buildDecisionRecord(truckPlanDto.getTruckDTO(), dispatchContext);
            // 发送训练数据到MQ
            this.sendTrainData(dispatchDecisionRecord);
            dispatchDecisionId = dispatchDecisionRecord.getDispatchDecisionId();

            // 基于AI进行对此次调度结果的预测，目前仅打印日志，不做调度的干预
            var features = dispatchDecisionRecord.getFeatures();
            var response = this.aigcFeign.transportTaskDispatch(JSONUtil.toJsonStr(features));
            log.info("调度预测 - 车辆: {}, 路线: {}-{}, AI预测: {}",truckPlanDto.getTruckId(), startOrganId, endOrganId, response);
        } catch (Exception e) {
            log.warn("运单任务延迟预测数据异常.", e);
        }

        // 这里不做空判断，也就是没有运单，也要生成运输任务
        // 生成运输任务
        this.createTransportTask(truckPlanDto, startOrganId, endOrganId, dispatchContext.getSelectedOrders(), dispatchDecisionId);


    // 省略其他代码 .....

    }

    // 省略其他代码 .....

    /**
     * 创建运输任务（发送MQ）
     */
    private void createTransportTask(TruckPlanDTO truckPlanDto,
                                     Long startOrganId,
                                     Long endOrganId,
                                     List<DispatchMsgDTO> dispatchList,
                                     String dispatchDecisionId) {

        // 运单ID列表
        var orderIds = CollStreamUtil.toList(dispatchList, DispatchMsgDTO::getTransportOrderId);

        // 司机列表（保证不为null）
        var driverIds = CollUtil.isNotEmpty(truckPlanDto.getDriverIds()) ? truckPlanDto.getDriverIds() : ListUtil.empty();

        // 汇总重量/体积
        var totalWeight = dispatchList.stream().mapToDouble(DispatchMsgDTO::getTotalWeight).sum();
        var totalVolume = dispatchList.stream().mapToDouble(DispatchMsgDTO::getTotalVolume).sum();

        // 构造消息
        var msg = Map.of(
                "truckId", truckPlanDto.getTruckId(),
                "driverIds", driverIds,
                "truckPlanId", truckPlanDto.getId(),
                "transportTripsId", truckPlanDto.getTransportTripsId(),
                "startOrganId", startOrganId,
                "endOrganId", endOrganId,
                "transportOrderIdList", orderIds,
                "totalWeight", totalWeight,
                "totalVolume", totalVolume,
                "dispatchDecisionId", dispatchDecisionId  // 将决策ID回填到运输任务中
        );

        // 发送MQ
        this.mqFeign.sendMsg(
                Constants.MQ.Exchanges.TRANSPORT_TASK,
                Constants.MQ.RoutingKeys.TRANSPORT_TASK_CREATE,
                JSONUtil.toJsonStr(msg)
        );

        // 删除已分配的运单（Set结构去重用）
        if (CollUtil.isNotEmpty(orderIds)) {
            var setKey = this.transportOrderDispatchMQListener.getSetRedisKey(startOrganId, endOrganId);
            stringRedisTemplate.opsForSet().remove(setKey, orderIds.toArray());
        }
    }

 // 省略其他代码 .....

}
```

### 5.4.3. 存储运输任务关联决策id

在`work`微服务中，接收`调度中心`发来的消息，此时创建运输任务，需要将传入的`决策id`关联并存储，由于之前的设计中没有预料该字段，所以将其以`json`字符串的方式存储到`mark`字段中。

```
    @Transactional
    public Long createTransportTask(TransportTaskCreateMsgDTO transportTaskMsg, TransportTaskAssignedStatusEnum assignedStatus) {
        //根据车辆计划id查询预计发车时间和预计到达时间
        var truckPlanId = transportTaskMsg.getTruckPlanId();
        var truckPlanDto = truckPlanFeign.findById(truckPlanId);

        //创建运输任务
        var transportTaskEntity = TransportTaskEntity.builder()
                .truckPlanId(transportTaskMsg.getTruckPlanId())
                .truckId(transportTaskMsg.getTruckId())
                .startAgencyId(transportTaskMsg.getStartOrganId())
                .endAgencyId(transportTaskMsg.getEndOrganId())
                .transportTripsId(transportTaskMsg.getTransportTripsId())
                .assignedStatus(assignedStatus)
                .planDepartureTime(truckPlanDto.getPlanDepartureTime())
                .planArrivalTime(truckPlanDto.getPlanArrivalTime())
                .status(TransportTaskStatusEnum.PENDING)
                .build();

        if (ObjectUtil.isNotEmpty(transportTaskMsg.getDispatchDecisionId())) {
            // 将dispatchDecisionId存储到mark字段，用于运输完成后回传真实结果
            var mark = JSONUtil.toJsonStr(Map.of("dispatchDecisionId", transportTaskMsg.getDispatchDecisionId()));
            transportTaskEntity.setMark(mark);
        }

        // 省略其他代码 .....

        return transportTaskEntity.getId();
    }
```

### 5.4.4. 发送COMPLETE消息

在运输任务完成后，需要发送发送COMPLETE消息，要传递是否延迟、是否需要人工干预等字段。**（这个是实现模型训练闭环的关键！）**

```
    /**
     * 完成运输任务
     */
    @Override
    public void completeTransportTask(TransportTaskCompleteDTO transportTaskCompleteDTO) {
        var transportTaskEntity = new TransportTaskEntity();
        transportTaskEntity.setId(Long.valueOf(transportTaskCompleteDTO.getTransportTaskId()));
        //已完成
        transportTaskEntity.setStatus(TransportTaskStatusEnum.COMPLETED);
        transportTaskEntity.setTransportCertificate(transportTaskCompleteDTO.getTransportCertificate());
        transportTaskEntity.setDeliverPicture(transportTaskCompleteDTO.getDeliverPicture());
        //实际到达时间
        transportTaskEntity.setActualArrivalTime(LocalDateTime.now());

        try {
            // 从mark字段中读取dispatchDecisionId
            var transportTask = super.getById(transportTaskCompleteDTO.getTransportTaskId());
            var mark = transportTask.getMark();
            if (StrUtil.isNotEmpty(mark)) {
                var jsonObj = JSONUtil.parseObj(mark);
                var dispatchDecisionId = jsonObj.getStr("dispatchDecisionId");
                if (StrUtil.isNotEmpty(dispatchDecisionId)) {
                    // 判断是否延误：当前时间 > 计划到达时间
                    var isDelayed = LocalDateTime.now().isAfter(transportTask.getPlanArrivalTime());
                    // 发送COMPLETE消息到Agent服务
                    var msg = JSONUtil.toJsonStr(Map.of(
                            "dispatchDecisionId", dispatchDecisionId,
                            "isDelayed", isDelayed,
                            "manualAdjusted", false,
                            "date", System.currentTimeMillis()
                    ));
                    this.mqFeign.sendMsg(Constants.MQ.Exchanges.AIGC, Constants.MQ.RoutingKeys.COMPLETE, msg);
                }
            }
        } catch (Exception e) {
            log.warn("发送消息失败", e);
        }

        super.updateById(transportTaskEntity);
    }
```

**关键点**：

- 通过 `LocalDateTime.now().isAfter(transportTask.getPlanArrivalTime())` 判断是否延误
- `manualAdjusted` 目前固定为 `false`，后续可扩展为检测是否有人工干预
- `COMPLETE`消息通过MQ异步发送，不影响运输任务完成的主流程

## 5.5. Agent服务：消费MQ消息

在前面Java端已经完成了消息的发送，接下来需要在Python端来接收消息进行消费。

### 5.5.1. RabbitMQ配置

```
# RabbitMQ 配置
rabbitmq:
  host: 192.168.150.101
  port: 5672
  username: cc
  password: cc123
  vhost: /dispatch
  aigc:
    exchange: cc.exchange.topic.aigc
    queue:
      dispatchTrain: cc.queue.aigc.dispatch.train
    routingKey:
      create: CREATE
      complete: COMPLETE
```

### 5.5.2. 消息处理的服务层

```
"""
调度训练业务服务层

负责处理CREATE和COMPLETE消息的业务逻辑
"""

import json
from typing import Dict, Any, Optional

from config import config_manager, logger
from agent.dispatch.transport_task.repository import dispatch_decision_repository
from agent.dispatch.transport_task.model import DispatchDecisionRecord


class DispatchTrainService:
    """
    调度训练业务服务

    负责处理来自RabbitMQ的消息，包括：
    - CREATE消息：创建新的调度决策记录
    - COMPLETE消息：更新已完成的调度决策记录
    """

    def __init__(self):
        """
        初始化服务

        Args:
            repository (Optional[DispatchDecisionRepository]): 数据访问层实例
        """
        self.repository = dispatch_decision_repository

    def handle_create_message(self, message_data: Dict[str, Any]) -> bool:
        """
        处理CREATE消息

        创建新的调度决策记录到MongoDB

        Args:
            message_data (Dict[str, Any]): CREATE消息数据

        Returns:
            bool: 处理成功返回True，失败返回False
        """
        try:
            # 验证消息格式
            if not self._validate_create_message(message_data):
                logger.error(f"CREATE消息格式验证失败: {message_data}")
                return False

            # 从消息创建记录
            record = DispatchDecisionRecord.from_create_message(message_data)

            # 插入到数据库（幂等操作）
            success = self.repository.insert_record(record)

            if success:
                logger.info(f"CREATE消息处理成功: {record.dispatchDecisionId}")
            else:
                logger.info(f"CREATE消息已存在，跳过处理: {record.dispatchDecisionId}")

            return True

        except Exception as e:
            logger.error(f"处理CREATE消息时发生错误: {e}")
            # 记录错误但不抛出异常，确保不影响核心调度流程
            return False

    def handle_complete_message(self, message_data: Dict[str, Any]) -> bool:
        """
        处理COMPLETE消息

        更新调度决策记录的结果信息

        Args:
            message_data (Dict[str, Any]): COMPLETE消息数据

        Returns:
            bool: 处理成功返回True，失败返回False
        """
        try:
            # 验证消息格式
            if not self._validate_complete_message(message_data):
                logger.error(f"COMPLETE消息格式验证失败: {message_data}")
                return False

            dispatch_decision_id = message_data["dispatchDecisionId"]
            is_delayed = message_data["isDelayed"]
            manual_adjusted = message_data["manualAdjusted"]

            # 更新记录
            success = self.repository.update_record_by_complete(
                dispatch_decision_id, is_delayed, manual_adjusted
            )

            if success:
                logger.info(f"COMPLETE消息处理成功: {dispatch_decision_id}")
            else:
                logger.warning(f"COMPLETE消息处理失败，记录不存在: {dispatch_decision_id}")

            return success

        except Exception as e:
            logger.error(f"处理COMPLETE消息时发生错误: {e}")
            # 记录错误但不抛出异常，确保不影响核心调度流程
            return False

    def _validate_create_message(self, message_data: Dict[str, Any]) -> bool:
        """
        验证CREATE消息格式

        Args:
            message_data (Dict[str, Any]): 消息数据

        Returns:
            bool: 验证通过返回True，否则返回False
        """
        try:
            # 检查必需字段
            required_fields = [
                "dispatchDecisionId", "truck", "features", "result",
                "status", "createdAt", "updatedAt"
            ]

            for field in required_fields:
                if field not in message_data:
                    logger.error(f"CREATE消息缺少必需字段: {field}")
                    return False

            # 检查truck字段
            truck = message_data["truck"]
            if "maxWeight" not in truck or "maxVolume" not in truck:
                logger.error("CREATE消息truck字段格式错误")
                return False

            # 检查features字段
            features = message_data["features"]
            required_feature_fields = [
                "usedWeightRatio", "usedVolumeRatio", "orderCount",
                "avgWeight", "stdWeight", "maxOrderWeightRatio",
                "skippedOrderCount", "remainingOrderCount",
                "remainingHighPriorityRatio", "rounds"
            ]

            for field in required_feature_fields:
                if field not in features:
                    logger.error(f"CREATE消息features缺少字段: {field}")
                    return False

            # 检查result字段
            result = message_data["result"]
            if "isFullLoaded" not in result:
                logger.error("CREATE消息result字段格式错误")
                return False

            return True

        except Exception as e:
            logger.error(f"验证CREATE消息时发生错误: {e}")
            return False

    def _validate_complete_message(self, message_data: Dict[str, Any]) -> bool:
        """
        验证COMPLETE消息格式

        Args:
            message_data (Dict[str, Any]): 消息数据

        Returns:
            bool: 验证通过返回True，否则返回False
        """
        try:
            # 检查必需字段
            required_fields = ["dispatchDecisionId", "isDelayed", "manualAdjusted"]

            for field in required_fields:
                if field not in message_data:
                    logger.error(f"COMPLETE消息缺少必需字段: {field}")
                    return False

            # 检查字段类型
            if not isinstance(message_data["isDelayed"], bool):
                logger.error("COMPLETE消息isDelayed字段类型错误")
                return False

            if not isinstance(message_data["manualAdjusted"], bool):
                logger.error("COMPLETE消息manualAdjusted字段类型错误")
                return False

            return True

        except Exception as e:
            logger.error(f"验证COMPLETE消息时发生错误: {e}")
            return False

    def get_statistics(self) -> Dict[str, int]:
        """
        获取调度决策统计信息

        Returns:
            Dict[str, int]: 统计信息
        """
        try:
            return self.repository.get_statistics()
        except Exception as e:
            logger.error(f"获取统计信息时发生错误: {e}")
            return {"total": 0, "pending": 0, "completed": 0}

    def get_pending_records(self, limit: int = 100) -> list:
        """
        获取待处理的记录

        Args:
            limit (int): 返回记录数量限制

        Returns:
            list: 待处理记录列表
        """
        try:
            records = self.repository.find_by_status("PENDING", limit)
            return [record.to_dict() for record in records]
        except Exception as e:
            logger.error(f"获取待处理记录时发生错误: {e}")
            return []

    def get_completed_records(self, start_date: Optional[str] = None,
                            end_date: Optional[str] = None,
                            limit: int = 1000) -> list:
        """
        获取已完成的记录，用于模型训练

        Args:
            start_date (Optional[str]): 开始时间 (ISO格式字符串)
            end_date (Optional[str]): 结束时间 (ISO格式字符串)
            limit (int): 返回记录数量限制

        Returns:
            list: 已完成记录列表
        """
        try:
            # 转换时间格式
            from datetime import datetime
            start_datetime = datetime.fromisoformat(start_date) if start_date else None
            end_datetime = datetime.fromisoformat(end_date) if end_date else None

            records = self.repository.find_completed_records(start_datetime, end_datetime, limit)
            return [record.to_dict() for record in records]
        except Exception as e:
            logger.error(f"获取已完成记录时发生错误: {e}")
            return []

    def process_message(self, routing_key: str, message_body: str) -> bool:
        """
        处理RabbitMQ消息的统一入口

        Args:
            routing_key (str): 路由键 (CREATE 或 COMPLETE)
            message_body (str): 消息体 (JSON字符串)

        Returns:
            bool: 处理成功返回True，失败返回False
        """
        try:
            # 解析JSON消息
            message_data = json.loads(message_body)

            # 根据路由键处理不同类型的消息
            if routing_key == config_manager.get("rabbitmq.aigc.routingKey.create"):
                return self.handle_create_message(message_data)
            elif routing_key == config_manager.get("rabbitmq.aigc.routingKey.complete"):
                return self.handle_complete_message(message_data)
            else:
                logger.warning(f"未知的路由键: {routing_key}")
                return False

        except json.JSONDecodeError as e:
            logger.error(f"JSON解析失败: {e}")
            return False
        except Exception as e:
            logger.error(f"处理消息时发生错误: {e}")
            return False


# 创建全局服务实例
dispatch_train_service = DispatchTrainService()
```

```
from .ModelManager import model_manager, VALID_MODES
from .PredictService import predict_service
from .DispatchTrainService import dispatch_train_service
```

### 5.5.3. 消息消费者

```
"""
调度训练消息消费者

负责监听RabbitMQ队列，处理CREATE和COMPLETE消息
"""

import threading
import time
from typing import Optional

import pika
from pika.exceptions import AMQPConnectionError, AMQPChannelError

from config import config_manager, logger
from agent.dispatch.transport_task.service import dispatch_train_service


class DispatchTrainConsumer:
    """
    调度训练消息消费者

    监听RabbitMQ队列，处理调度训练相关的消息
    """

    def __init__(self):
        """
        初始化消费者

        Args:
            service (Optional[DispatchTrainService]): 业务服务实例
        """
        self.service = dispatch_train_service
        self.connection = None
        self.channel = None
        self._is_running = False
        self._consumer_thread = None

        # 从配置获取RabbitMQ设置
        self.rabbitmq_host = config_manager.get("rabbitmq.host")
        self.rabbitmq_port = config_manager.get("rabbitmq.port")
        self.rabbitmq_username = config_manager.get("rabbitmq.username")
        self.rabbitmq_password = config_manager.get("rabbitmq.password")
        self.virtual_host = config_manager.get("rabbitmq.vhost")

        self.exchange_name = config_manager.get("rabbitmq.aigc.exchange")
        self.queue_name = config_manager.get("rabbitmq.aigc.queue.dispatchTrain")
        self.create_routing_key = config_manager.get("rabbitmq.aigc.routingKey.create")
        self.complete_routing_key = config_manager.get("rabbitmq.aigc.routingKey.complete")

        # 验证配置
        self._validate_config()

    def _validate_config(self):
        """
        验证RabbitMQ配置
        """
        required_configs = [
            ("rabbitmq.host", self.rabbitmq_host),
            ("rabbitmq.port", self.rabbitmq_port),
            ("rabbitmq.aigc.exchange", self.exchange_name),
            ("rabbitmq.aigc.queue.dispatchTrain", self.queue_name),
            ("rabbitmq.aigc.routingKey.create", self.create_routing_key),
            ("rabbitmq.aigc.routingKey.complete", self.complete_routing_key)
        ]

        for config_name, config_value in required_configs:
            if not config_value:
                raise ValueError(f"RabbitMQ配置缺失: {config_name}")

    def _connect(self) -> bool:
        """
        连接到RabbitMQ服务器

        Returns:
            bool: 连接成功返回True，失败返回False
        """
        try:
            # 创建连接参数
            credentials = pika.PlainCredentials(
                self.rabbitmq_username, self.rabbitmq_password
            )
            parameters = pika.ConnectionParameters(
                host=self.rabbitmq_host,
                port=int(self.rabbitmq_port),
                virtual_host=self.virtual_host,
                credentials=credentials,
                # 设置心跳和连接超时
                heartbeat=600,
                blocked_connection_timeout=300
            )

            # 建立连接
            self.connection = pika.BlockingConnection(parameters)
            self.channel = self.connection.channel()

            # 声明交换机
            self.channel.exchange_declare(
                exchange=self.exchange_name,
                exchange_type='topic',
                durable=True
            )

            # 声明队列
            self.channel.queue_declare(
                queue=self.queue_name,
                durable=True
            )

            # 绑定队列到交换机
            self.channel.queue_bind(
                exchange=self.exchange_name,
                queue=self.queue_name,
                routing_key=self.create_routing_key
            )
            self.channel.queue_bind(
                exchange=self.exchange_name,
                queue=self.queue_name,
                routing_key=self.complete_routing_key
            )

            logger.info(f"成功连接到RabbitMQ: {self.rabbitmq_host}:{self.rabbitmq_port}")
            return True

        except Exception as e:
            logger.error(f"连接RabbitMQ失败: {e}")
            return False

    def _on_message(self, channel, method, properties, body):
        """
        消息处理回调函数

        Args:
            channel: 通道对象
            method: 方法帧
            properties: 属性
            body: 消息体
        """
        try:
            routing_key = method.routing_key
            message_body = body.decode('utf-8')

            logger.info(f"收到消息: routing_key={routing_key}, body_length={len(message_body)}")

            # 处理消息
            success = self.service.process_message(routing_key, message_body)

            if success:
                # 消息处理成功，确认消息
                channel.basic_ack(delivery_tag=method.delivery_tag)
                logger.info(f"消息处理成功并已确认: {routing_key}")
            else:
                # 消息处理失败，拒绝消息并不重新入队
                channel.basic_reject(
                    delivery_tag=method.delivery_tag,
                    requeue=False
                )
                logger.error(f"消息处理失败，已拒绝: {routing_key}")

        except Exception as e:
            logger.error(f"处理消息时发生异常: {e}")
            # 发生异常时拒绝消息
            try:
                channel.basic_reject(
                    delivery_tag=method.delivery_tag,
                    requeue=False
                )
            except:
                pass

    def _consume_messages(self):
        """
        消费消息的主循环
        """
        while self._is_running:
            try:
                if not self.connection or self.connection.is_closed:
                    logger.info("尝试连接到RabbitMQ...")
                    if not self._connect():
                        time.sleep(5)  # 连接失败后等待5秒重试
                        continue

                # 设置QoS，限制每次处理的消息数量
                self.channel.basic_qos(prefetch_count=1)

                # 开始消费消息
                self.channel.basic_consume(
                    queue=self.queue_name,
                    on_message_callback=self._on_message
                )

                logger.info(f"开始消费队列: {self.queue_name}")

                # 开始消费循环
                self.channel.start_consuming()

            except AMQPConnectionError as e:
                logger.error(f"RabbitMQ连接错误: {e}")
                self._reconnect()
            except AMQPChannelError as e:
                logger.error(f"RabbitMQ通道错误: {e}")
                self._reconnect()
            except Exception as e:
                logger.error(f"消费消息时发生未知错误: {e}")
                self._reconnect()

    def _reconnect(self):
        """
        重新连接RabbitMQ
        """
        try:
            if self.connection:
                self.connection.close()
        except:
            pass

        self.connection = None
        self.channel = None

        if self._is_running:
            logger.info("等待5秒后重新连接...")
            time.sleep(5)

    def start(self):
        """
        启动消费者
        """
        if self._is_running:
            logger.warning("消费者已经在运行中")
            return

        self._is_running = True
        self._consumer_thread = threading.Thread(target=self._consume_messages, daemon=True)
        self._consumer_thread.start()

        logger.info("调度训练消费者已启动")

    def stop(self):
        """
        停止消费者
        """
        if not self._is_running:
            logger.warning("消费者已经停止")
            return

        self._is_running = False

        try:
            if self.channel and self.channel.is_open:
                self.channel.stop_consuming()
        except:
            pass

        try:
            if self.connection and self.connection.is_open:
                self.connection.close()
        except:
            pass

        if self._consumer_thread:
            self._consumer_thread.join(timeout=5)

        logger.info("调度训练消费者已停止")

    def is_running(self) -> bool:
        """
        检查消费者是否正在运行

        Returns:
            bool: 正在运行返回True，否则返回False
        """
        return self._is_running

# 创建全局消息消费者对象
dispatch_train_consumer = DispatchTrainConsumer()
```

```
from .dispatch_train_consumer import dispatch_train_consumer
```

### 5.5.4. 消费者生命周期管理

```
from agent.dispatch.transport_task.consumer import dispatch_train_consumer

@asynccontextmanager
async def lifespan(app: FastAPI):
    await startup()
    yield
    await shutdown()

async def startup():
    # 初始化所有 Agent
    for agent in AGENTS.values():
        await agent.init()

    # 向nacos注册服务
    register_service()

    # 启动消息消费者（模型训练闭环的关键组件）
    dispatch_train_consumer.start()

async def shutdown():
    for agent in AGENTS.values():
        await agent.destroy()

    deregister_service()

    # 停止消息消费者
    dispatch_train_consumer.stop()
```

## 5.6. 测试

启动Agent服务，从日志中可以看出，已经开始监听消息了：

```
2026-06-08 15:33:08,213 - chain-cloud-agent-server - INFO - ✅ Registered chain-cloud-agent-server to Nacos: True
2026-06-08 15:33:08,214 - chain-cloud-agent-server - INFO - 尝试连接到RabbitMQ...
2026-06-08 15:33:08,215 - chain-cloud-agent-server - INFO - 调度训练消费者已启动
INFO:     Application startup complete.
INFO:     Uvicorn running on http://0.0.0.0:28001 (Press CTRL+C to quit)
2026-06-08 15:33:08,356 - chain-cloud-agent-server - INFO - 成功连接到RabbitMQ: 192.168.150.101:5672
2026-06-08 15:33:08,363 - chain-cloud-agent-server - INFO - 开始消费队列: cc.queue.aigc.dispatch.train
```

### 5.6.1. CREATE消息

发出预测数据消息：

```
{
    "dispatchDecisionId": "a1b2c3d4e5f678901234567890abcdef",
    "truck": {
        "maxWeight": 5000.0,
        "maxVolume": 30.0
    },
    "features": {
        "usedWeightRatio": 0.75,
        "usedVolumeRatio": 0.68,
        "orderCount": 5,
        "avgWeight": 800.0,
        "stdWeight": 0.0,
        "maxOrderWeightRatio": 0.4,
        "skippedOrderCount": 2,
        "remainingOrderCount": 10,
        "remainingHighPriorityRatio": 0.0,
        "rounds": 3
    },
    "result": {
        "isFullLoaded": false,
        "isDelayed": null,
        "manualAdjusted": null
    },
    "status": "PENDING",
    "createdAt": 1780904896476,
    "updatedAt": 1780904896476
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780904593163-876edcda-6ef9-4068-82e0-6c69c4573905.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

日志：

```
2026-06-08 15:48:48,306 - chain-cloud-agent-server - INFO - 收到消息: routing_key=CREATE, body_length=704
2026-06-08 15:48:48,315 - chain-cloud-agent-server - INFO - 成功插入记录: a1b2c3d4e5f678901234567890abcdef
2026-06-08 15:48:48,316 - chain-cloud-agent-server - INFO - CREATE消息处理成功: a1b2c3d4e5f678901234567890abcdef
2026-06-08 15:48:48,316 - chain-cloud-agent-server - INFO - 消息处理成功并已确认: CREATE
```

可以看到数据已经写到MongoDB了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780905064526-0f95f3e1-7c14-4473-8ece-3091591edd7b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_20%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 5.6.2. COMPLETE消息

发送完成消息：

```
{
    "dispatchDecisionId": "a1b2c3d4e5f678901234567890abcdef",
    "isDelayed": false,
    "manualAdjusted": false,
    "date": 1780905138000
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780905243870-6db51a80-51b1-4f5a-b640-973f5a73c786.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

日志：

```
2026-06-08 15:54:29,443 - chain-cloud-agent-server - INFO - 收到消息: routing_key=COMPLETE, body_length=149
2026-06-08 15:54:29,472 - chain-cloud-agent-server - INFO - 成功更新记录: a1b2c3d4e5f678901234567890abcdef
2026-06-08 15:54:29,472 - chain-cloud-agent-server - INFO - COMPLETE消息处理成功: a1b2c3d4e5f678901234567890abcdef
2026-06-08 15:54:29,472 - chain-cloud-agent-server - INFO - 消息处理成功并已确认: COMPLETE
```

MongoDB中的数据也更新了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780905333379-272903cd-a329-4264-9434-780ce7148c16.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.7. 真实数据训练模型

当真实数据积累到一定量后，就可以使用真实数据来训练XGBoost模型了。

### 5.7.1. 训练脚本

**文件**：`chain-cloud-agent-server/agent/dispatch/transport_task/train/train_xgboost.py`

训练器从MongoDB的 `dispatch_decision_record` 集合中读取已完成的记录（`status=COMPLETED`），提取10个特征和 `isDelayed` 标签，进行模型训练。

```
def train_real_model() -> bool:
    """使用真实数据训练并保存模型。"""
    return XGBoostTrainer().train_and_save(use_mock_data=False) # 注意：use_mock_data要改为False，
```

**训练流程：**

1. 从MongoDB读取 `status=COMPLETED` 的记录
2. 提取特征矩阵（10个特征）和目标向量（`isDelayed`）
3. 使用 `StandardScaler` 标准化特征
4. 划分训练集/测试集（8:2），训练 `XGBClassifier`
5. 评估模型（准确率、精确率、召回率、F1、AUC）
6. 将模型 + Scaler 打包保存为 `real_model.pkl`

### 5.7.2. 切换模型模式

训练完成后，修改 `application.yml` 中的模型模式配置：

```
ai:
  dispatch:
    model:
      enabled: true
      mode: real  # 从 mock 切换为 real
      path:
        mock: agent/dispatch/transport_task/models/mock_model.pkl
        real: agent/dispatch/transport_task/models/real_model.pkl
```

重启Agent服务后，`ModelManager` 会自动加载 `real_model.pkl`，后续预测将使用真实数据训练的模型。

## 5.8. 总结

![](https://cdn.nlark.com/yuque/0/2026/svg/27683667/1780905974260-ed8fdfa9-9326-474f-8c37-8b32183c6669.svg)

# 6. 有待优化的内容

## 6.1. 当前实现的不足

### 6.1.1. 部分特征未真实计算

```
feature.setStdWeight(0.0);                              // 固定为 0
.remainingHighPriorityRatio(0.0)                        // 暂时不填写
```

`stdWeight` 应该基于订单重量分布计算；`remainingHighPriorityRatio` 需要从 Redis ZSet 中计算高优先级订单占比。

### 6.1.2. manualAdjusted 固定为 false

```
"manualAdjusted", false  // 运输任务完成时固定为 false
```

系统还没有真实记录人工调整行为。后续需要在业务系统中记录人工调整标志。

### 6.1.3. 模型暂未干预调度

```
// 基于AI进行对此次调度结果的预测，目前仅打印日志，不做调度的干预
```

当前 AI 预测只打印日志，适合教学和灰度验证。后续需要让预测结果进入业务流程：

- `confidence >= 0.8` 且 `prediction_label = delayed` → 触发人工复核
- 高延误风险任务进入待确认状态
- 系统尝试降低装载率或减少订单数量，重新预测

### 6.1.4. 缺少自动训练和模型发布流程

训练脚本可以工作，但没有完整的自动训练调度和模型版本发布流程。生产环境通常还需要：

- 定时训练任务（每天凌晨）
- 训练数据时间窗口（最近 30 天）
- 模型评估阈值（指标不达标不发布）
- 模型版本管理和回滚
- 在线服务热加载

## 6.2. 后续优化方向

### 6.2.1. 优化特征工程

增加更多与延误相关的特征：

- 线路距离、计划运输时长
- 发车时间段、是否夜间运输
- 是否节假日、当前天气
- 司机历史准点率、车辆历史故障率
- 起始/目的网点拥堵程度

### 6.2.2. 保存预测结果到运输任务

```
var transportTaskEntity = TransportTaskEntity.builder()
    .mark(JSONUtil.toJsonStr(Map.of(
        "dispatchDecisionId", dispatchDecisionId,
        "predictionLabel", predictionLabel,
        "predictionConfidence", confidence
    )))
```

运营人员可以在后台看到每个运输任务的 AI 风险提示。

### 6.2.3. 加入人工复核流程

```
AI 判断高风险
  → 运输任务状态标记为待复核
  → 调度员查看原因
  → 调整运单或车辆
  → 保存 manualAdjusted = true
```

### 6.2.4. 实现自动再训练

```
每天凌晨
  → 查询最近 30 天 COMPLETED 样本
  → 训练新模型
  → 评估指标
  → 如果指标达标，保存为新版本
  → 切换 Agent 使用的新模型
```

### 6.2.5. 形成完整业务决策闭环

```
规则调度生成候选方案
  → AI 预测延误风险
  → 低风险 → 直接创建运输任务
  → 高风险 → 尝试调整方案 → 再次预测
  → 选择风险更低的方案
  → 运输完成后回填结果
  → 继续训练模型
```

# 7. 每日作业

## 7.1. 作业一：完成课堂代码

**难度系数：**★★★☆☆

**描述：完整实现本节课中所有业务代码，包括：**

1. 模拟数据生成器（MockDataGenerator）—— 生成10000条训练数据
2. XGBoost模型训练脚本（XGBoostTrainer）—— 训练并保存model+scaler
3. 预测服务封装（ModelManager + PredictService）—— 线程安全加载与推理
4. TransportTaskDispatchAgent —— Agent 实现
5. 模型训练闭环 —— DispatchTrainService + DispatchTrainConsumer
6. Java侧集成 —— AIGC Feign接口 + DispatchJob调用

## 7.2. 作业二：完整训练闭环测试

**难度系数：**★★★★☆

**描述：**模拟真实业务的完整训练闭环流程，验证"调度 → 预测 → 记录 → 执行 → 反馈 → 再训练"的完整链路。

**步骤：**

1. 启动调度服务，执行一次完整的运输任务调度
2. 观察RabbitMQ中CREATE消息是否正确发送
3. 观察MongoDB中`dispatch_decision_record`集合是否有新记录插入
4. 模拟运输任务完成，发送COMPLETE消息
5. 观察MongoDB中对应记录的`result.isDelayed`是否被正确回填
6. 积累足够的真实数据后，执行真实数据训练脚本
7. 通过PredictService切换模型模式为`real`，验证预测服务正常工作

**预期产出：** 提交MongoDB中真实数据的截图（含CREATE和COMPLETE后的完整记录）、真实数据训练日志、切换后预测服务的测试结果。

## 7.3. 作业三（选做）：端到端特征扩展

**难度系数：**★★★★★

**描述：**当前模型使用了10个特征，但实际业务中仍有其他影响延误的因素。请新增以下2个特征，完成端到端扩展（数据生成 → 模型训练 → 预测服务 → Agent → Java集成）。

请新增以下两个特征：

| 特征                        | 类型    | 范围    | 说明                                    |
| ------------------------- | ----- | ----- | ------------------------------------- |
| `weather_severity`        | int   | 0~3   | 当前线路天气恶劣程度（0=晴，1=小雨/雾，2=大雨/雪，3=暴雪/台风） |
| `driver_experience_score` | float | 0~100 | 分配司机的平均经验评分（综合历史准时率、事故率等）             |

💡 **修改要点：**

1. **DispatchDecisionRecord**：在 `features` 字典中新增 `weatherSeverity` 和 `driverExperienceScore` 字段
2. **MockDataGenerator**：生成逻辑中加入这两个特征的随机值，天气恶劣/经验低时适当提高延误概率
3. **XGBoostTrainer**：在 `FEATURE_COLUMNS` 列表中新增两个特征名（共12维）
4. **PredictService**：在 `FEATURE_META` 中新增值域约束，在 `_validate_features` 中新增校验逻辑
5. **DispatchJob.java**：在构造特征Map时新增两个字段的从业务系统获取/计算逻辑
6. 重新训练模型，观察新特征对准确率的影响

# 8. 面试连环问

**面试官问：**

- 你们系统中为什么不让AI直接调度，而是只做延误预测？这样设计是出于什么考虑？
- 能说一下XGBoost在这类延误预测场景下相比深度学习的优势吗？你们是怎么做特征工程的？
- 你们选了10个特征来训练延误预测模型，这10个特征分别代表了什么业务含义？为什么选这些而不是其他的？
- 能完整描述一下你们"模型训练闭环"的链路吗？从调度发生到模型更新，经过了哪些步骤？
- RabbitMQ在这个闭环中起到什么作用？CREATE和COMPLETE消息分别是什么意思？如何处理消息的幂等性？
- 为什么选择MongoDB存储调度决策记录而不是MySQL？数据是如何从模拟数据切换到真实数据的？
- 你们的Agent预测出高风险延误后，Java侧做了什么处理？如果Agent服务挂了怎么办？有没有降级策略？


