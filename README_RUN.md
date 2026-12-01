# EvalScope 源码运行手册（Windows PowerShell）

从当前源码运行 EvalScope 只需要三步：**装依赖 → 构建前端 → 启动服务**。前两步只做一次，之后日常只有 `service.bat start` / `stop`。

```powershell
Set-Location 'D:\Users\fuhan\Documents\github\evalscope'
uv venv --python 3.12 .venv-web
uv pip install --python .\.venv-web\Scripts\python.exe -e ".[service]"
npm.cmd --prefix .\evalscope\web ci
npm.cmd --prefix .\evalscope\web run build
.\scripts\service.bat start
```

以下所有命令都在**仓库根目录**执行。只想跑命令行评测、不需要网页时，跳过前端构建，见第 5 节。

**第一次用网页面板的，直接跳到第 8 节**，那里是「点哪里、填什么、失败怎么查」的完整流程。

## 1. 环境要求

| 组件 | 要求 | 本机状态 |
| --- | --- | --- |
| 系统 | Windows 10/11，PowerShell 5.1 及以上 | 满足 |
| uv | 0.5 及以上，用于建环境、装依赖 | 0.11.21 |
| Python | **3.12**（见下方说明，不要用 3.13/3.14） | uv 可自动下载 3.12.13 |
| Node.js / npm | Node 18 及以上 | v26.12.1 / 11.20.0 |

**为什么 Python 必须是 3.12。** 基础依赖 `editdistance`（见 [requirements/framework.txt](requirements/framework.txt)）只提供到 CPython 3.12 的 Windows 预编译包，3.13 和 3.14 没有对应的 wheel。用 3.13/3.14 安装时 uv 会退回到源码编译，需要本机有 MSVC C++ 编译工具链；本机没有，实测两个版本都在这一步失败：

```
pdm.backend.exceptions.BuildError: Error occurs when running [... 'editdistance-0.8.1' ... 'setup.py', 'build' ...]
```

仓库里现有的 `.venv` 是 Python 3.14.6，装不上这套依赖，请保持原样不要删除。运行时统一使用下文创建的 `.venv-web`（3.12）。`scripts\service.bat` 会自动挑选装有 EvalScope 的那个环境，因此不需要每次手动指定。

Python 版本可以先用下面两条命令确认：

```powershell
uv --version
uv python list | Select-String 'cpython-3.12'
```

## 2. 安装依赖（一次性）

```powershell
Set-Location 'D:\Users\fuhan\Documents\github\evalscope'
uv venv --python 3.12 .venv-web
uv pip install --python .\.venv-web\Scripts\python.exe -e ".[service]"
```

- `uv venv` 创建独立环境，不影响已有的 `.venv`；`--clear` 可重建。
- `-e` 表示按当前源码可编辑安装，改 Python 代码立即生效。
- `[service]` 包含 Web 面板和性能压测所需的依赖（`requirements/service.txt` + `requirements/perf.txt`）。
- 只用命令行评测时，把 `".[service]"` 换成 `"."` 即可，体积更小。
- 下载慢可临时换镜像：`uv pip install --index-url https://pypi.tuna.tsinghua.edu.cn/simple --python .\.venv-web\Scripts\python.exe -e ".[service]"`。

验证安装：

```powershell
.\.venv-web\Scripts\python.exe --version
.\.venv-web\Scripts\evalscope.exe --version
```

应输出 `Python 3.12.13` 和 EvalScope 版本号。下文都直接调用虚拟环境里的可执行文件，无需激活 PowerShell 环境。

## 3. 构建前端（一次性，改前端后重做）

Web 面板的静态文件不在源码里，需要构建一次：

```powershell
npm.cmd --prefix .\evalscope\web ci
npm.cmd --prefix .\evalscope\web run build
```

成功时末尾会打印 `✓ built in ...`，并生成 `evalscope\web\dist\index.html`。检查一下：

```powershell
Test-Path .\evalscope\web\dist\index.html
```

返回 `True` 即可启动。`ci` 按 `package-lock.json` 安装，依赖已装过时可跳过；改了 `evalscope/web` 下的前端代码后，只需重跑 `run build`。

## 4. 启动 Web 面板

日常用脚本后台启动，脚本会等健康检查通过再返回：

```powershell
.\scripts\service.bat start
```

看到 `Running (PID xxxxx): http://127.0.0.1:9000/dashboard` 后，浏览器打开[评测面板](http://127.0.0.1:9000/dashboard)看报告，或打开[任务页](http://127.0.0.1:9000/tasks)提交评测。服务只监听本机，启动命令返回后可以关闭这个终端，之后在新的终端进仓库用同样命令管理同一实例。

| 命令 | 用途 |
| --- | --- |
| `.\scripts\service.bat start` | 后台启动；已在运行则显示当前实例，不重复启动 |
| `.\scripts\service.bat status` | 显示 PID、端口和面板地址 |
| `.\scripts\service.bat stop` | 停止服务及其子进程，正在跑的评测会被中断 |
| `.\scripts\service.bat restart` | 重启，沿用上次的端口、结果目录和环境 |
| `.\scripts\service.bat help` | 显示用法 |

常用参数，写在 `start` / `restart` 后面：

```powershell
.\scripts\service.bat start -Port 9001                               # 换端口
.\scripts\service.bat start -Outputs .\examples\viz                  # 浏览仓库自带示例报告
.\scripts\service.bat start -Venv .\.venv-web                        # 明确指定环境
```

**首次启动要等一会儿。** 冷启动（第一次导入依赖、生成字节码）通常 30–90 秒，脚本最多等 4 分钟，中途不要重复执行 `start`。超时后先跑 `status`，再不行看日志。

**想在终端直接看服务输出**（调试用），就不要用脚本，直接前台运行：

```powershell
.\.venv-web\Scripts\evalscope.exe service --host 127.0.0.1 --port 9000
```

保持窗口打开，按 `Ctrl+C` 停止。前台启动的实例不由 `service.bat` 管理，`status` / `stop` 对它无效。

网页提交评测时，表单里要填**已运行**的模型服务地址（OpenAI 兼容 API）和模型名；只查看报告不需要模型。`/health` 返回 `"status": "ok"` 但面板 404，说明前端没构建好，回到第 3 节重新构建并重启服务。

## 5. 命令行评测（不需要 Web UI）

### 用本地权重跑 Qwen

本地推理需要 PyTorch 和 Accelerate，先装一次：

```powershell
uv pip install --python .\.venv-web\Scripts\python.exe torch accelerate
```

然后跑 5 道 GSM8K 数学题：

```powershell
.\.venv-web\Scripts\evalscope.exe eval --model Qwen/Qwen2.5-0.5B-Instruct --datasets gsm8k --limit 5
```

首次运行会联网下载模型和数据集，之后走默认缓存。已有本地模型目录时，把 `--model` 换成该目录路径即可。命令跑完自动退出。

### 评测已经运行的模型 API

本机有 OpenAI 兼容服务监听 `8000` 端口时的例子，模型名和地址按实际服务修改：

```powershell
.\.venv-web\Scripts\evalscope.exe eval --eval-type openai_api --model Qwen/Qwen2.5-0.5B-Instruct --api-url http://127.0.0.1:8000/v1 --datasets gsm8k --limit 5
```

需要鉴权时先设置密钥环境变量，再在命令末尾加 `--api-key $env:MODEL_API_KEY`。

### 结果去哪了

两种方式的输出都在 `outputs\<时间戳>\` 下：

| 目录 | 内容 |
| --- | --- |
| `reports/` | 汇总得分 |
| `predictions/` | 模型回答 |
| `reviews/` | 逐题评分 |
| `logs/` | 运行日志 |
| `configs/` | 本次任务的配置 |

用第 4 节的默认 `start` 启动面板，即可在网页里看这些结果；`-Outputs` 可指向别的结果目录。

更多参数见[命令行评测指南](docs/zh/get_started/basic_usage.md)和 [Web 面板说明](docs/zh/get_started/visualization.md)。

## 6. 关键路径

| 路径 | 作用 |
| --- | --- |
| `.venv-web\` | Python 3.12 运行环境，装有 EvalScope |
| `.venv\` | 原有 Python 3.14 环境，装不上依赖，仅保留 |
| `evalscope\web\dist\` | 构建好的前端，缺少时面板 404 |
| `.cache\evalscope-service\service.json` | 后台实例的 PID、端口、环境记录 |
| `.cache\evalscope-service\stdout.log` / `stderr.log` | 后台服务的输出与报错 |
| `outputs\` | 评测结果 |

## 7. 常见问题

- **`editdistance` 编译报错**：环境不是 Python 3.12。删掉该环境，按第 2 节用 `--python 3.12` 重建（`uv venv --python 3.12 --clear .venv-web`）。
- **`EvalScope is missing in ...`**：该环境没装本项目的依赖，回到第 2 节；或确认 `-Venv` 指向的是 `.venv-web`。
- **`Web UI is missing`**：没构建前端，执行第 3 节两条命令。
- **`Port 9000 is unavailable`**：端口被别的程序占用，换 `-Port 9001`，面板地址随之改变。
- **健康检查超时 / 进程提前退出**：先 `status`，再看最近日志：

```powershell
Get-Content .\.cache\evalscope-service\stderr.log -Encoding utf8 -Tail 40
Get-Content .\.cache\evalscope-service\stdout.log -Encoding utf8 -Tail 40
```

- **`stop` 后端口仍被占用**：确认是否为前台启动的实例（用原窗口 `Ctrl+C`），或用 `Get-NetTCPConnection -LocalPort 9000 -State Listen` 查占用进程。
- **面板能开但任务列表为空**：默认读取 `outputs\`；想先看示例数据，用 `start -Outputs .\examples\viz`。

## 8. 网页面板第一次使用（评测怎么跑起来）

面板地址 http://127.0.0.1:9000/dashboard 。第一次用只需要理解一件事：**模型名称和数据集是两个不同的东西**，填错就是最常见的失败原因。

| 填错的地方 | 正确做法 |
| --- | --- |
| 「模型名称」填成数据集名 | 填推理服务里实际加载的模型 ID，例如 `qwen3.8-flash-next-iq3_s-256k` |
| 「数据集」填成模型名 | 只能填 EvalScope 内置的基准名（`gsm8k`、`mmlu`、`ceval`、`arc`…），从下拉列表里选 |

### 8.1 五个页面各管什么

| 页面 | 地址 | 作用 |
| --- | --- | --- |
| 看板 | `/dashboard` | 指定一个结果目录，扫描后显示统计和报告列表 |
| 评估 | `/reports` | 已完成的评测报告，点进去看分数明细 |
| 性能 | `/performance` | 压测结果（`evalscope perf` 产出的报告） |
| 任务 | `/tasks` | **提交任务、看实时日志、停止任务，日常就在这里** |
| 基准测试 | `/benchmarks` | 内置数据集目录，查有哪些数据集可选、各自评什么 |

`/tasks` 里有用 / tabs 切换「模型评估」和「性能测试」，两个页签共用同一份「模型连接」配置。

### 8.2 完整跑一次评测（示例：评测本机 8090 上的服务）

**第 1 步：确认模型服务活着**（需要 key 的服务会返回 401，这是正常的）

```
curl http://127.0.0.1:8090/v1/models
```

**第 2 步：打开 http://127.0.0.1:9000/tasks**

**第 3 步：填「模型连接」**（只配置一次，可保存复用）

| 字段 | 示例值 | 说明 |
| --- | --- | --- |
| 模型API URL | `http://127.0.0.1:8090/v1` | OpenAI 兼容地址，末尾要带 `/v1` |
| 模型API Key | 你的密钥 | 服务不校验就留空 |
| 模型名称 | `qwen3.8-flash-next-iq3_s-256k` | 必须是服务端暴露的 model id |
| 别名（可选） | `Qwen3.8 256K` | 只用于显示，多个服务同名模型时好区分 |

点「保存」把它存成一份连接，下次直接从下拉里加载。

**第 4 步：填「模型评估」参数**

| 字段 | 示例值 | 说明 |
| --- | --- | --- |
| 数据集 | `gsm8k` | 从下拉里选，不要手输模型名 |
| 样本限制 | `20` | 整数 = 条数；`0`～`1` 小数 = 比例；`0` 或留空 = 全量 |
| 批大小 | `1` | 本机小服务保持 1 |
| 更多参数 | 按需 | 温度、max_tokens、超时、开启思考等 |

**第 5 步：点「开始评估」**
右侧「运行状态与日志」会实时滚动，状态依次是 准备中 → 运行中 → 正在生成报告 → 已完成。中途可点停止。

**第 6 步：看结果**
状态变成「已完成」后点「查看报告」，或回到看板扫描 `outputs` 目录。

### 8.3 看板怎么读

- 顶部输入结果目录，默认 `D:\Users\fuhan\Documents\github\evalscope\outputs`，改完点「扫描」。
- 四个数字分别是：评测总数、性能压测、已评估模型、最近运行。
- **只有跑出 `reports\` 的任务才计入统计**。失败任务留下的目录只有 `logs\` 和 `task_info.json`，所以数字是 0 不代表没跑过，代表没有成功的报告。
- 列表为空时，可以直接点「浏览基准测试」看看有哪些数据集；想先看有数据的界面，用示例报告启动：

```
.\scripts\service.bat stop
.\scripts\service.bat start -Outputs .\examples\viz
```

看完记得 `stop`，再正常 `start` 回 `outputs`。

### 8.4 任务失败了怎么查

任务页能直接看日志；服务端完整报错在 `.cache\evalscope-service\stderr.log`：

```
Get-Content .\.cache\evalscope-service\stderr.log -Encoding utf8 -Tail 60
```

常见报错对照：

| 报错 | 原因 | 处理 |
| --- | --- | --- |
| `Benchmark 'xxx' not found. Did you mean: 'lawbench'?` | 「数据集」填了模型名或其他非内置名 | 从数据集下拉里选一个真实基准名 |
| `401 Unauthorized` / `authentication` | API Key 没填或不对 | 填对密钥，或确认该服务是否需要鉴权 |
| 连接超时 / `Connection refused` | API URL 少了 `/v1`，或服务没启动 | 补 `/v1`，先用 `curl` 确认端口通 |
| `Evaluation completed but no results were produced` | 所有样本都失败了 | 看任务日志里的单条报错，通常是模型返回格式不符 |
| 选择 `Local Transformers` 提示不可用 | 本地权重只支持性能测试 | 模型评估请用 OpenAI-compatible 连接 |

### 8.5 同一条评测的命令行等价写法

面板只是包了一层 CLI，排查问题时命令行更快：

```
.\.venv-web\Scripts\evalscope.exe eval --eval-type openai_api --model qwen3.8-flash-next-iq3_s-256k --api-url http://127.0.0.1:8090/v1 --api-key 你的密钥 --datasets gsm8k --limit 20
```

`--limit` 和面板的「样本限制」含义一致：整数是条数，0～1 是比例。结果同样落在 `outputs\<时间戳>\`，跑完在看板扫描即可看到。

### 8.6 「更多参数」怎么填

三档：**先跑通 → 再调优 → 再做对照**。下表默认场景是「本机 OpenAI 兼容服务上的 Qwen3.8，数据集 gsm8k」。

**必须改的三项（不改大概率失败或白跑）**

| 字段 | 常见填法 | 建议 | 原因 |
| --- | --- | --- | --- |
| 超时时间 (秒) | 60 | **300** | 带思考的模型单条经常 1～3 分钟，60 秒会让样本直接超时，最后表现为「全部样本失败」 |
| 推理 Token 预算 | 262144 | **清空** | 该字段只对 Anthropic 生效（内部映射为 `thinking.budget_tokens`），OpenAI 兼容/Qwen 服务不读它；填成整个上下文更没有意义，它必须小于 Max Tokens |
| 开启思考 | 开 | **先关** | 打开后每条都要先生成长推理，耗时和分数一起变。先用关闭状态跑出基线，再单独开一次对比 |

**按数据集调（gsm8k 这类短答案场景）**

| 字段 | 常见填法 | 建议 | 原因 |
| --- | --- | --- | --- |
| Max Tokens | 32768 | **2048** | gsm8k 答案只有几十个 token。设满 32768 只会让每次生成等到超时，模型跑飞时也更难早停。要测长输出再调大 |
| Temperature | 空 | **0**（或按模型卡） | 留空 = 用服务默认值，同一任务重跑分数会漂。要可复现就显式填 0；思考模型官方多要求 0.6，按模型卡来 |
| Top P / Top K | 空 | **留空** | 留空用服务默认值。部分 OpenAI 兼容层不支持 `top_k`，填了可能直接 400 |
| 推理强度 | 空 | **留空** | 会原样透传给服务端 `reasoning_effort`；确认服务端支持某个值（low/medium/high）再填 |
| 重复次数 | 1 | **1** | 保持 1。要多跑取平均或算稳定性再改大 |
| 流式输出 | 开 | **开** | 长任务更稳，界面能持续收到进度 |
| 批大小 | 1 | **1** | 本机单卡服务保持 1，调大只是排队 |

**可以清空，留着也不报错**

| 字段 | 现状 | 说明 |
| --- | --- | --- |
| 数据集参数 (JSON) | `{"gsm8k": {"few_shot_num": 4}}` | gsm8k 内置默认就是 4-shot，写 4 等于没改。**想看 0-shot 必须显式写 0** |
| 额外配置 (JSON) | `{"agent_config": {"max_steps": 20}}` | `agent_config` 只对 agent 类基准生效，普通数据集不起作用；留着容易误以为在生效，建议清空 |

> 上下文窗口（例如 262144）是模型服务侧的参数，面板这里没有对应字段，不用也不能填。

**起步配置可以直接照抄**

```
重复次数    1
超时时间    300
流式输出    开
Temperature 空
Top P       空
Max Tokens  2048
Top K       空
推理强度    空
推理Token预算 空
开启思考    关
数据集参数   空
额外配置    空
批大小      1
样本限制    20
```

跑通之后再做对照实验，而且**一次只改一个维度**（例如只切开思考，或只把 Max Tokens 从 2048 改到 8192），否则分数变化说不清是谁造成的。
