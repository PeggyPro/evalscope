# EvalScope 源码启动指南（Windows PowerShell）

**打开 Web 面板**，依次执行第 1、2 节。**直接用命令行跑评测**，执行第 1、3 节即可。两种方式共用同一个 Python 环境。以下命令均在仓库根目录运行。

## 1. 使用现有 uv 环境安装依赖

本机已有 uv 管理的 `.venv`，解释器是 Python 3.14.6。先确认当前目录和解释器：

```powershell
Set-Location 'D:\Users\fuhan\Documents\github\evalscope'
uv --version
uv python find
.\.venv\Scripts\python.exe --version
```

要同时使用 CLI 和 Web 面板，执行：

```powershell
uv pip install --python .\.venv\Scripts\python.exe -e '.[service]'
.\.venv\Scripts\evalscope.exe --version
```

`-e` 表示以可编辑模式安装当前源码。只用 CLI 时，把安装命令里的 `'.[service]'` 换成 `'.'` 即可。下文直接调用虚拟环境里的可执行文件，无需激活 PowerShell 环境。

**Python 3.14 的安装兼容性。** 本机上 uv 可以解析 `.[service]` 的依赖，但基础依赖 `editdistance` 缺少匹配 Windows CPython 3.14 的预编译包，安装时需要本地 C++ 编译。若在这一步报错，可以用本机已有的 Python 3.11 另建环境，该版本能取得对应的预编译包。选择此路径后，将下文命令里的 `.venv\Scripts` 换成 `.venv-web\Scripts`：

```powershell
uv venv --python 3.11 .venv-web
uv pip install --python .\.venv-web\Scripts\python.exe -e '.[service]'
```

## 2. 从命令行启动 Web UI

首次运行时安装前端依赖并构建网页。使用本机的 Node.js 和 npm：

```powershell
npm.cmd --prefix .\evalscope\web ci
npm.cmd --prefix .\evalscope\web run build
```

构建成功后会生成 `evalscope/web/dist/index.html`。**日常后台启动**可用 `.\scripts\service.cmd start`，查看状态或停止用 `status`、`stop`，详见[启动脚本使用说明](scripts/README.md)。如果希望在当前终端直接看服务输出，执行：

```powershell
.\.venv\Scripts\evalscope.exe service --host 127.0.0.1 --port 9000
```

保持终端打开，在浏览器访问 [评测面板](http://127.0.0.1:9000/dashboard) 查看报告，或打开 [任务页](http://127.0.0.1:9000/tasks) 提交评测。网页提交评测时，填写已运行的模型服务的模型名、API 地址及所需密钥。只浏览报告无需启动模型。按 `Ctrl+C` 停止面板服务。

**第一次想看一份现成的报告**，用下面这条启动命令替换上一条，再打开同一个面板。它会读取仓库自带的示例结果：

```powershell
.\.venv\Scripts\evalscope.exe service --host 127.0.0.1 --port 9000 --outputs .\examples\viz
```

默认启动命令读取 `./outputs`。如果 [健康检查](http://127.0.0.1:9000/health) 返回 `"status": "ok"`，但面板返回 404，检查前端构建是否成功，并在构建完成后重启服务。修改前端源码后也需要重新构建。

## 3. 从命令行运行评测

### 用本地权重跑 Qwen

本地推理需要 PyTorch 和 Accelerate。首次准备本地推理环境后，用 Qwen 做 5 道 GSM8K 数学题：

```powershell
uv pip install --python .\.venv\Scripts\python.exe torch accelerate
.\.venv\Scripts\evalscope.exe eval --model Qwen/Qwen2.5-0.5B-Instruct --datasets gsm8k --limit 5
```

首次使用这个模型和数据集时需要联网下载。已有本地模型目录时，可将 `--model` 的值换成该目录。评测命令执行完会退出，整个过程无需启动 Web UI。

### 评测已经运行的模型 API

例如，本机的 OpenAI 兼容模型服务监听 `8000` 端口时，可以运行下例。将模型名和 API 地址换成服务实际提供的值。需要鉴权时，在当前终端设置好密钥环境变量，并在命令末尾加上 `--api-key $env:MODEL_API_KEY`。

```powershell
.\.venv\Scripts\evalscope.exe eval --eval-type openai_api --model Qwen/Qwen2.5-0.5B-Instruct --api-url http://127.0.0.1:8000/v1 --datasets gsm8k --limit 5
```

两种评测的默认结果都在 `outputs/<时间戳>/` 下。`reports/` 存放汇总得分，`predictions/` 存放模型回答，`reviews/` 存放逐题评分。用第 2 节的默认命令启动面板，即可浏览自己的结果。

更多参数见[命令行评测指南](docs/zh/get_started/basic_usage.md)和 [Web 面板说明](docs/zh/get_started/visualization.md)。
