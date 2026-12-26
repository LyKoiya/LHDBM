# 剑侠情缘网络版叁 · 茗伊插件集 · 荷花鲤团队监控数据

为「茗伊插件集」团队监控模块维护的一套副本、阵营、任务、奇遇等场景监控数据，按版本整理、持续更新，可直接导入游戏或通过发布包更新。

## 使用方式

- **插件订阅**：茗伊插件集-团队-团队监控-数据语音订阅-「荷花鲤」
- **魔盒订阅**：魔盒（JX3BOX）搜索「荷花鲤」订阅，随版本自动更新。
- **自行构建**：见下方「本地构建」。

## 仓库结构

| 目录 | 内容 |
| --- | --- |
| `秘境/` | 各资料片的副本监控（按版本分目录） |
| `阵营/` | 攻防、矿车、世界首领、帮会跑商与联赛等 |
| `任务/` | 地图任务、茶馆、公共事件、名望与声望日常 |
| `奇遇/` | 宠物奇遇、普通奇遇、绝世奇遇、跟宠与蹲宠 |
| `江湖/` | 江湖百态、技艺、家园、帮会、科举等 PVX 玩法 |
| `节日/` | 节日活动与节日剧情 |
| `联动/` | 联动与公益活动 |
| `预热/` | 资料片预热活动与任务 |
| `乐游纪/` | 乐游纪系列玩法 |
| `武学/` | 门派武学招式（读条技能）监控 |
| `气劲/` | 团队气劲、通用气劲（xlsx 源表） |
| `成就/` | 门派事件、侠义首领等成就相关监控 |
| `模板/` | 通用模板、加载与杂项、倒计时条 |
| `datadiff/` | 提交时自动生成的数据差异记录（工具产物） |
| `xlsxdiff/` | 由 xlsx 自动转换出的中间数据（工具产物） |
| `output/` | 构建产物（发布用，勿手改） |
| `!src-dist/` | 构建脚本、Lua 解析器、类型定义与打包清单 |

## 数据格式

每个 `.formatted.jx3dat` 是一个返回 Lua 表的文件，含 7 张监控表与 `__meta`：

```lua
return {
	BUFF = {},     -- 气劲（获得/失去）
	DEBUFF = {},   -- 不利气劲
	CASTING = {},  -- 武学招式（读条）
	NPC = {},      -- 角色
	DOODAD = {},   -- 交互物件
	CHAT = {},     -- 系统频道
	TALK = {},     -- 角色喊话
	__meta = {
		nTimeStamp = 1791190289,
	},
}
```

- 表内以 `[-1]` 这类地图组为键，值为条目数组；`-1` 表示通用，负数为通用分组、正数为地图 ID。
- 字段定义见 `!src-dist/types/TeamMonData.lua`（Emmylua 注解，编辑器内可直接补全）。
- 条目键位约定：`BUFF`/`DEBUFF` 用 1=获得、2=失去；`CASTING` 用 8=开始读条、9=释放成功；`NPC` 用 3=进入、4=离开、12/13=出现/消失等；`DOODAD` 用 17/18/19；`CHAT`/`TALK` 用 10/14/20。

## 本地构建

环境：Windows + Python 3（仓库内 `.venv` 已带依赖）。

```bat
python -m pip install -r "!src-dist/data/requirements.txt"
python "!src-dist/scripts/build.py"
```

产物为 `output/mergeDBM.jx3dat`，另生成一份供魔盒云数据使用的 `mergeDBM_JX3BOX.jx3dat`（`\n` 转义差异）。

打包范围由 `!src-dist/data/packConfig.py` 控制：`Checked: False` 表示数据留档但不参与打包，需要时改成 `True`；`Method` 决定合并方式（`Merge`/`Append`）。

## 数据体检

```bat
python "!src-dist/scripts\audit_teamdata.py"
python "!src-dist/scripts\audit_teamdata.py" --strict
```

脚本会用仓库自带 `lua.exe` 真实加载每个数据文件，检查重复 dwID、非法事件下标、缺少编号、计时条异常与空喊话，报告写入 `!src-dist/.test/audit_report.txt`；`--strict` 下存在结构性问题时退出码为 1（CI 使用）。

## 编码与编辑器

- `.jx3dat` 简体（zhcn）为 GBK，`*zhtw*` 为 UTF-8；`.md`/`.py`/`.yml` 为 UTF-8。
- 请用 `LHDBM.code-workspace` 打开仓库：已配置 `files.encoding`、`encoding-guard` 的按类型编码映射，以及 Emmylua 补全与 Lua 5.1 调试。
- 提交前钩子（`!src-dist/scripts/pre-commit.py`）会把改动的 xlsx 转成 `xlsxdiff/` 下的数据、把 `.jx3dat` 的变动记录到 `datadiff/`，并做有序化格式化。

## 提交与更新日志约定

- 提交信息前缀：`feat:` 新增数据、`fix:` 修正数据、`refactor:` 结构调整、`build:` 生成版本数据、`docs:` 文档、`chore:` 杂项。
- `CHANGELOG.md` 按日期倒序，标题为 `## 荷花鲤团队监控 - YYYY-MM-DD`，条目格式 `* [分类] 描述`，分类用现有中文标签（如 `[秘境]`、`[阵营]`、`[程序]`、`[文档]`）。

## 发布

打 `v*` 标签后由 `.github/workflows/release.yml` 在 Windows runner 上构建，并把 `output/mergeDBM<tag>.jx3dat` 附加到 GitHub Release。

## 参与贡献

新增或修改数据的流程见 [CONTRIBUTING.md](CONTRIBUTING.md)。

## 许可

本项目采用 [BSD 3-Clause](LICENSE) 许可：允许使用、修改、二次分发（含打包进整合包、商用），但必须保留版权声明与免责声明，且不得用「荷花鲤」的名义为衍生作品背书。

版权人：荷花鲤（LICENSE 中写作 `HeHuaLi`，因该文件按纯 ASCII 保存，避免在工作区默认 GBK 编码下显示乱码）。
