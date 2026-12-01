# 在 Windows 上管理 EvalScope Web 面板

首次使用，先按[源码运行手册](../README_RUN.md)第 2 节装依赖、第 3 节构建前端。之后用本目录的 [service.bat](service.bat) 在后台运行面板：

```powershell
Set-Location 'D:\Users\fuhan\Documents\github\evalscope'
.\scripts\service.bat start
```

看到 `Running (PID xxxxx)` 和面板地址后，打开[评测面板](http://127.0.0.1:9000/dashboard)或[任务页](http://127.0.0.1:9000/tasks)。服务只监听本机，启动命令返回后可以关闭终端，稍后在新终端进仓库即可管理同一实例。

## 日常命令

| 在仓库根目录执行 | 用途 |
| --- | --- |
| `.\scripts\service.bat start` | 启动面板并等待健康检查。重复启动只显示已有实例。 |
| `.\scripts\service.bat status` | 显示受管实例是否在运行、PID 和面板地址。 |
| `.\scripts\service.bat stop` | 停止服务及其子进程。正在执行的评测或压测会被中断，建议先在任务页确认任务已结束。 |
| `.\scripts\service.bat restart` | 重启，沿用其端口、虚拟环境和结果目录；已停止时按启动默认值运行。 |
| `.\scripts\service.bat help` | 显示命令与可选参数。 |

已经在 `scripts` 目录时，Windows 命令提示符（cmd.exe）里直接输入 `service.bat status`；在 PowerShell 里要写 `.\service.bat status`，注意是反斜杠 `\`。

每份仓库维护一个后台实例。手动用 `evalscope service` 前台启动的进程由原终端 `Ctrl+C` 停止，不受本脚本管理。

## 启动耗时

冷启动需要导入整套依赖，通常 30–90 秒；首次生成字节码时更久。脚本最多等 4 分钟，返回前会打印 PID。期间不要重复执行 `start`，超时后先跑 `status` 确认。

## 端口、结果目录和虚拟环境

用 **9001** 端口浏览仓库自带的示例报告：

```powershell
.\scripts\service.bat restart -Port 9001 -Outputs .\examples\viz
```

然后打开[示例报告面板](http://127.0.0.1:9001/dashboard)。`-Outputs` 指向已有目录，省略时新实例默认读取 `outputs`；要从示例配置切回默认配置，先 `stop` 再 `start`。

默认优先使用 `.venv`，其中没有 EvalScope 时自动改用 `.venv-web`（Python 3.12，见[手册](../README_RUN.md)第 1 节）。需要明确指定时：

```powershell
.\scripts\service.bat restart -Venv .\.venv-web
```

`-Port`、`-Outputs`、`-Venv` 用于 `start` 和 `restart`。相对路径以仓库根目录为准，带空格的路径用双引号包住。

## 启动失败时

- **提示缺少 EvalScope 或 Web UI**：按[手册](../README_RUN.md)第 2、3 节补齐对应环境的依赖和前端构建。
- **提示端口不可用**：用 `.\scripts\service.bat start -Port 9001` 选空闲端口，面板地址随端口变化。
- **进程提前退出或健康检查超时**：查看最近一次启动的日志，然后 `status` 或 `stop`。

```powershell
Get-Content .\.cache\evalscope-service\stderr.log -Encoding utf8 -Tail 40
Get-Content .\.cache\evalscope-service\stdout.log -Encoding utf8 -Tail 40
```
