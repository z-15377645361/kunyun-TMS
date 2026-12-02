# 课程安排

- 掌握 xxl-job 分片式任务调度
- 理解分布式锁在调度场景中的应用
- 实现智能调度：按车辆运力分配运单并生成运输任务
- 实现运输任务与司机作业单的创建
- 实现司机入库后的运单流转与任务结束

# 学习目标

今天课程将带领学生深入智能调度的第三个核心模块，从 xxl-job 分片式调度入手，实现运输任务的自动生成与分配，并完成司机入库后的运单节点流转。课程将分布式锁、消息队列与调度算法三者结合，完成运输环节的完整闭环。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解调度是站在车辆角度推进的：查询车辆 → 计算运力 → 分配运单 → 生成运输任务 → 生成司机作业单
- 认识运输任务与运单的一对多关系，以及司机作业单的分配规则（一车至少两司机）
- 理解司机入库的核心含义：入库即代表此次运输结束，需要触发下一节点的运单流转

**【工程能力】**

- 掌握 xxl-job 分片广播模式的配置与使用，理解分片如何避免重复调度
- 掌握 Redisson 公平锁在调度线路上的加锁实践，保证同一条线路的数据一致性
- 掌握 Redis ZSet 优先级队列的批量消费与回退策略，避免大单卡死队列
- 能够基于运力（载重/体积）计算分配运单，并考虑安全系数与满载判断
- 掌握运输任务表、运单关联表、司机作业单表的表结构设计与 MQ 消息消费逻辑

**【调度算法】**

- 理解"多轮批量拉取 + 回退"的调度算法设计，兼顾效率与公平
- 掌握满载阈值控制（98% 接近满载提前终止）与跳过计数器的使用场景
- 了解 DispatchContext 上下文对象在调度结果传递中的作用

**【运单流转】**

- 掌握运单当前节点与下一节点的更新逻辑，能够解析完整运输链路找出后续节点
- 理解拒收场景下反向循环查找节点的设计思路
- 掌握到达终点时通知快递员派件与未到达时触发新一轮调度的路由判断

# 1. 背景说明

通过前面的学习，已经可以将相同转运节点的运单合并，合并之后就需要进行调度计算，按照车辆的运力生成运输任务，以及司机的作业单，这样的话就可以进入到司机与车辆的运输环节了。

# 2. 任务调度

## 2.1. 分析

通过前面的实现，已经将相同转运节点的运单写入到了Redis的队列中，谁来处理呢？这就需要调度任务进行处理了，基本的思路是：

查询待分配任务的车辆 -> 计算运力 -> 分配运单 -> 生成运输任务 -> 生成司机作业单

**也就是说，调度是站在车辆角度推进的。**

司机入库具体的处理业务流程如下：

![](https://cdn.nlark.com/yuque/0/2022/jpeg/27683667/1662475718945-dca87903-da1b-4d20-a083-df4af3bf97b6.jpeg)

## 2.2. xxl-job快速入门

参考文档：[xxl-job快速入门](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/zylgg5abustke3h1)

## 2.3. 实现

这里采用的是xxl-job的**分片式任务**调度，主要目的是为了并行多处理车辆，提升调度处理效率。

### 2.3.1. 业务流程

![](C:/Users/Mbing/AppData/Roaming/marktext/images/2026-11-25-23-30-32-1.png)

### 2.3.2. 调度入口

```
package com.itheima.ms.dispatch.job;

import cn.hutool.core.collection.CollUtil;
import com.itheima.chaincloud.api.base.truck.TruckPlanFeign;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.common.util.ObjectUtil;
import com.itheima.chaincloud.domain.base.truck.TruckDTO;
import com.itheima.chaincloud.domain.base.truck.TruckPlanDTO;
import com.itheima.ms.dispatch.dto.DispatchMsgDTO;
import com.itheima.ms.dispatch.mq.TransportOrderDispatchMQListener;
import com.xxl.job.core.context.XxlJobHelper;
import com.xxl.job.core.handler.annotation.XxlJob;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.redisson.api.RedissonClient;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import java.util.List;

/**
 * 调度运输任务
 * <p>
 * 核心能力：
 * 1. 使用 Redis ZSet 实现"优先级调度"
 * 2. 支持跳过大单（避免阻塞）
 * 3. 批量拉取减少 Redis IO
 * 4. 无递归，避免栈溢出
 */
@Slf4j
@Component
@RequiredArgsConstructor
public class DispatchJob {

    private final TransportOrderDispatchMQListener transportOrderDispatchMQListener;
    private final TruckPlanFeign truckPlanFeign;
    private final RedissonClient redissonClient;

    /**
     * 容积使用比例（预留安全空间，避免装不下）
     */
    @Value("${cc.volume.ratio:0.95}")
    private Double volumeRatio;

    /**
     * 载重使用比例（避免超载）
     */
    @Value("${cc.weight.ratio:0.95}")
    private Double weightRatio;

    /**
     * XXL-Job入口
     * <p>
     * 分片广播模式：
     * 每个执行器只处理一部分车辆，避免重复调度
     */
    @XxlJob("transportTask")
    public void transportTask() {
        // 当前分片索引
        var shardIndex = XxlJobHelper.getShardIndex();
        // 总分片数
        var shardTotal = XxlJobHelper.getShardTotal();

        // 拉取"未分配任务"的车辆计划（已按分片过滤）
        var truckPlanList = this.truckPlanFeign.pullUnassignedPlan(shardTotal, shardIndex);
        if (CollUtil.isEmpty(truckPlanList)) {
            log.debug("无车辆可调度， shardIndex = {}，shardTotal = {}", shardIndex, shardTotal);
            return;
        }

        // 遍历每辆车
        for (var truckPlanDto : truckPlanList) {
            // 基础数据校验（防止脏数据）
            if (ObjectUtil.hasEmpty(
                    truckPlanDto.getStartOrganId(),
                    truckPlanDto.getEndOrganId(),
                    truckPlanDto.getTransportTripsId(),
                    truckPlanDto.getId())) {

                log.error("车辆计划数据异常: {}", truckPlanDto);
                continue;
            }

            var startOrganId = truckPlanDto.getStartOrganId();
            var endOrganId = truckPlanDto.getEndOrganId();

            // ZSet Key（同起点+终点共享一个队列）
            var redisKey = this.transportOrderDispatchMQListener.getZSetRedisKey(startOrganId, endOrganId);

            // 分布式锁Key（保证同一线路只被一个线程处理）
            var lockKey = Constants.LOCKS.DISPATCH_LOCK_PREFIX + redisKey;

            var lock = redissonClient.getFairLock(lockKey);

            // 本次调度结果（要分配给这辆车的运单）
            DispatchContext dispatchContext = new DispatchContext();
            try {
                // 阻塞获取锁（保证数据一致性）
                lock.lock();

                // 核心调度逻辑
                dispatchContext = this.executeTransportTask(redisKey, truckPlanDto.getTruckDTO());
            } catch (Exception e) {
                log.error("调度异常", e);
            } finally {
                if (lock.isHeldByCurrentThread()) {
                    lock.unlock();
                }
            }

            // 这里不做空判断，也就是没有运单，也要生成运输任务
            // 生成运输任务
            this.createTransportTask(truckPlanDto, startOrganId, endOrganId, dispatchContext.getSelectedOrders());
        }

        // 标记车辆计划已完成调度
        this.completeTruckPlan(truckPlanList);
    }

    /**
     * 核心调度算法（重点）
     * <p>
     * 设计目标：
     * 1. 按优先级（score）从高到低消费
     * 2. 避免"大单卡死队列"
     * 3. 减少 Redis 访问次数
     * 4. 防止死循环
     */
    private DispatchContext executeTransportTask(String redisKey, TruckDTO truckDto) {
        //TODO 待实现
        return null;
    }

    /**
     * 创建运输任务（发送MQ）
     */
    private void createTransportTask(TruckPlanDTO truckPlanDto,
                                     Long startOrganId,
                                     Long endOrganId,
                                     List<DispatchMsgDTO> dispatchList) {
        //TODO 待实现
    }

    /**
     * 标记车辆计划完成
     */
    private void completeTruckPlan(List<TruckPlanDTO> list) {

    }
}
```

### 2.3.3. 装载运单

循环消费Redis中zset队列中的运单，需要考虑到车辆的运力：

```
import org.springframework.data.redis.core.ZSetOperations;
import org.springframework.data.redis.core.DefaultTypedTuple;

import java.math.BigDecimal;
import java.util.ArrayList;
import java.util.HashSet;
import java.util.List;

import static cn.hutool.core.util.NumberUtil.*;

    private final StringRedisTemplate stringRedisTemplate;

    /**
     * 核心调度算法（重点）
     * <p>
     * 设计目标：
     * 1. 按优先级（score）从高到低消费
     * 2. 避免"大单卡死队列"
     * 3. 减少 Redis 访问次数
     * 4. 防止死循环
     */
    private DispatchContext executeTransportTask(String redisKey, TruckDTO truckDto) {
        var resultList = new ArrayList<DispatchMsgDTO>();
        var zSetOps = stringRedisTemplate.boundZSetOps(redisKey);

        // 每次从Redis拉取的最大数量（减少IO）
        final int BATCH_SIZE = 20;

        // 当前已装载重量/体积
        var currentWeight = BigDecimal.ZERO;
        var currentVolume = BigDecimal.ZERO;

        // 车辆最大允许载重（带安全系数） 单位：kg
        var maxAllowableLoad = mul(truckDto.getAllowableLoad(), weightRatio, 1000);

        // 最大允许体积
        var maxAllowableVolume = mul(truckDto.getAllowableVolume(), volumeRatio);

        int skippedCount = 0;
        int rounds = 0;
        // 多轮扫描（避免一次拉取不够）
        while (true) {
            rounds++;
            // 1. 从ZSet取出"优先级最高"的一批数据（score从大到小）
            var tupleSet = zSetOps.reverseRangeWithScores(0, BATCH_SIZE - 1);
            if (CollUtil.isEmpty(tupleSet)) {
                // 队列已空
                break;
            }

            // 先全部 remove，避免并发重复消费
            var values = CollStreamUtil.toList(tupleSet, ZSetOperations.TypedTuple::getValue);
            zSetOps.remove(values.toArray());

            // 需要回退的数据（装不下的）
            var rollbackList = new ArrayList<ZSetOperations.TypedTuple<String>>();

            boolean hasAdded = false;

            // 2. 本地计算（不再频繁访问Redis）
            for (var tuple : tupleSet) {
                var data = tuple.getValue();
                var score = tuple.getScore();

                var dto = JSONUtil.toBean(data, DispatchMsgDTO.class);

                // 计算加入后的重量/体积
                var newWeight = add(currentWeight, BigDecimal.valueOf(dto.getTotalWeight()));
                var newVolume = add(currentVolume, BigDecimal.valueOf(dto.getTotalVolume()));

                // 3. 判断是否超出车辆运力
                if (isGreaterOrEqual(newWeight, maxAllowableLoad)
                        || isGreaterOrEqual(newVolume, maxAllowableVolume)) {
                    // 装不下，不丢弃，而是回退到ZSet （避免数据丢失 + 保持优先级）
                    rollbackList.add(new DefaultTypedTuple<>(data, score));
                    skippedCount++;   // 跳过计数器+1
                    continue;
                }

                // ✅ 可以装
                resultList.add(dto);
                currentWeight = newWeight;
                currentVolume = newVolume;
                hasAdded = true;
            }

            // 4. 批量回填未使用数据
            if (CollUtil.isNotEmpty(rollbackList)) {
                zSetOps.add(new HashSet<>(rollbackList));
            }

            /*
              5. 终止条件

              如果这一轮一个都没装进去：
              → 说明剩下的都装不下
              → 再循环也没意义（避免死循环）
             */
            if (!hasAdded) {
                break;
            }

            // 接近满载 → 提前结束（避免无意义扫描）
            if (isGreaterOrEqual(currentWeight, mul(maxAllowableLoad, 0.98))
                    || isGreaterOrEqual(currentVolume, mul(maxAllowableVolume, 0.98))) {
                break;
            }
        }

        return DispatchContext.builder()
                .selectedOrders(resultList)
                .skippedCount(skippedCount)
                .rounds(rounds)
                .remainingCount(zSetOps.size()) // 剩余数量
                .remainingHighPriorityRatio(0.0) // 暂时不填写，后续完善
                .build();
    }
```

### 2.3.4. 消息通知生成运输任务

```
    /**
     * 创建运输任务（发送MQ）
     */
    private void createTransportTask(TruckPlanDTO truckPlanDto,
                                     Long startOrganId,
                                     Long endOrganId,
                                     List<DispatchMsgDTO> dispatchList) {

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
                "totalVolume", totalVolume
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
```

### 2.3.5. 消息通知完成车辆计划

通过消息的方式通知base微服务，完成车辆计划。

```
    /**
     * 标记车辆计划完成
     */
    private void completeTruckPlan(List<TruckPlanDTO> list) {
        //{"ids":[1,2,3], "created":123456}
        var msg = Map.of(
                "ids", CollStreamUtil.toList(list, TruckPlanDTO::getId),
                "created", System.currentTimeMillis()
        );

        //发送消息
        this.mqFeign.sendMsg(
                Constants.MQ.Exchanges.TRUCK_PLAN,
                Constants.MQ.RoutingKeys.TRUCK_PLAN_COMPLETE,
                JSONUtil.toJsonStr(msg)
        );
    }
```

## 2.4. xxl-job任务

编写完任务调度代码之后，需要在xxl-job中创建定时任务。地址：http://xxl-job.chain-cloud.com/xxl-job-admin/

**第一步，**设置执行器，AppName为：`chain-cloud-ms-dispatch`

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780657890742-1314bda0-93f0-41ae-abd7-e3df9861728b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**第二步，**创建任务，任务的分发方式为分片式调度（每5分钟执行一次）：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662541712358-b96a0b76-86d3-42b7-af69-141957bc0b1c.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_38%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

创建完成：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662543900604-8253cb43-e7df-4683-8620-083fe3486268.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 2.5. 测试

### 2.5.1. 测试xxl-job

将`chain-cloud-ms-dispatch-service`服务启动，发现在xxl-job中已经注册了服务：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780658084819-4c262cf4-76c2-4a4b-9fb5-e8977397d401.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_45%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

在这里一定要注意，注册的这个ip地址与101机器是否能通信，就上面的情况，显然是不能通信的，所以需要需要在配置文件中指定注册的ip地址。

如果可以通信就不需要指定。

指定xxl-job中注册任务的ip地址：

```
xxl:
  job:
    executor:
      ip: 192.168.150.1
```

点击执行一次，进行测试看是否会触发代码的执行：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662549269766-7f226498-f414-4be3-8754-bf41cacc8084.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_31%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以看到已经执行了：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780658185543-f0578e7e-f19d-4894-9f3b-a88ca13c4fb5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_30%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 2.5.2. 添加车辆车次

在前面的测试中，查询可用车辆是空的，所以我们需要添加车辆、车次。

需要将必要的微服务启动，如果已经启动请忽略。如果没有服务，请先在Jenkins中进行部署。

- chain-cloud-gateway
- chain-cloud-ms-base-service
- chain-cloud-ms-transport-service
- chain-cloud-ms-web-manager
- chain-cloud-ms-web-driver

首先需要在权限系统中添加司机，系统中要求一个车辆至少配置2个司机，所以至少要创建2个司机，为司机完善好排班之后，还需要完善司机的驾驶证信息：

🔔 完善司机驾驶证信息需要上传图片，上传图片需要先在nacos中的`chain-cloud-ms-web-manager.properties`配置oss相关的配置项，否则不能正常上传图片。

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662628168556-db650bec-5330-4cdb-b1fc-7f0d90261c4f.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

为司机设置排班，如果司机休息也是不可以进行调度的：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662628248613-bae656b3-814d-48c3-bde2-423da5138c04.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_46%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10 "工作模式")

排班：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662628273484-4f21a9d1-9e19-41a3-b506-e8d9c3f8c0e1.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_46%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

创建车型：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1662558143520-9067cf48-9396-4236-8463-947669ff4226.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_44%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

新增车辆：

![](https://cdn.nlark.com/yuque/0/2023/png/28217986/1673675461431-688cd81d-09c6-4c1f-b3e4-a4fe65a63729.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

🔔 **请注意：**

添加车辆时，需要为车辆设置行驶证信息，否则是无法配置的，配置行驶证信息需要上传图片，上传图片需要先在nacos中的`chain-cloud-ms-web-manager.properties`配置oss相关的配置项，否则不能正常上传图片。

为司机配置车辆：

![](https://cdn.nlark.com/yuque/0/2023/png/28217986/1673675720174-b2d91f91-209d-46ee-a794-dac3de724a1d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_43%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

为线路添加车次与车辆（确保添加车次是测试数据中转运的路线，否则没有数据可以处理）：

![](https://cdn.nlark.com/yuque/0/2023/png/27683667/1673422684995-4b0c6167-9c89-4318-b3b2-eb96630fd7a0.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_46%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

另外，一定要注意，设置车次的时间要比当前测试时间+2小时要小才能查询到数据，否则查询不到。

### 2.5.3. 完整测试

现在就可以查询到车次数据，通过xxl-job的调度进行测试。

车辆计划数据的状态要为1，调度状态为0，才能获取到车次数据。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780668741408-b4c8c355-9bbd-467b-894f-99a119cb684f.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

Redis中存在队列数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780668772389-e3d20339-5e6c-4db7-887d-645f6850b8d6.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_25%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

获取到数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780668869075-20da2a92-121c-4c31-a4ab-5474c55ef949.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_25%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780668925163-65a881f8-0752-49c8-9023-7d9d2fd59d7e.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

调度执行后，redis数据被处理掉了，车辆的计划调度状态也改为了【已调度】状态：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780669007362-780f6bf3-ea75-437c-a2e2-f30d40f1ee4d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_17%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

另外，生成运输任务的消息已经发出了，只是我们还没有监听处理消息，在后面我们将实现对该消息的处理，就可以生成运输任务了。

# 3. 运输任务

运输任务是针对于车辆的一次运输生成的，每一个运输任务都有对应的司机作业单。

**例如：**

张三发了一个，从北京金燕龙营业部发往上海浦东航头营业部的快递，它的转运路线是：`金燕龙营业部 → 昌平区分拣中心 → 北京转运中心 → 上海转运中心 → 浦东区分拣中心 → 航头营业部`，在此次的转运中一共会产生5个运输任务和至少10个司机作业单（一个车辆至少配备2个司机）。

需要注意的是，一个运输任务中包含了多个运单，就是一辆车拉了一车的快件包裹，是一对多的关系。

## 3.1. 表结构

运输任务在`work`微服务中，主要涉及到2张表，分别是：`cc_transport_task（运输任务表）`、`cc_transport_order_task（运输任务与运单关系表）`。司机作业单是存储在司机微服务中的`cc_driver_job（司机作业单）`表中。

```
CREATE TABLE `cc_transport_task` (
  `id` bigint NOT NULL COMMENT 'id',
  `truck_plan_id` bigint DEFAULT NULL COMMENT '车辆计划id',
  `transport_trips_id` bigint DEFAULT NULL COMMENT '车次id',
  `start_agency_id` bigint NOT NULL COMMENT '起始机构id',
  `end_agency_id` bigint NOT NULL COMMENT '目的机构id',
  `status` int NOT NULL COMMENT '任务状态，1为待执行（对应 未发车）、2为进行中（对应在途）、3为待确认（保留状态）、4为已完成（对应 已交付）、5为已取消',
  `assigned_status` tinyint NOT NULL COMMENT '任务分配状态(1未分配2已分配3待人工分配)',
  `loading_status` int NOT NULL COMMENT '满载状态(1.半载2.满载3.空载)',
  `truck_id` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '车辆id',
  `cargo_pick_up_picture` varchar(1000) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci DEFAULT NULL COMMENT '提货凭证',
  `cargo_picture` varchar(1000) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci DEFAULT NULL COMMENT '货物照片',
  `transport_certificate` varchar(1000) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci DEFAULT NULL COMMENT '运回单凭证',
  `deliver_picture` varchar(1000) CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci DEFAULT NULL COMMENT '交付货物照片',
  `delivery_latitude` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '提货纬度值',
  `delivery_longitude` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '提货经度值',
  `deliver_latitude` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '交付纬度值',
  `deliver_longitude` varchar(255) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '交付经度值',
  `plan_departure_time` datetime DEFAULT NULL COMMENT '计划发车时间',
  `actual_departure_time` datetime DEFAULT NULL COMMENT '实际发车时间',
  `plan_arrival_time` datetime DEFAULT NULL COMMENT '计划到达时间',
  `actual_arrival_time` datetime DEFAULT NULL COMMENT '实际到达时间',
  `mark` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '备注',
  `distance` double DEFAULT NULL COMMENT '距离，单位：米',
  `created` datetime DEFAULT NULL COMMENT '创建时间',
  `updated` datetime DEFAULT NULL COMMENT '更新时间',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `transport_trips_id` (`truck_plan_id`) USING BTREE,
  KEY `status` (`status`) USING BTREE,
  KEY `created` (`created`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=DYNAMIC COMMENT='运输任务表';
```

```
CREATE TABLE `cc_transport_order_task` (
  `id` bigint NOT NULL COMMENT 'id',
  `transport_order_id` varchar(18) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT '运单id',
  `transport_task_id` bigint NOT NULL COMMENT '运输任务id',
  `created` datetime DEFAULT NULL COMMENT '创建时间',
  `updated` datetime DEFAULT NULL COMMENT '更新时间',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `transport_order_id` (`transport_order_id`) USING BTREE,
  KEY `transport_task_id` (`transport_task_id`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=DYNAMIC COMMENT='运单与运输任务关联表';
```

```
CREATE TABLE `cc_driver_job` (
  `id` bigint NOT NULL COMMENT 'id',
  `start_agency_id` bigint DEFAULT NULL COMMENT '起始机构id',
  `end_agency_id` bigint DEFAULT NULL COMMENT '目的机构id',
  `status` int DEFAULT NULL COMMENT '作业状态，1为待执行（对应 待提货）、2为进行中（对应在途）、3为改派（对应 已交付）、4为已完成（对应 已交付）、5为已作废',
  `driver_id` bigint DEFAULT NULL COMMENT '司机id',
  `transport_task_id` bigint DEFAULT NULL COMMENT '运输任务id',
  `start_handover` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '提货对接人',
  `finish_handover` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci DEFAULT NULL COMMENT '交付对接人',
  `plan_departure_time` datetime DEFAULT NULL COMMENT '计划发车时间',
  `actual_departure_time` datetime DEFAULT NULL COMMENT '实际发车时间',
  `plan_arrival_time` datetime DEFAULT NULL COMMENT '计划到达时间',
  `actual_arrival_time` datetime DEFAULT NULL COMMENT '实际到达时间',
  `created` datetime DEFAULT NULL COMMENT '创建时间',
  `updated` datetime DEFAULT NULL COMMENT '更新时间',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `task_transport_id` (`transport_task_id`) USING BTREE,
  KEY `created` (`created`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=DYNAMIC COMMENT='司机作业单';
```

## 3.2. 编码实现

### 3.2.1. 监听消息

```
package com.itheima.ms.work.mq;

import cn.hutool.core.collection.CollUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.driver.DriverJobFeign;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.domain.work.enums.TransportTaskAssignedStatusEnum;
import com.itheima.ms.work.mq.bean.TransportTaskCreateMsgDTO;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Slf4j
@Component
@RequiredArgsConstructor
public class TransportTaskMQListener {

    private final DriverJobFeign driverJobFeign;

    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.WORK_TRANSPORT_TASK_CREATE),
            exchange = @Exchange(name = Constants.MQ.Exchanges.TRANSPORT_TASK, type = ExchangeTypes.TOPIC),
            key = Constants.MQ.RoutingKeys.TRANSPORT_TASK_CREATE
    ))
    public void listenTransportTaskMsg(String msg) {
        //解析消息 {"driverIds":[123,345], "truckPlanId":456, "truckId":1210114964812075008,"totalVolume":4.2,"endOrganId":90001,"totalWeight":7,"transportOrderIdList":[320733749248,420733749248],"startOrganId":100280}
        var transportTaskMsg = JSONUtil.toBean(msg, TransportTaskCreateMsgDTO.class);
        //获取到司机id列表
        var driverIds = transportTaskMsg.getDriverIds();
        // 分配状态
        var assignedStatus = CollUtil.isEmpty(driverIds) ? TransportTaskAssignedStatusEnum.MANUAL_DISTRIBUTED : TransportTaskAssignedStatusEnum.DISTRIBUTED;
        //创建运输任务
        var transportTaskId = this.createTransportTask(transportTaskMsg, assignedStatus);

        if (CollUtil.isEmpty(driverIds)) {
            log.info("生成司机作业单，司机列表为空，需要手动设置司机作业单 -> msg = {}", msg);
            return;
        }

        //生成司机作业单
        driverIds.forEach(driverId -> this.driverJobFeign.createDriverJob(transportTaskId, driverId));
    }

    @Transactional
    public Long createTransportTask(TransportTaskCreateMsgDTO transportTaskMsg, TransportTaskAssignedStatusEnum assignedStatus) {
        //TODO 待实现
        return null;
    }

}
```

### 3.2.2. 创建运输任务

```
package com.itheima.ms.work.mq;

import cn.hutool.core.collection.CollStreamUtil;
import cn.hutool.core.collection.CollUtil;
import cn.hutool.json.JSONUtil;
import com.itheima.chaincloud.api.base.truck.TruckPlanFeign;
import com.itheima.chaincloud.api.driver.DriverJobFeign;
import com.itheima.chaincloud.api.transport.TransportLineFeign;
import com.itheima.chaincloud.common.constant.Constants;
import com.itheima.chaincloud.common.util.ObjectUtil;
import com.itheima.chaincloud.domain.transport.domain.TransportLineSearchDTO;
import com.itheima.chaincloud.domain.work.enums.TransportOrderSchedulingStatusEnum;
import com.itheima.chaincloud.domain.work.enums.TransportTaskAssignedStatusEnum;
import com.itheima.chaincloud.domain.work.enums.TransportTaskLoadingStatusEnum;
import com.itheima.chaincloud.domain.work.enums.TransportTaskStatusEnum;
import com.itheima.ms.work.entity.TransportOrderEntity;
import com.itheima.ms.work.entity.TransportOrderTaskEntity;
import com.itheima.ms.work.entity.TransportTaskEntity;
import com.itheima.ms.work.mq.bean.TransportTaskCreateMsgDTO;
import com.itheima.ms.work.service.TransportOrderService;
import com.itheima.ms.work.service.TransportOrderTaskService;
import com.itheima.ms.work.service.TransportTaskService;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.amqp.core.ExchangeTypes;
import org.springframework.amqp.rabbit.annotation.Exchange;
import org.springframework.amqp.rabbit.annotation.Queue;
import org.springframework.amqp.rabbit.annotation.QueueBinding;
import org.springframework.amqp.rabbit.annotation.RabbitListener;
import org.springframework.stereotype.Component;
import org.springframework.transaction.annotation.Transactional;

@Slf4j
@Component
@RequiredArgsConstructor
public class TransportTaskMQListener {

    private final DriverJobFeign driverJobFeign;
    private final TruckPlanFeign truckPlanFeign;
    private final TransportLineFeign transportLineFeign;
    private final TransportTaskService transportTaskService;

    @RabbitListener(bindings = @QueueBinding(
            value = @Queue(name = Constants.MQ.Queues.WORK_TRANSPORT_TASK_CREATE),
            exchange = @Exchange(name = Constants.MQ.Exchanges.TRANSPORT_TASK, type = ExchangeTypes.TOPIC),
            key = Constants.MQ.RoutingKeys.TRANSPORT_TASK_CREATE
    ))
    public void listenTransportTaskMsg(String msg) {
        //解析消息 {"driverIds":[123,345], "truckPlanId":456, "truckId":1210114964812075008,"totalVolume":4.2,"endOrganId":90001,"totalWeight":7,"transportOrderIdList":[320733749248,420733749248],"startOrganId":100280}
        var transportTaskMsg = JSONUtil.toBean(msg, TransportTaskCreateMsgDTO.class);
        //获取到司机id列表
        var driverIds = transportTaskMsg.getDriverIds();
        // 分配状态
        var assignedStatus = CollUtil.isEmpty(driverIds) ? TransportTaskAssignedStatusEnum.MANUAL_DISTRIBUTED : TransportTaskAssignedStatusEnum.DISTRIBUTED;
        //创建运输任务
        var transportTaskId = this.createTransportTask(transportTaskMsg, assignedStatus);

        if (CollUtil.isEmpty(driverIds)) {
            log.info("生成司机作业单，司机列表为空，需要手动设置司机作业单 -> msg = {}", msg);
            return;
        }

        //生成司机作业单
        driverIds.forEach(driverId -> this.driverJobFeign.createDriverJob(transportTaskId, driverId));
    }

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

        // TODO 完善满载状态
        if (CollUtil.isEmpty(transportTaskMsg.getTransportOrderIdList())) {
            transportTaskEntity.setLoadingStatus(TransportTaskLoadingStatusEnum.EMPTY);
        } else {
            transportTaskEntity.setLoadingStatus(TransportTaskLoadingStatusEnum.FULL);
        }

        //查询路线距离
        var transportLineSearchDTO = TransportLineSearchDTO.builder()
                .page(1).pageSize(1)
                .startOrganId(transportTaskEntity.getStartAgencyId())
                .endOrganId(transportTaskEntity.getEndAgencyId()).build();

        var transportLineResponse = this.transportLineFeign.queryPageList(transportLineSearchDTO);
        var transportLineDTO = CollUtil.getFirst(transportLineResponse.getItems());
        if (ObjectUtil.isNotEmpty(transportLineDTO)) {
            //设置距离
            transportTaskEntity.setDistance(transportLineDTO.getDistance());
        }

        //保存数据
        this.transportTaskService.save(transportTaskEntity);

        //创建运输任务与运单之间的关系
        this.createTransportOrderTask(transportTaskEntity.getId(), transportTaskMsg);
        return transportTaskEntity.getId();
    }

    private void createTransportOrderTask(final Long transportTaskId, final TransportTaskCreateMsgDTO transportTaskMsg) {
        // TODO 待实现
    }

}
```

### 3.2.3. 创建运单关系

```
    private void createTransportOrderTask(final Long transportTaskId, final TransportTaskCreateMsgDTO transportTaskMsg) {
        //创建运输任务与运单之间的关系
        var transportOrderIdList = transportTaskMsg.getTransportOrderIdList();
        if (CollUtil.isEmpty(transportOrderIdList)) {
            return;
        }

        //将运单id列表转成运单实体列表
        var resultList = CollStreamUtil.toList(transportOrderIdList, transportOrderId ->
                TransportOrderTaskEntity.builder().transportOrderId(transportOrderId).transportTaskId(transportTaskId).build());

        //批量保存运输任务与运单的关联表
        this.transportOrderTaskService.batchSaveTransportOrder(resultList);

        //批量标记运单为已调度状态
        var list = CollStreamUtil.toList(transportOrderIdList, transportOrderId ->
                TransportOrderEntity.builder()
                        .id(transportOrderId)
                        .schedulingStatus(TransportOrderSchedulingStatusEnum.SCHEDULED) //状态设置为已调度
                        .build());
        this.transportOrderService.updateBatchById(list);
    }
```

## 3.3、测试

基于调度中心进行测试，需要`chain-cloud-ms-dispatch-service`、`chain-cloud-ms-work-service`、`chain-cloud-ms-oms-service`、`chain-cloud-ms-driver-service`服务跑起来进行测试。

可以看到队列已经绑定到交换机：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780737873191-f7eb9f52-08e1-471c-b8ef-a9545da50446.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

可以通过直接发送消息的方式测试：

```
{"totalVolume":0,"startOrganId":1024771753995515873,"truckId":1575354690074128386,"driverIds":[1024987378881793537,1024997316655995489],"totalWeight":0,"endOrganId":1024706903290237921,"transportTripsId":2063195900893982722,"transportOrderIdList":["CC1000000001167","CC1000000001165"],"truckPlanId":2063195916962361345}
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780739464006-7ce088a4-c7a6-46dd-a5e6-be034bb43c73.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_27%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

经过测试发现已经生成了运输任务：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780739541340-95f52d74-f4f5-4ad0-a81e-9e594896d353.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_20%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

运输任务与运单的关系数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780739570597-e9681422-a4ee-462b-a5e5-f3ae6b0f3bf5.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

生成的司机作业单：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1780739649417-a1f22a91-6428-4e45-9be6-78bda4c13f27.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_35%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

司机作业单对应的是两条数据，每个司机会有对应的一条作业单。

# 4. 司机入库

司机入库业务是非常核心的业务，司机入库就意味着车辆入库，也就是此次运输结束，需要开始下一个运输、结束此次运输任务、完成司机作业单等操作。

司机入库的流程是在`chain-cloud-ms-driver-service`微服务中完成的，基本的逻辑已经实现，现在需要我们实现运单向下一个节点的转运，即：开始新的转运工作。

## 4.1. 业务实现

业务代码是在`chain-cloud-ms-driver-service`微服务中。

```
    /**
     * 司机入库，修改运单的当前节点和下个节点 以及 修改运单为待调度状态，结束运输任务
     *
     * @param driverDeliverDTO 司机作业单id
     */
    @Override
    @GlobalTransactional
    public void intoStorage(DriverDeliverDTO driverDeliverDTO) {
        //1.司机作业单，获取运输任务id
        DriverJobEntity driverJob = super.getById(driverDeliverDTO.getId());
        if (ObjectUtil.isEmpty(driverJob)) {
            throw new SLException(DriverExceptionEnum.DRIVER_JOB_NOT_FOUND);
        }
        if (ObjectUtil.notEqual(driverJob.getStatus(), DriverJobStatus.PROCESSING)) {
            throw new SLException(DriverExceptionEnum.DRIVER_JOB_STATUS_UNKNOWN);
        }

        //运输任务id
        Long transportTaskId = driverJob.getTransportTaskId();

        //2.更新运输任务状态为完成
        //加锁，只能有一个司机操作，任务已经完成的话，就不需要进行流程流转，只要完成司机自己的作业单即可
        String lockRedisKey = Constants.LOCKS.DRIVER_JOB_LOCK_PREFIX + transportTaskId;
        //2.1获取锁
        RLock lock = this.redissonClient.getFairLock(lockRedisKey);
        if (lock.tryLock()) {
            //2.2获取到锁
            try {
                //2.3查询运输任务
                TransportTaskDTO transportTask = this.transportTaskFeign.findById(transportTaskId);
                //2.4判断任务是否已结束，不能再修改流转
                if (!ObjectUtil.equalsAny(transportTask.getStatus(), TransportTaskStatus.CANCELLED, TransportTaskStatus.COMPLETED)) {
                    //2.5修改运单流转节点，修改当前节点和下一个节点
                    this.transportOrderFeign.updateByTaskId(String.valueOf(transportTaskId));

                    //2.6结束运输任务
                    TransportTaskCompleteDTO transportTaskCompleteDTO = BeanUtil.toBean(driverDeliverDTO, TransportTaskCompleteDTO.class);
                    transportTaskCompleteDTO.setTransportTaskId(String.valueOf(transportTaskId));
                    this.transportTaskFeign.completeTransportTask(transportTaskCompleteDTO);
                }
            } finally {
                lock.unlock();
            }
        } else {
            throw new SLException(DriverExceptionEnum.DRIVER_JOB_INTO_STORAGE_ERROR);
        }

        //3.修改所有与运输任务id相关联的司机作业单状态和实际到达时间
        LambdaUpdateWrapper<DriverJobEntity> updateWrapper = new LambdaUpdateWrapper<>();
        updateWrapper.eq(ObjectUtil.isNotEmpty(transportTaskId), DriverJobEntity::getTransportTaskId, transportTaskId)
                .set(DriverJobEntity::getStatus, DriverJobStatus.DELIVERED)
                .set(DriverJobEntity::getActualArrivalTime, LocalDateTime.now());
        this.update(updateWrapper);
    }
```

可以看到，大部分的业务逻辑已经实现，我们只需要实现`transportOrderFeign`中的`updateByTaskId()`方法，也就是实现`work`微服务中`com.itheima.ms.work.service.impl.TransportOrderServiceImpl#updateByTaskId()`的方法即可。

## 4.2. 运单流转

实现的关键点：

- 设置当前所在网点id为下一个网点id（司机入库，说明已经到达目的地）
- 解析完整运输链路，找出下一个转运节点，需要考虑到拒收、最后一个节点等情况
- 发送消息通知，参与新的调度或生成快递员的取派件任务
- 发送物流信息的消息（先TODO）

代码实现：

```
    @Override
    public boolean updateByTaskId(Long taskId) {
        //通过运输任务查询运单id列表
        var transportOrderIdList = this.transportTaskService.queryTransportOrderIdListById(taskId);
        if (CollUtil.isEmpty(transportOrderIdList)) {
            return false;
        }
        //查询运单列表
        var transportOrderList = super.listByIds(transportOrderIdList);
        for (var transportOrder : transportOrderList) {
            //获取将发往的目的地机构
//            OrganDTO organDTO = organFeign.queryById(transportOrder.getNextAgencyId());

            //TODO 发送运单跟踪消息

            //设置当前所在机构id为下一个机构id
            transportOrder.setCurrentAgencyId(transportOrder.getNextAgencyId());

            //解析完整的运输链路，找到下一个机构id
            var transportLine = transportOrder.getTransportLine();
            var transportLineNodeDTO = JSONUtil.toBean(transportLine, TransportLineNodeDTO.class);
            var nextAgencyId = 0L;
            var nodeList = transportLineNodeDTO.getNodeList();
            //这里反向循环主要是考虑到拒收的情况，路线中会存在相同的节点，始终可以查找到后面的节点
            //正常：A B C D E ，拒收：A B C D E D C B A
            for (var i = nodeList.size() - 1; i >= 0; i--) {
                var node = nodeList.get(i);
                var agencyId = node.getId();
                if (ObjectUtil.equal(agencyId, transportOrder.getCurrentAgencyId())) {
                    if (i == nodeList.size() - 1) {
                        //已经是最后一个节点了，也就是到最后一个机构了
                        nextAgencyId = agencyId;
                        transportOrder.setStatus(TransportOrderStatusEnum.ARRIVED_END);
                        //发送消息更新状态
                        this.sendUpdateStatusMsg(ListUtil.toList(transportOrder.getId()), TransportOrderStatusEnum.ARRIVED_END);
                    }else {
                        //后面还有节点
                        nextAgencyId = nodeList.get(i + 1).getId();
                        //设置运单状态为待调度
                        transportOrder.setSchedulingStatus(TransportOrderSchedulingStatusEnum.TO_BE_SCHEDULED);
                    }
                    break;
                }
            }
            //设置下一个节点id
            transportOrder.setNextAgencyId(nextAgencyId);

            //如果运单没有到达终点，需要发送消息到运单调度的交换机中
            //如果已经到达最终网点，需要发送消息，进行分配快递员作业
            if (ObjectUtil.notEqual(transportOrder.getStatus(), TransportOrderStatusEnum.ARRIVED_END)) {
                this.sendTransportOrderMsgToDispatch(transportOrder);
            } else {
                //发送消息生成派件任务
                this.sendDispatchTaskMsgToDispatch(transportOrder);
            }
        }
        //批量更新运单
        return super.updateBatchById(transportOrderList);
    }
```

## 4.3. 测试

编写测试用例：

```
package com.itheima.ms.work.service;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;

import javax.annotation.Resource;

@SpringBootTest
class TransportOrderServiceTest {

    @Resource
    private TransportOrderService transportOrderService;

    @Test
    void updateByTaskId() {
        //设置运输任务id
        this.transportOrderService.updateByTaskId(1568165717632933889L);
    }
}
```

测试之前，观察当前机构、下个机构：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663041171009-7586fce4-3d37-42d8-964f-e5e0093d5204.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

测试之后，发现调度状态、当前机构、下个机构都已经更新，并且会发送消息再次进行调度：

![](https://cdn.nlark.com/yuque/0/2022/png/27683667/1663041851679-6e7adab8-f1de-40ba-85ff-b4499b0772f7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_33%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 5. 每日作业

## 5.1. 作业一：完成课堂代码

**难度系数：**★★☆☆☆

**描述：完成本节课中所编写的业务代码。**

## 5.2. 作业二：完整功能测试

**难度系数：**★★☆☆☆

**描述：使用各个终端完成功能测试，用户端 -> 快递员端 -> 司机端 ，最后在后端管理端查看运单、运输任务等信息。**

# 6、面试连环问

**面试官问：**

- 能说一下xxl-job的分片式调度是在什么场景下使用的吗？这样做的好处是什么？
- 有用过分布式事务吗？你们是怎么用的？用在什么场景？
- 不同的运单流转节点是不一样的，你们如何将运单合并？如何确保redis的高可用？
- 你们系统中，车辆、车次和路线之间是什么关系？车辆有司机数量限制吗？
