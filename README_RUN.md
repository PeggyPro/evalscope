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
