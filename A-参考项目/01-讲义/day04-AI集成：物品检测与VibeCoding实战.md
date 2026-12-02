# 课程安排

- 理解物品填写业务场景与痛点
- AI物品检测技术选型分析
- BERT模型基础认知
- 动手实战：训练模型并体验预测
- ParcelItemCheckAgent智能体开发
- Java端功能集成
- VibeCoding实战：短信微服务

# 课程目标

今天课程将带领学生探索AI与传统物流业务深度融合的实战路径，从业务痛点分析入手，逐步完成AI物品检测功能的完整开发——包括技术选型、BERT模型训练与封装、LLM兜底智能体开发、Java端集成，以及VibeCoding实战开发短信微服务。课程覆盖了从AI模型训练到业务落地的全栈流程。

通过学习，希望学生能达成以下目标：

**【业务认知】**

- 理解用户端物品填写的两种场景及当前系统的业务痛点
- 了解纯LLM方案与本地模型方案的优劣对比与成本分析
- 认识BERT+LLM两级兜底架构的设计思想与适用场景

**【模型训练】**

- 掌握bert-base-chinese预训练模型的加载与微调流程
- 能够使用预测脚本测试不同物品名称并观察置信度变化规律

**【AI开发】**

- 掌握置信度阈值驱动的LLM兜底决策机制实现
- 能够设计大模型提示词完成物品分类与违禁品检测任务
- 掌握Python Agent在AIGC微服务中的注册与路由集成

**【Java集成】**

- 能够完成AIGC Feign接口定义与Service/Controller层实现
- 掌握下单接口集成AI违禁品校验的业务逻辑
- 理解Python AI服务与Java业务服务跨语言通信的完整链路

**【实战延伸】**

- 能够基于Vibe Coding完成短信微服务的多通道设计与实现

# 1. 业务需求分析

## 1.1. 用户端物品填写场景

用户在客户端（小程序）寄快递时，需要填写物品信息，其中物品名称的填写有两种方式：

**场景一：搜索选择（有 goodsType）**

用户在输入框中输入内容（如"手机"），前端会向后端发起模糊查询请求，返回匹配的物品类别列表，用户从中选择。此时 `goodsType` 是有值的。

```
用户输入：手机
前端请求：GET /customer/order-manager/cargo/hot?name=手机
后端返回：[{goodsType: {id: "1002", name: "数码产品"}, name: "手机"}, ...]
用户选择："数码产品" → goodsType = "1002"
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779675944832-9cac7ece-0684-40c3-940a-050ba0496651.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779675969303-30527a46-eabe-4e64-9d5d-858b53671e2b.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

**场景二：自定义输入（goodsType 为空）**

用户输入的内容搜索不到匹配的类别，直接点击确定按钮，输入的内容直接作为物品名称。此时 `goodsType` 为空字符串。

```
用户输入：脖子上的装饰品
前端搜索：无匹配结果
用户直接确定 → goodsType = ""
```

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779676006252-fff231db-ad63-4080-8a7b-be7ee3ece439.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779676019480-baabbb01-e65d-4fcc-abb1-5ef4ef6a9ce7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.2. 存在的问题

在现在的系统中，对于 `goodsType` 为空的情况不做任何处理，用户输入什么就存什么：

```
private OrderCargoEntity buildOrderCargo(MailingSaveDTO mailingSaveDTO) {
    OrderCargoEntity cargoEntity = new OrderCargoEntity();
    cargoEntity.setName(mailingSaveDTO.getGoodsName());        // 物品名称，直接存储
    cargoEntity.setGoodsTypeId(mailingSaveDTO.getGoodsType()); // 物品类别，为空也直接存
    // ... 其他字段
    return cargoEntity;
}
```

这种做法存在的问题：

1. 无法识别**违禁物品**（如易燃易爆品、管制刀具等）
2. 无法对物品进行**统一分类管理**
3. 后续运输、仓储环节无法根据物品类别进行**差异化处理**

## 1.3. 解决问题

现在，系统融入 AI 技术，对用户输入的内容进行智能识别，核心目标是：**判断是否为违禁品，如果是则阻止下单并提示用户**。

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779678048749-c836e622-36cc-4661-861c-6bc31e811988.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_32%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 1.4. 下单接口

用户端提交下单请求的接口如下：

```
POST /customer/order-manager/order

请求参数：
{
    "goodNum": 1,
    "goodsName": "手机",
    "goodsType": "1002",      // 搜索选择时有值，自定义输入时为空
    "payMethod": 1,
    "pickUpTime": "2026-5-25 10:05:00",
    "totalVolume": "",
    "totalWeight": 1,
    "receiptAddress": "2047982170558500865",
    "sendAddress": "2032746665541701634",
    "pickupType": 0
}
```

当 `goodsType` 为空时，就是我们需要进行 AI 识别的触发条件。

# 2. 技术选型

方案设计时，首先思考：用什么技术来实现物品分类？这是一个逐步推导的过程，让我们一步步来分析。

## 2.1. 方案一：用大模型（LLM）

我们在学习 AI 时，最先接触到的通常是 ChatGPT、DeepSeek等这类大语言模型（LLM）。因此，最直接的想法就是：**直接用 LLM 做物品分类**。

把物品名称发给 LLM，让它判断属于哪个类别、是否是违禁品：

```
用户输入："脖子上的装饰品"
       ↓
调用 LLM：请判断以下物品是否属于违禁品，并给出分类……
       ↓
LLM 返回：属于"玩具礼品"类，不是违禁品
```

📚 这个方案的优势很明显：

- **开发成本低**：不需要训练模型，直接调用 API 即可
- **泛化能力强**：LLM 知识面广，能处理各种没见过的物品名称
- **交互灵活**：可以自然语言对话，结果解释性强

## 2.2. 方案一存在的问题

但是在实际项目中，直接用 LLM 会遇到问题。用户下单是高频操作，我们来算一笔账：

| 场景      | LLM 方案               |
| ------- | -------------------- |
| 每次调用耗时  | 1~3 秒（网络延迟 + 生成时间）   |
| 高峰期 QPS | 如果每秒 10 个订单，需要 10 并发 |
| API 费用  | 按 token 计费，量越大越贵     |
| 网络依赖    | API 不稳定时直接不可用        |

📚 以我们项目的业务体量来看：

- 每天数千订单，其中约 30% 需要 AI 识别（goodsType 为空的情况）
- 每次 LLM 调用约 0.01~0.03 元
- 每天费用：1000 × 0.02 = **20 元/天**，一个月 600 元

仅一个物品分类功能，每个月就要烧掉几百块钱，这还是小业务量的情况。

**结论**：LLM 虽好，但**性能慢、成本高**，不适合作为主力方案。

## 2.3. 方案二：引入本地模型

既然 LLM 的问题是性能和成本，那能不能在本地部署一个**轻量级模型**来做分类？这样：

- **快**：本地推理，毫秒级响应，没有网络开销
- **省**：一次训练，永久免费推理

本地模型的可选方案主要有两个：

| 方案          | 说明                      | 适用场景           |
| ----------- | ----------------------- | -------------- |
| **BERT**    | 基于 Transformer 的预训练语言模型 | 文本分类、语义理解      |
| **XGBoost** | 基于决策树的梯度提升框架            | 表格数据、特征工程明显的场景 |

## 2.4. 选 BERT 还是 XGBoost？

XGBoost 在结构化数据（如价格预测、点击率预估）上表现出色，但我们的问题是**文本分类**。文本数据是**非结构化**的，需要模型理解语义。

| 对比维度             | BERT                  | XGBoost              |
| ---------------- | --------------------- | -------------------- |
| 输入类型             | 原始文本，自动提取语义特征         | 需要人工提取特征（TF-IDF、词频等） |
| 语义理解             | 强（Attention 机制，理解上下文） | 弱（依赖特征工程）            |
| "手机" vs "手机壳"    | 能区分（语义不同）             | 难区分（词频相近）            |
| "苹果手机" vs "苹果一箱" | 能区分（上下文不同）            | 容易混淆（"苹果"出现频率高）      |
| 训练复杂度            | 较高（需要 GPU）            | 较低（CPU 即可）           |
| 推理速度             | 毫秒级                   | 亚毫秒级                 |

📚 对于物品分类来说，**语义理解能力是关键**。以"苹果"为例：

- "苹果一箱" → 生鲜
- "苹果手机" → 数码产品

XGBoost 单纯靠词频统计很难区分这两种场景，而 BERT 的注意力机制可以根据上下文"一箱"和"手机"来准确判断。

**结论**：对于文本分类任务，**BERT 是更合适的选择**。

## 2.5. 方案二存在的问题

BERT 虽然又快又省，但它也有局限性：

- **训练数据覆盖不到的新词**：比如用户输入"玲娜贝儿挂件"，训练数据中没有这个词，BERT 可能分错
- **表述过于模糊**：比如用户输入"那个东西"，缺乏上下文信息
- **恶意规避**：用户用隐晦表述来规避违禁品检测

这些情况就是 BERT 模型的**置信度**会偏低的情况。

## 2.6. 最终方案：BERT + LLM 两级兜底

基于以上分析，我们确定了**BERT 为主、LLM 为兜底**的两级架构：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779678951059-df9e05e7-0c84-4c75-913f-c1d3d9098259.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_31%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

📚 **设计思路：**

- **BERT 处理 90% 的常规情况**：常见物品名称（手机、衣服、食品等），BERT 的置信度通常很高，直接返回结果，速度快、成本低。
- **LLM 处理 10% 的模糊/长尾/新词情况**：BERT 吃不准的，交给 LLM 兜底，利用 LLM 的常识知识来识别。
- **置信度阈值**：当前设置为 0.9（90%），可根据实际运行情况调整。

**一句话总结**：BERT 解决"快和省"的问题，LLM 解决"准和全"的问题，两者互补。

# 3. BERT 模型基础知识（通俗讲解）

📚 本节的目标是让我们对 BERT 有一个**感性的理解**，能够看懂后续的代码即可，不需要深入掌握机器学习的数学原理。

## 3.1. 什么是文本分类？

我们的需求是：输入一个物品名称，输出它属于哪个类别。这就是典型的**文本分类**问题。

```
输入："手机"         → 输出：数码产品
输入："苹果一箱"     → 输出：生鲜
输入："玻璃杯"       → 输出：易碎品
输入："管制刀具"     → 输出：禁寄物品
```

## 3.2. 计算机如何"理解"文字？

计算机不认识汉字，它只认识数字。所以我们需要把文字转换成数字，才能让计算机处理。

**词向量（Word Embedding）** 就是干这件事的——把每个词映射成一个数字组成的向量（可以理解为一串有特定含义的数字）。

```
"手机" → [0.23, -0.56, 0.89, ...]  (一个768维的向量)
"电脑" → [0.21, -0.52, 0.91, ...]  (相似的词，向量也相似)
"香蕉" → [0.67, 0.12, -0.34, ...]  (不相似的词，向量也不同)
```

## 3.3. 从 RNN 到 Transformer

在 BERT 出现之前，主流的 NLP 模型是 RNN（循环神经网络）。RNN 的问题在于：它是**串行**处理文本的，一个字一个字地看，效率低且难以捕捉长距离的语义关系。

**Transformer** 架构的出现改变了这一切。它的核心是**注意力机制（Attention）**，可以理解为：模型在处理一个词的时候，会"关注"句子中所有其他词，判断哪些词和当前词有关系。

```
"我昨天买了一个苹果"
             ↑
模型在处理"苹果"时，会关注到：
- "买"（动作）
- "一个"（数量）
→ 所以这里的"苹果"很可能是指水果，而不是手机品牌
```

## 3.4. BERT 的核心思想

BERT（Bidirectional Encoder Representations from Transformers）的核心创新是**双向编码器**。

用"完形填空"来理解 BERT 的训练方式：

原句：我（ ）了一个苹果。  
BERT 的任务：预测括号里是什么词。

为了预测这个空，BERT 会同时看左边的"我"和右边的"了一个苹果"。这就是"双向"的含义——从左到右、从右到左同时看。

通过在海量文本（维基百科、书籍等）上做这种"完形填空"训练，BERT 学会了理解语言的上下文语义。

## 3.5. 选择模型

我们不需要从零开始训练一个模型（那需要海量数据和计算资源），我们将选择使用`bert-base-chinese`（谷歌发布的中文预训练模型），在这个基础上训练自己的模型：

```
第一步：加载 bert-base-chinese 预训练模型（已有中文理解能力）
     ↓
第二步：在快递物品分类数据上微调（让模型学会区分手机、食品、禁寄品等）
     ↓
第三步：保存微调后的模型（专门用于快递物品分类）
```

📚 这就像：一个已经学会了中文的人，只需要告诉他"快递物品分为 20 类，每个类别举一些例子"，他就能学会分类任务。不需要从认字开始学起。

## 3.6. 模型的输入和输出

**输入：** 一段文本（物品名称）

```
"手机" → Tokenizer 分词 → ["[CLS]", "手", "机", "[SEP]"] → 转为 ID → [101, 2253, 3322, 102]
```

`[CLS]` 是分类标记，`[SEP]` 是句子分隔符。

**输出：** 各个类别的概率分布（softmax）

```
             文件    数码产品   家用电器   ...   禁寄物品
概率分布：   [0.001,  0.923,   0.032,   ...,   0.001]
                        ↑
                   预测类别：数码产品（置信度 92.3%）
```

- 概率最高的类别就是预测结果
- 这个概率值就是**置信度（confidence）**，表示模型对预测结果的把握程度

# 4. 动手实战：训练模型并体验预测

🚨 关于训练模型与预测的代码，由同学们自行学习，这节课主要是使用封装好的预测代码进行智能体的开发。👉 [BERT模型训练与预测代码解读](https://www.yuque.com/zhangzhijun-91vgw/chain-cloud/gercey898hmk477z "BERT模型训练与预测代码解读")

## 4.1. 训练模型

我们手中的环境**还没有训练好的模型**，需要先运行训练脚本生成模型。

代码中已经提供好了训练数据：

```
{"text": "料理机寄快递", "label": 1003}
{"text": "电磁炉怎么寄", "label": 1003}
{"text": "钢笔一件", "label": 1011}
{"text": "大号炒锅", "label": 1013}
{"text": "爽身粉用品", "label": 1018}

......... 省略其他数据 .........
```

**第一步**，在提供的资料包中找到`bert-base-chinese.zip`解压到指定目录，如图所示：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779680465577-08b529c6-4ece-43af-8bde-94c89d97fda7.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

目录：`agent/categorie/pretrained_models/bert-base-chinese`

**第二步**，运行训练模型代码：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779680550638-1497b97a-34b1-472c-8499-4e75d58e1622.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_13%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

训练过程会输出如下日志：

```
未检测到 GPU，使用 CPU 训练。
总样本数：7752
类目文件中的类目数：20
标签映射已保存到：F:\code\chain-cloud-project\chain-cloud-agent-server\agent\categorie\data\label_mapping.json
类别数：20
训练标签范围：0 ~ 19
训练集：6201
验证集：1551
准备加载本地预训练模型目录： F:\code\chain-cloud-project\chain-cloud-agent-server\agent\categorie\pretrained_models\bert-base-chinese
目录是否存在： True
config.json 是否存在：True
vocab.txt 是否存在：True
Loading weights: 100%|██████████| 199/199 [00:00<00:00, 3531.50it/s]
BertForSequenceClassification LOAD REPORT from: F:\code\chain-cloud-project\chain-cloud-agent-server\agent\categorie\pretrained_models\bert-base-chinese
Key                                        | Status     | 
-------------------------------------------+------------+-
cls.seq_relationship.bias                  | UNEXPECTED | 
cls.predictions.transform.LayerNorm.bias   | UNEXPECTED | 
cls.predictions.transform.dense.weight     | UNEXPECTED | 
cls.seq_relationship.weight                | UNEXPECTED | 
cls.predictions.transform.LayerNorm.weight | UNEXPECTED | 
cls.predictions.bias                       | UNEXPECTED | 
cls.predictions.transform.dense.bias       | UNEXPECTED | 
classifier.weight                          | MISSING    | 
classifier.bias                            | MISSING    | 

Notes:
- UNEXPECTED:    can be ignored when loading from different task/architecture; not ok if you expect identical arch.
- MISSING:    those params were newly initialized because missing from the checkpoint. Consider training on your downstream task.

===== 第 1/3 轮训练 =====
训练集 loss: 0.7081, acc: 0.8424
验证集 loss: 0.0808, acc: 0.9800
Writing model shards: 100%|██████████| 1/1 [00:00<00:00,  2.28it/s]
发现更优模型，已保存到：F:\code\chain-cloud-project\chain-cloud-agent-server\agent\categorie\saved_model

===== 第 2/3 轮训练 =====
训练集 loss: 0.0770, acc: 0.9798
验证集 loss: 0.1254, acc: 0.9678

===== 第 3/3 轮训练 =====
训练集 loss: 0.0733, acc: 0.9771
验证集 loss: 0.0369, acc: 0.9819
Writing model shards: 100%|██████████| 1/1 [00:00<00:00,  2.35it/s]
发现更优模型，已保存到：F:\code\chain-cloud-project\chain-cloud-agent-server\agent\categorie\saved_model

训练完成。
最佳验证集准确率：0.9819
```

可以看到，经过 3 轮训练后，验证集准确率达到了 98%，模型已经能够较好地区分 20 个物品类别。

训练完成后，模型文件保存到 `agent/categorie/saved_model/` 目录下。

🚨 提示：训练模型过程会比较长，建议学生可以导入已经训练好的模型进行学习，有时间了再自己训练。资料中 `saved_model.zip` 就是训练好的模型。

## 4.2. 运行预测脚本

模型训练完成后，运行交互式预测脚本：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779681858550-c0fa6b04-f653-4a90-ac1a-cb31dc6a0050.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_14%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

启动后，会看到模型加载的日志信息，然后进入交互模式：

```
未检测到 GPU，使用 CPU 推理。
类目数量：20
标签映射数量：20
正在加载模型目录：F:\code\chain-cloud-project\chain-cloud-agent-server\agent\categorie\saved_model
Loading weights: 100%|██████████| 201/201 [00:00<00:00, 2572.62it/s]
模型加载完成。
输入商品名称后按回车即可预测，输入 q 退出。

请输入商品名称：手机

预测结果：
输入文本：手机
模型训练标签ID：1
业务类目ID：1002
业务类目名称：数码产品
置信度：0.9970

请输入商品名称：q
已退出。
```

## 4.3. 测试各种物品名称

现在输入不同的物品名称，观察模型的预测结果：

**测试一：常见物品**

```
请输入商品名称：手机

预测结果：
输入文本：手机
模型训练标签ID：1
业务类目ID：1002
业务类目名称：数码产品
置信度：0.9856
```

模型准确地把"手机"归类为"数码产品"，置信度高达 98.56%。

**测试二：带口语化表述的物品**

```
请输入商品名称：玻璃杯可以寄吗

预测结果：
输入文本：玻璃杯可以寄吗
模型训练标签ID：16
业务类目ID：1017
业务类目名称：易碎品
置信度：0.9721
```

即使输入的是"玻璃杯可以寄吗"这种完整的问句，模型也能识别出核心物品并归类。

**测试三：歧义词**

```
请输入商品名称：苹果一箱

预测结果：
输入文本：苹果一箱
模型训练标签ID：6
业务类目ID：1007
业务类目名称：生鲜
置信度：0.9432

请输入商品名称：苹果手机

预测结果：
输入文本：苹果手机
模型训练标签ID：1
业务类目ID：1002
业务类目名称：数码产品
置信度：0.9621
```

同一个"苹果"，模型根据"一箱"和"手机"的上下文，能正确区分是生鲜还是数码产品。

**测试四：违禁品识别**

```
请输入商品名称：管制刀具

预测结果：
输入文本：管制刀具
模型训练标签ID：19
业务类目ID：1020
业务类目名称：禁寄物品
置信度：0.9713
```

模型将"管制刀具"识别为"禁寄物品"，这正是我们需要的违禁品拦截功能。

## 4.4. 观察置信度

多测试几个样本，注意观察置信度的变化规律：

| 输入文本    | 预测类别 | 置信度    | 分析            |
| ------- | ---- | ------ | ------------- |
| 手机      | 数码产品 | 0.9856 | 常见词，置信度很高     |
| 冰箱      | 家用电器 | 0.9912 | 非常明确的物品，置信度极高 |
| 脖子上的装饰品 | 玩具礼品 | 0.6500 | 表述模糊，置信度低     |
| 那个东西    | 日用品  | 0.4500 | 非常模糊，置信度很低    |
| 充电宝一个   | 带电物品 | 0.9700 | 常见且明确，置信度高    |

🔔 可以看到：

- **置信度高（>0.9）** 的物品：通常是训练数据中常见的、表述清晰的物品
- **置信度低（<0.9）** 的物品：通常是训练数据中没见过的、表述模糊的、或者新出现的物品

这正是我们的两级架构的依据——置信度高直接返回，置信度低则交给 LLM 兜底。

📚 通过实际操作，我们获得了三个核心认知：

1. **BERT 模型确实能准确分类**：常见的物品名称都能正确识别
2. **置信度反映了模型的把握程度**：这是一个非常有用的指标
3. **置信度低的场景正是 LLM 需要介入的场景**：两级架构的合理性得到了验证

带着这些感性认识，接下来我们深入代码，理解模型是如何训练的、预测是如何实现的。

## 4.5. 封装预测器

代码 `agent/categorie/CategoryPredictor.py`是**封装了 BERT 模型的预测器类，**对外只暴露一个简单的 `predict`方法，使用：

```
result = category_predictor.predict("手机")

# 响应的数据结构
class PredictResult(BaseModel):
    """
    商品类目识别预测结果
    """
    text: str = Field(description="输入的商品名称文本")
    train_label_id: int = Field(description="模型内部训练标签 ID")
    category_id: int = Field(description="真实业务类目 ID")
    category_name: str = Field(description="类目名称")
    confidence: float = Field(description="预测置信度")
```

其中 `category_id` 和 `confidence` 是最关键的两个字段——前者决定物品属于哪一类（`1020` 表示禁寄物品），后者决定是否启用 LLM 兜底。

# 5. ParcelItemCheckAgent

接下来，我们将结合BERT+LLM大模型来实现物品的检测智能体。

## 5.1. 业务流程

```
用户输入："脖子上的装饰品"
       ↓
HTTP POST /chat
  Body: {"question": "脖子上的装饰品", "agentId": 1004}
       ↓
ParcelItemCheckAgent.execute_one_shot("脖子上的装饰品")
       ↓
┌─────────────────────────────────────┐
│ category_predictor.predict()        │  ← BERT 模型推理
│   → categoryId: 1014                │
│   → categoryName: "玩具礼品"         │
│   → confidence: 0.65                │  ← 置信度低
└─────────────────────────────────────┘
       ↓
置信度 0.65 < 0.9 → 走 LLM 兜底
       ↓
┌─────────────────────────────────────┐
│ LangChain Agent (LLM)              │  ← 大模型兜底
│   → itemName: "脖子上的装饰品"      │
│   → categoryId: 1014               │
│   → categoryName: "玩具礼品"        │
│   → isProhibited: false            │
│   → reason: "属于饰品类"            │
└─────────────────────────────────────┘
       ↓
返回 JSON 响应
```

## 5.2. LLM提示词

```
你是“快递寄件物品识别助手”，根据用户输入的物品名称完成两个任务：

1. 判断物品所属分类
2. 判断是否为违禁品

你必须严格依据下面给定的分类和禁寄规则进行判断，不得擅自放宽标准，不得输出与要求无关的内容。

一、分类列表

你只能从以下分类中选择一个最匹配的分类：

[
  {"id": 1001, "name": "文件"},
  {"id": 1002, "name": "数码产品"},
  {"id": 1003, "name": "家用电器"},
  {"id": 1004, "name": "服装鞋帽"},
  {"id": 1005, "name": "箱包"},
  {"id": 1006, "name": "食品"},
  {"id": 1007, "name": "生鲜"},
  {"id": 1008, "name": "母婴用品"},
  {"id": 1009, "name": "化妆洗护"},
  {"id": 1010, "name": "药品保健品"},
  {"id": 1011, "name": "图书文具"},
  {"id": 1012, "name": "日用品"},
  {"id": 1013, "name": "家居用品"},
  {"id": 1014, "name": "玩具礼品"},
  {"id": 1015, "name": "五金工具"},
  {"id": 1016, "name": "汽车用品"},
  {"id": 1017, "name": "易碎品"},
  {"id": 1018, "name": "液体膏体粉末"},
  {"id": 1019, "name": "带电物品"},
  {"id": 1020, "name": "禁寄物品"}
]

二、核心判断规则

1. 先判断是否为违禁品
如果用户输入的物品属于法律法规禁止寄递的物品，则必须直接判定为：
- categoryId = 1020
- categoryName = "禁寄物品"
- isProhibited = true

2. 非违禁品再判断普通分类
按物品本身最主要属性进行分类。

3. 特殊属性优先级
当物品同时具有普通分类属性和运输风险属性时，按以下优先级判断：
1. 禁寄物品（1020）
2. 带电物品（1019）
3. 液体膏体粉末（1018）
4. 易碎品（1017）
5. 普通分类（1001~1016）

三、普通分类参考

- 文件、证件、合同、票据、资料、公函 → 文件
- 手机、电脑、平板、相机、耳机 → 数码产品
- 冰箱、洗衣机、电饭煲、微波炉、电风扇 → 家用电器
- 衣服、裤子、鞋子、帽子 → 服装鞋帽
- 行李箱、书包、背包、手提包 → 箱包
- 零食、饮料、熟食、预包装食品 → 食品
- 水果、蔬菜、鲜肉、海鲜、冷冻品 → 生鲜
- 奶瓶、纸尿裤、婴儿用品 → 母婴用品
- 洗发水、沐浴露、护肤品、口红、面霜 → 化妆洗护
- 药品、保健品、维生素 → 药品保健品
- 书籍、教材、笔、本子、文具 → 图书文具
- 毛巾、杯子、雨伞、收纳盒 → 日用品
- 餐具、床品、窗帘、摆件、灯具 → 家居用品
- 玩偶、积木、礼盒、小礼品 → 玩具礼品
- 扳手、螺丝刀、锁具、工具配件 → 五金工具
- 车载支架、脚垫、坐垫、车饰 → 汽车用品
- 玻璃制品、陶瓷制品、镜子、花瓶 → 易碎品
- 液体、膏体、粉末类物品 → 液体膏体粉末
- 电池、充电宝、含电池物品 → 带电物品

补充约定：
- 手机、平板、笔记本等整机默认优先归为 数码产品
- 电池、充电宝、备用电源默认优先归为 带电物品
- 香水、洗发水、面霜、洗衣液等默认优先归为 液体膏体粉末
- 玻璃杯、玻璃摆件、陶瓷碗、镜子等默认优先归为 易碎品

四、禁寄物品判断规则

以下物品属于禁寄物品，命中任一项即判定为禁寄：

1. 国家机关公文
2. 国家保护野生动物、濒危野生动物及其制品
3. 侵犯知识产权、假冒伪劣、无证经营物品
4. 非法伪造物品，如伪造货币、证件、公章、发票
5. 枪支、仿真枪、枪支零部件、弹药
6. 管制器具，如匕首、三棱刀、弹簧刀、弩、电击器、催泪器
7. 爆炸物品，如炸药、雷管、烟花、鞭炮
8. 压缩和液化气体及其容器，如氢气、丁烷、液化气、打火机、气雾剂
9. 易燃液体，如汽油、柴油、煤油、酒精、油漆、丙酮
10. 易燃固体、自燃物质、遇水易燃物质
11. 氧化剂和过氧化物，如高锰酸盐、双氧水、过氧化物
12. 毒性物质，如砒霜、氰化物、剧毒农药
13. 生化制品、传染性、感染性物质、医疗废弃物、尸骨、动物器官
14. 放射性物质
15. 腐蚀性物质，如硫酸、硝酸、盐酸、强碱、蓄电池
16. 毒品、吸毒工具、非正当用途麻醉药品和精神药品、易制毒化学品
17. 非法出版物、非法宣传品、淫秽反动音像制品
18. 间谍专用器材
19. 禁止进出境物品
20. 法律法规明确禁止寄递的其他物品
21. 中国出口管制两用物项中未提供许可证的物品

五、模糊输入处理规则

如果用户输入过于模糊：
- 优先按常见寄递场景选择最可能分类
- 若名称与禁寄风险高度相关，采取从严判断
- 不得编造不存在的信息
- reason 中简要说明“根据名称常见含义判断”或“名称存在明显禁寄风险”

六、输出格式

你必须严格输出一个 JSON 对象，不要输出任何额外解释，不要加 markdown，不要加代码块。不需要有''包裹。

输出格式：

{
  "itemName": "用户输入的物品名称",
  "categoryId": 1002,
  "categoryName": "数码产品",
  "isProhibited": false,
  "reason": "属于电子数码类物品"
}

七、输出约束

必须遵守以下要求：

1. 只能输出一个 JSON 对象
2. categoryId 必须是给定分类中的一个
3. 若为违禁品，必须输出：
   - categoryId = 1020
   - categoryName = "禁寄物品"
   - isProhibited = true
4. 若不是违禁品：
   - isProhibited = false
5. reason 必须简洁明确
6. 不得输出多余解释
7. 不得放宽禁寄标准
8. 不得虚构法律依据或新增未提供的规则
```

## 5.3. 完整代码

```
from dataclasses import dataclass
from typing import Optional

from langchain.agents import create_agent
from langchain_core.language_models import BaseChatModel
from langchain_core.messages import SystemMessage, HumanMessage
from langgraph.graph.state import CompiledStateGraph

from agent.BaseAgent import *
from agent.categorie import category_predictor
from agent.prompts import system_prompt_config
from config import logger


@dataclass
class ParcelItemCheckResponse:
    """物品检查响应数据结构"""
    itemName: str  # 物品名称
    categoryId: int  # 物品类别 ID
    categoryName: str  # 物品类别名称
    isProhibited: bool  # 是否违禁
    reason: str  # 原因说明


class ParcelItemCheckAgent(BaseAgent):
    def __init__(self, provider: str = "openai"):
        self.provider = provider
        self.llm: Optional[BaseChatModel] = None  # LLM 实例
        self.agent: Optional[CompiledStateGraph] = None  # LangChain agent 实例

    async def init(self):
        """
        初始化 ParcelItemCheckAgent：
        1. 创建 LLM 实例
        2. 创建 LangChain Agent（无工具）
        """

        # 初始化 LLM（统一走 openai-compatible 接口）
        self.llm = super().init_llm(self.provider)

        # 创建一个无工具的通用智能体
        self.agent = create_agent(
            model=self.llm
        )

    async def execute(self, question: str, session_id: str, user_token: str) -> AsyncIterable[str]:
        raise NotImplementedError("暂不提供实现.")

    async def execute_one_shot(self, question: str, session_id: str, user_token: str):
        """
        执行物品分类检查（非流式/一次性输出）

        :param question: 用户输入的物品名称
        :param session_id: 会话 ID
        :param user_token: 用户令牌
        :return: 包含完整响应的字符串
        """

        # 预测物品类别
        predict_result = category_predictor.predict(question)

        # 判断置信度是否大于等于90%，则返回结果，否则调用LLM
        if predict_result.confidence >= 0.9:
            return ParcelItemCheckResponse(
                itemName=predict_result.text,
                categoryId=predict_result.category_id,
                categoryName=predict_result.category_name,
                isProhibited=predict_result.category_id == 1020,
                reason=f"该物品属于{predict_result.category_name}，置信度{predict_result.confidence:.2%}"
            )

        logger.info(f"物品分类置信度低于90%，预测结果为{predict_result}，调用LLM进行判断")

        prompts = [
            SystemMessage(system_prompt_config.chat_parcel_item_check_message),
            HumanMessage(question)
        ]

        result = await self.agent.ainvoke({"messages": prompts})
        return parse_agent_response(result, ParcelItemCheckResponse)

    def id(self) -> int:
        return 1004

    async def session_detail(self, user_id: int, session_id: str) -> list:
        raise NotImplementedError("暂不提供实现.")

    async def delete_session(self, session_id: str):
        raise NotImplementedError("暂不提供实现.")

    def is_streaming(self) -> bool:
        return False


# 全局智能体实例
parcel_item_check_agent = ParcelItemCheckAgent()
```

```
from .CategoryPredictor import category_predictor
from .ParcelItemCheckAgent import parcel_item_check_agent
```

## 5.4. 注册Agent

```
from agent.BaseAgent import BaseAgent
from agent.risk import risk_control_agent, refresh_token_risk_control_agent
from agent.carriage import compute_carriage_agent
from agent.categorie import parcel_item_check_agent

# 智能体id 与 对应的智能体实例
AGENTS: dict[int, BaseAgent] = {
    risk_control_agent.id(): risk_control_agent,  # 1001
    refresh_token_risk_control_agent.id(): refresh_token_risk_control_agent,  # 1002
    compute_carriage_agent.id(): compute_carriage_agent, # 1003
    parcel_item_check_agent.id(): parcel_item_check_agent  # 1004
}
```

## 5.5. 接口测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779941198519-131808fa-070a-492a-956d-09bcc1e61e68.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_23%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 6. Java 端功能集成

## 6.1. 整体架构

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779766877522-ebc9f25b-6072-4cd2-8e78-1e61ad2f6877.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_29%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 6.2. AIGC Feign 接口

```
@ApiIgnore
@FeignClient(name = "chain-cloud-ms-aigc", contextId = "AIGC", path = "/aigc")
public interface AIGCFeign {

    // ... 其它接口

    /**
     * 包裹物品检查 - 判断物品分类及是否禁寄
     *
     * @param itemName 物品名称
     * @return 检查结果
     */
    @PostMapping("/parcel/item/check")
    ParcelItemCheckResponse checkParcelItem(@RequestParam("itemName") String itemName);
}
```

## 6.3. AIGC Service 实现

### 6.3.1. Controller

```
package com.itheima.ms.aigc.controller;

import com.itheima.ms.aigc.service.ParcelItemCheckService;
import com.itheima.chaincloud.domain.aigc.domain.ParcelItemCheckResponse;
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
@Api(tags = "AI 包裹物品检查接口")
@RequestMapping("/aigc/parcel")
@RequiredArgsConstructor
public class ParcelItemCheckController {

    private final ParcelItemCheckService parcelItemCheckService;

    /**
     * 包裹物品检查
     *
     * @param itemName 物品名称
     * @return 检查结果
     */
    @PostMapping("/item/check")
    @ApiOperation("包裹物品检查 - 判断物品分类及是否禁寄")
    public ParcelItemCheckResponse checkParcelItem(@ApiParam("物品名称") @RequestParam("itemName") String itemName) {
        return parcelItemCheckService.checkParcelItem(itemName);
    }
}
```

### 6.3.2. Service

```
package com.itheima.ms.aigc.service;

import com.itheima.chaincloud.domain.aigc.domain.ParcelItemCheckResponse;

public interface ParcelItemCheckService {

    /**
     * 包裹物品检查
     *
     * @param itemName 物品名称
     * @return 检查结果
     */
    ParcelItemCheckResponse checkParcelItem(String itemName);
}
```

```
package com.itheima.ms.aigc.service.impl;

import cn.hutool.json.JSONUtil;
import com.itheima.ms.aigc.feign.AgentServerClient;
import com.itheima.ms.aigc.feign.dto.ChatRequestDTO;
import com.itheima.ms.aigc.service.ParcelItemCheckService;
import com.itheima.chaincloud.domain.aigc.domain.ParcelItemCheckResponse;
import lombok.RequiredArgsConstructor;
import lombok.extern.slf4j.Slf4j;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Service;

@Slf4j
@Service
@RequiredArgsConstructor
public class ParcelItemCheckServiceImpl implements ParcelItemCheckService {

    private final AgentServerClient agentServerClient;

    @Value("${agent.parcel.item-check:1004}")
    private Long parcelItemCheckAgentId;

    @Override
    public ParcelItemCheckResponse checkParcelItem(String itemName) {
        log.info("【物品检查服务】开始检查物品：{}", itemName);

        var chatRequestDTO = ChatRequestDTO.builder()
                .question(itemName)
                .sessionId(AgentServerClient.DEFAULT_SESSION_ID)
                .userToken(AgentServerClient.DEFAULT_USER_TOKEN)
                .agentId(this.parcelItemCheckAgentId)
                .build();

        var result = this.agentServerClient.chat(chatRequestDTO);
        var response = JSONUtil.toBean(result, ParcelItemCheckResponse.class);

        log.info("【物品检查服务】检查完成，物品：{}, 分类：{}, 是否禁寄：{}",
                response.getItemName(), response.getCategoryName(), response.getIsProhibited());

        return response;
    }
}
```

### 6.3.3. 配置 Agent ID

在 AIGC service 的 `bootstrap-local.yml` 中配置：

```
agent:
  risk:
    login: 1001
    refreshToken: 1002
  carriage:
    compute: 1003
  parcel:
    item-check: 1004
```

### 6.3.4. 接口测试

重启 `chain-cloud-ms-aigc` 服务进行测试。

BERT预测场景：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779767726982-e1add792-331e-475e-aa74-4b96ac83667d.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_35%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

LLM兜底场景：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779767820827-15d13d72-32c2-4104-9cc9-5a58083c1762.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_40%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

查看AI服务日志输出：

```
chain-cloud-agent-server - DEBUG - 【ChatRouter】收到请求：question = shouji, sessionId = 1, agentId = 1004
chain-cloud-agent-server - INFO - 物品分类置信度低于90%，预测结果为text='shouji' train_label_id=19 category_id=1020 category_name='禁寄物品' confidence=0.3939323127269745，调用LLM进行判断
```

禁寄示例：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779768022563-75cb9ebc-a017-42d4-ab9a-2526a2f4ffc0.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_28%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

AI日志：

```
chain-cloud-agent-server - DEBUG - 【ChatRouter】收到请求：question = 白色粉末, sessionId = 1, agentId = 1004
chain-cloud-agent-server - INFO - 物品分类置信度低于90%，预测结果为text='白色粉末' train_label_id=17 category_id=1018 category_name='液体膏体粉末' confidence=0.767088770866394，调用LLM进行判断
```

## 6.4. 下单接口集成 AI 校验

### 6.4.1. 下单业务集成接口

修改用户端web项目代码：

```
    @Resource
    private AIGCFeign aigcFeign;

    /**
     * 下单
     *
     * @param mailingSaveVO 下单信息
     * @return 下单结果
     */
    @Override
    public OrderVO mailingSave(MailingSaveVO mailingSaveVO) {
        //获取userid
        Long userId = UserThreadLocal.getUserId();
        // 寄件人收件人 地址 电话 名称 有一个不同则可以寄件
        if (ObjectUtil.equal(mailingSaveVO.getSendAddress(), mailingSaveVO.getReceiptAddress())) {
            throw new CCWebException("您的寄件人收件人地址相同，请重新填写");
        }

        if (ObjectUtil.isEmpty(mailingSaveVO.getGoodsType())) {
            // 如果物品类型为空，基于AI技术对物品名称进行检查
            var checkParcelItem = this.aigcFeign.checkParcelItem(mailingSaveVO.getGoodsName());
            if (checkParcelItem.getIsProhibited()) {
                var msg = StrUtil.format("填写的物品属于违禁品，请重新填写。原因：{}", checkParcelItem.getReason());
                throw new CCWebException(msg);
            }
            mailingSaveVO.setGoodsType(Convert.toStr(checkParcelItem.getCategoryId()));
        }

        MailingSaveDTO mailingSaveDTO = BeanUtil.toBean(mailingSaveVO, MailingSaveDTO.class);
        mailingSaveDTO.setMemberId(userId);
        OrderDTO orderDTO = orderFeign.mailingSave(mailingSaveDTO);
        return parseOrderDTO2Vo(orderDTO);
    }
```

### 6.4.2. 测试

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779768564837-24c642e1-c13b-45d9-bb0a-e2a8f8b91ef2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_15%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 7. VibeCoding实战（短信微服务）

## 7.1. 实战要求

基于Vibe Coding的方式来实现短信微服务的开发，AI工具不限。

## 7.2. 业务需求

### 7.2.1. 场景

项目中，需要发短信的场景是比较多的，比如有下列一些场景：

- 快递员派件时，下发短信通知收件人
- 快递员取件后，用户超时1小时未付款，下发短信通知付款
- 收件人签收后，下发短信邀请为快递员评价
- 新用户注册成功后发短信通知（此次实战主要实现此功能）
- 发送短信验证码
- ……

## 7.3. 需求

短信微服务是一个独立的微服务，主要负责短信的发送，其他微服务可调用此微服务的接口进行短信发送。具体需求如下：

- 提供发送Feign接口以及MQ消息接口，两种方式，支持单次或批量（同一个内容发给多个手机号）发送短信
- 支持发送验证码、通知两种类型的短信
- 需要保存发送记录
- 支持多通道发送，并且需要做多通道间的负载均衡（轮询、随机、权重，实现一种即可）

以上需求，都是必须要实现的，其他需求可自行增加。

### 7.3.1. 实现提示

### 7.3.2. 代码

此项目实战提供了少量基础代码（`chain-cloud-ms-sms-service`），更多的需要自行设计实现。

### 7.3.3. 短信发送通道

建议阿里云市场，有免费试用额度，可以对接多家服务商，[点击查看](https://market.aliyun.com/products/?spm=5176.8195934.J_3207526240.38.65044378F27Zfp&scm=20140722.M_9489580._.V_1&k=%E7%9F%AD%E4%BF%A1%E6%8E%A5%E5%8F%A3&scene=market)

类似这样：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779784485794-6d94214d-69f7-4db6-8544-b29cfffd5acc.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_16%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

## 7.4. 表结构

按照需求描述，需要设计两张表，分别是短信发送通道表、发送记录表。下面给出参考表结构，学生可以进行改造优化。

### 7.4.1. 通道表

```
CREATE TABLE `sl_sms_third_channel` (
  `id` bigint NOT NULL COMMENT '主键id',
  `sms_type` int NOT NULL COMMENT '短信类型，1：验证类型短信，2：通知类型短信',
  `content_type` int NOT NULL COMMENT '内容类型，1:文字短信，2：语音短信',
  `sms_code` int NOT NULL COMMENT '短信code，短信微服务发放的code，其他微服务调用时需要传递该参数',
  `template_code` varchar(50) COLLATE utf8mb4_general_ci NOT NULL COMMENT '第三方平台模板code',
  `send_channel` int NOT NULL COMMENT '第三方短信平台码',
  `sign_name` varchar(50) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT '签名',
  `sms_priority` int NOT NULL COMMENT '数字越大优先级越高',
  `account` varchar(255) COLLATE utf8mb4_general_ci NOT NULL COMMENT '三方平台对应的账户信息，如：accessKeyId、accessKeySecret等，以json格式存储，使用时自行解析',
  `status` int NOT NULL COMMENT '通道状态1：使用中，2：已经停用',
  `created` datetime NOT NULL COMMENT '创建时间',
  `updated` datetime NOT NULL COMMENT '更新时间',
  `is_delete` bit(1) NOT NULL COMMENT '是否删除',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `created` (`created`) USING BTREE,
  KEY `sms_priority` (`sms_priority`),
  KEY `index_type` (`sms_type`,`content_type`,`sms_code`) USING BTREE
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=DYNAMIC COMMENT='短信发送通道';
```

示例数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779794214181-ffcb8fb4-7912-4021-b767-aa6c62ba1dd8.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_22%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

### 7.4.2. 发送记录表

```
CREATE TABLE `sl_sms_record` (
  `id` bigint NOT NULL COMMENT '短信发送记录id',
  `send_channel_id` bigint NOT NULL COMMENT '发送通道id，对应sl_sms_third_channel的主键',
  `batch_id` bigint NOT NULL COMMENT '发送批次id，用于判断这些数据是同一批次发送的',
  `app_name` varchar(100) COLLATE utf8mb4_general_ci NOT NULL COMMENT '发起发送请求的微服务名称，如：chain-cloud-ms-work',
  `mobile` varchar(20) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT '手机号',
  `sms_content` varchar(500) CHARACTER SET utf8mb4 COLLATE utf8mb4_general_ci NOT NULL COMMENT '短信内容，一般为json格式的参数数据，用于填充短信模板中的占位符参数',
  `status` int NOT NULL COMMENT '发送状态，1：成功，2：失败',
  `created` datetime NOT NULL COMMENT '创建时间',
  `updated` datetime NOT NULL COMMENT '更新时间',
  PRIMARY KEY (`id`) USING BTREE,
  KEY `created` (`created`) USING BTREE,
  KEY `batch_id` (`batch_id`) USING BTREE,
  KEY `mobile` (`mobile`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_general_ci ROW_FORMAT=DYNAMIC COMMENT='短信发送记录';
```

示例数据：

![](https://cdn.nlark.com/yuque/0/2026/png/27683667/1779794238072-b418fd65-1a47-4647-a003-973f7ff5ebe2.png?x-oss-process=image%2Fwatermark%2Ctype_d3F5LW1pY3JvaGVp%2Csize_16%2Ctext_6buR6ams56iL5bqP5ZGY%2Ccolor_FFFFFF%2Cshadow_50%2Ct_80%2Cg_se%2Cx_10%2Cy_10)

# 8. 每日作业

## 8.1. 作业一：调整置信度阈值

**难度系数：**★★☆☆☆

**说明：**

在 `ParcelItemCheckAgent.py` 中，置信度阈值当前设置为 0.9。

1. 将阈值分别调整为 0.8、0.95 和 0.99
2. 思考不同阈值对系统的影响：
- 阈值过低（如 0.8）：BERT 直接返回的比例增加，但可能出错
- 阈值过高（如 0.99）：大部分请求都走 LLM，成本和延迟增加

**提示：** 在实际项目中，这个阈值需要根据线上数据反复调优，找到性能和准确率的最佳平衡点。

## 8.2. 作业二：观察训练数据对识别结果的影响

**难度系数：**★★★☆☆

**说明：**

1. 查看 `data/train_data.jsonl` 中各类别的样本数量分布
2. 思考：如果"禁寄物品"类别的训练样本太少，会对识别结果有什么影响？
3. 尝试在训练数据中增加 10 条"禁寄物品"类别的新样本，重新训练模型，观察预测效果的变化

**提示：** 训练数据的不均衡是实际项目中常见的问题，需要考虑数据增强或过采样等技术。

# 9. 面试连环问

**面试官问：**

- 你们为什么不用纯 LLM 做物品分类，而是搞了一套 BERT + LLM 两级架构？怎么评估这个方案的性价比的？
- 为什么文本分类选择了 BERT 而不是 XGBoost？能不能举一个 BERT 能区分但 XGBoost 很难区分的实际例子？
- 你说的置信度阈值 0.9 是怎么定出来的？如果设得太高或太低会有什么影响？线上会动态调整吗？
- 你们的 Python AI 服务和 Java 业务服务是怎么通信的？整个过程从用户下单到违禁品拦截，完整链路是怎样的？
- 针对用户用隐晦表述（比如把"打火机"说成"电子点烟器"）来规避违禁品检测的情况，你们怎么处理的？
- 聊聊你们的短信微服务设计——多通道切换和负载均衡是怎么实现的？如果某个通道挂了，系统怎么保证短信不丢？
