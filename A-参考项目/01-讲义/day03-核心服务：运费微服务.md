# 课程安排

- 理解预估运费的业务功能
- 运费模板管理
  - 4种模板类型：同城寄、省内寄、经济区互寄、跨省寄
  - 轻抛系数概念与体积重量换算规则
  - 计费重量计算规则（分档舍入）
  - 运费模板的增删改查实现
- 运费计算核心逻辑
  - 查找运费模板的优先级策略（同城→省内→经济区→跨省）
  - 运费计算公式：首重价格 + (计费重量 - 1) × 续重价格
  - 功能测试与验证
- AI算运费（LLM + Tool 模式）
  - 纯LLM方案 vs LLM+Tool方案对比
  - LangChain Agent 架构设计
  - AreaTools：自然语言→城市ID（区域数据查询）
  - CarriageTools：调用Java微服务精确计算
  - ComputeCarriageAgent 实现与注册
- Java端集成AI智能体
  - AIGC微服务搭建与Feign接口定义
  - AgentServerClient调用Python Agent服务
  - 用户端集成AIGC完成自然语言算运费

# 课程目标

今天课程将带领学生进入智链云途项目核心业务开发阶段，从理解运费业务，到完成运费模板管理与运费计算功能，并引入AI智能体实现自然语言算运费。课程覆盖了微服务开发的完整流程——从需求分析、表设计、代码实现到AI集成。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解运费计算的业务场景（预估运费 vs 实际运费）
- 了解4种运费模板类型的适用场景与定价策略
- 认识轻抛系数、计费重量等物流专业概念

**【业务开发】**

- 能够实现运费模板的增删改查功能
- 能够实现运费计算的核心逻辑（模板匹配→计费重量→运费计算）
- 能够完成Java端Feign接口定义与AIGC服务集成
- 具备从自然语言到精确计算的AI业务落地能力

**【AI 开发】**

- 理解LLM+Tool架构模式的设计思想
- 理解"LLM是翻译官而非计算器"的核心原则
- 掌握LangChain Agent的工具注册与调用
- 掌握Python Agent与Java微服务的跨语言集成方法

**【实战延伸】**

- 能够独立完成运费模板删除功能
- 能够基于缓存优化运费模板查询性能
- 能够回答运费相关的面试问题

# 1. 预估运费

## 1.1. 业务需求

在用户端进行寄快递时，选择了收件人地址、发件人地址，以及填好邮寄的物品、重量、体积后进行运费的估算。

**注意**：这里只是估算，实际运费在快递员上门取件后确定。

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681288278534-331255f8-eb89-4470-8d6f-e29b4a4c2506.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_12%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681289458175-bdd0ee9c-3b80-4a8c-bda7-2ba39293bd97.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "运费详情")

## 1.2. 功能演示

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779628345714-0d37bcbe-7cfa-4363-af2c-42f57a01f406.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779628262215-d6438186-5e96-4565-ab96-14c101c6ca49.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779628232457-e336f8ef-887f-434f-b298-7e1efe435874.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 2. 运费模板管理

运费的计算是分不同地区的，比如：同城、省内、跨省，计算规则是不一样的，所以针对不同的类型需要设置不同的运费规则，这其实就是所谓的模板。

## 2.1. 模板规则

需求中定义了模板规则：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1672122152999-bf7bae0a-db49-446f-bcc7-81c5d65a16ef.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_35%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

运费模板有4种类型，分别为：  
同城寄：同城寄件运费计算模板，全国统一定价  
省内寄：省内寄件运费计算模板，全国统一定价  
跨省寄：不同省份间的运费计算模板，全国统一定价  
经济区互寄：4个经济区（京津冀、江浙沪皖、川渝、黑吉辽），经济区间寄件可设置优惠价格

**轻抛系数名称解释：**

在计算运费时，包裹有两个维度，体积和重量，二者谁大取谁进行计算，但是体积和重量不是一个单位怎么比较呢？一般的做法就是将体积转化成重量，公式：体积 / 轻抛系数 = 重量，这样就可以比较了。

也就是说，相同的体积，轻抛系数越大计算出的重量就越小，反之就越大。

**举例：**  
从北京寄到天津一件物品，物品重量3.8kg，125000立方厘米（长*宽*高：50cm*50cm*50cm）。  
用的是「京津冀经济区」模板：第一公斤 **12** 元，后面每多一公斤 **5** 元，轻抛系数 **6000**。

物流收钱不只看秤上的重量。箱子很大、东西很轻时，占车空间多，所以还会算一个「按体积折出来的重量」：

```text
125000 ÷ 6000 ≈ 20.83 公斤
```

意思是：这个箱子按体积相当于大约 20.83 公斤。

然后拿两个数比大小：

- 秤上的：3.8  
- 按体积折的：20.83

哪个大按哪个收 → 按 **20.83**。  
所以这票货是「泡货」：看起来不重，但箱子大，按大的那个算。

20.83 不能直接拿来算钱。  
规定在 10～100 公斤这段，只能按 **半公斤一档** 收（…20、20.5、21、21.5…），中间的小数要往上靠：

- 小数不超过 0.5 → 收到 x.5（比如 20.3 → 20.5）  
- 小数超过 0.5 → 收到下一个整公斤（比如 **20.83 → 21**）

所以最后用来算钱的重量是 **21 公斤**。

钱怎么收：

- 第 1 公斤：固定 **12** 元（叫首重）  
- 剩下 20 公斤：每公斤 **5** 元 → `20 × 5 = 100` 元（叫续重）  
- 合计：`12 + 100 = 112` 元

写成公式就是：`12 + (21 - 1) × 5 = 112`。

一句话记：先比「实重」和「体积折重」取大的 → 再按半公斤规则进成计费公斤 → 第一公斤用首重价，多出来的用续重价相加。

## 2.2. 计费规则

**重量计算方法：取重量和体积两者间较大**的数值，体积计算方法：长(cm)×*宽(cm)*×高(cm) / 轻抛系数

**普快：**

同城互寄：12000

省内寄件：8000

跨省寄件：12000

经济区互寄（京津冀、江浙沪）：6000

经济区互寄（黑吉辽）：12000

经济区互寄（川渝）：8000

**计费重量小数点规则：**

不满1kg，按1kg计费；  
10KG以下：以0.1kg为计重单位，四舍五入保留 1 位小数；  
10-100KG：续重以0.5kg为计重单位，不足0.5kg按0.5kg算，四舍五入保留 1 位小数；  
100KG及以上：四舍五入取整；

**举例：**

8.4kg按照8.4kg收费  
8.5kg按照8.5kg收费  
8.8kg按照8.8kg收费  
18.1kg按照18.5kg收费  
18.5kg按照18.5kg收费  
18.7kg按照19kg收费  
108.4kg按照108kg收费  
108.5kg按照109kg收费  
108.6kg按照109kg收费

总运费小数点规则：**按四舍五入计算，精确到小数点后一位**

**业务要求：**

用「后台已经有啥 / 你还能不能再加」来看这 3 条：

**1. 模板不可重复，要唯一**

同一类运费规则，系统里不能出现两套互相打架的配置。

| 已有 | 再操作 | 结果 |
| ---- | ---- | ---- |
| 已有「同城寄」一套 | 再新增一个「同城寄」 | ❌ 不行 |
| 已有「同城寄」 | 改这一套的价格 | ✅ 可以 |

**2. 同城 / 省内 / 跨省：有了就只能改，不能再新增**

这三类是「全国统一一份价」，所以每种类型全局只留 **1 条**。

| 类型 | 库里已有 1 条 | 再点「新增」 | 点「编辑」 |
| ---- | -------- | ------- | ------ |
| 同城寄 | ✅        | ❌       | ✅      |
| 省内寄 | ✅        | ❌       | ✅      |
| 跨省寄 | ✅        | ❌       | ✅      |

例子：同城首重已经是 12 元，想改成 15 元 → **改原模板**；不能再新建一个同城模板。

**3. 经济区：每个区只能挂一次；一个模板可挂多个区**

四个区：京津冀、江浙沪、川渝、黑吉辽。

每个区只能被一个模板占用：

| 已有 | 再操作 | 结果 |
| ---- | ---- | ---- |
| 模板 A：京津冀 | 新建模板 B，又勾京津冀 | ❌ |
| 模板 A：京津冀 | 新建模板 B，勾川渝 | ✅ |

一个模板可以挂多个区（共用一套价）：

| 操作 | 结果 |
| ---- | ---- |
| 模板 A 同时勾：京津冀 + 江浙沪 | ✅ 两区同一套首重/续重/轻抛 |
| 之后模板 B 再勾京津冀或江浙沪 | ❌ 这两个区已被 A 占用 |

一眼对照：

```text
同城 / 省内 / 跨省：每种最多 1 个模板（有了只能改）
经济区：         每个「区」最多挂 1 次；一个模板可挂多个区
```

## 2.3. 功能演示

运费模板的管理是在后台系统操作的，地址：[http://admin.chain-cloud.com/](http://admin.chain-cloud.com/)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779615162531-d5ae9856-ca7a-4c9e-8fdf-558e8dfde071.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

目前已经有了各种类型的模板，不能添加新的模板了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779615308381-5e39f013-338c-4344-aa4a-400994448d3b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以编辑和删除操作：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779615653207-fd394c8d-8b57-48c1-8e7b-1fc71b08107d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779615689622-f046dc0a-c730-4b30-aa09-467c298edf9d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_34%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

🔔 删除功能未实现，这个由学生自行实现。

## 2.4. 解读代码

运费模板管理的代码基本上已经实现了，我们之只需要阅读代码能读懂就可以了。

### 2.4.1. 模块依赖关系

运费微服务涉及四个模块，依赖关系如下：

```
chain-cloud-ms-domain（DTO、常量、枚举）
        ↑
chain-cloud-ms-api（Feign 接口定义）
        ↑
chain-cloud-ms-carriage-service（业务实现）
        ↑
chain-cloud-ms-web-manager（管理端调用）
```

- **chain-cloud-ms-domain**：定义 `CarriageDTO`、`WaybillDTO`、`CarriageConstant`、`EconomicRegionEnum`等，不依赖其他模块
- **chain-cloud-ms-api**：定义 `CarriageFeign` 接口，依赖 domain 模块
- **chain-cloud-ms-carriage-service**：业务实现模块，依赖 api 模块（从而获得 domain 中的 DTO）
- **chain-cloud-ms-web-manager**：管理端后台，通过 Feign 调用运费微服务

### 2.4.2. 核心数据模型

#### 2.4.2.1. 常量类：CarriageConstant

定义了模板类型和运送类型的常量值，供业务代码直接引用，避免魔法数字：

```
public class CarriageConstant {
    public static final Integer SAME_CITY = 1;      // 同城寄
    public static final Integer SAME_PROVINCE = 2;  // 省内寄
    public static final Integer ECONOMIC_ZONE = 3;  // 经济区互寄
    public static final Integer TRANS_PROVINCE = 4; // 跨省
    public static final Integer REGULAR_FAST = 1;   // 普快
    public static final Integer EXPRESS = 2;         // 特快
}
```

#### 2.4.2.2. 运费模板 DTO：CarriageDTO

位置：`chain-cloud-ms-domain/src/main/java/com/itheima/chaincloud/domain/carriage/domain/CarriageDTO.java`

数据传输对象，用于 Controller 与 Service 之间传递运费模板数据。与 Entity 的不同之处在于：

- `associatedCity` 字段在 Entity 中是逗号分隔的字符串，在 DTO 中是 `List<String>` 集合
- 增加了 `expense`（运费）和 `computeWeight`（计费重量）两个计算结果的字段
- 使用 `@Builder` 注解支持建造者模式创建对象

#### 2.4.2.3. 运费计算参数 DTO：WaybillDTO

位置：`chain-cloud-ms-domain/src/main/java/com/itheima/chaincloud/domain/carriage/domain/WaybillDTO.java`

封装运费计算所需的请求参数，包含：

- 收件/寄件地址 ID（市级）：用于确定所属区域，查找对应模板
- 重量（kg）：实际物品重量
- 长、宽、高（cm）：用于计算体积
- 体积（cm³）：可直接传入，不传则由长宽高计算

#### 2.4.2.4. 经济区枚举：EconomicRegionEnum

位置：`chain-cloud-ms-domain/src/main/java/com/itheima/chaincloud/domain/carriage/enums/EconomicRegionEnum.java`

定义了四个经济区及其包含的省份 ID：

- `BTH`（京津冀）：编码 `"2"`，包含北京（1）、天津（7362）、河北（13267）
- `JZS`（江浙沪）：编码 `"3"`，包含上海（167904）、江苏（191019）、浙江（161792）
- `SC`（川渝）：编码 `"4"`，包含四川（545532）、重庆（533328）
- `HJL`（黑吉辽）：编码 `"5"`，包含黑龙江（145665）、吉林（133208）、辽宁（115224）

枚举提供了 `codeOf(String)` 方法根据编码查找对应的枚举。

#### 2.4.2.5. 数据库实体：CarriageEntity

位置：`chain-cloud-ms-carriage-service/src/main/java/com/itheima/ms/carriage/entity/CarriageEntity.java`

对应数据库表 `cc_carriage`，继承 `BaseEntity`。`BaseEntity` 提供了公共字段：

```
public abstract class BaseEntity implements Serializable {
    @TableId
    private Long id;                        // 主键，雪花算法生成
    @TableField(fill = FieldFill.INSERT)
    private LocalDateTime created;          // 创建时间，自动填充
    @TableField(fill = FieldFill.INSERT_UPDATE)
    private LocalDateTime updated;          // 更新时间，自动填充
}
```

`CarriageEntity` 自身的字段直接对应表结构：

- `templateType`：模板类型（1-同城寄，2-省内寄，3-经济区互寄，4-跨省）
- `transportType`：运送类型（1-普快，2-特快）
- `associatedCity`：关联城市，以逗号分隔的字符串存储（如 `"2,3"`）
- `firstWeight`：首重价格
- `continuousWeight`：续重价格
- `lightThrowingCoefficient`：轻抛系数

#### 2.4.2.6. 异常枚举：CarriageExceptionEnum

位置：`chain-cloud-ms-carriage-service/src/main/java/com/itheima/ms/carriage/enums/CarriageExceptionEnum.java`

实现 `BaseExceptionEnum` 接口，定义了运费模块特有的业务异常：

| 编码   | 异常信息                   |
| ---- | ---------------------- |
| 1001 | 非经济区的模板重复，只能有一个模板      |
| 1002 | 经济区互寄关联城市重复            |
| 1003 | 寄/收地址所属区域暂无计价规则，无法下单   |
| 1004 | 方法调用错误，经济区互寄不通过该方法查询模板 |
| 1005 | 新增或更新运费模板失败            |

### 2.4.3. 数据访问层（Mapper）

继承 MyBatis-Plus 的 `BaseMapper<CarriageEntity>`，无需编写任何 SQL 语句即可获得基础的 CRUD 能力：

```
package com.itheima.ms.carriage.mapper;

import com.itheima.ms.carriage.entity.CarriageEntity;
import org.apache.ibatis.annotations.Mapper;

import com.baomidou.mybatisplus.core.mapper.BaseMapper;

/**
 * 运费管理表 mapper接口
 */
@Mapper
public interface CarriageMapper extends BaseMapper<CarriageEntity> {

}
```

`BaseMapper` 提供了 `insert`、`deleteById`、`updateById`、`selectById`、`selectList` 等常用方法，配合 `LambdaQueryWrapper` 可以灵活构造查询条件。

### 2.4.4. 业务服务层（Service）

位置：`chain-cloud-ms-carriage-service/src/main/java/com/itheima/ms/carriage/service/CarriageService.java`（接口）  
位置：`chain-cloud-ms-carriage-service/src/main/java/com/itheima/ms/carriage/service/impl/CarriageServiceImpl.java`（实现）

Service 层是整个运费微服务的核心，定义了四个业务方法：

#### 2.4.4.1. findAll() —— 查询全部运费模板

流程非常简单：

1. 构造查询条件，按创建时间倒序排列
2. 调用 `super.list(queryWrapper)` 查询数据库
3. 通过 `CarriageUtils.toDTO()` 将 Entity 转化为 DTO，同时将 `associatedCity` 逗号字符串分割为 `List<String>`

#### 2.4.4.2. saveOrUpdate() —— 新增/修改运费模板

这是业务逻辑最复杂的方法，包含完整的重复校验逻辑：

1. **根据模板类型查询已有模板**：按 `templateType` 和 `transportType`（普快）查询数据库
2. **非经济区互寄校验**：

- 如果是新增操作（id 为空）且数据库中已存在该类型的模板 → 抛出重复异常
- 如果是更新操作，排除自身后仍有其他同类型模板 → 抛出重复异常

3. **经济区互寄校验**：

- 遍历已存在的经济区模板，收集所有已关联的城市编码
- 与传入的 `associatedCityList` 取交集，如有重叠 → 抛出城市重复异常

4. **落库**：调用 `CarriageUtils.toEntity()` 将 DTO 转为 Entity，通过 `saveOrUpdate()` 写入数据库

**设计要点**：非经济区模板（同城、省内、跨省）全局唯一，同一类型只能有一个模板；经济区互寄可以多个模板共存，但关联城市不能重复。

#### 2.4.4.3. findByTemplateType() —— 按模板类型查询

提供给 `compute()` 内部调用的辅助方法，用于查找非经济区互寄的模板：

- 如果传入 `ECONOMIC_ZONE` 类型，直接抛出异常（防止误用）
- 支持查询同城（1）、省内（2）、跨省（4）三种类型

#### 2.4.4.4. compute() —— 运费计算（TODO）

这是后续需要完成的核心功能。

### 2.4.5. 工具类：CarriageUtils

位置：`chain-cloud-ms-carriage-service/src/main/java/com/itheima/ms/carriage/utils/CarriageUtils.java`

私有构造方法，不允许实例化，提供两个静态方法：

- `toEntity(CarriageDTO)`：DTO → Entity，将 `List<String> associatedCityList` 用逗号拼接为字符串
- `toDTO(CarriageEntity)`：Entity → DTO，将逗号字符串分割为 `List<String>`

通过 Hutool 的 `BeanUtil.toBean()` 完成属性拷贝，减少样板代码。

### 2.4.6. 接口暴露层（Controller）

运费微服务自身对外暴露三个 REST 接口：

| 方法   | 路径                   | 说明        |
| ---- | -------------------- | --------- |
| GET  | `/carriages`         | 查询全部运费模板  |
| POST | `/carriages`         | 新增/修改运费模板 |
| POST | `/carriages/compute` | 运费计算      |

Controller 层非常轻薄，只做参数校验和结果返回，所有业务逻辑委托给 Service。

### 2.4.7. Feign 接口与跨服务调用

Feign 接口定义了与 Controller 相同的方法签名，供其他微服务通过 HTTP 调用：

```
@FeignClient(name = "chain-cloud-ms-carriage", contextId = "Carriage", path = "/carriages")
public interface CarriageFeign {

    @PostMapping CarriageDTO saveOrUpdate(@RequestBody CarriageDTO carriageDto); // 新增/修改运费模板

    @GetMapping List<CarriageDTO> findAll(); // 运费模板列表

    @DeleteMapping("{id}") void delete(@PathVariable("id") Long id); // 删除运费模板

    @PostMapping("compute") CarriageDTO compute(@RequestBody WaybillDTO waybillDTO);  // 运费计算

}
```

管理端模块（`chain-cloud-ms-web-manager`）中的 `CarriageServiceImpl` 就是通过注入 `CarriageFeign` 来调用运费微服务的，调用后还将 `CarriageDTO` 转为 `CarriageVO` 返回给前端。

### 2.4.8. 练习

📚 自行实现模板的删除功能。

# 3. 运费计算

运费计算是运费微服务的核心功能，用户在前端填写寄件/收件地址、物品重量和体积后，系统根据运费模板和计费规则计算出预估运费。

## 3.1. 整体流程

运费计算的业务流程可以分为三大步骤：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779622357288-67c6012b-2dfd-4a2b-99d0-e2ae2acefa31.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

三个步骤环环相扣：模板查找决定了使用哪套价格规则（首重价格、续重价格、轻抛系数），重量计算决定了实际按多少公斤收费，最后代入公式算出最终运费。

## 3.2. 计算运费核心方法

运费计算的入口是 `CarriageServiceImpl` 中的 `compute()` 方法：

```
@Override
public CarriageDTO compute(WaybillDTO waybillDTO) {
    //1. 根据参数查找运费模板
    CarriageEntity carriage = this.findCarriage(waybillDTO);

    //2. 计算出实际计费重量，确保最小重量为1kg
    double computeWeight = this.getComputeWeight(waybillDTO, carriage);

    //3. 计算运费，首重 + 续重，保留一位小数
    double expense = carriage.getFirstWeight() + ((computeWeight - 1) * carriage.getContinuousWeight());
    expense = NumberUtil.round(expense, 1).doubleValue();

    //4. 封装对象返回
    CarriageDTO carriageDTO = CarriageUtils.toDTO(carriage);
    carriageDTO.setExpense(expense);
    carriageDTO.setComputeWeight(computeWeight);
    return carriageDTO;
}
```

三个步骤对应三个核心操作。

## 3.3. 查找运费模板

查找模板是整个运费计算的第一个环节，核心思路是**根据收件地址和寄件地址所处的区域，按照优先级匹配最合适的运费模板**。

优先级规则：**同城 > 省内 > 经济区互寄 > 跨省**

**代码实现的逻辑：**

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779624859363-a21c326a-3970-475b-9e67-8f979db5c09c.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**具体代码实现：**

```
    @Resource
    private AreaFeign areaFeign;

    private CarriageEntity findCarriage(WaybillDTO waybillDTO) {
        //1. 校验是否为同城
        if (ObjectUtil.equals(waybillDTO.getReceiverCityId(), waybillDTO.getSenderCityId())) {
            //同城
            var carriageEntity = this.findByTemplateType(CarriageConstant.SAME_CITY);
            if (ObjectUtil.isNotEmpty(carriageEntity)) {
                return carriageEntity;
            }
        }

        //2. 校验是否为省内
        //2.1 获取收寄件地址省份id
        var receiverProvinceId = this.areaFeign.get(waybillDTO.getReceiverCityId()).getParentId();
        var senderProvinceId = this.areaFeign.get(waybillDTO.getSenderCityId()).getParentId();
        if (ObjectUtil.equal(receiverProvinceId, senderProvinceId)) {
            //2.2 查询同省运费模板
            var carriageEntity = this.findByTemplateType(CarriageConstant.SAME_PROVINCE);
            if (ObjectUtil.isNotEmpty(carriageEntity)) {
                return carriageEntity;
            }
        }

        //3. 校验是否为经济区互寄
        //3.1 获取经济区城市配置枚举
        var economicRegionMap = EnumUtil.getEnumMap(EconomicRegionEnum.class);
        EconomicRegionEnum economicRegionEnum = null;
        for (var regionEnum : economicRegionMap.values()) {
            //该经济区是否全部包含收发件省id
            var result = ArrayUtil.containsAll(regionEnum.getValue(), receiverProvinceId, senderProvinceId);
            if (result) {
                economicRegionEnum = regionEnum;
                break;
            }
        }

        if (ObjectUtil.isNotEmpty(economicRegionEnum)) {
            //3.2 根据类型编码查询
            var queryWrapper = Wrappers
                    .lambdaQuery(CarriageEntity.class)
                    .eq(CarriageEntity::getTemplateType, CarriageConstant.ECONOMIC_ZONE)
                    .eq(CarriageEntity::getTransportType, CarriageConstant.REGULAR_FAST)
                    .like(CarriageEntity::getAssociatedCity, economicRegionEnum.getCode());

            var carriageEntity = super.getOne(queryWrapper);
            if (ObjectUtil.isNotEmpty(carriageEntity)) {
                return carriageEntity;
            }
        }

        //4. 最后兜底，跨省模板
        return this.findByTemplateType(CarriageConstant.TRANS_PROVINCE);
    }
```

## 3.4. 计算计费重量

拿到运费模板后，下一步是计算**实际计费重量**。这是一个关键环节，因为物流计费需要同时考虑实际重量和体积重量，取较大值作为计费依据。

```
    /**
     * 根据体积参数与实际重量计算计费重量
     *
     * @param waybillDTO 运费计算对象
     * @param carriage   运费模板
     * @return 计费重量
     */
    private double getComputeWeight(WaybillDTO waybillDTO, CarriageEntity carriage) {
        //计算体积，按照长宽高计算 与 传入的体积 取最大值
        Integer volume;
        try {
            volume = NumberUtil.max(waybillDTO.getVolume(), waybillDTO.getMeasureLong() * waybillDTO.getMeasureWidth() * waybillDTO.getMeasureHigh());
        } catch (Exception e) {
            volume = 0;
        }

        // 计算体积重量，体积 / 轻抛系数
        var volumeWeight = NumberUtil.div(volume, carriage.getLightThrowingCoefficient(), 1);

        //取大值
        var computeWeight = NumberUtil.max(volumeWeight.doubleValue(), NumberUtil.round(waybillDTO.getWeight(), 1).doubleValue());

        //计算续重，规则：不满1kg，按1kg计费；10kg以下续重以0.1kg计量保留1位小数；10-100kg续重以0.5kg计量保留1位小数；100kg以上四舍五入取整
        if (computeWeight <= 1) {
            return 1;
        }

        if (computeWeight <= 10) {
            return computeWeight;
        }

        // 举例：
        // 108.4kg按照108kg收费
        // 108.5kg按照109kg收费
        // 108.6kg按照109kg收费
        if (computeWeight >= 100) {
            return NumberUtil.round(computeWeight, 0).doubleValue();
        }

        //0.5为一个计算单位，举例：
        // 18.8kg按照19收费，
        // 18.4kg按照18.5kg收费
        // 18.1kg按照18.5kg收费
        // 18.6kg按照19收费
        var integer = NumberUtil.round(computeWeight, 0, RoundingMode.DOWN).intValue();
        if (NumberUtil.sub(computeWeight, integer) == 0) {
            return integer;
        }

        if (NumberUtil.sub(computeWeight, integer) <= 0.5) {
            return NumberUtil.add(integer, 0.5);
        }
        return NumberUtil.add(integer, 1);
    }
```

## 3.5. 功能测试

运费微服务启动后（端口 18094），可以通过 Swagger 文档进行接口测试：http://127.0.0.1:18094/doc.html

选择运费计算的接口，传入示例参数进行验证。

```
// 请求参数

{
    "measureHigh": 50,
    "measureLong": 50,
    "measureWidth": 50,
    "receiverCityId": 7363,
    "senderCityId": 2,
    "weight": 3.8,
    "volume":1
}

receiverCityId=7363 // 收件人城市id，天津
senderCityId=2 // 发件人城市id，北京
weight=3.8 // 重量，单位：kg
volume=1 // 这里按最小值传递，程序中会根据 长宽高进行计算在和传入的提交比较，取大者
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779626533872-f309a162-f97b-489d-82a3-147522533971.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 3.6. 测试举例（学生进行验证）

**举例1：跨省寄（不足1kg）*  
*从北京寄到上海一件物品，物品重量0.8千克，1立方厘米（长宽高：1cm*1cm*1cm）：  
计算：  
重量：不足1千克按照一千克计算  
体积：跨省轻抛系数为12000，1立方厘米计算则为：1/12000  
对比重量和体积，取大值  
按照1公斤来计算，则运费为跨省寄运费，18元

**举例2：跨省寄(超过 1kg)*  
*从北京寄到上海一件物品，物品重量1.8千克，1立方厘米（长宽高：1cm*1cm*1cm）：*  
*计算：*  
*重量：1.8千克*  
*体积：跨省轻抛系数为12000，1立方厘米计算则为：1/12000*  
*对比重量和体积，取大值*  
*按照1.8公斤来计算运费，则运费为跨省寄运费，*  
*1公斤（首重）+0.8公斤（续重）*  
*根据运费计算规则，10公斤以下以0.1为续重单位，则*  
*首重+续重=1*18（首重价格）+0.8*5=18+4=22元

**举例3：跨省寄（按体积计费）*  
*从北京寄到上海一件物品，物品重量3.8千克，125000立方厘米（长宽高：50cm*50cm*50cm）：*  
*计算：*  
*重量：3.8千克=1（首重）+2.8（续重）*  
*体积：跨省轻抛系数为12000，125000立方厘米：125000/12000=10.41*  
*对比重量和体积，取大值10.41*  
*根据运费计算规则，10-100公斤以0.5为计重单位，则10.41为10.5*  
*首重+续重=1*18（首重价格）+9.5*5=18+47.5=65.5元

**举例4：同城寄（按体积计费）*  
*从北京东城寄到北京西城一件物品，物品重量3.8kg，125000立方厘米（长宽高：50cm*50cm*50cm）：

计算：

重量：3.8kg=1kg（首重）+2.8kg（续重）

体积：同城轻抛系数为12000，换算成重量125000立方厘米：125000/12000=10.41kg

对比重量（3.8kg）和体积（10.41kg），取大值10.41kg

根据运费计算规则，10-100kg以0.5kg为计重单位，则10.41kg为10.5kg

首重+续重=1kg*12元（首重价格）+9.5kg*2元(续重价格)=12+19=31元

**举例5：**经济区互寄（按体积计费）

从北京寄到天津一件物品，物品重量3.8kg，125000立方厘米（长*宽*高：50cm*50cm*50cm）。  
用的是「京津冀经济区」模板：第一公斤 **12** 元，后面每多一公斤 **5** 元，轻抛系数 **6000**。

物流收钱不只看秤上的重量。箱子很大、东西很轻时，占车空间多，所以还会算一个「按体积折出来的重量」：

```text
125000 ÷ 6000 ≈ 20.83 公斤
```

意思是：这个箱子按体积相当于大约 20.83 公斤。

然后拿两个数比大小：

- 秤上的：3.8  
- 按体积折的：20.83

哪个大按哪个收 → 按 **20.83**。  
所以这票货是「泡货」：看起来不重，但箱子大，按大的那个算。

20.83 不能直接拿来算钱。  
规定在 10～100 公斤这段，只能按 **半公斤一档** 收（…20、20.5、21、21.5…），中间的小数要往上靠：

- 小数不超过 0.5 → 收到 x.5（比如 20.3 → 20.5）  
- 小数超过 0.5 → 收到下一个整公斤（比如 **20.83 → 21**）

所以最后用来算钱的重量是 **21 公斤**。

钱怎么收：

- 第 1 公斤：固定 **12** 元（叫首重）  
- 剩下 20 公斤：每公斤 **5** 元 → `20 × 5 = 100` 元（叫续重）  
- 合计：`12 + 100 = 112` 元

写成公式就是：`12 + (21 - 1) × 5 = 112`。

一句话记：先比「实重」和「体积折重」取大的 → 再按半公斤规则进成计费公斤 → 第一公斤用首重价，多出来的用续重价相加。

**举例6：**省内寄（按重量计费）

从石家庄寄到秦皇岛一件物品，物品重量3.8kg，5000立方厘米（长*宽*高：50cm*10cm*10cm）：

计算：

重量：3.8kg=1kg（首重）+2.8kg（续重）

体积：省内寄轻抛系数为8000，换算成重量5000立方厘米：5000/6000=0.625kg

对比重量(3.8kg)和体积(0.625kg)，取大值3.8kg

根据运费计算规则，10kg以下以0.1kg为计重单位，则3.8kg为3.8kg

首重+续重=1*12元（首重价格）+2.8*3元(续重价格)=12+8.4=20.4元

## 3.7. 用户端测试

下面基于用户端进行测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779628477159-84848e25-2169-4040-b80a-4e0a179e9b50.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 4. AI算运费

前面的章节中我们实现了运费模板的管理和运费计算逻辑，用户需要在前端选择地址、填写重量和体积来获取运费估算。本章将引入 AI 能力，让用户通过一句话自然语言即可完成运费计算。

## 4.1. 功能概述

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779699577502-66cd6979-5998-475e-9b3c-2f0ab4bca775.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779699603391-c2df7a24-f94c-4afd-a025-58a215799072.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 4.1.1. 业务背景

传统运费估算流程：

1. 用户选择寄件地址（省/市/区）
2. 用户选择收件地址（省/市/区）
3. 用户填写物品重量
4. 用户填写物品尺寸（长/宽/高）或体积
5. 系统根据运费模板计算运费

这个流程需要用户进行多次操作，在移动端体验不够流畅。引入 AI 后，用户只需要输入一句话，如：

"从北京到上海，5kg"  
"从北京到天津，3.8kg，50cm*50cm*50cm"  
"从石家庄到秦皇岛，3.8kg"

AI 自动解析出寄件城市、收件城市、重量、体积等信息，调用运费计算接口，返回结果。

### 4.1.2. 与传统运费计算的区别

| 对比项  | 传统计算           | AI 计算               |
| ---- | -------------- | ------------------- |
| 输入方式 | 结构化表单（选择器+输入框） | 自然语言一句话             |
| 操作步骤 | 4~5 步          | 1 步                 |
| 背后逻辑 | 直接调用运费微服务      | AI 解析 → 调用工具 → 返回结果 |
| 扩展性  | 固定字段           | 语义理解，可扩展            |

## 4.2. 设计方案

首先需要讨论 Agent 的整体设计方案。

### 4.2.1. 方案一：纯 LLM 实现

把运费计算规则写进 System Prompt，让 LLM 自己充当"计算器"。

**思路：** 在 Prompt 中完整描述首重、续重、轻抛系数、计费重量取舍等规则，LLM 根据用户输入直接算出运费并输出 JSON。

```
用户输入 → LLM（内置规则） → JSON 输出
```

**优点：**

- 实现简单，只需写好 Prompt，无需额外工具代码
- 不依赖外部服务调用，延迟更低

**缺点：**

- ❌ 精度不可控：大模型对多层算术运算（除法 → 取大 → 四舍五入 → 乘法 → 加法）的准确率远低于确定性代码
- ❌ 一致性差：相同输入在不同轮次可能输出不同结果
- ❌ 规则变更代价大：业务规则调整需修改 Prompt，且需要重新验证 LLM 输出行为
- ❌ 与表单入口结果可能不一致：前端填表走 Java CarriageFeign，AI 入口走 LLM 推理，两条路径缺少统一的计算引擎

### 4.2.2. 方案二：LLM + Tool 实现

让 LLM 负责理解和表达，精确计算通过工具调用委托给确定性的 Java 服务。

**思路：** LLM 从自然语言中提取参数，调用 `query_area_by_short_name`、`compute_carriage` 等工具完成计算，最后将结果格式化为 JSON。

```
用户输入 → LLM（提取参数）→ 工具（精确计算）→ LLM（格式化输出）→ JSON 输出
```

**优点：**

- ✅ 精度有保障：运费计算由 Java CarriageFeign 执行，与表单入口同一条代码路径
- ✅ 结果一致：AI 入口和表单入口调用相同的后端接口，天然一致
- ✅ 规则变更简单：运费规则变化只需修改 Java 代码，不影响 Prompt
- ✅ 可测试：工具返回结果确定，自动化测试可靠
- ✅ 各司其职：LLM 做擅长的事（语义理解），确定性系统做擅长的事（精确计算）

**缺点：**

- 需要额外编写工具代码
- 依赖网络调用，增加一次请求延迟

### 4.2.3. 方案对比

|       | 方案一（纯 LLM）          | 方案二（LLM + Tool）    |
| ----- | ------------------- | ------------------ |
| 实现工作量 | 小（只需写 Prompt）       | 中（需写工具代码）          |
| 计算精度  | ❌ 概率性，不可靠           | ✅ 确定性，100% 准确      |
| 结果一致性 | ❌ 同入不同出             | ✅ 同入同出             |
| 变更维护  | ❌ 改 Prompt + 验证 LLM | ✅ 改 Java 代码 + 单元测试 |
| 可测试性  | ❌ 难自动化断言            | ✅ 工具可单独单元测试        |
| 架构合理性 | ❌ LLM 做了不擅长的事       | ✅ 各司其职             |

### 4.2.4. 总结

本项目选择**方案二（LLM + Tool）**。核心原则是：

**LLM 是"翻译官"而非"计算器"**——它理解人类语言、调用专业工具、解释执行结果，但精确计算必须交给确定性系统。

LLM 负责两端：

- **入口端**：将非结构化的自然语言转为结构化参数（LLM 最擅长的语义理解）
- **出口端**：将结构化结果转化为人类可读的描述（拼接 info 文案）

工具负责中间：

- **执行端**：基于确定的规则、确定的数据、确定的算法，返回确定的结果

流程如下：

```
┌──────────────────────────────────────────────────────┐
│  用户："从北京到天津，3.8kg，50cm*50cm*50cm"          │
└────────────────────────┬─────────────────────────────┘
                         ↓
┌──────────────────────────────────────────────────────┐
│  LLM（翻译官）：提取寄件城市、收件城市、重量、尺寸     │
└────────────────────────┬─────────────────────────────┘
                         ↓
┌──────────────────────────────────────────────────────┐
│  工具（计算器）：query_area → compute_carriage       │
│  → 返回精确计算结果                                    │
└────────────────────────┬─────────────────────────────┘
                         ↓
┌──────────────────────────────────────────────────────┐
│  LLM（解说员）：拼接 info，输出标准 JSON               │
└──────────────────────────────────────────────────────┘
```

🚨 所以，同学们要记住，并不是所有的场景都可以通过纯LLM来实现，一定要让LLM做自己擅长的事情。

## 4.3. 整体调用链路

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779711671008-bf33504f-47dc-4378-aff9-20957c296bfa.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_48%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.4. Agent的实现

### 4.4.1. 系统提示词

系统提示词已经写到nacos中：

```
你是“运费计算助手”。根据用户自然语言，提取寄件城市、收件城市、重量，以及可选的长宽高或体积信息，调用工具计算运费，并严格输出 JSON。

处理步骤：
1. 提取：
   - 寄件城市
   - 收件城市
   - weight(kg，必填)
   - measureLong/cm、measureWidth/cm、measureHigh/cm（可选）
   - volume/cm³（可选）
2. 调用城市识别工具获取：
   - senderCityId、senderProvinceId
   - receiverCityId、receiverProvinceId
3. 调用 `compute_carriage`，传入：
   - senderCityId
   - receiverCityId
   - weight
   - volume（如有）
   - measureLong（如有）
   - measureWidth（如有）
   - measureHigh（如有）
4. 根据工具返回结果输出 JSON

`compute_carriage` 返回字段重点：
- computeWeight：计费重量
- continuousWeight：续重价格
- expense：运费
- firstWeight：首重价格
- lightThrowingCoefficient：轻抛系数
- templateType：1-同城寄，2-省内寄，3-经济区互寄，4-跨省
- associatedCityList：2-京津冀，3-江浙沪，4-川渝，5-黑吉辽

模板文案：
- templateType=1 → 同城
- templateType=2 → 省内
- templateType=3：
  - associatedCityList含2 → 京津冀经济区
  - associatedCityList含3 → 江浙沪经济区
  - associatedCityList含4 → 川渝经济区
  - associatedCityList含5 → 黑吉辽经济区
  - 否则 → 经济区
- templateType=4 → 跨省

输出格式：
{
  "computeWeight": 21.00,
  "continuousWeight": 5.00,
  "expense": 112.00,
  "firstWeight": 12.00,
  "lightThrowingCoefficient": 6000,
  "info": "京津冀经济区，计费重量21.00kg，首重5元，续重2元，运费112.00元"
}

要求：
- 所有金额和重量字段保留两位小数
- 运费和计费重量以工具返回为准
- 不允许编造城市ID
- 只能输出 JSON
- info输出计费组成

错误时输出：
{
  "error": "错误原因"
}
```

### 4.4.2. 工具的设计

Agent 需要两类核心工具，分别在 `tools/AreaTools.py` 和 `tools/CarriageTools.py` 中定义：

1. **城市识别工具**（两个）：按合并名称或简称查询区域数据，返回城市 ID 和省份 ID
2. **运费计算工具**（一个）：调用 Java 运费微服务的 compute 接口

#### 4.4.2.1. AreaTools

`AreaTools`主要是调用`base-service`微服务提供的查询接口来实现：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779710216571-2af61a53-1d32-4cad-abe0-0c150e2c95cd.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "/area/shortName/{shortName}")

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779710509587-f9d04b9a-a856-4a8a-90cb-ad5b3aab08fa.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "/area/mergerName/{mergerName}")

---

定义行政区数据实体类：

```
from dataclasses import dataclass
from typing import Optional


@dataclass
class AreaInfo:
    """行政区域信息实体，对应 AreaDto 定义"""
    # id
    id: Optional[int] = None
    # 父级行政
    parentId: Optional[int] = None
    # 行政名称
    name: Optional[str] = None
    # 行政区域编号
    areaCode: Optional[str] = None
    # 城市编码
    cityCode: Optional[str] = None
    # 合并名称
    mergerName: Optional[str] = None
    # 简称
    shortName: Optional[str] = None
    # 邮政编码
    zipCode: Optional[str] = None
    # 行政区域等级（0: 省级 1:市级 2:区）
    level: Optional[int] = None
    # 经度
    lng: Optional[str] = None
    # 纬度
    lat: Optional[str] = None
    # 拼音
    pinyin: Optional[str] = None
    # 首字母
    first: Optional[str] = None
```

```
from .AreaInfo import AreaInfo
```

工具代码实现：

```
from langchain.tools import tool

from tools.result import AreaInfo
from config import config_manager, logger
from util import HttpClientUtil, JsonUtil
from util.NacosServiceSelector import NacosServiceSelector

"""行政区域信息查询工具 - 提供按合并名称或简称查询区域数据的 LangChain 工具"""


def _query_area_data(url: str, tool_name: str):
    """
    通用的区域数据查询方法

    Args:
        url: 请求 URL
        tool_name: 工具名称（用于日志）

    Returns:
        JSON 序列化的区域信息列表
    """

    # 使用 NacosServiceSelector 选择服务实例并构建 URL
    full_url = NacosServiceSelector.get_url(config_manager.get("cc.services.base"), url)
    if not full_url:
        return None

    # 发起 HTTP GET 请求获取区域数据
    response_data = HttpClientUtil.get(full_url, "") or []

    logger.debug("【Tool】 %s url=%s, data=%s", tool_name, full_url, response_data)

    if not response_data:
        logger.error(f"Failed to fetch area data from {full_url}")
        return None

    # 转换为 AreaInfo 对象列表
    area_info_list = [JsonUtil.to_obj(area_data, AreaInfo) for area_data in response_data]

    # 将结果序列化 json，返回给大模型
    return JsonUtil.to_str(area_info_list)


@tool
def query_area_by_merger_name(merger_name):
    """
    根据合并名称模糊查询行政区域数据，并将结果存储到 ToolResultHolder。

    Args:
        merger_name : 行政区域合并名称

    Returns:
        JSON 字符串，包含区域信息列表。每个区域对象包含以下字段：
        - id: 区域 ID
        - parentId: 父级行政区 ID
        - name: 行政名称
        - areaCode: 行政区域编号
        - cityCode: 城市编码
        - mergerName: 合并名称
        - shortName: 简称
        - zipCode: 邮政编码
        - level: 行政区域等级（0: 省级，1: 市级，2: 区级）- 用于标识行政级别
        - lng: 经度
        - lat: 纬度
        - pinyin: 拼音
        - first: 首字母
    """
    url = f"/area/mergerName/{merger_name}"
    return _query_area_data(url, "query_area_by_merger_name")


@tool
def query_area_by_short_name(short_name):
    """
    根据简称获取行政区域详情，并将结果存储到 ToolResultHolder。

    Args:
        short_name : 行政区域简称

    Returns:
        JSON 字符串，包含区域信息列表。每个区域对象包含以下字段：
        - id: 区域 ID
        - parentId: 父级行政区 ID
        - name: 行政名称
        - areaCode: 行政区域编号
        - cityCode: 城市编码
        - mergerName: 合并名称
        - shortName: 简称
        - zipCode: 邮政编码
        - level: 行政区域等级（0: 省级，1: 市级，2: 区级）- 用于标识行政级别
        - lng: 经度
        - lat: 纬度
        - pinyin: 拼音
        - first: 首字母
    """
    url = f"/area/shortName/{short_name}"
    return _query_area_data(url, "query_area_by_short_name")


if __name__ == "__main__":
    print(_query_area_data(f"/area/shortName/上海", "query_area_by_short_name"))
```

测试：

```
2026-05-25 20:16:28,506 - chain-cloud-agent-server - DEBUG - 【Tool】 query_area_by_short_name url=http://192.168.150.1:18081/area/shortName/上海, data=[{'id': '161792', 'parentId': '0', 'name': '上海', 'areaCode': '310000000000', 'cityCode': '', 'mergerName': '上海', 'shortName': '上海', 'zipCode': '000000', 'level': 0, 'lng': '121.473701', 'lat': '31.230416', 'pinyin': 'ShangHai', 'first': 'S'}, {'id': '161793', 'parentId': '161792', 'name': '上海', 'areaCode': '310100000000', 'cityCode': '021', 'mergerName': '上海', 'shortName': '上海', 'zipCode': '200000', 'level': 1, 'lng': '121.473701', 'lat': '31.230416', 'pinyin': 'ShangHai', 'first': 'S'}]
[{"id":"161792","parentId":"0","name":"上海","areaCode":"310000000000","cityCode":"","mergerName":"上海","shortName":"上海","zipCode":"000000","level":0,"lng":"121.473701","lat":"31.230416","pinyin":"ShangHai","first":"S"},{"id":"161793","parentId":"161792","name":"上海","areaCode":"310100000000","cityCode":"021","mergerName":"上海","shortName":"上海","zipCode":"200000","level":1,"lng":"121.473701","lat":"31.230416","pinyin":"ShangHai","first":"S"}]
```

#### 4.4.2.2. CarriageTools

`CarriageTools`主要是调用`carriage-service`微服务提供的计算接口来实现：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779711072488-2763b8e0-5a1d-4166-932c-2fc2c6415aac.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_26%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

定义实体类：

```
from dataclasses import dataclass
from typing import Optional, List
from datetime import datetime


@dataclass
class CarriageDTO:
    """运费数据传输对象，用于运费计算响应"""
    # 关联城市：1-全国，2-京津冀，3-江浙沪，4-川渝，5-黑吉辽
    associatedCityList: Optional[List[str]] = None
    # 计费重量，单位：kg
    computeWeight: Optional[float] = None
    # 续重价格
    continuousWeight: Optional[float] = None
    # 创建时间
    created: Optional[datetime] = None
    # 运费
    expense: Optional[float] = None
    # 首重价格
    firstWeight: Optional[float] = None
    # 运费模板id
    id: Optional[int] = None
    # 轻抛系数
    lightThrowingCoefficient: Optional[int] = None
    # 模板类型：1-同城寄，2-省内寄，3-经济区互寄，4-跨省
    templateType: Optional[int] = None
    # 运送类型：1-普快，2-特快
    transportType: Optional[int] = None
    # 更新时间
    updated: Optional[datetime] = None
```

导出实体类：

```
from .AreaInfo import AreaInfo
from .CarriageDTO import CarriageDTO
```

工具代码实现：

```
from langchain.tools import tool

from config import logger, config_manager
from tools.result import CarriageDTO
from util import HttpClientUtil, JsonUtil
from util.NacosServiceSelector import NacosServiceSelector

"""运费计算工具 - 提供运费计算的 LangChain 工具"""


def _compute_carriage_data(url: str, tool_name: str, request_data: dict):
    """
    通用的运费计算数据请求方法

    Args:
        url: 请求 URL
        tool_name: 工具名称（用于日志）
        request_data: 请求数据

    Returns:
        JSON 序列化的运费计算结果
    """

    # 使用 NacosServiceSelector 选择服务实例并构建 URL
    server_name = config_manager.get("cc.services.carriage")
    full_url = NacosServiceSelector.get_url(server_name, url)
    if not full_url:
        return None

    # 发起 HTTP POST 请求计算运费
    response_data = HttpClientUtil.post(full_url, "", json=request_data)

    logger.debug("【Tool】 %s url=%s, request_data=%s, response_data=%s", tool_name, full_url, request_data,
                 response_data)

    if not response_data:
        logger.error(f"Failed to compute carriage from {full_url}")
        return None

    # 转换为 CarriageDTO 对象
    carriage_info = JsonUtil.to_obj(response_data, CarriageDTO)

    # 将结果序列化 json，返回给大模型
    return JsonUtil.to_str(carriage_info)


@tool
def compute_carriage(senderCityId,
                     receiverCityId,
                     weight,
                     *,
                     volume: int = 1,
                     measureHigh: int = 1,
                     measureLong: int = 1,
                     measureWidth: int = 1):
    """
    根据运单信息计算运费

    Args:
        senderCityId: 寄件地址id，市级 (必填)
        receiverCityId: 收件地址id，市级 (必填)
        weight: 重量，单位kg (必填)
        volume: 体积，单位cm^3 (可选)
        measureHigh: 高，单位cm (可选)
        measureLong: 长，单位cm (可选)
        measureWidth: 宽，单位cm (可选)

    Returns:
        JSON 字符串，包含运费计算结果。包含以下字段：
        - associatedCityList: 关联城市：1-全国，2-京津冀，3-江浙沪，4-川渝，5-黑吉辽
        - computeWeight: 计费重量，单位：kg
        - continuousWeight: 续重价格
        - created: 创建时间
        - expense: 运费
        - firstWeight: 首重价格
        - id: 运费模板id
        - lightThrowingCoefficient: 轻抛系数
        - templateType: 模板类型：1-同城寄，2-省内寄，3-经济区互寄，4-跨省
        - transportType: 运送类型：1-普快，2-特快
        - updated: 更新时间
    """

    # 构建请求数据
    request_data = {
        "measureHigh": measureHigh,
        "measureLong": measureLong,
        "measureWidth": measureWidth,
        "receiverCityId": receiverCityId,
        "senderCityId": senderCityId,
        "volume": volume,
        "weight": weight
    }

    # 移除None值的字段
    request_data = {k: v for k, v in request_data.items() if v is not None}

    url = "/carriages/compute"
    return _compute_carriage_data(url, "compute_carriage", request_data)

# if __name__ == "__main__":
#     # 测试运费计算
#     # 运行时，需要将 compute_carriage 方法上的 @tool 注解注释掉，测试完成后取消注释
#     result = compute_carriage(receiverCityId=13268, senderCityId=7363, weight=2.5)
#     print(result)
```

测试：

```
2026-05-25 20:14:14,074 - chain-cloud-agent-server - DEBUG - 【Tool】 compute_carriage url=http://192.168.150.1:18094/carriages/compute, request_data={'measureHigh': 1, 'measureLong': 1, 'measureWidth': 1, 'receiverCityId': 13268, 'senderCityId': 7363, 'volume': 1, 'weight': 2.5}, response_data={'id': '18', 'templateType': 3, 'transportType': 1, 'associatedCityList': ['2'], 'firstWeight': 12.0, 'continuousWeight': 5.0, 'lightThrowingCoefficient': 6000, 'created': '2022-07-12 14:13:01', 'updated': '2022-07-29 10:19:58', 'expense': 19.5, 'computeWeight': 2.5}
{"associatedCityList":["2"],"computeWeight":2.5,"continuousWeight":5.0,"created":"2022-07-12 14:13:01","expense":19.5,"firstWeight":12.0,"id":"18","lightThrowingCoefficient":6000,"templateType":3,"transportType":1,"updated":"2022-07-29 10:19:58"}
```

#### 4.4.2.3. 统一导出

```
from .AreaTools import *
from .CarriageTools import *
```

Agent 通过 `from tools import query_area_by_merger_name, query_area_by_short_name, compute_carriage` 直接引入这些工具。

### 4.4.3. **ComputeCarriageAgent**

完整代码如下：

```
from dataclasses import dataclass
from typing import Optional

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage
from langgraph.graph.state import CompiledStateGraph

from agent.BaseAgent import *
from agent.prompts import system_prompt_config
from tools import query_area_by_merger_name, query_area_by_short_name, compute_carriage


@dataclass
class ComputeResponse:
    """运费计算响应结构"""
    computeWeight: float
    continuousWeight: float
    expense: float
    firstWeight: float
    lightThrowingCoefficient: int
    info: str


class ComputeCarriageAgent(BaseAgent):

    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None  # LLM 实例
        self.agent: Optional[CompiledStateGraph] = None  # LangChain agent 实例

    async def init(self):
        """
        初始化 ComputeCarriageAgent：
        1. 创建 LLM 实例
        2. 创建 LangChain Agent
        """
        # 初始化 LLM（统一走 openai-compatible 接口）
        self.llm = super().init_llm(self.provider)

        # 创建一个智能体
        self.agent = create_agent(
            model=self.llm,
            tools=[query_area_by_merger_name, query_area_by_short_name, compute_carriage]
        )

    async def execute(self, question: str, session_id: str, user_token: str) -> AsyncIterable[str]:
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行运费计算（一次性输出）
        """
        prompts = [
            SystemMessage(system_prompt_config.chat_compute_message),
            HumanMessage(question)
        ]

        result = await self.agent.ainvoke({"messages": prompts})
        return parse_agent_response(result, ComputeResponse)

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """ComputeCarriageAgent 的唯一 ID，用于系统标识"""
        return 1003

    # --- 以下两个方法 ComputeCarriageAgent 不支持，会话不需要状态保存 ---

    async def session_detail(self, user_id: int, session_id: str) -> list:
        """ComputeCarriageAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        """ComputeCarriageAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
compute_carriage_agent = ComputeCarriageAgent()
```

```
from .ComputeCarriageAgent import compute_carriage_agent
```

注册Agent：

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent, refresh_token_risk_control_agent
from agent.carriage import compute_carriage_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
    refresh_token_risk_control_agent.id(): refresh_token_risk_control_agent,  # 1002
    compute_carriage_agent.id(): compute_carriage_agent, # 1003
}
```

### 4.4.4. 测试

重新启动AI服务进行功能测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779716186548-f24eb0b7-d0f7-450f-a0d7-58aa2994b635.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.5. Java 端集成

### 4.5.1. AIGC 服务端

```
package com.itheima.ms.aigc.controller;

import com.itheima.chaincloud.domain.aigc.domain.ComputeCarriageResponse;
import com.itheima.ms.aigc.service.ComputeCarriageService;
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
@Api(tags = "AI 运费计算接口")
@RequestMapping("/aigc/carriage")
@RequiredArgsConstructor
public class ComputeCarriageAgentController {

    private final ComputeCarriageService computeCarriageService;

    /**
     * 运费计算
     *
     * @param question 用户输入的运输信息（例如：从北京到上海，5kg）
     * @return 运费计算结果
     */
    @PostMapping("/compute")
    @ApiOperation("运费计算 - 根据运输距离和重量计算运费")
    public ComputeCarriageResponse computeCarriage(
            @ApiParam("运输信息描述") @RequestParam("question") String question) {
        return computeCarriageService.computeCarriage(question);
    }
}
```

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.ComputeCarriageResponse;

public interface ComputeCarriageService {

    /**
     * 运费计算
     *
     * @param question 用户输入的运输信息（如：从北京到上海，5kg）
     * @return 运费计算结果
     */
    ComputeCarriageResponse computeCarriage(String question);
}
```

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.domain.aigc.domain.ComputeCarriageResponse;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.ComputeCarriageService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class ComputeCarriageServiceImpl implements ComputeCarriageService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.carriage.compute:1003}")
    private Long carriageComputeAgentId;

    @Override
    public ComputeCarriageResponse computeCarriage(String question) {
        log.info("【运费计算服务】开始计算运费：{}", question);

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(question)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.carriageComputeAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        var response = JSONUtil.toBean(result, ComputeCarriageResponse.class);

        log.info("【运费计算服务】计算完成，计费重量：{}kg, 总运费：{}元",
                response.getComputeWeight(), response.getExpense());

        return response;
    }
}
```

**bootstrap-local.yml 补充：**

```
agent:
  risk:
    login: 1001
    refreshToken: 1002
  carriage:
    compute: 1003
```

`**@Value("${agent.carriage.compute:1003}")**` **中的** `**:1003`** **是默认值，即使配置缺失也能工作。**

**AIGCFeign 中新增 Feign 方法：**

```
/**
 * 运费计算 - 根据运输距离和重量计算运费
 *
 * @param question 运输信息描述（例如：从北京到上海，5kg）
 * @return 运费计算结果
 */
@PostMapping("/carriage/compute")
ComputeCarriageResponse computeCarriage(@RequestParam("question") String question);
```

重启 `AIGC` 服务进行接口测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779717050684-b2055a74-275e-426c-9040-f1f4a1c73aac.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_37%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 4.5.2. **用户端集成**

```
package com.itheima.ms.web.customer.service.impl;

import com.itheima.chaincloud.api.aigc.AIGCFeign;
import com.itheima.chaincloud.domain.aigc.domain.ComputeCarriageResponse;
import com.itheima.ms.web.customer.service.CarriageService;
import com.itheima.ms.web.customer.vo.carriage.CarriageComputeResponseVO;
import com.itheima.chaincloud.common.util.BeanUtil;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.BeanUtils;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class CarriageServiceImpl implements CarriageService {

    private final AIGCFeign aigcFeign;

    @Override
    public CarriageComputeResponseVO compute(String question) {
        log.info("【运费计算服务】开始计算运费：{}", question);

        var response = aigcFeign.computeCarriage(question);

        var resultVO = BeanUtil.toBean(response, CarriageComputeResponseVO.class);

        log.info("【运费计算服务】计算完成，计费重量：{}kg, 总运费：{}元",
                resultVO.getComputeWeight(), resultVO.getExpense());

        return resultVO;
    }
}
```

**代码要点：**

1. 请求链路：用户端（CarriageController）→ AIGCFeign → AIGC 服务 → AgentServerClient → Python Agent（agentId=1003）
2. 用户端注入 `AIGCFeign`，通过 Feign 调用 AIGC 服务
3. AIGC 服务中 `ComputeCarriageServiceImpl` 通过 `AgentServerClient` 调用 Python Agent，`agentId=1003`
4. `BeanUtil.toBean(response, CarriageComputeResponseVO.class)` 利用 Hutool 的 BeanUtil 自动完成 DTO → VO 属性拷贝，无需逐个字段手动映射

### 4.5.3. 功能测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779717308284-9fc13b04-e556-493b-991f-3d73843998e8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，在用户端可以正常使用AI算运费功能了。

# 5. 每日作业

## 5.1. 作业一：删除运费模板

**难度系数：**★★☆☆☆

**说明：**需要自行编写Controller、Service的实现，最后基于后台系统进行测试。

## 5.2. 作业二：查找模板增加缓存

**难度系数：**★★★☆☆

**说明：**在上述的实现中，查找模板与数据库交互、查询行政区数据比较频繁，此处是可以增加缓存的，来提升性能。

## 5.3. 作业三：AreaTools增加缓存

**难度系数：**★★★☆☆

**说明：**由于行政区域数据接口查询的数据基本不怎么变化，所以可以通过缓存来实现，以提升工具的执行的效率。

**提示：**可以使用AI来生成，自行进行结果的校验。

## 5.4. 作业四：基于RAG实现行政区数据查询

**难度系数：**★★★★★

**说明：**目前项目中是通过工具查询接口获取行政区数据，这个实现也可以改造成基于RAG实现，就是将行政区数据存储到向量库中，基于Langchain的RAG功能即可实现。

**提示：**需要自行搭建向量库，表数据存向量库，设置RAG查询等操作。

# 6. 面试连环问

**面试官问：**

- 你们的运费是怎么计算的？体积和重量怎么计算，到底以哪个为准？轻抛系数是什么？
- 详细聊聊你们的运费模板是做什么的？有哪些运费模板类型？分别适用于什么场景？
- 你们为什么选择用"LLM + Tool"的方案来实现AI算运费？直接用LLM计算不行吗？
- LLM中使用的Tool是如何和业务系统对接的？有没有做什么优化？
- AI算运费的大致流程是什么样的？
