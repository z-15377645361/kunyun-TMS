## 一、训练数据

训练数据位于 `agent/categorie/data/` 目录下，包含三个文件：

### 1.1 categories.json - 类目定义

定义了 20 个物流物品类别，每个类别有一个业务 ID 和名称。

```
[
  {"id": 1001, "name": "文件"},
  {"id": 1002, "name": "数码产品"},
  {"id": 1003, "name": "家用电器"},
  // ... 共20个类目
  {"id": 1020, "name": "禁寄物品"}
]
```

这 20 个类目覆盖了物流运输中最常见的物品类型。其中特别注意 `id=1020` 的"禁寄物品"——这就是我们做违禁品拦截的判断依据。

### 1.2 train_data.jsonl - 训练数据

每行一个 JSON 对象，包含物品名称文本和对应的业务类目 ID。共 1148 条训练数据。

```
{"text": "手机一件", "label": 1002}
{"text": "苹果一箱", "label": 1007}
{"text": "玻璃杯一个", "label": 1017}
{"text": "菜刀可以寄吗", "label": 1013}
{"text": "充电宝一个", "label": 1019}
```

注意看，训练数据的文本是**用户真实的表达方式**：

- 包含数量词："手机**一件**"、"苹果**一箱**"

- 包含疑问句式："菜刀**可以寄吗**"

- 包含口语化表达："**那个**充电宝"、"**帮我寄**玻璃杯"

这样训练出来的模型更贴近实际使用场景，不会因为用户加了"可以寄吗"就识别不出来。

### 1.3 label_mapping.json - 标签映射

这份文件是训练时**自动生成**的，供预测脚本使用：

```
{
  "label2id": { "1001": 0, "1002": 1, "1003": 2, ... },
  "id2label": { "0": 1001, "1": 1002, "2": 1003, ... }
}
```

## 二、为什么要做标签映射？

你可能注意到了，训练数据中的 label 是 `1002`、`1007` 这样的数字，看起来可以直接用，为什么还要做一层映射？

原因在于模型训练时使用的损失函数——**CrossEntropyLoss（交叉熵损失）**。这个函数要求标签必须是 **0 到 num_labels-1 的连续整数**。

而我们的业务类目 ID（1001, 1002, ..., 1020）之间是有跳跃的。所以需要做一层映射：

```
业务类目 ID             模型训练标签 ID
1001（文件）      →     0
1002（数码产品）   →     1
1003（家用电器）   →     2
...                       ...
1020（禁寄物品）   →     19
```

这样模型只需要输出 0~19 之间的数字，我们再通过 `id2label` 映射回真实的业务类目 ID。

---

## 三、训练脚本整体流程

打开 `agent/categorie/train_bert.py`，让我们逐段理解训练流程。

### 3.1 配置参数

脚本开头的配置定义了训练所需的所有参数：

```
MAX_LEN = 32       # 商品名最长32个字符（通常够用）
BATCH_SIZE = 8     # CPU训练时批次不要太大，否则很慢
EPOCHS = 3         # 训练3轮
LR = 2e-5          # 学习率（BERT微调的标准值）
SEED = 42          # 随机种子，保证结果可复现
FORCE_RETRAIN = False  # 是否强制重新训练
```

这些参数中，学习率 `2e-5` 是 BERT 微调的标准配置。如果学习率太大，会导致预训练好的权重被破坏；太小则训练速度过慢。

### 3.2 主函数流程

```
def main():
    set_seed(SEED)           # 1. 固定随机种子
    device = get_device()    # 2. 选择设备（GPU/CPU）

    raw_data = load_jsonl(TRAIN_FILE)       # 3. 读取训练数据
    categories = load_categories(CATEGORY_FILE)  # 4. 读取类目定义

    # 5. 构建标签映射
    label2id, id2label = build_label_mapping(categories)
    save_label_mapping(label2id, id2label, LABEL_MAP_FILE)

    # 6. 转换训练数据中的标签
    data = encode_train_data(raw_data, label2id)

    # 7. 判断是否已有训练好的模型
    if model_exists(MODEL_DIR) and not FORCE_RETRAIN:
        tokenizer, model = load_local_model(MODEL_DIR, device)
        return  # 已有模型，直接跳过训练

    # 8. 划分训练集和验证集（8:2）
    train_data, val_data = train_test_split(data, test_size=0.2)

    # 9. 初始化模型（加载bert-base-chinese预训练权重）
    tokenizer, model = build_new_model(num_labels, device)

    # 10. 创建DataLoader
    train_dataset = GoodsDataset(train_data, tokenizer)
    val_dataset = GoodsDataset(val_data, tokenizer)
    train_loader = DataLoader(train_dataset, batch_size=8, shuffle=True)
    val_loader = DataLoader(val_dataset, batch_size=8, shuffle=False)

    # 11. 训练并保存最佳模型
    train_and_save_model(model, tokenizer, train_loader, val_loader, device)
```

**代码中涉及的关键概念：**

| 代码                                            | 说明           | 通俗理解                      |
| --------------------------------------------- | ------------ | ------------------------- |
| `set_seed(42)`                                | 固定随机种子       | 每次训练结果保持一致，方便调试           |
| `get_device()`                                | 自动选择 GPU/CPU | 有显卡用显卡，没有用 CPU            |
| `train_test_split(data, test_size=0.2)`       | 划分训练集和验证集    | 80% 数据学**习**，20% 数据**考试** |
| `GoodsDataset`                                | 自定义数据集类      | 把数据包装成模型能吃的格式             |
| `DataLoader(..., batch_size=8, shuffle=True)` | 批量加载器        | 每次取 8 条数据，打乱顺序训练          |

### 3.3 `build_new_model` - 加载预训练模型

```
def build_new_model(num_labels: int, device):
    tokenizer = AutoTokenizer.from_pretrained(str(MODEL_NAME), local_files_only=True)
    model = AutoModelForSequenceClassification.from_pretrained(
        str(MODEL_NAME), num_labels=num_labels, local_files_only=True
    )
    model.to(device)
    return tokenizer, model
```

`AutoModelForSequenceClassification.from_pretrained` 是 Hugging Face Transformers 库提供的标准方法。它做了两件事：

1. **加载 bert-base-chinese 预训练权重**：模型已经具备了中文理解能力

2. **在顶部添加一个分类头**：`num_labels=20` 告诉模型我们要分 20 个类别

这就像：一个已经学会中文的人，只需要给他戴上一副"分类眼镜"，他就能学会辨别 20 种物品类别。

### 3.4 `GoodsDataset` - 数据集类

```
class GoodsDataset(Dataset):
    def __init__(self, data, tokenizer, max_len=32):
        self.data = data
        self.tokenizer = tokenizer
        self.max_len = max_len

    def __len__(self):
        return len(self.data)

    def __getitem__(self, idx):
        item = self.data[idx]
        text = item["text"]
        label = item["label"]

        encoding = self.tokenizer(
            text,
            truncation=True,          # 截断过长的文本
            padding="max_length",     # 填充到固定长度
            max_length=self.max_len,  # 最大长度32
            return_tensors="pt"       # 返回 PyTorch 张量
        )

        return {
            "text": text,
            "input_ids": encoding["input_ids"].squeeze(0),
            "attention_mask": encoding["attention_mask"].squeeze(0),
            "labels": torch.tensor(label, dtype=torch.long)
        }
```

这个类的作用是把我们的训练数据（文本+标签）转换成模型能够接受的格式。

核心操作是 **Tokenizer（分词器）**。它把"手机"这样的中文文本转换成模型认识的数字 ID：

```
"手机" → ["[CLS]", "手", "机", "[SEP]"] → [101, 2253, 3322, 102]
```

其中：

- `[CLS]`（ID=101）：分类标记，BERT 用它来代表整个句子的语义

- `[SEP]`（ID=102）：句子分隔符

- `2253`、"3322"：分别是"手"和"机"在词表中的 ID

### 3.5 训练循环

```
def train_one_epoch(model, dataloader, optimizer, device):
    model.train()
    total_loss = 0.0
    all_preds = []
    all_labels = []

    for batch in dataloader:
        input_ids = batch["input_ids"].to(device)
        attention_mask = batch["attention_mask"].to(device)
        labels = batch["labels"].to(device)

        optimizer.zero_grad()

        # 前向传播：模型给出预测
        outputs = model(input_ids=input_ids, attention_mask=attention_mask, labels=labels)
        loss = outputs.loss      # 预测值和真实值的差异
        logits = outputs.logits  # 原始预测分数

        # 反向传播：根据差异调整参数
        loss.backward()
        optimizer.step()

        total_loss += loss.item()
        preds = torch.argmax(logits, dim=1)
        all_preds.extend(preds.detach().cpu().numpy().tolist())
        all_labels.extend(labels.detach().cpu().numpy().tolist())

    acc = accuracy_score(all_labels, all_preds)
    return avg_loss, acc
```

这个循环可以通俗地理解为"做题→改错→再做"的迭代过程：

1. **前向传播**（做题）：把一批数据输入模型，模型给出预测结果（logits）

2. **计算损失**（批改）：用 CrossEntropyLoss 对比预测结果和真实标签，算出差异值（loss）

3. **反向传播**（订正）：根据 loss 的大小，反向调整模型内部参数（optimizer.step()）

4. **重复**：遍历完所有数据，完成一个 epoch

训练 3 个 epoch 后，模型就学会了区分 20 个物品类别。

### 3.6 模型保存

```
model.save_pretrained(MODEL_DIR)    # 保存模型权重
tokenizer.save_pretrained(MODEL_DIR) # 保存分词器
```

保存后的目录结构：

```
agent/categorie/saved_model/
├── config.json              # 模型配置（层数、维度等）
├── model.safetensors        # 模型权重文件（最重要的文件）
├── tokenizer.json           # 分词器配置
├── vocab.txt                # 词表（所有中文字符的编号）
└── special_tokens_map.json  # 特殊标记映射
```

---

## 四、预测器代码解读

在智能体集成开发中，我们实际上只需要调用 `category_predictor.predict(question)` 这一行代码。但理解预测器内部的实现，有助于我们更好地使用它。

### 4.1 CategoryPredictor 类

位于 `agent/categorie/CategoryPredictor.py`。

**构造函数做了四件事：**

```
class CategoryPredictor:
    def __init__(self, model_dir=None, category_file=None, label_map_file=None):
        # 1. 自动选择设备
        self.device = self._get_device()

        # 2. 检查文件是否存在
        self._check_required_files()

        # 3. 加载类目映射和标签映射
        self.category_map = self._load_categories()
        self.label2id, self.id2label = self._load_label_mapping()

        # 4. 加载模型和分词器
        self.tokenizer, self.model = self._load_model()
```

**关键设计：全局单例**

```
# 在文件末尾创建全局实例
category_predictor = CategoryPredictor()
```

这意味着项目启动时**只加载一次模型**，后续所有请求都复用同一个模型实例，避免了重复加载的开销。

### 4.2 核心预测方法

```
def predict(self, text: str) -> PredictResult:
    self.model.eval()  # 设为评估模式（关闭dropout等训练专用机制）

    # 1. 分词：文本 → 数字ID
    encoding = self.tokenizer(
        text,
        truncation=True,
        padding="max_length",
        max_length=32,          # 商品名通常较短
        return_tensors="pt"
    )

    # 2. 模型推理
    with torch.no_grad():      # 推理不需要计算梯度（省内存、加速）
        outputs = self.model(
            input_ids=input_ids,
            attention_mask=attention_mask
        )

    logits = outputs.logits    # 原始分数（20个类别的得分）

    # 3. softmax：分数 → 概率（所有类别概率之和 = 1）
    probs = torch.softmax(logits, dim=1)

    # 4. 取概率最高的类别
    pred_train_label_id = torch.argmax(probs, dim=1).item()
    pred_prob = probs[0][pred_train_label_id].item()

    # 5. 还原为业务类目
    raw_category_id = self.id2label[pred_train_label_id]
    raw_category_name = self.category_map.get(raw_category_id, "未知类目")

    return PredictResult(
        text=text,
        train_label_id=pred_train_label_id,
        category_id=raw_category_id,
        category_name=raw_category_name,
        confidence=pred_prob
    )
```

### 4.3 关键概念：softmax 和置信度

**softmax** 的作用是把模型的原始输出分数（logits）转换成概率分布。例如模型对"手机"的预测：

```
原始分数（logits）：[0.5, 5.2, 3.1, ..., 0.3]
                          ↑ 数码产品得分最高

softmax处理后（probs）：[0.001, 0.923, 0.032, ..., 0.001]
                           ↑ 数码产品概率 92.3%
```

- 所有类别的概率之和 = 1

- 概率最高的类别 = 预测结果

- 这个概率值 = **置信度（confidence）**

### 4.4 PredictResult 响应对象

```
class PredictResult(BaseModel):
    text: str           # 输入的物品名称，如"手机"
    train_label_id: int # 模型内部的训练标签ID，如1
    category_id: int    # 业务类目ID，如1002（数码产品）
    category_name: str  # 类目名称，如"数码产品"
    confidence: float   # 置信度，如0.923（92.3%）
```

在实际开发中，我们主要用到 `category_id`（判断类目）、`category_name`（展示名称）和 `confidence`（判断是否走 LLM 兜底）。

### 4.5 代码要点速查

| 代码片段                           | 作用       | 通俗理解             |
| ------------------------------ | -------- | ---------------- |
| `tokenizer(text, ...)`         | 文本转数字 ID | 把"手机"转成模型认识的数字编码 |
| `model(input_ids, ...)`        | 模型推理     | 模型根据输入"思考"属于哪个类别 |
| `torch.softmax(logits, dim=1)` | 分数转概率    | 把原始得分转成百分比       |
| `torch.argmax(probs, dim=1)`   | 取最大值下标   | 选概率最高的类别         |
| `id2label[pred_id]`            | 标签还原     | 把模型内部编号还原成业务类目ID |
| `with torch.no_grad()`         | 关闭梯度计算   | 推理模式，省内存、加速      |

## 五、完整流程图

```
训练阶段：
  训练数据(train_data.jsonl) → 标签映射 → 训练集/验证集划分
       ↓
  bert-base-chinese 预训练模型 → 微调训练(3轮) → 保存(save_pretrained)
       ↓
  生成: saved_model/ + label_mapping.json

预测阶段：
  用户输入("手机")
       ↓
  Tokenizer 分词 → input_ids + attention_mask
       ↓
  BERT 模型推理 → logits
       ↓
  softmax → 概率分布
       ↓
  argmax → 最高概率类别
       ↓
  id2label + category_map → 还原业务类目
       ↓
  返回 PredictResult(categoryId=1002, confidence=0.92)
```

## 六、常见问题

### Q1：为什么要用 BERT 而不是传统的机器学习方法（如朴素贝叶斯、SVM）？

传统方法依赖**特征工程**——需要人工设计哪些词重要、哪些词不重要。而 BERT 可以自动学习语义特征。对于"苹果一箱"vs"苹果手机"这种需要上下文语义的场景，传统方法很难区分，BERT 能轻松做到。

### Q2：训练数据越多越好吗？

一般来说是的。但更重要的是**数据质量**和**覆盖度**。如果训练数据中"禁寄物品"类别只有 10 条，而"数码产品"有 200 条，模型就会偏向于预测数码产品。实际项目中需要保证各类别的数据量均衡。

### Q3：为什么强调查看置信度？

置信度是两级架构的核心指标。它告诉我们 BERT 对当前预测结果的"自信程度"。如果置信度高（>0.9），我们相信 BERT 的判断；如果置信度低（<0.9），说明 BERT 遇到了它不熟悉的输入，需要 LLM 兜底。
