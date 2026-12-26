# 贡献指南

感谢补充数据。这个仓库的数据会被打包成 `mergeDBM.jx3dat` 发布，所以新增内容必须走完「登记 → 格式化 → 构建 → 体检」四步，否则不会出现在发布包里。

## 一、准备环境

1. 用 `LHDBM.code-workspace` 打开仓库（编码映射和 Emmylua 补全都靠它）。
2. 依赖已装在 `.venv`；如缺失执行 `python -m pip install -r "!src-dist/data/requirements.txt"`。
3. 确认 Git 钩子生效：`git config core.hooksPath` 为空时，按需把 `!src-dist/scripts/pre-commit.py` 配置为 `pre-commit` 钩子，或提交前手动执行。

## 二、新增或修改数据

### 方式 A：从 xlsx 源表生成（推荐，气劲、模板、部分阵营数据使用）

xlsx 的前几个工作表名固定为：`有利气劲`、`不利气劲`、`武学招式`、`系统角色`、`交互物件`、`角色喊话`、`系统频道`。

- 每个工作表的**第一行是表头**，需要生成数据的列，其表头单元格必须以 `return` 开头。
- 单表有效数据需超过 3 行，否则会被忽略。
- 保存后执行提交前钩子：xlsx 会被转换成 `xlsxdiff/<同名>.formatted.jx3dat`，再并入目标数据文件。

### 方式 B：直接编辑 `.formatted.jx3dat`

适用于绝大多数场景数据。

- 文件是 GBK 编码的 Lua 表，缩进用 **Tab**，条目保持「一行一条」的写法，方便 diff。
- 字段含义查 `!src-dist/types/TeamMonData.lua`，不要臆造字段。
- 同一条目内的计时条允许共用同一个 `key`（获得用 `nClass=1`、失去用 `nClass=2`），这是标准写法。

### 命名规范

- 文件名：`分类·限定·名称.formatted.jx3dat`，用全角间隔号 `·` 分隔，不带空格，例如 `秘境·安史之乱·大明宫.formatted.jx3dat`、`阵营矿车·跨服·渝州.formatted.jx3dat`。
- 副本按资料片放子目录；一次性活动放在对应分类根目录，并在 `CHANGELOG` 注明有效期。

## 三、登记到打包清单

新增文件必须写入 `!src-dist/data/packConfig.py` 的 `packList`：

```python
{
    "Path": "分类\\文件名.formatted.jx3dat",
    "Method": "Merge",   # Merge / Append
    "Checked": True      # False = 留档但不打包
}
```

- 已结束的限时活动请用 `Checked: False` 留档，不要直接删文件。
- 路径用反斜杠开头、相对仓库根目录。

## 四、构建与体检

```bat
python "!src-dist/scripts/build.py"
python "!src-dist/scripts/audit_teamdata.py"
```

- 构建产物在 `output/`，不要手工编辑；`output/`、`datadiff/`、`xlsxdiff/` 都是工具产物。
- 体检报告写到 `!src-dist/.test/audit_report.txt`，结构性问题（重复 dwID、非法事件下标、缺 dwID、空喊话）必须清零；内容类提示（重复喊话、未指定图标）可自行判断。

## 五、更新日志

在 `CHANGELOG.md` 顶部的当天日期小节追加一行：

```
* [分类] 描述
```

分类沿用现有中文标签：`[秘境]`、`[阵营]`、`[任务]`、`[奇遇]`、`[江湖]`、`[节日]`、`[联动]`、`[预热]`、`[乐游纪]`、`[武学]`、`[气劲]`、`[成就]`、`[模板]`、`[程序]`、`[文档]`。

## 六、提交与 PR

- 提交信息用前缀 + 中文描述：`feat:` 新增、`fix:` 修正、`refactor:` 结构调整、`build:` 生成版本数据、`docs:` 文档、`chore:` 杂项。
- PR 请说明：影响了哪些场景、数据来源（客户端实测 / 截图 / jcl 回放 / 其他作者交叉核对）、是否已本地构建并体检通过。
- 不要把 `output/` 的手工改动混进功能提交，版本数据单独用 `build:` 提交。
