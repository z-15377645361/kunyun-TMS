# 课程安排

- 了解快递员取派件任务业务需求
- 实现快递员取派件任务消费与生成
- 掌握快递员排班和位置查询
- 理解运单合并的业务背景与设计思路
- 掌握 Redis ZSet 实现优先级排序
- 掌握 XGBoost 模型训练与预测器封装
- 实现 TransportOrderDispatchAgent 智能体
- Java 端集成 AI 算分服务

# 学习目标

今天课程将带领学生深入智能调度的第二个核心模块，从快递员取派件任务的消费与生成入手，逐步掌握运单合并的 Redis 实现方案，并基于 XGBoost 实现运输订单的 AI 优先级评分，最终在 Java 调度微服务中完成 AI 算分的集成落地。课程覆盖了从传统 ML 模型训练到智能体开发，再到 Java 工程集成的全流程。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解快递员取派件任务的生成流程，知道消费 MQ 消息后如何转化为数据库记录
- 认识运单合并的背景：为什么需要按线路合并？合并后如何排序？
- 理解"混合评分"的设计思想：AI 综合评分 + 等待时间补偿，兼顾效率与公平
- 理解不同物品类型（生鲜、食品、药品等）对调度优先级的影响

**【工程能力】**

- 掌握快递员取派件任务表的表结构设计，能够编写 MQ 消费逻辑生成任务记录
- 掌握 Redis ZSet（有序集合）在优先级排序场景中的应用
- 熟悉 Redis Set 实现消息幂等控制的常见方案
- 能够基于业务规则生成模拟训练数据，并使用 XGBoost 训练分类模型
- 掌握预测器的封装技巧：自动加载/训练、多格式输入支持、score 接口暴露

**【AI 开发】**

- 了解纯 XGBoost 模型与 "LLM + XGBoost 混合架构"的适用场景差异
- 能够将训练好的 XGBoost 模型封装为 TransportOrderDispatchAgent
- 掌握不调用 LLM 的轻量级 Agent 开发模式，理解何时需要 LLM 何时不需要

**【Java 集成】**

- 掌握在 AIGC 微服务中新增 Feign 四层调用模式的完整流程
- 理解 API 模块 Feign 接口、AIGC 模块 Service/Controller、业务模块整合的分层职责
- 能够在 TransportOrderDispatchMQListener 中将 AI 算分与等待时间评分加权融合

# 1. 背景说明

通过前面的学习，在调度中心中处理了来自订单微服务发送的新订单消息，在调度中心中处理完成后，发出了快递员取派件任务的消息，接下来要做的事情就是需要为快递员生成取派件任务，这样快递员才能够进行相关的取件或派件作业。

# 2. 需求分析

快递员在登录到APP端后，可以查看取/派件任务列表：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663558501646-3c4639dd-979a-4fe7-a4e3-0298270a84d6.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663558501646-3c4639dd-979a-4fe7-a4e3-0298270a84d6.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 3. 消费消息

在`chain-cloud-ms-work-service`微服务中可以接收到来自调度中心的消息，接下来，我们需要编写消费消息的逻辑，生成快递员的取派件任务。

## 3.1. 表结构

对于快递员的取件和派件动作，除了类型不同外其他的属性基本都是一样的，所以我们可以将它们存储在一张表中。取派件任务存储在cc_work数据库中。

```
CREATE TABLE `cc_pickup_dispatch_task` (
  `id` bigint NOT NULL COMMENT 'id',
  `order_id` bigint NOT NULL COMMENT '关联订单id',
  `task_type` tinyint DEFAULT NULL COMMENT '任务类型，1为取件任务，2为派件任务',
  `status` int DEFAULT NULL COMMENT '任务状态，1为新任务、2为已完成、3为已取消',
  `sign_status` int DEFAULT '0' COMMENT '签收状态(0为未签收, 1为已签收，2为拒收)',
  `sign_recipient` tinyint DEFAULT '0' COMMENT '签收人，1本人，2代收',
  `agency_id` bigint DEFAULT NULL COMMENT '网点ID',
  `courier_id` bigint DEFAULT NULL COMMENT '快递员ID',
  `estimated_start_time` datetime DEFAULT NULL COMMENT '预计取/派件开始时间',
  `actual_start_time` datetime DEFAULT NULL COMMENT '实际开始时间',
  `estimated_end_time` datetime DEFAULT NULL COMMENT '预计完成时间',
  `actual_end_time` datetime DEFAULT NULL COMMENT '实际完成时间',
  `cancel_time` datetime DEFAULT NULL COMMENT '取消时间',
  `cancel_reason` int DEFAULT NULL COMMENT '取消原因',
  `cancel_reason_description` varchar(100) CHARACTER SET armscii8 COLLATE utf8mb4 DEFAULT NULL COMMENT '取消原因具体描述',
  `assigned_status` int NOT NULL COMMENT '任务分配状态(1未分配2已分配3待人工分配)',
  `mark` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4 DEFAULT NULL COMMENT '备注',
  `created` datetime DEFAULT NULL COMMENT '创建时间',
  `updated` datetime DEFAULT NULL COMMENT '更新时间',
  `is_deleted` int DEFAULT '0' COMMENT '删除：0-否，1-是',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `order_id` (`order_id`) USING BTREE,
  KEY `created` (`created`) USING BTREE,
  KEY `task_type` (`task_type`) USING BTREE,
  KEY `courier_id` (`courier_id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4 ROW_FORMAT=DYNAMIC COMMENT='取件、派件任务信息表';
```

## 3.2. 消费消息

```
package com.itheima.ms.work.mq;

import cn.hutool.core.collection.CollUtil;
import cn.hutool.core.date.LocalDateTimeUtil;
import cn.hutool.core.stream.StreamUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.oms.OrderFeign;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.common.exception.CCException;
import com.itheima.chaincloud.common.util.BeanUtil;
import com.itheima.chaincloud.common.util.ObjectUtil;
import com.itheima.chaincloud.common.util.StrUtil;
import com.itheima.chaincloud.common.vo.CourierMsg;
import com.itheima.chaincloud.common.vo.CourierTaskMsg;
import com.itheima.chaincloud.domain.oms.enums.OrderStatusEnum;
import com.itheima.chaincloud.domain.work.enums.PickupDispatchTaskAssignedStatusEnum;
import com.itheima.chaincloud.domain.work.enums.PickupDispatchTaskSignStatusEnum;
import com.itheima.chaincloud.domain.work.enums.PickupDispatchTaskStatusEnum;
import com.itheima.chaincloud.domain.work.enums.PickupDispatchTaskTypeEnum;
import com.itheima.ms.work.entity.PickupDispatchTaskEntity;
import com.itheima.ms.work.service.PickupDispatchTaskService;
import com.itheima.ms.work.service.TransportOrderService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;

import java.time.temporal.ChronoUnit;
import java.util.stream.Collectors;

/**
 * 快递员的消息处理，该处理器处理两个消息：
 * 1. 生成快递员取派件任务
 * 2. 快递员取件成功，订单转运单
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class CourierMQListener {

    private final PickupDispatchTaskService pickupDispatchTaskService;
    private final TransportOrderService transportOrderService;
    private final OrderFeign orderFeign;

    /**
     * 生成快递员取派件任务
     *
     * @param msg 消息
     */
    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.WORK_PICKUP_DISPATCH_TASK_CREATE),
            exchange = @Exchange(name = Constants.MQ.Exchanges.PICKUP_DISPATCH_TASK_DELAYED, type = ExchangeTypes.TOPIC, delayed = Constants.MQ.DELAYED),
            key = Constants.MQ.RoutingKeys.PICKUP_DISPATCH_TASK_CREATE
    ))
    public void listenCourierTaskMsg(String msg) {
        //{"taskType":1,"orderId":225125208064,"created":1654767899885,"courierId":1001,"agencyId":8001,"estimatedStartTime":1654224658728,"mark":"带包装"}
        log.info("接收到快递员任务的消息 >>> msg = {}", msg);
        //解析消息
        var courierTaskMsg = JSONUtil.toBean(msg, CourierTaskMsg.class);

        //幂等性处理：判断订单对应的取派件任务是否存在，判断条件：订单号+任务状态
        var pickupDispatchTaskEntityList = this.pickupDispatchTaskService.findByOrderId(courierTaskMsg.getOrderId(), PickupDispatchTaskTypeEnum.codeOf(courierTaskMsg.getTaskType()));
        var list = StreamUtil.of(pickupDispatchTaskEntityList)
                .filter(entity -> entity.getStatus() == PickupDispatchTaskStatusEnum.NEW)
                .collect(Collectors.toList());
        if (CollUtil.isNotEmpty(list)) {
            //消息重复消费
            return;
        }

        // 订单不存在 不进行调度
        var orderDTO = this.orderFeign.findById(courierTaskMsg.getOrderId());
        if (ObjectUtil.isEmpty(orderDTO)) {
            return;
        }

        // 如果已经取消或者删除 则不再生成取派件任务
        if (ObjectUtil.equalsAny(orderDTO.getStatus(), OrderStatusEnum.CANCELLED.getCode(), OrderStatusEnum.CLOSE.getCode(),
                OrderStatusEnum.DEL.getCode())) {
            //无需创建任务，忽略此消息
            return;
        }

        //构造取派件任务对象
        var pickupDispatchTask = BeanUtil.toBean(courierTaskMsg, PickupDispatchTaskEntity.class);
        //任务类型
        pickupDispatchTask.setTaskType(PickupDispatchTaskTypeEnum.codeOf(courierTaskMsg.getTaskType()));

        //预计开始时间，结束时间向前推一小时
        var estimatedStartTime = LocalDateTimeUtil.offset(pickupDispatchTask.getEstimatedEndTime(), -1, ChronoUnit.HOURS);
        pickupDispatchTask.setEstimatedStartTime(estimatedStartTime);

        // 默认未签收状态
        pickupDispatchTask.setSignStatus(PickupDispatchTaskSignStatusEnum.NOT_SIGNED);

        //任务分配状态
        if (ObjectUtil.isNotEmpty(pickupDispatchTask.getCourierId())) {
            pickupDispatchTask.setAssignedStatus(PickupDispatchTaskAssignedStatusEnum.DISTRIBUTED);
        } else {
            pickupDispatchTask.setAssignedStatus(PickupDispatchTaskAssignedStatusEnum.MANUAL_DISTRIBUTED);
        }

        var result = this.pickupDispatchTaskService.saveTaskPickupDispatch(pickupDispatchTask);
        if (result == null) {
            //保存任务失败
            throw new CCException(StrUtil.format("快递员任务保存失败 >>> msg = {}", msg));
        }

    }

    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.WORK_COURIER_PICKUP_SUCCESS),
            exchange = @Exchange(name = Constants.MQ.Exchanges.COURIER, type = ExchangeTypes.TOPIC),
            key = Constants.MQ.RoutingKeys.COURIER_PICKUP
    ))
    public void listenCourierPickupMsg(String msg) {
        log.info("接收到快递员取件成功的消息 >>> msg = {}", msg);
        // TODO 待实现
    }
}
```

## 3.3. 测试

通过发送消息的方式测试，消息内容：（订单id要设置你自己数据库中存在的订单）

`{"courierId":1,"agencyId":1024981239465110017,"taskType":1,"orderId":1590586360180998146,"estimatedEndTime":1681827300000,"created":1681904628629}`

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780539098239-3d6eca9b-8db4-4efd-81af-18e0c48f5f9d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

数据已经存储到数据库中（cc_work库中的cc_pickup_dispatch_task表）：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681976507109-f1ecb4d2-a91c-4979-ab7a-22530a71665b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

也可以整合到前端进行功能测试：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681982398877-8bedd881-5e47-4c0a-85af-76247f0221a7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1681982420824-e6822284-97f1-4357-a2d3-3845f0155455.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 4. 快递员取件（阅读代码）

快递员上门取件，与客户确定了寄件的物品以及重量等信息，就可以完成取件动作。

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1682041365886-4befdfce-a9c9-488d-ab5d-e668c396a167.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.1. 接口

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1682041478319-d68fa51d-7908-464f-8a58-e0b0438813ae.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_41%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

请求参数：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1682041593507-9b2d7db6-f3d8-4e4c-b10d-dff822cc3ac3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_35%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.2. Controller

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780541006851-4698b712-1b3a-4b9d-94c9-d7977e581e06.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_42%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 4.3. Service

在Service中的业务就比较多了，具体如下：

1. 取件动作开启了分布式事务，方法上加了`@GlobalTransactional`，因为会涉及到多个微服务中的数据修改

2. 现在不能重复取件动作

3. 校验实名认证，要求寄件必须是已经实名认证的

4. 代码中已经对接三方实名认证接口，是需要收费的，默认是关闭状态

5. 对于身份证号的规则也做了校验

6. 更新取件任务的状态为【已完成】

7. 更新订单信息，重量、运费、付款方式等

8. 发送取件成功的消息，通知其他系统，开启后续的业务

代码如下：

```
    /**
     * 取件
     *
     * @param vo 取件对象
     * @return 是否成功
     */
    @Override
    @GlobalTransactional
    public boolean pickup(TaskPickupVO vo) {
        log.info("取件信息:{}", vo);
        //1.根据任务id查询取派件任务
        var taskDTO = pickupDispatchTaskFeign.findById(Long.valueOf(vo.getId()));
        if (ObjectUtil.notEqual(taskDTO.getStatus(), PickupDispatchTaskStatusEnum.NEW)) {
            throw new CCWebException("快递必须是未取状态！");
        }
        var orderId = taskDTO.getOrderId();

        //2.根据订单id查询订单
        var orderDB = orderFeign.findById(orderId);

        //3.身份校验:先查询用户信息，若已实名认证直接放行；未实名认证必须进行认证
        var memberDto = memberFeign.detail(orderDB.getMemberId());//用户信息
        if (!memberDto.getIdCardNoVerify().equals(MemberIdCardVerifyStatusEnum.SUCCESS.getCode())) {
            if (CharSequenceUtil.hasBlank(vo.getIdCard(), vo.getName())) {
                throw new CCWebException("用户未实名认证，必须输入身份证号和姓名！");
            }
            var taskIdCardCheckVO = BeanUtil.toBean(vo, TaskIdCardCheckVO.class);
            var realNameVerifyVO = idCardCheck(taskIdCardCheckVO);
            if (Boolean.FALSE.equals(realNameVerifyVO.getFlag())) {
                return false;
            }
        }
        log.info("取件动作-身份校验通过");

        //4.更新取派件任务
        var pickupDispatchTaskDTO = pickupDispatchTaskFeign.findById(Long.valueOf(vo.getId()));
        pickupDispatchTaskDTO.setStatus(PickupDispatchTaskStatusEnum.COMPLETED);//任务状态
        pickupDispatchTaskFeign.updateStatus(pickupDispatchTaskDTO);

        //5.获取快递员信息
        var userDTO = AuthTemplateThreadLocal.get().opsForUser().getUserById(UserThreadLocal.getUserId()).getData();

        //6.构建更新订单消息数据
        var orderPickupDTO = BeanUtil.toBean(vo, OrderPickupDTO.class);
        orderPickupDTO.setId(orderId);
        String orderPickupJson = JSONUtil.toJsonStr(orderPickupDTO);

        //6.1更新订单相关信息
        orderFeign.orderPickup(orderPickupDTO);

        //7.发送取件成功的消息
        String msg = CourierMsg.builder().orderId(orderId).courierId(userDTO.getId()).courierName(userDTO.getName()).courierMobile(userDTO.getMobile()).created(System.currentTimeMillis())
                //更新订单消息放到扩展信息中，需要的业务再处理，不需要的忽略即可
                .info(orderPickupJson).build().toJson();
        this.mqFeign.sendMsg(Constants.MQ.Exchanges.COURIER, Constants.MQ.RoutingKeys.COURIER_PICKUP, msg);

        return true;
    }
```

## 4.4. 测试

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1682042545859-f6f06ce9-41cd-4693-b9e8-7e6172b25e6d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

目前，【去收款】功能还没法测试，因为需要查询运单的接口服务，而运单接口服务还没开发完成，待后续开发完成后进行测试。

# 5. 订单转运单

通过前面的学习，用户可以在微信小程序端下单，快递员可以上门取件，取件成功后，就意味着智链云途公司开始正式接收此包裹，开始运输，此时就需要将订单转为运单，并且开始一系列的转运、运输工作，如何转运、司机如何参与运输等这些问题就需要再接下来的课程中来完成。

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1667813584952-24320691-7837-4c72-97c1-2d99b7da71fe.jpeg)

关键流程说明：

- 用户下单后，会产生取件任务，该任务也是由调度中心进行调度的
- 订单转运单后，会发送消息到调度中心，在调度中心中对相同节点的运单进行合并（这里是指最小转运单元）
- 调度中心同样也会对派件任务进行调度，用于生成快递员的派件任务
- 司机的出库和入库操作也是流程中的核心动作，尤其是入库操作，是推动运单流转的关键

## 5.1. 业务流程

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1668991294862-17db157e-3c58-4d2f-a921-a4fb9cb9d78f.jpeg)

## 5.2. 运单表结构

运单表是在cc_work数据库中，表名为：cc_transport_order，结构如下：

```
CREATE TABLE `cc_transport_order` (
  `id` varchar(18) CHARACTER SET utf16 COLLATE utf16_general_ci NOT NULL DEFAULT '' COMMENT 'id',
  `order_id` bigint NOT NULL COMMENT '订单ID',
  `status` int DEFAULT NULL COMMENT '运单状态(1.新建 2.已装车 3.运输中 4.到达终端网点 5.已签收 6.拒收)',
  `scheduling_status` int DEFAULT NULL COMMENT '调度状态(1.待调度2.未匹配线路3.已调度)',
  `start_agency_id` bigint DEFAULT NULL COMMENT '起始网点id',
  `end_agency_id` bigint DEFAULT NULL COMMENT '终点网点id',
  `current_agency_id` bigint DEFAULT NULL COMMENT '当前所在机构id',
  `next_agency_id` bigint DEFAULT NULL COMMENT '下一个机构id',
  `transport_line` text CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci COMMENT '完整的运输路线',
  `total_volume` decimal(32,4) DEFAULT NULL COMMENT '货品总体积，单位：立方米',
  `total_weight` decimal(32,2) DEFAULT NULL COMMENT '货品总重量，单位：kg',
  `is_rejection` tinyint(1) DEFAULT NULL COMMENT '是否为拒收运单',
  `created` datetime DEFAULT NULL COMMENT '创建时间',
  `updated` datetime DEFAULT NULL COMMENT '更新时间',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `order_id` (`order_id`) USING BTREE,
  KEY `created` (`created`) USING BTREE,
  KEY `status` (`status`) USING BTREE,
  KEY `scheduling_status` (`scheduling_status`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=DYNAMIC COMMENT='运单表';
```

## 5.3. 揽收成功的消息

订单转运单的业务的触发点在于快递员的揽收成功，这个通过是通过消息传递的，之所以通过消息是为了减少系统间的耦合度。

### 5.3.1. 发送消息

快递员揽件成功后，发出消息，这个逻辑是在`chain-cloud-ms-web-courier`工程的`com.itheima.ms.web.courier.service.impl.TaskServiceImpl#pickup()`方法中实现的。如下：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662043261249-d3053650-76c4-4cc0-8df0-3291df27dc78.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_52%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

📚 消息的交换机名称、路由key均是在`chain-cloud-common`模块中的`Constants.MQ`常量类中定义的。

### 5.3.2. 消费消息

消息的消费是在`chain-cloud-ms-work-service`工程中的`com.itheima.ms.work.mq.CourierMQListener#listenCourierPickupMsg()`方法中完成。具体实现如下：

```
    /**
     * 快递员取件成功
     *
     * @param msg 消息
     */
    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.WORK_COURIER_PICKUP_SUCCESS),
            exchange = @Exchange(name = Constants.MQ.Exchanges.COURIER, type = ExchangeTypes.TOPIC),
            key = Constants.MQ.RoutingKeys.COURIER_PICKUP
    ))
    public void listenCourierPickupMsg(String msg) {
        log.info("接收到快递员取件成功的消息 >>> msg = {}", msg);
        //解析消息
        var courierMsg = JSONUtil.toBean(msg, CourierMsg.class);

        //订单转运单
        this.transportOrderService.orderToTransportOrder(courierMsg.getOrderId());

        //TODO 发送运单跟踪消息
    }
```

🔔 该消息监听中的交换机、路由key必须与上述消息发送的一致，否则接收不到消息。队列名唯一，不能与其他业务共用。

*发送运单跟踪消息的业务逻辑我们将在后面做实现，现在暂时不做实现。*

## 5.4. 生成运单号

对于运单号的生成有特殊的要求，格式：CC+13位数字，例如：CC1000000000760，对于这个需求，如果采用MP提供的雪花id生成是19位，是不能满足需求的，所以我们需要自己生成id，并且要确保唯一不能重复。

在这里我们采用美团的`Leaf`作为`id`生成服务，其源码托管于`GitHub`：

https://github.com/Meituan-Dianping/Leaf

这里有个美团的技术播客，专门介绍了`Leaf`：

https://tech.meituan.com/2017/04/21/mt-leaf.html

目前Leaf覆盖了美团点评公司内部金融、餐饮、外卖、酒店旅游、猫眼电影等众多业务线。在4C8G VM基础上，通过公司RPC方式调用，QPS压测结果近5w/s，TP999 1ms。

Leaf 提供两种生成的ID的方式（segment模式和snowflake模式），我们采用segment模式（号段）来生成运单号。

```
# get请求，获取到id
http://192.168.150.101:28838/api/segment/get/transport_order
```

### 5.4.1. 号段模式

号段模式采用的是基于MySQL数据生成id的，它并不是基于MySQL表中的自增长实现的，因为基于MySQL的自增长方案对于数据库的依赖太大了，性能不好，Leaf的号段模式是基于一张表来实现，每次获取一个号段，生成id时从内存中自增长，当号段用完后再去更新数据库表，如下：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662125471701-efa4b58f-ed17-4f2e-ab86-ae02921fac57.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_43%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

字段说明：

- biz_tag：业务标签，用来区分业务
- max_id：表示该biz_tag目前所被分配的ID号段的最大值
- step：表示每次分配的号段长度。如果把step设置得足够大，比如1000，那么只有当1000个号被消耗完了之后才会去重新读写一次数据库。
- description：描述
- update_time：更新时间

Leaf架构图：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662125788321-957ebc76-d65f-47d1-a1ca-f23bbb2428dd.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "图片来源：https://tech.meituan.com/2017/04/21/mt-leaf.html")

说明：test_tag在第一台Leaf机器上是1~1000的号段，当这个号段用完时，会去加载另一个长度为step=1000的号段，假设另外两台号段都没有更新，这个时候第一台机器新加载的号段就应该是3001~4000。同时数据库对应的biz_tag这条数据的max_id会从3000被更新成4000，更新号段的SQL语句如下：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662126115506-5eadff29-7017-4f71-9935-e00219ba518e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_43%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

Leaf 取号段的时机是在号段消耗完的时候进行的，也就意味着号段临界点的ID下发时间取决于下一次从DB取回号段的时间，并且在这期间进来的请求也会因为DB号段没有取回来，导致线程阻塞。如果请求DB的网络和DB的性能稳定，这种情况对系统的影响是不大的，但是假如取DB的时候网络发生抖动，或者DB发生慢查询就会导致整个系统的响应时间变慢。

Leaf为此做了优化，增加了双buffer优化。

当号段消费到某个点时就异步的把下一个号段加载到内存中。而不需要等到号段用尽的时候才去更新号段。这样做就可以很大程度上的降低系统的TP999指标。

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662126607917-aac97710-f0de-4e75-80da-0adbfe93d5c8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "双buffer原理，来自：https://tech.meituan.com/2017/04/21/mt-leaf.html")

采用双buffer的方式，Leaf服务内部有两个号段缓存区segment。当前号段已下发10%时，如果下一个号段未更新，则另启一个更新线程去更新下一个号段。当前号段全部下发完后，如果下个号段准备好了则切换到下个号段为当前segment接着下发，循环往复。

- 每个biz-tag都有消费速度监控，通常推荐segment长度设置为服务高峰期发号QPS（秒处理事务数）的600倍（10分钟），这样即使DB宕机，Leaf仍能持续发号10-20分钟不受影响。
- 每次请求来临时都会判断下个号段的状态，从而更新此号段，所以偶尔的网络抖动不会影响下个号段的更新。

### 5.4.2. 部署服务

我们只用到了号段的方式，并没有使用雪花方式，所以只需要创建数据库表即可，无需安装ZooKeeper。

Leaf官方是没有docker镜像的，我们将其进行了镜像制作，并且上传到阿里云仓库，可以直接下载使用。目前已经在101机器部署完成。

```
docker run \
-d \
-v /itcast/meituan-leaf/leaf.properties:/app/conf/leaf.properties \
--name meituan-leaf \
-p 28838:8080 \
--restart=always \
registry.cn-hangzhou.aliyuncs.com/itheima/meituan-leaf:1.0.1
```

```
leaf.name=leaf-server
leaf.segment.enable=true
leaf.jdbc.url=jdbc:mysql://192.168.150.101:3306/cc_leaf?useUnicode=true&characterEncoding=utf8&autoReconnect=true&allowMultiQueries=true&useSSL=false
leaf.jdbc.username=root
leaf.jdbc.password=123

leaf.snowflake.enable=false
#leaf.snowflake.zk.address=
#leaf.snowflake.port=
```

创建`cc_leaf`数据库脚本：

```
CREATE TABLE `leaf_alloc` (
  `biz_tag` varchar(128) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci NOT NULL DEFAULT '',
  `max_id` bigint NOT NULL DEFAULT '1',
  `step` int NOT NULL,
  `description` varchar(256) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci DEFAULT NULL,
  `update_time` timestamp NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
  PRIMARY KEY (`biz_tag`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

-- 插入运单号生成规划数据
INSERT INTO `leaf_alloc` (`biz_tag`, `max_id`, `step`, `description`, `update_time`) VALUES ('transport_order', 1000000000001, 100, 'Test leaf Segment Mode Get Id', '2022-07-07 11:32:16');
```

测试：

```
# transport_order 与 biz_tag字段的值相同
http://192.168.150.101:28838/api/segment/get/transport_order

#监控
http://192.168.150.101:28838/cache
```

### 5.4.3. 封装服务

在项目中，已经将Leaf集成到`chain-cloud-common`工程中，代码如下：

```
package com.itheima.chaincloud.common.service;

import cn.hutool.core.util.StrUtil;
import cn.hutool.http.HttpRequest;
import cn.hutool.http.HttpResponse;
import com.itheima.chaincloud.common.enums.IdEnum;
import com.itheima.chaincloud.common.exception.CCException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

/**
 * id服务，用于生成自定义的id
 *
 * @author zzj
 * @version 1.0
 */
@Service
public class IdService {

    @Value("${cc.id.leaf:}")
    private String leafUrl;

    /**
     * 生成自定义id
     *
     * @param idEnum id配置
     * @return id值
     */
    public String getId(IdEnum idEnum) {
        String idStr = this.doGet(idEnum);
        return idEnum.getPrefix() + idStr;
    }

    private String doGet(IdEnum idEnum) {
        if (StrUtil.isEmpty(this.leafUrl)) {
            throw new CCException("生成id，cc.id.leaf配置不能为空.");
        }
        //访问leaf服务获取id
        String url = StrUtil.format("{}/api/{}/get/{}", this.leafUrl, idEnum.getType(), idEnum.getBiz());
        //设置超时时间为10s
        HttpResponse httpResponse = HttpRequest.get(url)
                .setReadTimeout(10000)
                .execute();
        if (httpResponse.isOk()) {
            return httpResponse.body();
        }
        throw new CCException(StrUtil.format("访问leaf服务出错，leafUrl = {}, idEnum = {}", this.leafUrl, idEnum));
    }

}
```

```
package com.itheima.chaincloud.common.enums;

import lombok.Getter;

/**
 * @author zzj
 * @version 1.0
 */
public enum IdEnum implements BaseEnum {

    TRANSPORT_ORDER(1, "运单号", "transport_order", "segment", "CC");

    private final Integer code;
    private final String value;
    @Getter
    private final String biz; //业务名称
    @Getter
    private final String type; //类型：自增长（segment），雪花id（snowflake）
    @Getter
    private final String prefix;//id前缀

    IdEnum(Integer code, String value, String biz, String type, String prefix) {
        this.code = code;
        this.value = value;
        this.biz = biz;
        this.type = type;
        this.prefix = prefix;
    }

    @Override
    public Integer getCode() {
        return this.code;
    }

    @Override
    public String getValue() {
        return this.value;
    }

    @Override
    public String toString() {
        return "IdEnum{" + "code=" + code +
                ", value='" + value + '\'' +
                ", biz='" + biz + '\'' +
                ", type='" + type + '\'' +
                ", prefix='" + prefix + '\'' +
                '}';
    }
}
```

📚 **使用步骤：**

- 在配置文件中进行配置`cc.id.leaf`为： http://192.168.150.101:28838
- 在`Service`中注入`IdService`，调用`getId()`方法即可，例如：`idService.getId(IdEnum.TRANSPORT_ORDER)`

## 5.5. 编码实现

订单转运单的实现是在`chain-cloud-ms-work-service`微服务中完成。具体编码实现：

```
    // 订单转运单
    @Override
    @Transactional
    public TransportOrderEntity orderToTransportOrder(Long orderId) {
        //幂等性校验
        var transportOrderEntity = this.findByOrderId(orderId);
        if (ObjectUtil.isNotEmpty(transportOrderEntity)) {
            return transportOrderEntity;
        }

        //查询订单
        var detailByOrder = this.orderFeign.findDetailByOrderId(orderId);
        if (ObjectUtil.isEmpty(detailByOrder)) {
            throw new CCException(WorkExceptionEnum.ORDER_NOT_FOUND);
        }

        //校验货物的重量和体积数据
        var cargoDto = detailByOrder.getOrderDTO().getOrderCargoDto();
        if (ObjectUtil.isEmpty(cargoDto)) {
            throw new CCException(WorkExceptionEnum.ORDER_CARGO_NOT_FOUND);
        }

        //校验位置信息
        var orderLocationDTO = detailByOrder.getOrderLocationDTO();
        if (ObjectUtil.isEmpty(orderLocationDTO)) {
            throw new CCException(WorkExceptionEnum.ORDER_LOCATION_NOT_FOUND);
        }

        var sendAgentId = Convert.toLong(orderLocationDTO.getSendAgentId());//起始网点id
        var receiveAgentId = Convert.toLong(orderLocationDTO.getReceiveAgentId());//终点网点id

        //默认参与调度
        var isDispatch = true;
        TransportLineNodeDTO transportLineNodeDTO = null;
        if (ObjectUtil.equal(sendAgentId, receiveAgentId)) {
            //起点、终点是同一个网点，不需要规划路线，直接发消息生成派件任务即可
            isDispatch = false;
        } else {
            //根据起始机构规划运输路线
            transportLineNodeDTO = this.transportLineFeign.queryPathByDispatchMethod(sendAgentId, receiveAgentId);
            if (ObjectUtil.isEmpty(transportLineNodeDTO) || CollUtil.isEmpty(transportLineNodeDTO.getNodeList())) {
                throw new CCException(WorkExceptionEnum.TRANSPORT_LINE_NOT_FOUND);
            }
        }

        //创建新的运单对象
        var transportOrder = new TransportOrderEntity();

        transportOrder.setId(this.idService.getId(IdEnum.TRANSPORT_ORDER)); //设置id
        transportOrder.setOrderId(orderId);//订单ID
        transportOrder.setStartAgencyId(sendAgentId);//起始网点id
        transportOrder.setEndAgencyId(receiveAgentId);//终点网点id
        transportOrder.setCurrentAgencyId(sendAgentId);//当前所在机构id

        if (ObjectUtil.isNotEmpty(transportLineNodeDTO)) {
            transportOrder.setStatus(TransportOrderStatusEnum.CREATED);
            transportOrder.setSchedulingStatus(TransportOrderSchedulingStatusEnum.TO_BE_SCHEDULED);
            transportOrder.setNextAgencyId(transportLineNodeDTO.getNodeList().get(1).getId());//下一个机构id
            transportOrder.setTransportLine(JSONUtil.toJsonStr(transportLineNodeDTO));//完整的运输路线
        } else {
            //下个网点就是当前网点
            transportOrder.setNextAgencyId(sendAgentId);
            transportOrder.setStatus(TransportOrderStatusEnum.ARRIVED_END);
            transportOrder.setSchedulingStatus(TransportOrderSchedulingStatusEnum.SCHEDULED);
        }

        transportOrder.setTotalVolume(cargoDto.getVolume());//货品总体积，单位m^3
        transportOrder.setTotalWeight(cargoDto.getWeight());//货品总重量，单位kg
        transportOrder.setIsRejection(false); //默认非拒收订单

        var result = super.save(transportOrder);
        if (result) {
            if (isDispatch) {
                //发送消息到调度中心，进行调度
                this.sendTransportOrderMsgToDispatch(transportOrder);
            } else {
                //不需要调度 发送消息更新订单状态
                this.sendUpdateStatusMsg(ListUtil.toList(transportOrder.getId()), TransportOrderStatusEnum.ARRIVED_END);
                //不需要调度，发送消息生成派件任务
                this.sendDispatchTaskMsgToDispatch(transportOrder);
            }

            //发消息通知其他系统，运单已经生成
            var msg = TransportOrderMsg.builder()
                    .id(transportOrder.getId())
                    .orderId(transportOrder.getOrderId())
                    .created(DateUtil.current())
                    .build()
                    .toJson();
            this.mqFeign.sendMsg(Constants.MQ.Exchanges.TRANSPORT_ORDER_DELAYED,
                    Constants.MQ.RoutingKeys.TRANSPORT_ORDER_CREATE, msg, Constants.MQ.NORMAL_DELAY);

            return transportOrder;
        }
        //保存失败
        throw new CCException(WorkExceptionEnum.TRANSPORT_ORDER_SAVE_ERROR);
    }
```

## 5.6. 测试

测试订单转运单功能，需要启动所必须的一些服务，`base`、`oms`、`transport`服务，编写测试用例：

```
package com.itheima.ms.work.mq;

import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.common.vo.CourierMsg;
import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

import javax.annotation.Resource;


@SpringBootTest
class CourierMQListenerTest {

    @Resource
    private CourierMQListener courierMQListener;

    @Test
    void listenCourierTaskMsg() {
    }

    @Test
    void listenCourierPickupMsg() {
        var courierMsg = new CourierMsg();
        //目前只用到订单id
        courierMsg.setOrderId(1590586236289646594L);

        var msg = JSONUtil.toJsonStr(courierMsg);
        this.courierMQListener.listenCourierPickupMsg(msg);
    }
}
```

测试时，需要确保在cc_oms数据库中的sl_order、sl_order_cargo、sl_order_location表中有对应的订单数据。

如果没有数据，可以通过以下SQL插入测试数据或者通过用户端进行下单。

```
use `cc_oms`;
INSERT INTO `cc_order` (`id`, `trading_order_no`, `trading_channel`, `payment_method`, `payment_status`, `amount`, `refund`, `is_refund`, `order_type`, `pickup_type`, `create_time`, `member_id`, `receiver_member_id`, `receiver_province_id`, `receiver_city_id`, `receiver_county_id`, `receiver_address`, `receiver_address_id`, `receiver_name`, `receiver_phone`, `sender_province_id`, `sender_city_id`, `sender_county_id`, `sender_address`, `sender_address_id`, `sender_name`, `sender_phone`, `current_agency_id`, `estimated_arrival_time`, `mark`, `estimated_start_time`, `distance`, `status`, `created`, `updated`) VALUES (1590586236289646594, 0, '0', 1, 1, 12.00, 0.00, NULL, 1, 0, '2022-11-10 14:04:45', 1555110960890843137, NULL, 545532, 545533, 545763, '西华大道16号', 1575682056178180097, '吴思涵', '15645237852', 545532, 545533, 545669, '光华大道一段1666号', 1575763704869625857, '邓诗涵', '15745678521', 1024771753995515873, '2022-11-14 14:04:45', NULL, '2022-11-10 15:04:00', 11265, 23000, '2022-11-10 14:04:45', '2022-11-10 14:04:45');
INSERT INTO `cc_order` (`id`, `trading_order_no`, `trading_channel`, `payment_method`, `payment_status`, `amount`, `refund`, `is_refund`, `order_type`, `pickup_type`, `create_time`, `member_id`, `receiver_member_id`, `receiver_province_id`, `receiver_city_id`, `receiver_county_id`, `receiver_address`, `receiver_address_id`, `receiver_name`, `receiver_phone`, `sender_province_id`, `sender_city_id`, `sender_county_id`, `sender_address`, `sender_address_id`, `sender_name`, `sender_phone`, `current_agency_id`, `estimated_arrival_time`, `mark`, `estimated_start_time`, `distance`, `status`, `created`, `updated`) VALUES (1590586360180998146, 0, '0', 1, 1, 12.00, 0.00, NULL, 1, 0, '2022-11-10 14:05:15', 1555110960890843137, NULL, 545532, 545533, 545669, '光华大道一段1666号', 1575763704869625857, '邓诗涵', '15745678521', 545532, 545533, 545669, '光华大道一段1666号', 1575681460301799425, '李成百', '15812357412', 1024771753995515873, '2022-11-14 14:05:15', NULL, '2022-11-10 15:05:00', 1, 23000, '2022-11-10 14:05:15', '2022-11-10 14:05:15');
INSERT INTO `cc_order` (`id`, `trading_order_no`, `trading_channel`, `payment_method`, `payment_status`, `amount`, `refund`, `is_refund`, `order_type`, `pickup_type`, `create_time`, `member_id`, `receiver_member_id`, `receiver_province_id`, `receiver_city_id`, `receiver_county_id`, `receiver_address`, `receiver_address_id`, `receiver_name`, `receiver_phone`, `sender_province_id`, `sender_city_id`, `sender_county_id`, `sender_address`, `sender_address_id`, `sender_name`, `sender_phone`, `current_agency_id`, `estimated_arrival_time`, `mark`, `estimated_start_time`, `distance`, `status`, `created`, `updated`) VALUES (1590587504731062273, 0, '0', 1, 1, 18.00, 0.00, NULL, 2, 0, '2022-11-10 14:09:47', 1555110960890843137, NULL, 161792, 161793, 165026, '上海迪士尼度假区', 1590587449528274946, '吕奉先', '18512345678', 545532, 545533, 545669, '光华大道一段1666号', 1575763704869625857, '邓诗涵', '15745678521', 1024771753995515873, '2022-11-14 14:09:47', NULL, '2022-11-10 15:09:00', 1990898, 23000, '2022-11-10 14:09:47', '2022-11-10 14:09:47');

INSERT INTO `cc_order_cargo` (`id`, `order_id`, `tran_order_id`, `goods_type_id`, `name`, `unit`, `cargo_value`, `cargo_barcode`, `quantity`, `volume`, `weight`, `remark`, `total_volume`, `total_weight`, `created`, `updated`) VALUES (1590586236767797249, 1590586236289646594, NULL, '1552846618315661320', '单肩包', NULL, NULL, NULL, 1, 1.0000000000, 1.0000000000, NULL, 1.0000000000, 1.0000000000, '2022-11-10 14:04:45', '2022-11-10 14:04:45');
INSERT INTO `cc_order_cargo` (`id`, `order_id`, `tran_order_id`, `goods_type_id`, `name`, `unit`, `cargo_value`, `cargo_barcode`, `quantity`, `volume`, `weight`, `remark`, `total_volume`, `total_weight`, `created`, `updated`) VALUES (1590586360294244354, 1590586360180998146, NULL, '1552846618315661321', '项链', NULL, NULL, NULL, 1, 1.0000000000, 1.0000000000, NULL, 1.0000000000, 1.0000000000, '2022-11-10 14:05:15', '2022-11-10 14:05:15');
INSERT INTO `cc_order_cargo` (`id`, `order_id`, `tran_order_id`, `goods_type_id`, `name`, `unit`, `cargo_value`, `cargo_barcode`, `quantity`, `volume`, `weight`, `remark`, `total_volume`, `total_weight`, `created`, `updated`) VALUES (1590587504747839490, 1590587504731062273, NULL, '1552846618315661323', '跑步鞋', NULL, NULL, NULL, 1, 1.0000000000, 1.0000000000, NULL, 1.0000000000, 1.0000000000, '2022-11-10 14:09:47', '2022-11-10 14:09:47');

INSERT INTO `cc_order_location` (`id`, `order_id`, `send_location`, `receive_location`, `send_agent_id`, `receive_agent_id`, `status`, `created`, `updated`) VALUES (1590586238537793537, 1590586236289646594, '103.960686,30.671626', '104.034504,30.721027', '1024771753995515873', '1024771466287232801', '1', '2022-11-10 14:04:46', '2022-11-10 14:04:46');
INSERT INTO `cc_order_location` (`id`, `order_id`, `send_location`, `receive_location`, `send_agent_id`, `receive_agent_id`, `status`, `created`, `updated`) VALUES (1590586360315215874, 1590586360180998146, '103.960686,30.671626', '103.960686,30.671626', '1024771753995515873', '1024771753995515873', '1', '2022-11-10 14:05:15', '2022-11-10 14:05:15');
INSERT INTO `cc_order_location` (`id`, `order_id`, `send_location`, `receive_location`, `send_agent_id`, `receive_agent_id`, `status`, `created`, `updated`) VALUES (1590587504756228097, 1590587504731062273, '103.960686,30.671626', '121.661735,31.141333', '1024771753995515873', '1024981295454874273', '1', '2022-11-10 14:09:47', '2022-11-10 14:09:47');
```

测试结果，运单已经写入到了`cc_transport_order`表中：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780546125642-10f2df7c-eac0-477f-9e26-0f2e52d23fff.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 6. 合并运单

## 6.1. 实现分析

### 6.1.1. 场景分析

运单在运输过程中，虽然快件的起点与终点都不一定相同，但是在中间转运环节有一些运输节点是相同的，例如：

```
运单1：
A → B → C → D

运单2：
A → B → C → E
```

可以发现：

```
A → B
B → C
```

这两段运输路径完全相同。

因此在调度中心看来：

```
运单1
运单2
```

可以先合并处理，再进行后续运输安排。

这样能够减少车辆空载率，提高运输资源利用率。

### 6.1.2. 合并运单面临的问题

对于同一条运输线路：

```
当前网点 → 下一网点
```

可能同时存在大量待调度运单。

例如：

```
A → B

CC1001
CC1002
CC1003
CC1004
...
```

调度中心需要持续从这些运单中选择合适的运单进行调度。

因此需要解决三个问题：

#### 6.1.2.1. 问题一：如何按照线路分类存储？

不同线路之间不能互相影响。

例如：

```
A → B

A → C

B → D
```

应分别存储。

#### 6.1.2.2. 问题二：如何快速获取待调度运单？

调度中心需要频繁读取待调度运单。

**要求：**

- 读取效率高
- 删除效率高

#### 6.1.2.3. 问题三：如何体现优先级？

现实场景中：

```
重量不同
体积不同
等待时间不同
```

调度优先级也不同。

例如：

```
CC1001 score=0.95
CC1002 score=0.60
CC1003 score=0.82
```

显然，`CC1001`应该优先调度。

### 6.1.3. 数据结构选择

根据以上需求，需要一种数据结构具备以下能力：

1. 支持按照线路分类存储
2. 支持自动排序
3. 支持快速获取最高优先级数据
4. 支持删除已处理数据

**所以，Redis 的 ZSet（有序集合）天然满足这些需求。**

📚 **ZSet特点**

每个元素包含：

- value
- score

例如：

- CC1001 0.95
- CC1002 0.60
- CC1003 0.82

Redis 会自动按照 score 排序。

### 6.1.4. Redis存储设计

按照线路维度构建 ZSet。

**Key设计**

DISPATCH_ZSET_{startId}_{endId}

例如：

DISPATCH_ZSET_100280_90001

表示：

100280 → 90001

线路上的待调度运单。

---

**Value设计**

存储运单信息：

{  
"transportOrderId":"CC1001",  
"totalWeight":30,  
"totalVolume":2.5  
}

---

**Score设计**

存储优先级分数：

0.95  
0.82  
0.60

分数越大：

优先级越高

### 6.1.5. 优先级得分的设计

优先级得分的计算，因为是比较复杂的，并且需要考虑的因素也比较多，所以我们采用AI来进行计算。

优先级由两部分组成：

AI评分 + 等待时间评分

计算公式：

FinalScore = 0.8 × AIScore + 0.2 × WaitScore

之所以考虑加入等待时间的得分，是为了防止小订单或低优先级订单长期排不到调度，这样既保证运输效率，又可以使等待过久的订单不会饿死。

📚 其实这是一种 **Hybrid Scoring** 思想的设计，本质上是将多个不同维度的评分信号进行加权融合，而不是依赖单一指标做决策。

在这个方案中，最终得分由 AIScore 和 WaitScore 共同构成，其中 AIScore 反映任务本身的智能评估结果，而 WaitScore 用于刻画等待时间或排队成本，从而避免系统过度偏向“质量最优”而忽略“时效最优”。

通过类似 FinalScore = 0.8 × AIScore + 0.2 × WaitScore 的加权方式，可以在效果与效率之间取得平衡，使得调度策略既保证整体服务质量，又能提升长时间等待任务的处理优先级，实现一种更稳健的多目标优化思路。

## 6.2. 整体流程

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780561001422-155f7e55-efd8-475c-a917-cf11c685b3c4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 6.3. 代码实现

在 `chain-cloud-ms-dispatch-service` 模块中编写代码。

```
package com.itheima.ms.dispatch.mq;

import cn.hutool.core.convert.Convert;
import cn.hutool.core.util.ObjectUtil;
import cn.hutool.core.util.StrUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.aigc.AIGCFeign;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.ms.dispatch.dto.DispatchMsgDTO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.data.redis.core.StringRedisTemplate;
import org.springframework.stereotype.Component;

import java.util.Map;

/**
 * 对于待调度运单消息的处理
 * 核心职责：
 * 1. 消费MQ中的运单消息
 * 2. 做幂等控制（防止重复消费）
 * 3. 调用AI服务计算优先级
 * 4. 将运单写入Redis ZSet，实现优先级排序
 * 👉 本类是"智能调度系统"的入口
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class TransportOrderDispatchMQListener {

    private final StringRedisTemplate stringRedisTemplate;
    private final AIGCFeign aigcFeign;

    /**
     * MQ监听方法
     * <p>
     * 整体流程：
     * MQ消息 → 幂等校验 → AI评分 → 写入ZSet排序
     */
    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.DISPATCH_MERGE_TRANSPORT_ORDER),
            exchange = @Exchange(
                    name = Constants.MQ.Exchanges.TRANSPORT_ORDER_DELAYED,
                    type = ExchangeTypes.TOPIC,
                    delayed = Constants.MQ.DELAYED
            ),
            key = Constants.MQ.RoutingKeys.JOIN_DISPATCH
    ))
    public void listenDispatchMsg(String msg) {

        // ================== 1. 消息解析 ==================
        // MQ传入JSON字符串 → 转DTO对象
        // 示例：
        // {"transportOrderId":"CC1000000000560","currentAgencyId":100280,"nextAgencyId":90001,"totalWeight":3.5,"totalVolume":2.1,"created":1652337676330}
        log.info("接收到新运单的消息 >>> msg = {}", msg);

        var dispatchMsgDTO = JSONUtil.toBean(msg, DispatchMsgDTO.class);
        if (ObjectUtil.isEmpty(dispatchMsgDTO)) {
            return; // 防御性校验，避免空指针
        }

        // ================== 2. 提取关键字段 ==================
        // 用于标识一条运输线路（起点→终点）
        var startId = dispatchMsgDTO.getCurrentAgencyId();
        var endId = dispatchMsgDTO.getNextAgencyId();
        var transportOrderId = dispatchMsgDTO.getTransportOrderId();

        // ================== 3. 幂等控制（非常关键） ==================
        var setRedisKey = this.getSetRedisKey(startId, endId);
        var setOps = this.stringRedisTemplate.boundSetOps(setRedisKey);

        var count = setOps.add(transportOrderId);
        if (ObjectUtil.equals(count, 0L)) {
            // 已存在，说明是重复消息，直接丢弃
            return;
        }

        try {
            // ================== 4. 构建优先级队列（ZSet） ==================
            var zSetRedisKey = this.getZSetRedisKey(startId, endId);
            var zSetOps = this.stringRedisTemplate.boundZSetOps(zSetRedisKey);

            // 当前线路订单数量（作为AI特征）
            // 👉 注意：这里每次都会访问Redis，有一定性能开销
            var score = this.getScore(dispatchMsgDTO, Convert.toLong(zSetOps.size(), 0L));

            // ================== 5. 写入ZSet ==================
            // 将运单按score排序存储
            zSetOps.add(msg, score);
        } catch (Exception e) {
            // ================== 6. 幂等回滚（非常关键） ==================
            setOps.remove(transportOrderId);

            // 抛异常 → MQ可能重试（多次失败后会进入死信队列）
            throw new RuntimeException(e);
        }
    }

    /**
     * 构建ZSet Key（按线路隔离）
     */
    public String getZSetRedisKey(Long startId, Long endId) {
        return StrUtil.format("DISPATCH_ZSET_{}_{}", startId, endId);
    }

    /**
     * 构建幂等Set Key
     */
    public String getSetRedisKey(Long startId, Long endId) {
        return StrUtil.format("DISPATCH_SET_{}_{}", startId, endId);
    }

    /**
     * 计算运单优先级（核心逻辑）
     * <p>
     * 设计思路：
     * 👉 AI评分 + 规则补偿（等待时间）
     * <p>
     * 为什么要混合？
     * - AI可能不稳定
     * - 小订单可能长期排不到（饿死问题）
     */
    private Double getScore(DispatchMsgDTO dto, Long count) {
        // TODO AI计算得分暂不实现
        // 只按等待时间排序
        return this.getWaitScore(dto);
    }

    /**
     * 等待时间评分（防止订单饿死）
     * <p>
     * 使用指数函数：
     * score = 1 - e^(-t)
     * <p>
     * 特点：
     * - 前期增长快（短时间也能提升优先级）
     * - 后期趋于1（不会无限增长）
     * - 平滑（避免硬截断）
     */
    private double getWaitScore(DispatchMsgDTO dto) {
        // 当前等待时间（毫秒）
        long waitTime = System.currentTimeMillis() - dto.getCreated();

        // 转换为平滑增长的0~1分数
        return 1 - Math.exp(-waitTime / 3600000.0);
    }

}
```

`getWaitScore` 是一个 **指数增长方法**，把等待时间平滑地映射到 [0,1] 的分数上：

- 短时间内，分数快速上升 → 确保新订单能尽快被处理
- 长时间后，分数接近 1 → 防止订单长期饿死
- 易于与 AI 优先级分数结合（可直接加权）

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780564561994-79d6e5f2-573c-46c6-b746-64db31a5d81a.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_55%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

- 0 分钟 → score ≈ 0
- 10 分钟 → score ≈ 0.15
- 30 分钟 → score ≈ 0.39
- 60 分钟 → score ≈ 0.63
- 120 分钟 → score ≈ 0.86

可以看到曲线初期上升快，后期趋于 1，非常符合“防止订单饿死”的设计思想。

## 6.4. 测试

将`chain-cloud-ms-dispatch-service`服务启动后，观察RabbitMQ服务，发现`cc.queue.dispatch.mergeTransportOrder`队列已经绑定到`cc.exchange.topic.transportOrder.delayed`交换机。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780573502310-db8ddb4c-4005-46ee-bcf6-c74399ffc254.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

测试方法：

在`work`微服务中的测试用例进行订单转运单的操作，让其发出消息，在dispatch微服务中进行断点跟踪，最终数据存储到了redis：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780573885284-1be26d8c-8df5-4b21-bc01-8d56789fd5a4.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_21%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780573902907-fc27d4ff-42c1-41a3-8a91-be1c63d6d668.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780573921106-bf46a8af-205c-4422-819c-0efa12b508f3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到，已经有运单数据写到Redis中了。

# 7. AI算得分

## 7.1. 为什么需要AI算得分

在前面的实现中，我们设计了优先级得分的计算公式：

```
FinalScore = 0.8 × AIScore + 0.2 × WaitScore
```

其中 `WaitScore` 已通过指数函数 `1 - e^(-t)` 实现，但仅靠等待时间排序存在明显不足：

| 问题    | 说明                         |
| ----- | -------------------------- |
| 维度单一  | 只考虑等待时间，忽略了重量、体积、线路繁忙程度等因素 |
| 不够智能  | 大客户的高价值订单无法获得更高优先级         |
| 缺乏预测性 | 无法提前识别可能需要优先处理的订单          |

**AI算分的核心价值**：通过机器学习模型综合多个维度的特征，输出一个 0~1 的优先级分数，让"重要且紧急"的订单得到优先调度。

## 7.2. 系统设计

### 7.2.1. 整体架构

![](https://cdn.nlark.com/yuque/0/2026/svg/27683667/1780576906601-f6b31280-b73d-4130-ab49-c04a0a8d74fd.svg)

### 7.2.2. 与快递员调度的区别

在前面学习的快递员调度，是采用 **LLM + XGBoost 混合架构**——LLM 负责理解需求、调用工具、决策选人，XGBoost 负责概率预测。

而运输订单优先级评分是一个**纯数值计算**问题，不需要语义理解。因此本场景采用 **纯 XGBoost 模型直接打分**，不经过 LLM：

| 维度  | 快递员调度            | 运输订单评分            |
| --- | ---------------- | ----------------- |
| 架构  | LLM + XGBoost 混合 | 纯 XGBoost 模型      |
| 输入  | 快递员特征（文本+数值）     | 运单特征（纯数值）         |
| 输出  | 选人决策 + 原因        | 0~1 优先级分数         |
| 延迟  | 秒级（LLM 推理）       | 毫秒级（模型推理）         |
| 复杂度 | 高（工具调用、Agent 编排） | 低（直接调用 Predictor） |

### 7.2.3. 模型设计

使用 **XGBoost 二分类器** ，预测运输订单是否为"高优先级"：

**特征定义**：

| 特征                  | 类型    | 说明                     |
| ------------------- | ----- | ---------------------- |
| `total_weight`      | float | 订单总重量 (kg)             |
| `total_volume`      | float | 订单总体积 (m³)             |
| `wait_time`         | float | 等待时间（秒，由 created 实时计算） |
| `route_order_count` | int   | 当前线路的订单数量              |

**标签定义**：

| 标签  | 含义    | 业务规则                                  |
| --- | ----- | ------------------------------------- |
| 0   | 普通优先级 | 等待时间 ≤ 30分钟 且 非大单                     |
| 1   | 高优先级  | 等待时间 > 30分钟 或 (重量 > 30kg 且 线路订单 > 20) |

💡 **AIScore 就是模型输出的"高优先级概率"** `predict_proba(features)[1]`，取值 0~1，值越大代表优先级越高。

## 7.3. 模拟数据生成

### 7.3.1. 为什么要用模拟数据？

你可能会问：**"用随机生成的假数据训练模型，这不是自欺欺人吗？真实项目也这么干？"**

答案是：**是的，真实项目在早期阶段正是这样做的。** 原因有三：

**原因一：冷启动问题**

任何 ML 项目在上线前都没有标注数据。系统还没上线，哪来的真实运单评分记录？但模型又不能等到上线后再训练——那样上线第一天就是"盲调"。所以**先用业务专家的经验规则生成模拟数据，训练出初始模型，让系统从第一天就能正常工作。**

---

**原因二：通过真实数据不断迭代**

模拟数据只是起点。系统上线后，真实的运单数据不断产生，调度决策的结果（比如某个评分高的订单是否真的被优先调度了）会被记录下来，形成真实的训练数据。团队会用这些真实数据**定期重训练模型**，模拟数据的权重逐渐降低，真实数据的权重逐渐上升。

```
第1周：模型 = 100% 模拟数据
第1月：模型 = 70% 模拟数据 + 30% 真实数据
第3月：模型 = 20% 模拟数据 + 80% 真实数据
第6月：模型 = 100% 真实数据（模拟数据完全退役）
```

---

**原因三：这是行业标准实践**

主流的 ML 项目（推荐系统、风控模型、广告点击率预估等）在早期阶段都使用**基于规则的模拟数据**：

- 初期：业务专家定义规则 → 生成模拟数据 → 训练初始模型
- 中期：真实数据积累到一定量 → 混合训练
- 成熟期：完全替换为真实数据

💡 **一句话总结**：模拟数据是"种子"，真实数据是"果实"。先种下种子让系统转起来，再用收获的果实培育更好的模型。没有种子，永远不会有果实。

### 7.3.2. 生成脚本

```
import random
import pandas as pd
import time


def generate_sample(n=5000):
    """
    生成运输订单优先级训练数据集

    该函数模拟生成用于训练运输订单调度优先级模型的样本数据。
    根据业务规则，优先级主要由等待时间和订单规模决定。

    参数:
        n (int): 需要生成的样本数量，默认为5000

    返回:
        pd.DataFrame: 包含以下字段的数据框
            - total_weight: 订单总重量(kg)
            - total_volume: 订单总体积(m³)
            - wait_time: 等待时间(秒)
            - route_order_count: 当前线路的订单数量
            - label: 优先级标签(0:普通, 1:高优先级)
    """
    data = []
    now = int(time.time())

    for _ in range(n):
        # 生成订单基础信息
        total_weight = random.uniform(1, 50)  # 订单重量: 1-50kg
        total_volume = random.uniform(0.5, 10)  # 订单体积: 0.5-10m³

        # 创建时间（模拟过去1小时内产生的订单）
        created = now - random.randint(0, 3600)

        # 计算等待时间（当前时间 - 创建时间）
        wait_time = now - created

        # 当前线路订单数（模拟线路繁忙程度）
        route_order_count = random.randint(1, 50)

        # ====== 优先级标签规则 ======
        # 业务规则：
        # 1. 等待时间超过30分钟(1800秒)的订单自动标记为高优先级
        # 2. 重量超过30kg且当前线路订单数超过20个的订单标记为高优先级
        # 3. 其他情况标记为普通优先级
        label = 0
        if wait_time > 1800 or (total_weight > 30 and route_order_count > 20):
            label = 1

        # 构建样本数据
        data.append({
            "total_weight": total_weight,
            "total_volume": total_volume,
            "wait_time": wait_time,
            "route_order_count": route_order_count,
            "label": label
        })

    return pd.DataFrame(data)


if __name__ == "__main__":
    # 生成10000个训练样本
    df = generate_sample(10000)

    # 保存到CSV文件用于模型训练
    df.to_csv("train_data.csv", index=False)
    print("数据生成完成")
```

运行后生成 10000 条训练数据，保存为 `train_data.csv`。内容类似：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780577461277-15f23bfc-7a0e-46cd-883b-f9200e233003.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_36%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

```
# CSV 字段说明：
# - total_weight:      订单总重量(kg)
# - total_volume:      订单总体积(m³)
# - wait_time:         等待时间(秒)
# - route_order_count: 当前线路订单数量
# - label:             优先级标签(0=普通, 1=高优先级)
```

## 7.4. 模型训练

### 7.4.1. 训练脚本

```
import pandas as pd
from xgboost import XGBClassifier
from sklearn.model_selection import train_test_split
from sklearn.metrics import accuracy_score
import joblib


# ====== 运输订单优先级预测模型训练 ======
# 该模块用于训练一个XGBoost分类器，预测运输订单的优先级
# 优先级用于指导调度系统决定订单处理的先后顺序

# 读取训练数据
df = pd.read_csv("../data/train_data.csv")

# 定义特征列
features = [
    "total_weight",        # 订单总重量(kg)
    "total_volume",        # 订单总体积(m³)
    "wait_time",          # 等待时间(秒)
    "route_order_count"   # 当前线路订单数量
]

# 准备训练数据
X = df[features]  # 特征矩阵
y = df["label"]   # 标签(0:普通优先级, 1:高优先级)

# 切分训练集和测试集
# test_size=0.2 表示20%的数据用于测试，80%用于训练
# random_state=42 确保每次运行结果一致
X_train, X_test, y_train, y_test = train_test_split(
    X, y, test_size=0.2, random_state=42
)

# 初始化XGBoost分类器
model = XGBClassifier(
    n_estimators=100,     # 树的数量
    max_depth=4,          # 树的最大深度
    learning_rate=0.1,    # 学习率
    eval_metric="logloss" # 评估指标：对数损失，让模型学会输出更靠谱的概率值
)

# 训练模型
print("开始训练模型...")
model.fit(X_train, y_train)

# 在测试集上评估模型性能
y_pred = model.predict(X_test)
acc = accuracy_score(y_test, y_pred)
print("Accuracy:", acc)

# 保存训练好的模型到文件
# 模型文件将用于后续的预测服务
joblib.dump(model, "transport_order_model.pkl")

print("模型训练完成并保存")
```

运行测试，输出示例：

```
开始训练模型...
Accuracy: 0.9995
模型训练完成并保存
```

训练完成后，当前目录下会生成 `transport_order_model.pkl` 模型文件。

可以看到基于简单的业务规则生成的模拟数据，XGBoost 就能达到 99%+ 的准确率——这说明**特征设计合理时，即使数据量不大，XGBoost 也能学到有效的判断逻辑**。

## 7.5. 封装预测器

### 7.5.1. 预测器实现

```
"""
运输订单调度预测器

该类负责加载、管理和使用XGBoost模型进行运输订单优先级预测。
主要功能包括：
1. 自动加载已训练的模型或触发训练流程
2. 提供模型预测接口
3. 支持批量和单个样本预测
"""

import os
import time
import joblib
import pandas as pd
from typing import List, Union, Dict, Any
from xgboost import XGBClassifier
from config import logger

class TransportOrderDispatchPredictor:
    """运输订单调度预测器

    该类负责加载、管理和使用XGBoost模型进行运输订单优先级预测。
    主要功能包括：
    1. 自动加载已训练的模型或触发训练流程
    2. 提供模型预测接口
    3. 支持批量和单个样本预测
    """

    def __init__(self, model_path: str = "transport_order_model.pkl", data_path: str = "../data/train_data.csv"):
        """
        初始化运输订单调度预测器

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

        # 特征列定义
        self.feature_columns = [
            "total_weight",        # 订单总重量(kg)
            "total_volume",        # 订单总体积(m³)
            "wait_time",          # 等待时间(秒)
            "route_order_count"   # 当前线路订单数量
        ]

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
            # 切换到当前目录以正确执行训练脚本
            original_cwd = os.getcwd()
            os.chdir(os.path.dirname(os.path.abspath(__file__)))

            # 直接执行训练脚本
            # 注意：这里会执行train.py中的所有代码，包括模型训练和保存
            exec(open("train.py").read())

            # 训练完成后重新加载模型
            if os.path.exists(self.model_path):
                self.model = joblib.load(self.model_path)
                logger.info("新模型训练并加载成功")
            else:
                raise FileNotFoundError("训练完成后未找到模型文件")

            # 恢复原始工作目录
            os.chdir(original_cwd)

        except Exception as e:
            logger.error(f"模型训练失败: {e}")
            raise RuntimeError(f"无法训练模型: {e}")

    def predict(self, features: Union[List[float], Dict[str, float], pd.DataFrame]) -> Union[int, List[int]]:
        """
        预测运输订单的优先级

        Args:
            features: 输入特征，支持以下格式：
                - List[float]: [total_weight, total_volume, wait_time, route_order_count]
                - Dict[str, float]: {'total_weight': x, 'total_volume': x, 'created': timestamp, 'route_order_count': x}
                - pd.DataFrame: 包含特征列的数据框

        Returns:
            预测结果：
                - 单个样本返回 int (0=普通优先级, 1=高优先级)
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
            X = pd.DataFrame([features], columns=self.feature_columns)
            prediction = self.model.predict(X)[0]
            return int(prediction)

        elif isinstance(features, dict):
            # 单个样本的字典格式
            required_keys = ["total_weight", "total_volume", "route_order_count"]

            # 检查必需的特征键
            if not all(key in features for key in required_keys):
                raise ValueError(f"字典必须包含所有必需的特征: {required_keys}")

            # 处理时间戳，计算等待时间
            if "created" in features:
                wait_time = int(time.time()) - features["created"]
            else:
                # 如果没有提供created，假设wait_time为0
                wait_time = 0

            feature_values = [
                features["total_weight"],
                features["total_volume"],
                wait_time,
                features["route_order_count"]
            ]

            X = pd.DataFrame([feature_values], columns=self.feature_columns)
            prediction = self.model.predict(X)[0]
            return int(prediction)

        elif isinstance(features, pd.DataFrame):
            # DataFrame格式（支持批量预测）
            required_columns = self.feature_columns.copy()

            # 如果DataFrame中包含created列，需要计算wait_time
            if "created" in features.columns:
                now = int(time.time())
                features = features.copy()  # 避免修改原始DataFrame
                features["wait_time"] = now - features["created"]

            if not all(col in features.columns for col in required_columns):
                raise ValueError(f"DataFrame必须包含所有必需的特征列: {required_columns}")

            X = features[required_columns]
            predictions = self.model.predict(X)
            return [int(pred) for pred in predictions]

        else:
            raise ValueError(
                "不支持的特征格式。请使用: "
                "1) List[float]: [total_weight, total_volume, wait_time, route_order_count] "
                "2) Dict[str, float]: {'total_weight': x, 'total_volume': x, 'created': timestamp, 'route_order_count': x} "
                "3) pd.DataFrame: 包含必需特征列的数据框"
            )

    def predict_proba(self, features: Union[List[float], Dict[str, float], pd.DataFrame]) -> Union[List[float], List[List[float]]]:
        """
        预测运输订单的优先级概率

        Args:
            features: 输入特征（格式同predict方法）

        Returns:
            概率预测结果：
                - 单个样本返回 [prob_normal, prob_high]
                - 多个样本返回 [[prob_normal, prob_high], ...]
        """
        if self.model is None:
            raise RuntimeError("模型未加载，请先调用_load_or_train_model()")

        # 处理不同的输入格式（与predict方法类似）
        if isinstance(features, list) and len(features) == 4:
            X = pd.DataFrame([features], columns=self.feature_columns)
            proba = self.model.predict_proba(X)[0]
            return proba.tolist()

        elif isinstance(features, dict):
            required_keys = ["total_weight", "total_volume", "route_order_count"]

            # 检查必需的特征键
            if not all(key in features for key in required_keys):
                raise ValueError(f"字典必须包含所有必需的特征: {required_keys}")

            # 处理时间戳，计算等待时间
            if "created" in features:
                wait_time = int(time.time()) - features["created"]
            else:
                # 如果没有提供created，假设wait_time为0
                wait_time = 0

            feature_values = [
                features["total_weight"],
                features["total_volume"],
                wait_time,
                features["route_order_count"]
            ]

            X = pd.DataFrame([feature_values], columns=self.feature_columns)
            proba = self.model.predict_proba(X)[0]
            return proba.tolist()

        elif isinstance(features, pd.DataFrame):
            required_columns = self.feature_columns.copy()

            # 如果DataFrame中包含created列，需要计算wait_time
            if "created" in features.columns:
                now = int(time.time())
                features = features.copy()  # 避免修改原始DataFrame
                features["wait_time"] = now - features["created"]

            if not all(col in features.columns for col in required_columns):
                raise ValueError(f"DataFrame必须包含所有必需的特征列: {required_columns}")

            X = features[required_columns]
            probabilities = self.model.predict_proba(X)
            return probabilities.tolist()

        else:
            raise ValueError(
                "不支持的特征格式。请使用: "
                "1) List[float]: [total_weight, total_volume, wait_time, route_order_count] "
                "2) Dict[str, float]: {'total_weight': x, 'total_volume': x, 'created': timestamp, 'route_order_count': x} "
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
                "data_path": self.data_path,
                "feature_columns": self.feature_columns
            }

        return {
            "status": "已加载",
            "model_path": self.model_path,
            "data_path": self.data_path,
            "model_type": type(self.model).__name__,
            "feature_columns": self.feature_columns,
            "n_estimators": getattr(self.model, "n_estimators", None),
            "max_depth": getattr(self.model, "max_depth", None),
            "learning_rate": getattr(self.model, "learning_rate", None)
        }

    def score(self, data: Dict[str, Any]) -> Dict[str, float]:
        """
        FastAPI接口兼容的评分方法

        Args:
            data: 输入数据字典，格式如下：
                {
                    "total_weight": 10,
                    "total_volume": 2,
                    "created": 1710000000,
                    "route_order_count": 20
                }

        Returns:
            包含分数的字典：{"score": 0.85}
        """
        try:
            # 使用predict_proba获取高优先级的概率
            probability = self.predict_proba(data)
            # 返回高优先级（类别1）的概率作为分数
            score = probability[1]  # probability[0]是普通优先级，probability[1]是高优先级

            return {"score": float(score)}

        except Exception as e:
            logger.error(f"评分失败: {e}")
            raise


def test():
    """
    演示TransportOrderDispatchPredictor的使用

    该函数展示了如何：
    1. 初始化运输订单调度预测器
    2. 进行单个样本预测
    3. 进行批量样本预测
    4. 获取模型信息
    """
    logger.info("=== 运输订单调度预测模型测试 ===")

    try:
        # 1. 初始化运输订单调度预测器
        logger.info("\n1. 初始化运输订单调度预测器...")
        predictor = TransportOrderDispatchPredictor()

        # 2. 获取模型信息
        logger.info("\n2. 模型信息:")
        model_info = predictor.get_model_info()
        for key, value in model_info.items():
            logger.info(f"   {key}: {value}")

        # 3. 单个样本预测（列表格式）
        logger.info("\n3. 单个样本预测（列表格式）:")
        sample_list = [10.5, 2.3, 3600, 15]  # 10.5kg重量，2.3m³体积，1小时等待，15个线路订单
        prediction = predictor.predict(sample_list)
        probability = predictor.predict_proba(sample_list)
        logger.info(f"   输入特征: {sample_list}")
        logger.info(f"   预测结果: {prediction} ({'高优先级' if prediction == 1 else '普通优先级'})")
        logger.info(f"   概率分布: 普通={probability[0]:.3f}, 高优先级={probability[1]:.3f}")

        # 4. 单个样本预测（字典格式，包含时间戳）
        logger.info("\n4. 单个样本预测（字典格式，包含时间戳）:")
        current_time = int(time.time())
        sample_dict = {
            "total_weight": 5.2,
            "total_volume": 1.1,
            "created": current_time - 7200,  # 2小时前创建
            "route_order_count": 8
        }
        prediction = predictor.predict(sample_dict)
        probability = predictor.predict_proba(sample_dict)
        logger.info(f"   输入特征: {sample_dict}")
        logger.info(f"   预测结果: {prediction} ({'高优先级' if prediction == 1 else '普通优先级'})")
        logger.info(f"   概率分布: 普通={probability[0]:.3f}, 高优先级={probability[1]:.3f}")

        # 5. 使用score方法（FastAPI接口格式）
        logger.info("\n5. FastAPI接口格式评分:")
        score_result = predictor.score(sample_dict)
        logger.info(f"   评分结果: {score_result}")

        # 6. 批量样本预测（DataFrame格式）
        logger.info("\n6. 批量样本预测（DataFrame格式）:")
        samples_df = pd.DataFrame({
            "total_weight": [8.5, 15.2, 3.1, 20.8],
            "total_volume": [1.8, 3.5, 0.9, 4.2],
            "created": [current_time - 1800, current_time - 3600, current_time - 900, current_time - 5400],
            "route_order_count": [12, 25, 6, 30]
        })
        predictions = predictor.predict(samples_df)
        probabilities = predictor.predict_proba(samples_df)

        logger.info("   批量预测结果:")
        for i, (pred, prob) in enumerate(zip(predictions, probabilities)):
            priority = "高优先级" if pred == 1 else "普通优先级"
            logger.info(f"     样本{i+1}: {priority} (概率: 高优先级={prob[1]:.3f})")

        logger.info("\n=== 测试完成 ===")

    except Exception as e:
        logger.error(f"测试过程中发生错误: {e}")
        import traceback
        logger.error(f"错误详情: {traceback.format_exc()}")


# 设置全局的预测对象
transport_order_dispatch_predictor = TransportOrderDispatchPredictor()

if __name__ == "__main__":
    test()
```

预测器在初始化时**自动检测模型文件**，如果不存在则自动触发训练，确保服务启动即可用。

```
from .TransportOrderDispatchPredictor import transport_order_dispatch_predictor
```

### 7.5.2. 关键方法详解：score

`score()` 方法是最核心的接口——Agent 和 Java 端最终调用的就是这个方法：

```
def score(self, data: Dict[str, Any]) -> Dict[str, float]:
    """
    输入示例：
    {
        "total_weight": 10,
        "total_volume": 2,
        "created": 1710000000,
        "route_order_count": 20
    }

    返回示例：
    {"score": 0.85}
    """
    probability = self.predict_proba(data)
    score = probability[1]  # probability[0]=普通, [1]=高优先级
    return {"score": float(score)}
```

💡 注意：输入中传入的是 `created` 时间戳，预测器内部会实时计算 `wait_time = now - created`，确保评分反映最新的等待时间。

## 7.6. 实现 TransportOrderDispatchAgent

### 7.6.1. 代码实现

```
from dataclasses import dataclass
from typing import Optional, Dict, Any

from agent.BaseAgent import *
from agent.dispatch.transport_order.model import transport_order_dispatch_predictor
from util import JsonUtil

@dataclass
class TransportOrderDispatchResponse:
    """运输订单调度响应结构"""
    score: float
    reason: str


class TransportOrderDispatchAgent(BaseAgent):

    def __init__(self):
        # 不需要provider参数，因为不调用LLM
        self.predictor = transport_order_dispatch_predictor  # 预测器实例

    async def init(self):
        """
        初始化 TransportOrderDispatchAgent：
        该类不调用LLM，只需要确保预测器已加载
        """
        # 不需要初始化LLM，预测器已在模块导入时初始化
        pass

    async def execute(self, question: str, session_id: str, user_token: str):
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行运输订单调度决策（一次性输出）

        Args:
            question: 包含运输订单数据的JSON字符串
            session_id: 会话ID
            user_token: 用户令牌

        Returns:
            TransportOrderDispatchResponse对象，包含评分和原因
        """
        try:
            # 解析输入数据
            data = JsonUtil.to_obj(question)

            # 使用预测器的score方法获取评分
            score_result = self.predictor.score(data)

            # 根据评分生成原因说明
            score = round(score_result.get("score", 0.0), 5)
            if score >= 0.85:
                reason = f"运输订单优先级评分较高 ({score})，建议优先调度"
            elif score >= 0.5:
                reason = f"运输订单优先级评分中等 ({score})，可正常排队调度"
            else:
                reason = f"运输订单优先级评分较低 ({score})，可延后处理"

            # 构造响应对象
            response = TransportOrderDispatchResponse(
                score=score,
                reason=reason
            )

            return response

        except Exception as e:
            # 错误处理
            error_response = TransportOrderDispatchResponse(
                score=0.0,
                reason=f"评分计算失败: {str(e)}"
            )
            return error_response

    def is_streaming(self) -> bool:
        return False

    def id(self) -> int:
        """TransportOrderDispatchAgent 的唯一 ID，用于系统标识"""
        return 1009

    # --- 以下两个方法 TransportOrderDispatchAgent 不支持，会话不需要状态保存 ---

    async def session_detail(self, user_id: int, session_id: str) -> list:
        """TransportOrderDispatchAgent 不进行会话持久化，因此无需实现 session_detail"""
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        """TransportOrderDispatchAgent 不具备持久化能力，因此无需删除会话"""
        raise NotImplementedError("暂不提供实现.")


# 全局智能体实例
transport_order_dispatch_agent = TransportOrderDispatchAgent()
```

```
from .CourierDispatchAgent import courier_dispatch_agent
from .TransportOrderDispatchAgent import transport_order_dispatch_agent
```

### 7.6.2. 注册 Agent

```
from agent.dispatch import courier_dispatch_agent, transport_order_dispatch_agent

AGENT_MAP: Dict[int, 'BaseAgent'] = {
    # ... 其他智能体
    transport_order_dispatch_agent.id(): transport_order_dispatch_agent,  # 1009
}
```

### 7.6.3. 接口测试

```
# 输入
{
    "question": "{\"total_weight\":10,\"total_volume\":2,\"created\":1710000000,\"route_order_count\":20}",
    "sessionId": "1",
    "userToken": "1",
    "agentId": 1009
}

# 输出
{
    "score": 0.9997,
    "reason": "运输订单优先级评分较高 (0.9997)，建议优先调度"
}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780578586235-6c3f1e73-d3dc-4503-ae7a-4f4ebd6a65f3.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_25%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 7.7. Java端集成

### 7.7.1. AIGC服务

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.TransportOrderDispatchResponse;

public interface TransportOrderDispatchService {

    /**
     * 运输智能调度
     *
     * @param request 调度请求信息（包含运输信息、会话信息等）
     * @return 调度结果（包含优先级评分和原因）
     */
    TransportOrderDispatchResponse transportOrderDispatch(String request);
}
```

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.TransportOrderDispatchService;
import com.itheima.chaincloud.domain.aigc.domain.TransportOrderDispatchResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class TransportOrderDispatchServiceImpl implements TransportOrderDispatchService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.transport-order.dispatch:1009}")
    private Long transportOrderDispatchAgentId;

    @Override
    public TransportOrderDispatchResponse transportOrderDispatch(String request) {
        log.info("运输订单调度请求: request={} ", request);

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(request)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.transportOrderDispatchAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        var response = JSONUtil.toBean(result, TransportOrderDispatchResponse.class);

        log.info("【运输订单】调度完成，得分：{}，原因：{}", response.getScore(), response.getReason());

        return response;
    }
}
```

```
package com.itheima.ms.aigc.controller;

import com.itheima.ms.aigc.service.TransportOrderDispatchService;
import com.itheima.chaincloud.domain.aigc.domain.TransportOrderDispatchResponse;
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
@Api(tags = "AI 运输订单调度接口")
@RequestMapping("/aigc/transport-order-dispatch")
@RequiredArgsConstructor
public class TransportOrderDispatchController {

    private final TransportOrderDispatchService transportOrderDispatchService;

    /**
     * 运输订单智能调度
     *
     * @param request 调度请求信息（包含运输订单信息、会话信息等）
     *                示例：
     *                {
     *                  "total_weight": 10,
     *                  "total_volume": 2,
     *                  "created": 1710000000,
     *                  "route_order_count": 20
     *                }
     * @return 调度结果（包含优先级评分和原因）
     */
    @PostMapping("/dispatch")
    @ApiOperation("运输订单智能调度 - 根据运输订单信息进行优先级评分和调度建议")
    public TransportOrderDispatchResponse transportOrderDispatch(@RequestBody String request) {
        return transportOrderDispatchService.transportOrderDispatch(request);
    }
}
```

接口测试：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780624555725-48dbe0c2-b981-4626-95d9-4f6c799b1911.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_24%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 7.7.2. 增加Feign接口

```
package com.itheima.chaincloud.api.aigc;

@ApiIgnore
@FeignClient(name = "chain-cloud-ms-aigc", contextId = "AIGC", path = "/aigc")
public interface AIGCFeign {

    // 省略其他代码.........

    /**
     * 运输订单智能调度
     *
     * @param request 调度请求信息（包含运输订单信息、会话信息等）
     *                示例：
     *                {
     *                "total_weight": 10,
     *                "total_volume": 2,
     *                "created": 1710000000,
     *                "route_order_count": 20
     *                }
     * @return 调度结果（包含优先级评分和原因）
     */
    @PostMapping("/transport-order-dispatch/dispatch")
    TransportOrderDispatchResponse transportOrderDispatch(@RequestBody String request);
}
```

### 7.7.3. 运单调度集成

```
    /**
     * 计算运单优先级（核心逻辑）
     * <p>
     * 设计思路：
     * 👉 AI评分 + 规则补偿（等待时间）
     * <p>
     * 为什么要混合？
     * - AI可能不稳定
     * - 小订单可能长期排不到（饿死问题）
     */
    private Double getScore(DispatchMsgDTO dto, Long count) {
        try {
            // ================== 1. 构造AI特征 ==================
            var param = Map.of(
                    "total_weight", dto.getTotalWeight(),      // 重量
                    "total_volume", dto.getTotalVolume(),      // 体积
                    "created", dto.getCreated(),               // 创建时间
                    "route_order_count", count                 // 当前线路订单数
            );

            // ================== 2. 调用AI服务 ==================
            var response = this.aigcFeign.transportOrderDispatch(JSONUtil.toJsonStr(param));

            // 获取AI评分
            double aiScore = response.getScore();

            // ================== 3. 等待时间评分 ==================
            double waitScore = this.getWaitScore(dto);

            /*
              ================== 4. 融合评分 ==================

              80% AI + 20% 等待时间

              👉 常见工业策略：Hybrid Scoring
             */
            var finalScore = aiScore * 0.8 + waitScore * 0.2;

            log.info("运单 {} 评分结果：AI={}, Wait={}, Final={}", dto.getTransportOrderId(), aiScore, waitScore, finalScore);
            return finalScore;

        } catch (Exception e) {
            // AI失败兜底（系统不能完全依赖AI）
            log.error("AI评分失败, transportOrderId={}", dto.getTransportOrderId(), e);
        }

        // 降级：只按等待时间排序
        return this.getWaitScore(dto);
    }
```

重新触发订单转运单逻辑，就会有消息发送到调度中心：

```
INFO  - c.i.m.dispatch.mq.TransportOrderDispatchMQListener - 运单 CC1000000001167 评分结果：AI=2.2E-4, Wait=0.6882567285385539, Final=0.1378273457077108
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780630203343-c873cf53-a417-4252-ae2b-43b5e19546b9.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 8. 每日作业

**难度系数：**★★★★☆

**描述：**扩展特征维度，当前模型只使用了 4 个特征（重量、体积、等待时间、线路订单数），但实际业务中影响优先级的因素远不止这些。请为模型**新增 2 个特征**，提升评分合理性。

请新增以下两个特征：

| 特征                   | 类型    | 范围      | 说明                  |
| -------------------- | ----- | ------- | ------------------- |
| `transport_distance` | float | 10~2000 | 当前机构到下一机构的运输距离 (km) |
| `is_priority_cargo`  | int   | 0 或 1   | 物品类型是否为优先品类         |

💡 **优先品类定义**：系统中物品类型有独立 ID，其中 `1007=生鲜`、`1006=食品`、`1010=药品保健品` 这三类对时效要求最高，需优先调度。`is_priority_cargo` 即根据 `cargo_type_id` 判断是否属于这三类。

**标签规则也需要同步扩展**——在原有规则基础上加入：

高优先级条件（满足任一即可）：

1. 等待时间 > 30分钟（原有）
2. 重量 > 30kg 且 线路订单 > 20（原有）
3. 运输距离 > 500km（新增——长途订单优先调度，预留装车时间）
4. is_priority_cargo = 1（新增——生鲜/食品/药品等时效敏感品类优先调度）

# 9. 面试连环问

**面试官问：**

- 物流项目中你参与了核心的功能开发吗？能说一下核心的业务逻辑吗？
- 你们的运单号是怎么生成的？如何确保性能？
- 能说一下订单转运单的业务逻辑吗？生成运单后如何与调度中心整合在一起的？
- 合并运单为什么使用Redis的ZSet作为队列？如何确保消息的幂等性的？
- ZSet队列中的是如何实现对运单的优先级处理的？得分的计算规则是什么样的？为什么要这样设计？


