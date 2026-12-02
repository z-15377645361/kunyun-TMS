# 课程安排

- 了解快递员取派件任务需求
- 阅读用户下单业务相关代码
- 调度中心分配快递员任务
- 了解快递员排班业务
- 根据位置查询快递员
- XGBoost 快速入门与模型训练
- AI智能选择快递员（LLM + XGBoost 混合架构）
- Java端集成AI调度服务

# 学习目标

今天课程将带领学生进入智能调度核心模块的开发，从快递员取派件任务的业务背景入手，逐步掌握 `XGBoost` 模型的训练与封装，并基于 `LLM + XGBoost` 混合架构实现 `CourierDispatchAgent` 智能体，最终在 Java 业务系统中完成 AI 调度服务的集成。课程覆盖了从传统机器学习模型训练到 AI 智能体开发，再到 Java 端工程落地的全栈流程。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解快递员取派件任务中"多快递员择优分配"的业务场景与核心决策因素
- 认识 XGBoost 在结构化数据分类问题上的优势，以及与 BERT（文本分类）的适用场景差异
- 理解"LLM 驱动 + 模型辅助"与"模型优先 + LLM 兜底"两种架构模式的设计思想与适用场景

**【模型训练】**

- 掌握使用业务逻辑生成模拟训练数据的方法（评分模型 + Sigmoid 概率转换）
- 能够使用 XGBoost 训练快递员配送准时率预测模型，并理解核心参数含义
- 掌握预测器的封装技巧：自动加载/训练、多格式输入、概率输出

**【AI开发】**

- 理解将预测器封装为 LLM 工具的设计思想（概率 vs 决策）
- 掌握基于 LangChain 的 Agent 开发：工具绑定、调用循环、响应解析
- 掌握系统提示词的 Nacos 热更新配置方法

**【Java集成】**

- 能够在 Java 业务系统中通过 Feign 客户端集成 Python AI 服务
- 理解 AI 服务调用的降级策略设计（超时降级、异常兜底）
- 实现完整 AI 调度实现的工程落地流程

# 1. 背景说明

通过前面的学习，已经掌握了路线规划的核心实现以及作业范围，接下来就需要进行智能调度的开发了，这将是物流项目最为核心的内容，一个好的调度系统可以高效的管理运单、运输任务、司机作业单、快递员取派件任务等，接下来你将参与智能调度的开发中，其中一部分业务功能已经实现，但核心的业务逻辑是需要你来实现的。

# 2. 智能调度

在智链云途项目中，采用智能调度的方式对车辆任务、快递员的取派件任务进行调度管理，这样更加有效的进行管理，降低企业运营成本。

## 2.1. 为什么需要调度？

可能你会有这样的疑问，用户下单了，快递员上门取件，取件后送回网点，网点有车辆运走，再经过车辆的一系列的运输，最后进行派件，对方就能收到快件，不就是这么简单的流程吗？为什么需要调度？

没错，看起来是简单的流程，实际上通过仔细的分析就会发现这个过程并不简单，甚至会非常的复杂，比如：

- 用户下单后，应该哪个网点的快递员上门呢？

- 这样就需要通过用户的发件人地址信息定位到所属服务范围内的网点进行服务

- 紧接着又会有一个问题，确定了网点后，这个网点有多个快递员，这个取件任务应该是指派谁呢？

- 这里就需要对快递员的工作情况以及排班情况进行分析，才能确定哪个快递员进行服务。

- 快递员把快件拿回到网点后，假设这个快件是从上海寄往北京的，是网点直接开车送到北京吗？

- 显然不是的，直接送的话成本太高了，怎么样成本最低呢？显然是车辆尽可能的满载，集中化运输（这个车上装的都是从A点→B点的快件，这里的A和B可能代表的是网点或转运中心，而非全路线）  
  ![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1661917060895-ec3a84bf-b36a-4308-937d-d3cc69e31e9d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_19%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "A→E与A→G 两个快件运转示意图")

- 一般物流公司会有很多的车辆、路线、司机，而每个路线都会设置不同的车次，如何能够将快件合理的分配到车辆上，分配时需要参考车辆的载重、司机的排班，车辆的状态以及车次等信息

- 快件到收件人地址所在服务范围内的网点了，系统该如何分配快递员？

- 还有一些其他的情况，比如：快件拒收应该怎么处理？车辆故障不能使用怎么处理？一车多个司机，运输任务是如何划分？等等

- 基于以上的问题分析，这就需要系统进行计算处理，这就是我们所说的【智能调度系统】，就是让整个物流流程中的参与者都通过系统的计算，可以井然有序的工作。

## 2.2. 整体核心业务流程

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1668825435514-c128df63-6fd2-4cb5-b2a1-5867f80727b5.jpeg)

📚 关键流程说明：

- 用户下单后，会产生取件任务，该任务也是由调度中心进行调度的
- 订单转运单后，会发送消息到调度中心，在调度中心中对相同节点的运单进行合并（这里是指最小转运单元）
- 调度中心同样也会对派件任务进行调度，用于生成快递员的派件任务
- 司机的出库和入库操作也是流程中的核心动作，尤其是入库操作，是推动运单流转的关键

# 3. 用户下单

## 3.1. 业务地图

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1667813584952-24320691-7837-4c72-97c1-2d99b7da71fe.jpeg)

📚 **流程说明：**

- 用户在**【用户端】**下单后，生成订单
- 系统会根据订单生成**【取件任务】**，快递员上门取件成功后生成**【运单】**
- 用户对订单进行支付，会产生**【交易单】**
- 快件开始运输，会经历起始营业部、分拣中心、转运中心、分拣中心、终点营业部之间的转运运输，在此期间会有多个**【运输任务】**
- 到达终点网点后，系统会生成**【派件任务】**，快递员进行派件作业
- 最后，用户将进行签收或拒收操作

现在，我们需要重点关注第一个流程，就是用户下单，生成订单的流程。

## 3.2. 阅读代码

### 3.2.1. 下单请求

在用户端设置了发件人、收件人、物品信息等内容就可以进行下单操作了。

🚨注意：需要启动相应的服务以及确保下单地址有服务范围内的网点。

下单：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681823994822-e07b23c2-3256-4903-9790-ecd0e21fda19.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

请求：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681823867453-43b0eca5-f00f-4977-9c30-6ee84dad0c4c.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

下单成功：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681823884039-2dddc575-b34c-4fc4-be17-c23534c2b4e9.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 3.2.2. 用户端web微服务

![](https://cdn.nlark.com/yuque/0/2023/jpeg/27683667/1681824966215-56ed79ed-a494-44b8-a39b-e4dd796b52eb.jpeg)

通过阅读代码，可以看到请求进入`OrderController`后，调用`OmsService`中的`mailingSave()`方法，最后再调用订单微服务中的下单服务完成下单业务。

### 3.2.3. 订单微服务

#### 3.2.3.1. Controller

```
    @ApiOperation(value = "下单")
    @PostMapping
    public OrderDTO mailingSave(@RequestBody MailingSaveDTO mailingSaveDTO) throws Exception {
        log.info("保存订单信息:{}", JSONUtil.toJsonStr(mailingSaveDTO));
        return orderService.mailingSave(mailingSaveDTO);
    }
```

#### 3.2.3.2. Service

在`Service`的实现中，主要逻辑有：

- 根据地址簿id查询地址信息，拼接出完整的详细地址，格式：省市区街道xx号
- 构建`OrderEntity`实体对象
- 构建`OrderLocationEntity`实体对象，在此需要通过作业范围微服务查找到起点、网点机构id，如果没有查询到作业范围的机构，会抛出异常，中断下单业务
- 调用运费微服务计算运费
- 构建`OrderCargoEntity`实体对象，保存物品信息，如：货物类型、数量、体积等
- 补充数据，如：距离、时间等
- 保存数据到数据库
- 发送新订单的消息，以便开始后续的业务
- 响应结果

```
    /**
     * 下单
     *
     * @param mailingSaveDTO 下单信息
     * @return 下单成功信息
     * @throws SLException
     */
    @Override
    public OrderDTO mailingSave(MailingSaveDTO mailingSaveDTO) throws Exception {
        // 获取地址详细信息
        HashMap<Long, AddressBookDTO> orderAddress = getOrderAddress(mailingSaveDTO.getSendAddress(), mailingSaveDTO.getReceiptAddress());
        AddressBookDTO sendAddress = orderAddress.get(mailingSaveDTO.getSendAddress());
        AddressBookDTO receiptAddress = orderAddress.get(mailingSaveDTO.getReceiptAddress());
        // 构建实体
        OrderEntity order = buildOrder(mailingSaveDTO, sendAddress, receiptAddress);
        log.info("订单信息入库:{}", order);

        // 订单位置
        OrderLocationEntity orderLocation = buildOrderLocation(order);
        log.info("订单位置为：{}", orderLocation);

        // 计算运费
        CarriageDTO carriageDTO = computeCarriage(mailingSaveDTO, sendAddress.getCityId(), receiptAddress.getCityId());
        order.setAmount(BigDecimal.valueOf(carriageDTO.getExpense()));
        log.info("订单运费为：{}", carriageDTO);

        // 货物
        OrderCargoEntity orderCargo = buildOrderCargo(mailingSaveDTO);

        // 距离 设置当前机构ID
        appendOtherInfo(order, orderLocation);

        // 执行保存
        crudOrderService.saveOrder(order, orderCargo, orderLocation);

        // 生成订单mq 调度服务用来调度 之后快递员服务处理
        noticeOrderStatusChange(order, orderLocation);

        // 返回下单成功页
        OrderDTO orderDTO = BeanUtil.toBean(order, OrderDTO.class);

        // 首重价格
        orderDTO.setFirstWeight(carriageDTO.getFirstWeight());
        // 续重价格
        orderDTO.setContinuousWeight(carriageDTO.getContinuousWeight());
        return orderDTO;
    }

    private void noticeOrderStatusChange(OrderEntity orderEntity, OrderLocationEntity orderLocation) {
        //{"order":{"orderId":123, "agencyId": 8001, "taskType":1, "mark":"带包装", "longitude":116.111, "latitude":39.00, "created":1654224658728, "estimatedStartTime": 1654224658728}, "created":123456}
        String[] split = orderLocation.getSendLocation().split(",");
        double lnt = Double.parseDouble(split[0]);
        double lat = Double.parseDouble(split[1]);
        OrderMsg orderMsg = OrderMsg.builder()
                .created(LocalDateTimeUtil.toEpochMilli(orderEntity.getCreateTime()))
                .estimatedEndTime(orderEntity.getEstimatedStartTime())
                .mark(orderEntity.getMark())
                .taskType(PickupDispatchTaskTypeEnum.PICKUP.getCode())
                .latitude(lat)
                .longitude(lnt)
                .agencyId(orderEntity.getCurrentAgencyId())
                .orderId(orderEntity.getId())
                .build();
        //发送消息
        this.mqFeign.sendMsg(Constants.MQ.Exchanges.ORDER_DELAYED, Constants.MQ.RoutingKeys.ORDER_CREATE, orderMsg.toJson(), Constants.MQ.LOW_DELAY);
    }
```

对于，下单业务代码，我们只需要能够读懂即可，在后续的业务中，主要是针对新订单消息展开的。

# 4. 分配快递员任务

用户下单后，需要分配快递员上门，如何分配快递员，这个就需要系统进行计算了，主要是需要考虑这几方面的问题：

- 选取在服务范围内的快递员
- 为快递员分配任务时，需要考虑到快递员的排班情况，不能给未上班的快递员分配取件任务
- 查询到相同服务范围的快递员可能不止一个，这时就需要基于AI进行智能选择
- 分配快递员时，不仅要考虑取件，同时也要考虑派件任务的分配情况
- 用户可以指定上门取件时间

## 4.1. 实现分析

基于上述的功能分析，可以看出分配快递员任务并不是一个简单的分配，而是需要一定的业务处理和计算，在后续的运单处理、司机运输任务的处理，都是需要计算的，所以在整个微服务架构中就需要一个调度系统，这个系统主要是用于各种核心业务的处理和计算，把这个系统称之为`dispatch`调度微服务。

在调度微服务中的处理模式是，`接收消息 **->** 业务处理计算 **->** 发出结果消息`，可见，在调度微服务中只是做计算处理，并不持久化数据，具体的快递员取派件任务数据存储到哪里呢？

在项目中，快递员取派件任务、司机的运输任务，这些数据都是通过`chain-cloud-ms-work`微服务进行存储的。

详细业务流程如下：

![](https://cdn.nlark.com/yuque/__puml/246bec54e8000452eb1e261e6a414173.svg)

## 4.2. 分配任务

### 4.2.1. 消息分析

订单微服务中发出新订单的消息，在调度中心中对消息进行处理，消息内容类似这样：

```
{
    "orderId": 123,
    "agencyId": 8001,
    "taskType": 1,
    "mark": "带包装",
    "longitude": 116.111,
    "latitude": 39.00,
    "created": 1654224658728,
    "estimatedEndTime": 1654224658728
}
```

📚 **实现的关键点：**

- 如果只查询到一个快递员，直接分配即可
- 如果是多个快递员，就需要选择快递员了，如何选择？这里我们采用AI的方式，智能选择
- 如果没有快递员，设置快递员id为空，可以在后台系统中，人为的进行调配快递员
- 对于取件任务而言，需要考虑用户选择的【期望上门时间】，与当前时间相比，大于2小时发送延时消息，否则发送实时消息

### 4.2.2. 代码实现

```
package com.itheima.ms.dispatch.mq;

import cn.hutool.core.collection.CollUtil;
import cn.hutool.core.convert.Convert;
import cn.hutool.core.date.LocalDateTimeUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.base.common.MQFeign;
import com.itheima.chaincloud.api.courier.CourierFeign;
import com.itheima.chaincloud.api.transport.DispatchConfigurationFeign;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.common.util.BeanUtil;
import com.itheima.chaincloud.common.util.ObjectUtil;
import com.itheima.chaincloud.common.vo.CourierTaskMsg;
import com.itheima.chaincloud.common.vo.OrderMsg;
import com.itheima.chaincloud.domain.work.enums.PickupDispatchTaskTypeEnum;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.List;

/**
 * 订单业务消息，接收到新订单后，根据快递员的负载情况，分配快递员
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class OrderMQListener {

    private final CourierFeign courierFeign;
    private final DispatchConfigurationFeign dispatchConfigurationFeign;
    private final MQFeign mqFeign;

    /**
     * 如果有多个快递员，需要通过AI智能选择快递员
     * <p>
     * 发送生成取件任务时需要计算时间差，如果小于2小时，实时发送；大于2小时，延时发送
     * 举例：
     * 1、现在10:30分，用户期望：11:00 ~ 12:00上门，实时发送
     * 2、现在10:30分，用户期望：13:00 ~ 14:00上门，延时发送，12点发送消息，延时1.5小时发送
     *
     * @param msg 消息内容
     */
    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.DISPATCH_ORDER_TO_PICKUP_DISPATCH_TASK),
            exchange = @Exchange(name = Constants.MQ.Exchanges.ORDER_DELAYED, type = ExchangeTypes.TOPIC, delayed = Constants.MQ.DELAYED),
            key = Constants.MQ.RoutingKeys.ORDER_CREATE
    ))
    public void listenOrderMsg(String msg) {
        //{"orderId":123, "agencyId": 8001, "taskType":1, "mark":"带包装", "longitude":116.111, "latitude":39.00, "created":1654224658728, "estimatedEndTime": 1654224658728}
        log.info("接收到订单的消息 >>> msg = {}", msg);
        //1. 解析消息
        var orderMsg = JSONUtil.toBean(msg, OrderMsg.class);
        var agencyId = orderMsg.getAgencyId();
        var longitude = orderMsg.getLongitude();
        var latitude = orderMsg.getLatitude();
        var epochMilli = LocalDateTimeUtil.toEpochMilli(orderMsg.getEstimatedEndTime());

        //2. 查询有排班、符合条件的快递员，并且选择快递员
        var courierIds = this.courierFeign.queryCourierIdListByCondition(agencyId, longitude, latitude, epochMilli);
        Long selectedCourierId = null;
        if (CollUtil.isNotEmpty(courierIds)) {
            //选择快递员
            selectedCourierId = this.selectCourierByAI(courierIds, orderMsg.getTaskType(), longitude, latitude);
        }

        //3. 如果是取件任务，需要计算时间差，来决定是发送实时消息还是延时消息
        // 假设现在的时间是：10:30，用户期望上门时间是13:00 ~ 14:00
        var diffMinutes = LocalDateTimeUtil.between(LocalDateTimeUtil.now(), orderMsg.getEstimatedEndTime(), ChronoUnit.MINUTES);
        var dispatchConfiguration = this.dispatchConfigurationFeign.findConfiguration();
        var dispatchTime = dispatchConfiguration.getDispatchTime() * 60;
        var delay = Constants.MQ.DEFAULT_DELAY;
        if (ObjectUtil.equals(orderMsg.getTaskType(), PickupDispatchTaskTypeEnum.PICKUP.getCode()) && diffMinutes > dispatchTime) {
            //延迟消息 13:00 向前推 2小时，得到11:00
            var date = LocalDateTimeUtil.offset(orderMsg.getEstimatedEndTime(), dispatchTime * -1L, ChronoUnit.MINUTES);
            //延迟的时间，单位：毫秒 计算： 0.5小时 * 60分钟 * 60秒 *  1000
            delay = Convert.toInt(LocalDateTimeUtil.between(LocalDateTimeUtil.now(), date, ChronoUnit.MILLIS));
        }

        //4. 发送消息，通知work微服务，用于创建快递员取派件任务
        //4.1 构建消息
        var courierTaskMsg = BeanUtil.toBeanIgnoreError(orderMsg, CourierTaskMsg.class);
        courierTaskMsg.setCourierId(selectedCourierId);
        courierTaskMsg.setCreated(System.currentTimeMillis());

        //4.2 发送消息
        this.mqFeign.sendMsg(Constants.MQ.Exchanges.PICKUP_DISPATCH_TASK_DELAYED,
                Constants.MQ.RoutingKeys.PICKUP_DISPATCH_TASK_CREATE, courierTaskMsg.toJson(), delay);

    }

    private Long selectCourierByAI(List<Long> courierIds, Integer taskType, Double longitude, Double latitude) {
        if (courierIds.size() == 1) {
            return courierIds.get(0);
        }
        // TODO AI智能选择快递员
        return courierIds.get(1);
    }

}
```

### 4.2.3. 测试用例

编写测试用例：

```
package com.sl.ms.dispatch.mq;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

import javax.annotation.Resource;

@SpringBootTest
class OrderMQListenerTest {

    @Resource
    private OrderMQListener orderMQListener;

    @Test
    void listenOrderMsg() {
        String msg = "{\"orderId\":123, \"agencyId\": 8001, \"taskType\":1, \"mark\":\"带包装\", \"longitude\":116.111, " +
                "\"latitude\":39.00, \"created\":1683856870000, \"estimatedEndTime\": 1683860400000}";
        this.orderMQListener.listenOrderMsg(msg);
    }
}
```

测试时，是查询不到快递员的，这个也属于正常情况，因为测试数据给的机构id是不存在的数据。

# 5. 查询快递员

在上述的代码实现中，根据根据位置查询快递员的方法是快递员微服务中提供，主要是：**根据机构、经纬度和预计结束时间，查询符合条件的快递员 ID 列表。**

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780449889666-9eaa031a-d4cb-4e7c-95d6-abe6df6ab5f3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_11%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.1. 执行流程

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780451520593-784bc101-ec1a-4154-b400-b99db009a764.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.2. 人员排班

在后台系统中，可以对快递员、司机进行排班，具体排班的代码我们无需实现，作为黑盒使用，具体是在`base`微服务中完成的：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780452074558-b17f87b8-2644-4ff7-9f2e-ad85686588a7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_54%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以自定义排班模式：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681897537556-bb417f53-0628-4fbf-ba5b-8cfd2876c199.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_45%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 5.3. 测试

依然通过测试用例来测试：

```
package com.sl.ms.dispatch.mq;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

import javax.annotation.Resource;

@SpringBootTest
class OrderMQListenerTest {

    @Resource
    private OrderMQListener orderMQListener;

    @Test
    void listenOrderMsg() {
        // 传入真实存在的机构进行测试
        String msg = "{\"orderId\":123, \"agencyId\": 1024981239465110017, \"taskType\":1, \"mark\":\"带包装\", \"longitude\":121.612519, " +
                "\"latitude\":31.034925, \"created\":1780452414000, \"estimatedEndTime\": 1780488000000}";
        this.orderMQListener.listenOrderMsg(msg);
    }
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780452607155-8e71bad8-cfdf-4b7c-b37e-7abdb23d50f9.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_20%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 6. AI智能选择快递员

## 6.1. 业务需求分析

### 6.1.1. 场景描述

前面，我们通过位置等信息查询到了快递员列表，一个订单可能同时匹配到多个快递员，如何从中**选择最优快递员**？

这就是智能调度要解决的核心问题。

### 6.1.2. 调度决策因素

选择快递员时，需要考虑以下关键因素：

| 因素        | 说明              | 影响                     |
| --------- | --------------- | ---------------------- |
| **当前任务数** | 快递员今日已分配的任务数量   | 任务越多，配送压力越大，准时率越低      |
| **配送距离**  | 快递员当前位置与用户位置的距离 | 距离越远，配送耗时越长            |
| **空闲时间**  | 快递员距离上次任务的空闲时长  | 空闲时间越长，状态越好            |
| **当前时段**  | 一天中的当前小时        | 高峰期（如11-13点午餐时段）配送难度增加 |

## 6.2. XGBoost 快速入门

前面我们学习了 BERT——一种基于 Transformer 的深度学习模型，擅长处理**文本分类**问题（如判断包裹里装的是什么物品）。本章我们要接触另一类机器学习模型：**XGBoost**，它擅长处理**结构化数据的分类/回归**问题。

### 6.2.1. 什么是 XGBoost？

XGBoost（eXtreme Gradient Boosting）是一种基于**决策树集成**的机器学习算法。它的核心思想非常直观：

```
一个快递员能不能按时送达？

问题1：他的任务数 > 10 个吗？
  ├── 是 → 大概率不能按时（压力大）
  └── 否 → 继续看问题2

问题2：他的距离 > 8 公里吗？
  ├── 是 → 可能不能按时
  └── 否 → 继续看问题3

问题3：他的空闲时间 > 60 分钟吗？
  ├── 是 → 大概率能按时
  └── 否 → 继续看问题4

... 综合所有问题的答案，给出最终判断
```

这就是**决策树**——像人类做判断一样，通过一系列"是/否"问题逐步得出结论。

而 XGBoost 的"Boosting"思想是：**不只用一棵树，而是用很多棵树，每棵树学习前面树的错误，最终综合所有树的结果**。

```
第1棵树：预测结果 → 有些样本预测错了
第2棵树：重点学习第1棵树的错误 → 又有一些错了
第3棵树：重点学习前两棵树的错误 → 错误更少
...
第100棵树：综合所有树的预测 → 最终结果

就像团队会诊：一个医生可能误诊，但100个医生投票，结果就靠谱了
```

### 6.2.2. XGBoost vs 神经网络（BERT）

| 对比维度      | XGBoost        | BERT（神经网络）      |
| --------- | -------------- | --------------- |
| **擅长数据**  | 结构化数据（表格、数值）   | 非结构化数据（文本、图像）   |
| **训练速度**  | 快（秒~分钟级）       | 慢（小时~天级，需要GPU）  |
| **推理速度**  | 极快（毫秒级）        | 较快（毫秒~秒级，需要GPU） |
| **数据量要求** | 少量数据即可训练       | 需要大量数据          |
| **可解释性**  | 强（可以看每棵树的判断逻辑） | 弱（黑盒）           |
| **特征类型**  | 数值型、类别型        | 文本、图像、音频        |
| **硬件要求**  | CPU 即可         | 通常需要 GPU        |

### 6.2.3. 总结

**BERT 像一个博览群书的文科生**，擅长理解语言和语义；

**XGBoost 像一个经验丰富的老调度员**，擅长根据几个关键数字快速做出判断。

快递员调度需要的是"看几个数字快速决策"，所以选 XGBoost。

## 6.3. 技术选型：为什么是 XGBoost + LLM？

前面我们用 BERT 来判断包裹物品类别——那是**文本分类**问题，输入是物品名称（文字），BERT 天然适合。

但快递员调度是**结构化数据分类**问题，输入是 4 个数值（任务数、距离、空闲时间、小时），输出是"能不能按时完成"。

### 6.3.1. 为什么不继续用 BERT？

| 原因          | 说明                                                                      |
| ----------- | ----------------------------------------------------------------------- |
| **数据类型不匹配** | BERT 的输入是文本序列，而快递员特征是纯数值。要把数值塞进 BERT，需要先转成文本描述（如"任务数3个，距离5.2公里"），反而多此一举 |
| **杀鸡用牛刀**   | BERT 有数亿参数，训练和推理都需要 GPU。而 4 个数值的判断问题，XGBoost 用 CPU 毫秒级就能搞定              |
| **数据量不足**   | BERT 需要大量标注数据才能发挥优势。快递员调度初期数据有限，XGBoost 在小数据集上表现更好                      |
| **可解释性差**   | BERT 给出结果但说不清为什么。XGBoost 可以输出每个特征的重要性，方便业务人员理解和调优                       |
| **推理成本高**   | BERT 推理需要调用大模型或加载神经网络，XGBoost 只需要加载一个几MB的模型文件                           |

### 6.3.2. 纯规则 vs 纯 LLM vs XGBoost + LLM 对比：

| 方案                | 优点            | 缺点                |
| ----------------- | ------------- | ----------------- |
| 纯规则（if-else）      | 简单直接          | 规则爆炸，无法覆盖所有组合     |
| 纯 LLM             | 灵活，能理解语义      | 推理慢（秒级），成本高，结果不稳定 |
| **XGBoost + LLM** | 预测快+决策灵活，成本可控 | 需要训练模型            |

### 6.3.3. XGBoost + LLM 混合架构

![](https://cdn.nlark.com/yuque/0/2026/svg/27683667/1780469857023-18124315-4095-44b3-b2b7-1eda067fd782.svg)

## 6.4. XGBoost 模型训练

### 6.4.1. 特征工程

模型使用4个特征进行预测：

| 特征名          | 类型    | 范围       | 说明          |
| ------------ | ----- | -------- | ----------- |
| `task_count` | int   | 0-19     | 当前任务数量      |
| `distance`   | float | 0.5-10.0 | 配送距离（公里）    |
| `idle_time`  | int   | 0-120    | 空闲时间（分钟）    |
| `hour`       | int   | 0-23     | 当前小时（24小时制） |

**标签：**`on_time`（1=按时完成，0=未按时完成）

### 6.4.2. 训练数据生成

由于真实业务数据需要时间积累，我们先用**模拟数据**训练初始模型。数据生成脚本基于业务逻辑构造评分模型：

```
"""
快递员调度数据生成器

该模块用于生成模拟的快递员配送数据，用于训练和测试调度算法。
生成的数据包含快递员的各种特征以及是否按时完成配送的标签。

主要功能：
- 生成包含快递员ID、任务数量、配送距离、空闲时间、时间段等特征的模拟数据
- 基于预设的权重模型计算配送成功率
- 将生成的数据保存为CSV文件供后续分析使用

"""

import pandas as pd
import numpy as np

# 设置随机种子以确保结果可重现
np.random.seed(42)

# 定义要生成的数据样本数量
data_size = 10000

# 初始化数据存储列表
data = []

# 生成模拟数据
for _ in range(data_size):
    # 生成快递员ID (1-49之间的随机整数)
    courier_id = np.random.randint(1, 50)

    # 生成当前任务数量 (0-19之间的随机整数)
    task_count = np.random.randint(0, 20)

    # 生成配送距离 (0.5-10公里之间的随机浮点数)
    distance = np.random.uniform(0.5, 10)  # 单位：km

    # 生成空闲时间 (0-120分钟之间的随机整数)
    idle_time = np.random.randint(0, 120)  # 单位：分钟

    # 生成当前小时 (0-23之间的随机整数)
    hour = np.random.randint(0, 24)

    # 基于业务逻辑构造评分模型
    # 各项特征的权重：
    # - 任务数量权重：0.4 (任务越多，配送压力越大)
    # - 配送距离权重：0.3 (距离越远，配送难度越大)
    # - 空闲时间权重：-0.2 (空闲时间越长，配送效率越高)
    # - 时间段权重：0.1 (11-13点为午餐高峰期，配送难度增加)
    score = (
        0.4 * task_count +
        0.3 * distance -
        0.2 * idle_time +
        0.1 * (1 if 11 <= hour <= 13 else 0)
    )

    # 使用sigmoid函数将评分转换为概率值
    # 减去5是为了调整概率分布的中心点
    prob = 1 / (1 + np.exp(score - 5))

    # 根据计算出的概率决定是否按时完成配送
    # 1表示按时完成，0表示未按时完成
    on_time = 1 if np.random.rand() < prob else 0

    # 将生成的样本数据添加到列表中
    data.append([
        courier_id, task_count, distance, idle_time, hour, on_time
    ])

# 将数据列表转换为Pandas DataFrame
# 定义各列的名称
columns = ["courier_id", "task_count", "distance", "idle_time", "hour", "on_time"]
df = pd.DataFrame(data, columns=columns)

# 将生成的数据保存到CSV文件中
# index=False表示不保存行索引
output_file = "courier_data.csv"
df.to_csv(output_file, index=False)

# 输出生成完成信息
print(f"数据生成完成，共生成 {data_size} 条记录，已保存到 {output_file}")
print(f"数据包含以下字段：{', '.join(columns)}")
print("\n字段说明：")
print("- courier_id: 快递员ID")
print("- task_count: 当前任务数量")
print("- distance: 配送距离（公里）")
print("- idle_time: 空闲时间（分钟）")
print("- hour: 当前小时（0-23）")
print("- on_time: 是否按时完成（1=是，0=否）")
```

运行`generate_data.py`文件，生成 10000 条训练数据，保存为 `courier_data.csv`。

```
数据生成完成，共生成 10000 条记录，已保存到 courier_data.csv
数据包含以下字段：courier_id, task_count, distance, idle_time, hour, on_time

字段说明：
- courier_id: 快递员ID
- task_count: 当前任务数量
- distance: 配送距离（公里）
- idle_time: 空闲时间（分钟）
- hour: 当前小时（0-23）
- on_time: 是否按时完成（1=是，0=否）
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780470172634-3bed07c4-eac7-4599-9142-7e3c545f5751.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780470254945-d920dc21-1f87-4478-8f44-b3d2c94b783a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_36%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 6.4.3. 模型训练

```
"""
快递员调度预测模型训练

该模块用于训练一个XGBoost分类器，预测快递员是否能够按时完成配送任务。
模型基于快递员的任务数量、配送距离、空闲时间和当前时间段等特征进行预测。

主要功能：
- 加载预处理后的快递员数据
- 准备训练特征和标签
- 使用XGBoost算法训练分类模型
- 评估模型性能
- 保存训练好的模型供后续使用
"""

import pandas as pd
from xgboost import XGBClassifier
from sklearn.model_selection import train_test_split
from sklearn.metrics import accuracy_score
import joblib

# 1. 数据加载和预处理
# 读取之前生成的快递员数据CSV文件
# 数据路径：../data/courier_data.csv (相对路径)
df = pd.read_csv("../data/courier_data.csv")

# 准备特征矩阵X和标签向量y
# 特征包括：任务数量、配送距离、空闲时间、当前小时
X = df[["task_count", "distance", "idle_time", "hour"]]
# 标签：是否按时完成配送 (1=按时完成，0=未按时完成)
y = df["on_time"]

# 2. 数据分割
# 将数据集分割为训练集和测试集
# test_size=0.2 表示20%的数据用于测试，80%用于训练
# random_state=42 确保每次运行结果一致，便于调试和复现
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.2, random_state=42
)

print(f"训练集样本数: {len(X_train)}")
print(f"测试集样本数: {len(X_test)}")
print(f"特征维度: {X_train.shape[1]}")

# 3. 模型训练
# 使用XGBoost分类器进行训练
# 参数说明：
# - n_estimators=100: 使用100棵决策树
# - max_depth=5: 每棵树的最大深度为5
# - learning_rate=0.1: 学习率为0.1，控制每棵树的贡献权重
model = XGBClassifier(
    n_estimators=100,
    max_depth=5,
    learning_rate=0.1
)

# 在训练集上训练模型
print("开始训练模型...")
model.fit(X_train, y_train)
print("模型训练完成")

# 4. 模型评估
# 在测试集上进行预测
y_pred = model.predict(X_test)

# 计算准确率
accuracy = accuracy_score(y_test, y_pred)
print(f"模型准确率: {accuracy:.4f}")

# 5. 模型保存
# 使用joblib保存训练好的模型
# 保存路径：当前目录下的xgb_model.pkl文件
model_filename = "xgb_model.pkl"
joblib.dump(model, model_filename)

print(f"模型已保存到: {model_filename}")
print("\n模型训练流程完成！")
print("\n使用说明：")
print("- 该模型可用于预测快递员配送的准时率")
print("- 输入特征：[task_count, distance, idle_time, hour]")
print("- 输出：0（未按时完成）或 1（按时完成）")
print("- 模型文件可通过 joblib.load() 加载使用")
```

运行 train.py 文件，开始训练模型：

```
训练集样本数: 8000
测试集样本数: 2000
特征维度: 4
开始训练模型...
模型训练完成
模型准确率: 0.9645
模型已保存到: xgb_model.pkl

模型训练流程完成！

使用说明：
- 该模型可用于预测快递员配送的准时率
- 输入特征：[task_count, distance, idle_time, hour]
- 输出：0（未按时完成）或 1（按时完成）
- 模型文件可通过 joblib.load() 加载使用
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780470359379-2f4afdca-5493-46c4-b41b-077cfe06e1ce.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_11%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 6.4.4. 封装预测器

封装了模型加载、预测和概率输出接口，预测器在初始化时自动检测模型文件，如果不存在则自动触发训练，确保服务启动即可用。

```
"""
快递员调度预测器

该类负责加载、管理和使用XGBoost模型进行快递员配送预测。
主要功能包括：
1. 自动加载已训练的模型或触发训练流程
2. 提供模型预测接口
3. 支持批量和单个样本预测
"""

import os
import joblib
import pandas as pd
from typing import List, Union, Dict, Any
from xgboost import XGBClassifier
from config import logger


class CourierDispatchPredictor:
    """快递员调度预测器

    该类负责加载、管理和使用XGBoost模型进行快递员配送预测。
    主要功能包括：
    1. 自动加载已训练的模型或触发训练流程
    2. 提供模型预测接口
    3. 支持批量和单个样本预测
    """

    def __init__(self, model_path: str = "xgb_model.pkl", data_path: str = "../data/courier_data.csv"):
        """
        初始化快递员调度预测器

        Args:
            model_path: 模型文件路径，相对于当前文件位置
            data_path: 训练数据路径，相对于当前文件位置
        """
        # 获取当前文件所在目录的绝对路径
        current_dir = os.path.dirname(os.path.abspath(__file__))

        # 构建模型和数据的绝对路径
        self.model_path = os.path.join(current_dir, model_path)
        self.data_path = os.path.join(current_dir, data_path)

        # 模型实例
        self.model: XGBClassifier = None

        # 自动加载模型
        self._load_or_train_model()

    def _load_or_train_model(self) -> None:
        """
        内部方法：加载模型或触发训练

        如果模型文件存在，则直接加载
        如果模型文件不存在，则调用训练脚本生成模型
        """
        if os.path.exists(self.model_path):
            logger.info(f"发现已训练的模型文件: {self.model_path}")
            try:
                self.model = joblib.load(self.model_path)
                logger.info("模型加载成功")
            except Exception as e:
                logger.error(f"模型加载失败: {e}")
                logger.info("将重新训练模型...")
                self._train_model()
        else:
            logger.warning(f"未找到模型文件: {self.model_path}")
            logger.info("将开始训练新模型...")
            self._train_model()

    def _train_model(self) -> None:
        """
        内部方法：训练新模型

        调用train.py中的训练逻辑来生成新的模型
        """
        try:
            # 直接执行训练脚本
            # 注意：这里会执行train.py中的所有代码，包括模型训练和保存
            exec(open("train.py").read())

            # 训练完成后重新加载模型
            if os.path.exists(self.model_path):
                self.model = joblib.load(self.model_path)
                logger.info("新模型训练并加载成功")
            else:
                raise FileNotFoundError("训练完成后未找到模型文件")

        except Exception as e:
            logger.error(f"模型训练失败: {e}")
            raise RuntimeError(f"无法训练模型: {e}")

    def predict(self, features: Union[List[float], Dict[str, float], pd.DataFrame]) -> Union[int, List[int]]:
        """
        预测快递员是否能够按时完成配送

        Args:
            features: 输入特征，支持以下格式：
                - List[float]: [task_count, distance, idle_time, hour]
                - Dict[str, float]: {'task_count': x, 'distance': x, 'idle_time': x, 'hour': x}
                - pd.DataFrame: 包含特征列的数据框

        Returns:
            预测结果：
                - 单个样本返回 int (0=未按时, 1=按时)
                - 多个样本返回 List[int]

        Raises:
            ValueError: 输入特征格式错误
            RuntimeError: 模型未加载
        """
        if self.model is None:
            raise RuntimeError("模型未加载，请先调用_load_or_train_model()")

        # 处理不同的输入格式
        if isinstance(features, list) and len(features) == 4:
            # 单个样本的列表格式
            X = pd.DataFrame([features], columns=["task_count", "distance", "idle_time", "hour"])
            prediction = self.model.predict(X)[0]
            return int(prediction)

        elif isinstance(features, dict):
            # 单个样本的字典格式
            required_keys = ["task_count", "distance", "idle_time", "hour"]
            if not all(key in features for key in required_keys):
                raise ValueError(f"字典必须包含所有必需的特征: {required_keys}")

            X = pd.DataFrame([list(features.values())], columns=required_keys)
            prediction = self.model.predict(X)[0]
            return int(prediction)

        elif isinstance(features, pd.DataFrame):
            # DataFrame格式（支持批量预测）
            required_columns = ["task_count", "distance", "idle_time", "hour"]
            if not all(col in features.columns for col in required_columns):
                raise ValueError(f"DataFrame必须包含所有必需的特征列: {required_columns}")

            X = features[required_columns]
            predictions = self.model.predict(X)
            return [int(pred) for pred in predictions]

        else:
            raise ValueError(
                "不支持的特征格式。请使用: "
                "1) List[float]: [task_count, distance, idle_time, hour] "
                "2) Dict[str, float]: {'task_count': x, 'distance': x, 'idle_time': x, 'hour': x} "
                "3) pd.DataFrame: 包含必需特征列的数据框"
            )

    def predict_proba(self, features: Union[List[float], Dict[str, float], pd.DataFrame]) -> Union[List[float], List[List[float]]]:
        """
        预测快递员按时完成配送的概率

        Args:
            features: 输入特征（格式同predict方法）

        Returns:
            概率预测结果：
                - 单个样本返回 [prob_class_0, prob_class_1]
                - 多个样本返回 [[prob_class_0, prob_class_1], ...]
        """
        if self.model is None:
            raise RuntimeError("模型未加载，请先调用_load_or_train_model()")

        # 处理不同的输入格式（与predict方法类似）
        if isinstance(features, list) and len(features) == 4:
            X = pd.DataFrame([features], columns=["task_count", "distance", "idle_time", "hour"])
            proba = self.model.predict_proba(X)[0]
            return proba.tolist()

        elif isinstance(features, dict):
            required_keys = ["task_count", "distance", "idle_time", "hour"]
            if not all(key in features for key in required_keys):
                raise ValueError(f"字典必须包含所有必需的特征: {required_keys}")

            X = pd.DataFrame([list(features.values())], columns=required_keys)
            proba = self.model.predict_proba(X)[0]
            return proba.tolist()

        elif isinstance(features, pd.DataFrame):
            required_columns = ["task_count", "distance", "idle_time", "hour"]
            if not all(col in features.columns for col in required_columns):
                raise ValueError(f"DataFrame必须包含所有必需的特征列: {required_columns}")

            X = features[required_columns]
            probabilities = self.model.predict_proba(X)
            return probabilities.tolist()

        else:
            raise ValueError(
                "不支持的特征格式。请使用: "
                "1) List[float]: [task_count, distance, idle_time, hour] "
                "2) Dict[str, float]: {'task_count': x, 'distance': x, 'idle_time': x, 'hour': x} "
                "3) pd.DataFrame: 包含必需特征列的数据框"
            )

    def get_model_info(self) -> Dict[str, Any]:
        """
        获取模型信息和状态

        Returns:
            包含模型信息的字典
        """
        if self.model is None:
            return {
                "status": "未加载",
                "model_path": self.model_path,
                "data_path": self.data_path
            }

        return {
            "status": "已加载",
            "model_path": self.model_path,
            "data_path": self.data_path,
            "model_type": type(self.model).__name__,
            "n_estimators": getattr(self.model, "n_estimators", None),
            "max_depth": getattr(self.model, "max_depth", None),
            "learning_rate": getattr(self.model, "learning_rate", None)
        }


def test():
    """
    演示CourierDispatchPredictor的使用

    该函数展示了如何：
    1. 初始化快递员调度预测器
    2. 进行单个样本预测
    3. 进行批量样本预测
    4. 获取模型信息
    """
    logger.info("=== 快递员调度预测模型测试 ===")

    try:
        # 1. 初始化快递员调度预测器
        logger.info("\n1. 初始化快递员调度预测器...")
        predictor = CourierDispatchPredictor()

        # 2. 获取模型信息
        logger.info("\n2. 模型信息:")
        model_info = predictor.get_model_info()
        for key, value in model_info.items():
            logger.info(f"   {key}: {value}")

        # 3. 单个样本预测（列表格式）
        logger.info("\n3. 单个样本预测（列表格式）:")
        sample_list = [3, 15.5, 30, 14]  # 3个任务，15.5km距离，30分钟空闲，下午2点
        prediction = predictor.predict(sample_list)
        probability = predictor.predict_proba(sample_list)
        logger.info(f"   输入特征: {sample_list}")
        logger.info(f"   预测结果: {prediction} ({'按时完成' if prediction == 1 else '未按时完成'})")
        logger.info(f"   概率分布: 未按时={probability[0]:.3f}, 按时={probability[1]:.3f}")

        # 4. 单个样本预测（字典格式）
        logger.info("\n4. 单个样本预测（字典格式）:")
        sample_dict = {
            "task_count": 2,
            "distance": 8.3,
            "idle_time": 45,
            "hour": 10
        }
        prediction = predictor.predict(sample_dict)
        probability = predictor.predict_proba(sample_dict)
        logger.info(f"   输入特征: {sample_dict}")
        logger.info(f"   预测结果: {prediction} ({'按时完成' if prediction == 1 else '未按时完成'})")
        logger.info(f"   概率分布: 未按时={probability[0]:.3f}, 按时={probability[1]:.3f}")

        # 5. 批量样本预测（DataFrame格式）
        logger.info("\n5. 批量样本预测（DataFrame格式）:")
        samples_df = pd.DataFrame({
            "task_count": [1, 4, 2, 5],
            "distance": [5.2, 20.1, 12.3, 25.8],
            "idle_time": [60, 15, 30, 10],
            "hour": [9, 16, 11, 18]
        })
        predictions = predictor.predict(samples_df)
        probabilities = predictor.predict_proba(samples_df)

        logger.info("   批量预测结果:")
        for i, (pred, prob) in enumerate(zip(predictions, probabilities)):
            status = "按时完成" if pred == 1 else "未按时完成"
            logger.info(f"     样本{i+1}: {status} (概率: 按时={prob[1]:.3f})")

        logger.info("\n=== 测试完成 ===")

    except Exception as e:
        logger.error(f"测试过程中发生错误: {e}")
        import traceback
        logger.error(f"错误详情: {traceback.format_exc()}")


# 设置全局的预测对象
courier_dispatch_predictor = CourierDispatchPredictor()

if __name__ == "__main__":
    test()
```

```
from .CourierDispatchPredictor import courier_dispatch_predictor
```

可以运行`CourierDispatchPredictor.py`进行测试。

## 6.5. 实现 CourierDispatchAgent 智能体

### 6.5.1. 架构设计

我们希望的执行流程是这样的：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780471920959-e2b1d9da-54b0-42c0-a741-d5e4af89cf7b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**🤔****思考：为什么不是直接调用预测器进行预测，得到结果，而是先走LLM，由LLM来决定调用预测器？**

这是因为，预测器给的是"概率"，不是"决策"。

XGBoost 预测快递员时，输出是“**快递员 C001 按时完成概率 0.65，C002 概率 0.89，C003 概率 0.42”**——这只是一组概率值，**谁是最优选择？**这个决策需要结合业务规则（概率相近时选任务数少的、所有概率都低时要标注风险提示等），而这个决策过程恰恰是 LLM 擅长的。

### 6.5.2. tools

#### 6.5.2.1. CourierFeatureTools

`CourierFeatureTools`是快递员特征查询工具，优先通过`chain-cloud-ms-courier`微服务（Nacos服务发现）获取快递员真实数据，失败时降级为模拟数据：

```
import json
import random
from typing import Dict, Any, List
from datetime import datetime

from langchain.tools import tool
from config import logger, config_manager
from util import HttpClientUtil
from util.NacosServiceSelector import NacosServiceSelector


class CourierFeatureTools:
    """快递员特征信息查询工具类

    该类提供快递员信息查询功能，包括任务数、距离、空闲时间和当前小时等信息。
    目前为模拟实现，后续可对接真实的服务端API。
    """

    @staticmethod
    def _generate_mock_courier_data(courier_id: str, user_longitude: float, user_latitude: float) -> Dict[str, Any]:
        """
        通过微服务获取快递员数据

        Args:
            courier_id: 快递员ID
            user_longitude: 用户经度
            user_latitude: 用户纬度

        Returns:
            包含快递员信息的字典
        """
        try:
            # 通过微服务获取快递员状态信息
            url = f"/couriers/status/{courier_id}"
            full_url = NacosServiceSelector.get_url(config_manager.get("cc.services.courier"), url)

            if not full_url:
                logger.warning(f"无法获取微服务地址，使用模拟数据: courier_id={courier_id}")
                return CourierFeatureTools._generate_fallback_data(courier_id, user_longitude, user_latitude)

            # 发起HTTP GET请求获取快递员数据
            courier_data = HttpClientUtil.get(full_url, "")

            if not courier_data:
                logger.warning(f"微服务返回空数据，使用模拟数据: courier_id={courier_id}")
                return CourierFeatureTools._generate_fallback_data(courier_id, user_longitude, user_latitude)

            logger.debug(f"【CourierFeatureTools】微服务返回数据: courier_id={courier_id}, data={courier_data}")

            # 从微服务响应中提取所需字段
            task_count = courier_data.get("tasks", {}).get("totalToday", random.randint(1, 8))
            idle_time = courier_data.get("availability", {}).get("idleDurationMin", random.randint(0, 120))

            # 如果微服务提供了位置信息，则使用真实位置计算距离
            location = courier_data.get("location", {})
            courier_lng = location.get("lng")
            courier_lat = location.get("lat")

            if courier_lng is not None and courier_lat is not None:
                # 使用真实位置计算距离
                distance = ((courier_lng - user_longitude) ** 2 + (courier_lat - user_latitude) ** 2) ** 0.5 * 111
            else:
                # 模拟快递员位置（在用户位置附近随机生成）
                courier_longitude = user_longitude + random.uniform(-0.1, 0.1)
                courier_latitude = user_latitude + random.uniform(-0.1, 0.1)
                distance = ((courier_longitude - user_longitude) ** 2 + (courier_latitude - user_latitude) ** 2) ** 0.5 * 111

            current_hour = datetime.now().hour

            return {
                "courier_id": courier_id,
                "task_count": task_count,
                "distance": round(distance, 2),
                "idle_time": idle_time,
                "hour": current_hour
            }

        except Exception as e:
            logger.error(f"通过微服务获取快递员数据失败，使用模拟数据: courier_id={courier_id}, error={e}")
            return CourierFeatureTools._generate_fallback_data(courier_id, user_longitude, user_latitude)

    @staticmethod
    def _generate_fallback_data(courier_id: str, user_longitude: float, user_latitude: float) -> Dict[str, Any]:
        """
        生成模拟的快递员数据（降级方案）

        Args:
            courier_id: 快递员ID
            user_longitude: 用户经度
            user_latitude: 用户纬度

        Returns:
            包含快递员信息的字典
        """
        # 模拟快递员位置（在用户位置附近随机生成）
        courier_longitude = user_longitude + random.uniform(-0.1, 0.1)
        courier_latitude = user_latitude + random.uniform(-0.1, 0.1)

        # 计算距离（简化计算，实际应用中应使用更精确的算法）
        distance = ((courier_longitude - user_longitude) ** 2 + (courier_latitude - user_latitude) ** 2) ** 0.5 * 111  # 粗略转换为公里

        # 生成模拟数据
        current_hour = datetime.now().hour
        task_count = random.randint(1, 8)  # 任务数1-8个
        idle_time = random.randint(0, 120)  # 空闲时间0-120分钟

        return {
            "courier_id": courier_id,
            "task_count": task_count,
            "distance": round(distance, 2),
            "idle_time": idle_time,
            "hour": current_hour
        }

    @staticmethod
    def query_single_courier(courier_id: str, user_longitude: float, user_latitude: float) -> Dict[str, Any]:
        """
        查询单个快递员的信息

        Args:
            courier_id: 快递员ID
            user_longitude: 用户经度
            user_latitude: 用户纬度

        Returns:
            包含快递员信息的字典
        """
        try:
            logger.info(f"查询快递员 {courier_id} 的信息，用户位置: ({user_longitude}, {user_latitude})")

            # 生成模拟数据
            courier_data = CourierFeatureTools._generate_mock_courier_data(courier_id, user_longitude, user_latitude)

            logger.info(f"快递员 {courier_id} 信息查询完成")
            return courier_data

        except Exception as e:
            logger.error(f"查询快递员 {courier_id} 信息时发生错误: {e}")
            raise

    @staticmethod
    def query_batch_couriers(courier_ids: List[str], user_longitude: float, user_latitude: float) -> Dict[str, Dict[str, Any]]:
        """
        批量查询多个快递员的信息

        Args:
            courier_ids: 快递员ID列表
            user_longitude: 用户经度
            user_latitude: 用户纬度

        Returns:
            字典，key为快递员ID，value为快递员信息
        """
        results = {}

        for courier_id in courier_ids:
            try:
                courier_data = CourierFeatureTools.query_single_courier(courier_id, user_longitude, user_latitude)
                results[courier_id] = courier_data
            except Exception as e:
                logger.error(f"查询快递员 {courier_id} 信息失败: {e}")
                # 继续处理其他快递员
                continue

        return results


@tool
def query_courier_info_single(courier_id: str, user_longitude: float, user_latitude: float) -> str:
    """
    查询单个快递员的信息

    Args:
        courier_id: 快递员ID (必填)
        user_longitude: 用户经度 (必填)
        user_latitude: 用户纬度 (必填)

    Returns:
        JSON字符串，包含快递员信息：
        {
            "courier_id": "快递员ID",
            "task_count": 任务数量,
            "distance": 与用户位置的距离（公里）,
            "idle_time": 空闲时间（分钟）,
            "hour": 当前小时（24小时制）
        }

    Example:
        query_courier_info_single("C001", 121.612519, 31.034925)
    """
    logger.info(f"开始查询快递员 {courier_id} 的信息")

    try:
        result = CourierFeatureTools.query_single_courier(courier_id, user_longitude, user_latitude)
        formatted_result = json.dumps(result, ensure_ascii=False, indent=2)

        logger.info(f"快递员 {courier_id} 信息查询完成")
        return formatted_result

    except Exception as e:
        error_msg = f"查询快递员 {courier_id} 信息时发生错误: {str(e)}"
        logger.error(error_msg)
        return json.dumps({"error": error_msg}, ensure_ascii=False)


@tool
def query_courier_info_batch(courier_ids: str, user_longitude: float, user_latitude: float) -> str:
    """
    批量查询多个快递员的信息

    Args:
        courier_ids: 快递员ID列表，用逗号分隔的字符串 (必填)
                     例如: "C001,C002,C003"
        user_longitude: 用户经度 (必填)
        user_latitude: 用户纬度 (必填)

    Returns:
        JSON字符串，包含所有快递员的查询结果：
        {
            "courier_id1": {
                "task_count": 任务数量,
                "distance": 与用户位置的距离（公里）,
                "idle_time": 空闲时间（分钟）,
                "hour": 当前小时（24小时制）
            },
            "courier_id2": {
                ...
            },
            ...
        }

    Example:
        query_courier_info_batch("C001,C002,C003", 121.612519, 31.034925)
    """
    logger.info(f"开始批量查询快递员信息，快递员IDs: {courier_ids}")

    try:
        # 解析快递员ID列表
        courier_id_list = [cid.strip() for cid in courier_ids.split(",") if cid.strip()]

        if not courier_id_list:
            raise ValueError("快递员ID列表不能为空")

        # 进行批量查询
        results = CourierFeatureTools.query_batch_couriers(courier_id_list, user_longitude, user_latitude)

        if not results:
            return json.dumps({"error": "没有有效的查询结果"}, ensure_ascii=False)

        # 格式化结果
        formatted_results = json.dumps(results, ensure_ascii=False, indent=2)

        logger.info(f"批量查询完成，共处理 {len(results)} 个快递员")
        return formatted_results

    except Exception as e:
        error_msg = f"批量查询快递员信息时发生错误: {str(e)}"
        logger.error(error_msg)
        return json.dumps({"error": error_msg}, ensure_ascii=False)
```

#### 6.5.2.2. PredictTools

`PredictTools`是预测工具，调用封装好的预测器进行预测。

```
import json
from dataclasses import dataclass
from typing import List, Dict, Any

from langchain.tools import tool

from agent.dispatch.courier.model import courier_dispatch_predictor
from config import logger


@dataclass
class CourierPredictionResult:
    """快递员预测结果数据类"""
    courier_id: str
    prediction: int  # 0=未按时完成, 1=按时完成
    probability: float  # 按时完成的概率
    status: str  # 状态描述


class CourierDispatchPredictTool:
    """快递员调度预测工具类

    该类封装了快递员调度预测功能，提供批量预测接口，
    用于预测快递员是否能按时完成配送任务。
    """

    @staticmethod
    def _prepare_features_for_prediction(courier_data: Dict[str, Any]) -> Dict[str, float]:
        """
        准备预测所需的特征数据

        Args:
            courier_data: 快递员数据字典，包含task_count, distance, idle_time, hour字段

        Returns:
            标准化后的特征字典
        """
        required_fields = ["task_count", "distance", "idle_time", "hour"]

        # 验证必需字段
        for field in required_fields:
            if field not in courier_data:
                raise ValueError(f"缺少必需字段: {field}")

        return {
            "task_count": float(courier_data["task_count"]),
            "distance": float(courier_data["distance"]),
            "idle_time": float(courier_data["idle_time"]),
            "hour": float(courier_data["hour"])
        }

    @staticmethod
    def predict_single_courier(courier_id: str, courier_data: Dict[str, Any]) -> CourierPredictionResult:
        """
        预测单个快递员是否能按时完成任务

        Args:
            courier_id: 快递员ID
            courier_data: 快递员特征数据，包含task_count, distance, idle_time, hour字段

        Returns:
            CourierPredictionResult对象，包含预测结果
        """
        try:
            # 准备特征数据
            features = CourierDispatchPredictTool._prepare_features_for_prediction(courier_data)

            # 进行预测
            prediction = courier_dispatch_predictor.predict(features)
            probabilities = courier_dispatch_predictor.predict_proba(features)

            # 按时完成的概率是第二个元素（索引1）
            on_time_probability = probabilities[1]

            # 转换为状态描述
            status = "按时完成" if prediction == 1 else "未按时完成"

            return CourierPredictionResult(
                courier_id=courier_id,
                prediction=prediction,
                probability=on_time_probability,
                status=status
            )

        except Exception as e:
            logger.error(f"预测快递员 {courier_id} 时发生错误: {e}")
            raise

    @staticmethod
    def predict_batch_couriers(couriers_data: Dict[str, Dict[str, Any]]) -> List[CourierPredictionResult]:
        """
        批量预测多个快递员是否能按时完成任务

        Args:
            couriers_data: 字典格式，key为快递员ID，value为快递员特征数据

        Returns:
            CourierPredictionResult对象列表
        """
        results = []

        for courier_id, courier_data in couriers_data.items():
            try:
                result = CourierDispatchPredictTool.predict_single_courier(courier_id, courier_data)
                results.append(result)
                logger.debug(f"快递员 {courier_id} 预测完成: {result.status}")
            except Exception as e:
                logger.error(f"预测快递员 {courier_id} 失败: {e}")
                # 继续处理其他快递员
                continue

        return results


def format_prediction_results(results: List[CourierPredictionResult]) -> str:
    """
    格式化预测结果为JSON字符串

    Args:
        results: CourierPredictionResult对象列表

    Returns:
        JSON格式的预测结果字符串
    """
    formatted_results = []

    for result in results:
        formatted_results.append({
            "courier_id": result.courier_id,
            "prediction": result.prediction,
            "probability": round(result.probability, 4),  # 保留4位小数
            "status": result.status
        })

    return json.dumps(formatted_results, ensure_ascii=False, indent=2)


@tool
def predict_courier_dispatch_single(courier_id: str, task_count: float, distance: float, idle_time: float,
                                    hour: float) -> str:
    """
    预测单个快递员是否能按时完成配送任务

    Args:
        courier_id: 快递员ID (必填)
        task_count: 任务数量 (必填)
        distance: 配送距离（公里）(必填)
        idle_time: 空闲时间（分钟）(必填)
        hour: 当前小时（24小时制，0-23）(必填)

    Returns:
        JSON字符串，包含预测结果：
        - courier_id: 快递员ID
        - prediction: 预测结果 (0=未按时完成, 1=按时完成)
        - probability: 按时完成的概率 (0-1之间的小数)
        - status: 状态描述 ("按时完成" 或 "未按时完成")

    Example:
        predict_courier_dispatch_single("C001", 3, 15.5, 30, 14)
    """
    logger.info(f"开始预测快递员 {courier_id} 的配送任务完成情况")

    courier_data = {
        "task_count": task_count,
        "distance": distance,
        "idle_time": idle_time,
        "hour": hour
    }

    try:
        result = CourierDispatchPredictTool.predict_single_courier(courier_id, courier_data)
        formatted_result = format_prediction_results([result])

        logger.info(f"快递员 {courier_id} 预测完成: {result.status}")
        return formatted_result

    except Exception as e:
        error_msg = f"预测快递员 {courier_id} 时发生错误: {str(e)}"
        logger.error(error_msg)
        return json.dumps({"error": error_msg}, ensure_ascii=False)


@tool
def predict_courier_dispatch_batch(couriers_json: str) -> str:
    """
    批量预测多个快递员是否能按时完成配送任务

    Args:
        couriers_json: JSON字符串，包含多个快递员的特征数据
                       格式: {"courier_id1": {"task_count": x, "distance": x, "idle_time": x, "hour": x}, ...}

    Returns:
        JSON字符串数组，包含所有快递员的预测结果：
        [
          {
            "courier_id": "快递员ID",
            "prediction": 预测结果 (0=未按时完成, 1=按时完成),
            "probability": 按时完成的概率,
            "status": "状态描述"
          },
          ...
        ]

    Example:
        predict_courier_dispatch_batch('{"C001": {"task_count": 3, "distance": 15.5, "idle_time": 30, "hour": 14}, "C002": {"task_count": 2, "distance": 8.3, "idle_time": 45, "hour": 10}}')
    """
    logger.info("开始批量预测快递员配送任务完成情况")

    try:
        # 解析JSON输入
        couriers_data = json.loads(couriers_json)

        if not isinstance(couriers_data, dict):
            raise ValueError("输入必须是JSON对象格式")

        # 进行批量预测
        results = CourierDispatchPredictTool.predict_batch_couriers(couriers_data)

        if not results:
            return json.dumps({"error": "没有有效的预测结果"}, ensure_ascii=False)

        # 格式化结果
        formatted_results = format_prediction_results(results)

        logger.info(f"批量预测完成，共处理 {len(results)} 个快递员")
        return formatted_results

    except json.JSONDecodeError as e:
        error_msg = f"JSON解析错误: {str(e)}"
        logger.error(error_msg)
        return json.dumps({"error": error_msg}, ensure_ascii=False)

    except Exception as e:
        error_msg = f"批量预测时发生错误: {str(e)}"
        logger.error(error_msg)
        return json.dumps({"error": error_msg}, ensure_ascii=False)
```

#### 6.5.2.3. 导出工具

```
from .PredictTools import (
    predict_courier_dispatch_single,
    predict_courier_dispatch_batch
)
from .CourierFeatureTools import (
    query_courier_info_single,
    query_courier_info_batch
)
```

### 6.5.3. Agent 核心代码

```
from dataclasses import dataclass
from typing import Optional

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage
from langgraph.graph.state import CompiledStateGraph

from agent.BaseAgent import *
from agent.prompts import system_prompt_config
from agent.dispatch.courier.tools import query_courier_info_single, query_courier_info_batch, predict_courier_dispatch_single, predict_courier_dispatch_batch

@dataclass
class CourierDispatchResponse:
    """快递员调度响应结构"""
    courierId: str
    reason: str


class CourierDispatchAgent(BaseAgent):

    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None  # LLM 实例
        self.agent: Optional[CompiledStateGraph] = None  # LangChain agent 实例

    async def init(self):
        """
        初始化 CourierDispatchAgent：
        1. 创建 LLM 实例
        2. 创建 LangChain Agent
        """
        # 初始化 LLM（统一走 openai-compatible 接口）
        self.llm = super().init_llm(self.provider)

        # 创建一个智能体，包含快递员特征查询和预测工具
        self.agent = create_agent(
            model=self.llm,
            tools=[query_courier_info_single, query_courier_info_batch,
                  predict_courier_dispatch_single, predict_courier_dispatch_batch]
        )

    async def execute(self, question: str, session_id: str, user_token: str) -> AsyncIterable[str]:
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行快递员调度决策（一次性输出）
        """
        prompts = [
            SystemMessage(system_prompt_config.chat_courier_dispatch_message),
            HumanMessage(question)
        ]

        result = await self.agent.ainvoke({"messages": prompts})
        return parse_agent_response(result, CourierDispatchResponse)

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """CourierDispatchAgent 的唯一 ID，用于系统标识"""
        return 1008

    # --- 以下两个方法 CourierDispatchAgent 不支持，会话不需要状态保存 ---

    async def session_detail(self, user_id: int, session_id: str) -> list:
        """CourierDispatchAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        """CourierDispatchAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
courier_dispatch_agent = CourierDispatchAgent()
```

```
from .CourierDispatchAgent import courier_dispatch_agent
```

### 6.5.4. 注册Agent

在 `Agents.py` 中注册：

```
from agent.dispatch import courier_dispatch_agent

AGENTS: dict[int, BaseAgent] = {
    # ... 其他智能体
    courier_dispatch_agent.id(): courier_dispatch_agent,  # 1008
}
```

配置提示词：

```
prompt:
  courier-dispatch: courier-dispatch-agent-system-message.txt
```

nacos中的提示词内容：

```
你是一个物流调度AI系统。

你的任务是：
1. 获取所有候选快递员的特征
2. 调用预测工具计算每个快递员的成功概率
3. 选择成功概率最高的快递员
4. 给出清晰的选择理由

要求：
- 必须基于工具结果做决策
- 不允许凭空猜测
- 输出必须是JSON格式数据，不能有其他内容，格式如下：

{
  "courierId": xxx,
  "reason": "详细解释原因"
}
```

### 6.5.5. 接口测试

```
// 输入
{
    "question": "{\"courierIds\":[1024985481462545409,1024985344870841121],\"longitude\":121.612519,\"latitude\":31.034925}",
    "sessionId": "1",
    "userToken": "1",
    "agentId": 1008
}

// 输出
{
    "courierId": "1024985344870841121",
    "reason": "快递员1024985344870841121的按时完成概率为0.9999，略高于快递员1024985481462545409的0.9998。虽然两者都预测能按时完成，但1024985344870841121的成功概率稍高，且其任务数量更少（1 vs 3），距离更短（9.64公里 vs 10.37公里），空闲时间相近（90分钟 vs 91分钟），综合表现更优。"
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780473693678-669583bd-42fc-4123-8f9c-c24cf452c9ae.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 6.6. Java 端集成 AI 调度服务

### 6.6.1. 业务流程

### 6.6.2. AIGC服务

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.CourierDispatchRequest;
import com.itheima.chaincloud.domain.aigc.domain.CourierDispatchResponse;

public interface CourierDispatchService {

    /**
     * 快递员智能调度
     *
     * @param request 调度请求信息（包含快递员ID列表、位置信息等）
     * @return 调度结果
     */
    CourierDispatchResponse courierDispatch(CourierDispatchRequest request);
}
```

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.CourierDispatchService;
import com.itheima.chaincloud.domain.aigc.domain.CourierDispatchRequest;
import com.itheima.chaincloud.domain.aigc.domain.CourierDispatchResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class CourierDispatchServiceImpl implements CourierDispatchService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.courier.dispatch:1008}")
    private Long courierDispatchAgentId;

    @Override
    public CourierDispatchResponse courierDispatch(CourierDispatchRequest request) {
        // 使用 Hutool 将请求对象序列化为 JSON 字符串
        var questionJson = JSONUtil.toJsonStr(request);
        log.info("【快递员调度服务】开始进行快递员调度：{}", questionJson);

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(questionJson)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.courierDispatchAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        var response = JSONUtil.toBean(result, CourierDispatchResponse.class);

        log.info("【快递员调度服务】调度完成，选中快递员：{}，原因：{}",
                response.getCourierId(), response.getReason());

        return response;
    }
}
```

```
package com.itheima.ms.aigc.controller;

import com.itheima.ms.aigc.service.CourierDispatchService;
import com.itheima.chaincloud.domain.aigc.domain.CourierDispatchRequest;
import com.itheima.chaincloud.domain.aigc.domain.CourierDispatchResponse;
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
@Api(tags = "AI 快递员调度接口")
@RequestMapping("/aigc/courier-dispatch")
@RequiredArgsConstructor
public class CourierDispatchController {

    private final CourierDispatchService courierDispatchService;

    /**
     * 快递员智能调度
     *
     * @param request 调度请求信息（包含快递员ID列表、位置信息等）
     * @return 调度结果
     */
    @PostMapping("/dispatch")
    @ApiOperation("快递员智能调度 - 根据快递员信息和位置进行智能调度")
    public CourierDispatchResponse courierDispatch(@RequestBody CourierDispatchRequest request) {
        return courierDispatchService.courierDispatch(request);
    }
}
```

### 6.6.3. 增加Feign接口

```
    /**
     * 快递员智能调度 - 根据快递员信息和位置进行智能调度
     *
     * @param request 调度请求信息，包含快递员ID列表、位置信息等，示例：
     *                <pre>
     *                {
     *                  "courierIds": [1, 2, 3],
     *                  "longitude": 116.111,
     *                  "latitude": 39.0
     *                }
     *                </pre>
     * @return 调度结果，包含选中的快递员ID和选择原因
     */
    @PostMapping("/courier-dispatch/dispatch")
    CourierDispatchResponse courierDispatch(@RequestBody CourierDispatchRequest request);
```

### 6.6.4. 应用AI服务

在调度微服务中调用AI服务来选择快递员：

```
    private final AIGCFeign aigcFeign;

    private Long selectCourierByAI(List<Long> courierIds, Integer taskType, Double longitude, Double latitude) {
        if (courierIds.size() == 1) {
            // 只有一个快递员，直接返回
            return courierIds.get(0);
        }

        // 构建请求参数
        var request = CourierDispatchRequest.builder()
                .courierIds(courierIds)
                .latitude(latitude)
                .longitude(longitude)
                .build();

        // 调用AI服务，选择快递员
        var response = aigcFeign.courierDispatch(request);
        return Convert.toLong(response.getCourierId());
    }
```

## 6.7. 小结

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780484844559-616d0ce9-9f87-4537-9311-31046ea6e7a5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 7. 每日作业

**难度系数：**★★★★☆

**描述：**在 `CourierFeatureTools` 中新增一个特征（如快递员历史准时率），修改数据生成、模型训练和预测工具，完成端到端的特征扩展。

# 8. 面试连环问

**面试官问：**

- 你简历中写的调度中心是什么意思？它有什么用？为什么要设计调度中心？
- 你们物流项目核心的业务逻辑你了解吗？能画一下吗？这个是你设计的吗？你都参与哪些业务模块的开发？
- 用户下单后，是如何确认上门取件的快递员的？如果有多个快递员怎么处理？怎么做到均衡分配任务的？
- 生成取件任务，为什么会用到延时队列？
- 生成取派件任务为什么不在work中直接生成，而是发消息到调度中心，再发消息到work中？
- 为什么选择 XGBoost 而不是深度学习模型？
- 为什么现在LLM + XGBoost？而不是纯LLM或XGBoost？
