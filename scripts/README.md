# 在 Windows 上管理 EvalScope Web 面板

首次使用，先按[源码启动指南](../README_RUN.md)第 1 节安装 `.[service]`，再按第 2 节运行两条 npm 命令构建前端。完成后，用本目录的 [service.bat](service.bat) 在后台运行面板。打开 PowerShell，执行：

```powershell
Set-Location 'D:\Users\fuhan\Documents\github\evalscope'
.\scripts\service.bat start
```

看到 `Running` 和 PID 后，打开[评测面板](http://127.0.0.1:9000/dashboard)或[任务页](http://127.0.0.1:9000/tasks)。默认只监听本机。启动命令返回后可以关闭终端，稍后在新的终端进入仓库即可管理同一实例。

## 日常命令

| 在仓库根目录执行 | 用途 |
| --- | --- |
| `.\scripts\service.bat start` | 启动面板并等待健康检查。重复启动会显示已有实例的状态。 |
| `.\scripts\service.bat status` | 显示本脚本管理的实例是否在运行、PID 和面板地址。 |
| `.\scripts\service.bat stop` | 停止服务及其子进程。正在执行的评测或压测会被中断，建议先在任务页确认任务已结束。 |
| `.\scripts\service.bat restart` | 重启运行中的实例，沿用其端口、虚拟环境和结果目录。服务已停止时，按启动默认值运行。 |
| `.\scripts\service.bat help` | 显示命令与可选参数。 |

如果已经在 `scripts` 目录，Windows 命令提示符（cmd.exe）里直接输入 `service.bat status`。在 PowerShell 里输入 `.\service.bat status`。需要在两种终端间复制命令时，统一使用 `.\service.bat`，注意这里是反斜杠 `\`。

每份仓库维护一个后台实例。手动在其他终端启动的 `evalscope service` 由原终端用 `Ctrl+C` 停止。

## 端口、示例报告和虚拟环境

要用 **9001** 端口浏览仓库自带的报告，执行：

```powershell
.\scripts\service.bat restart -Port 9001 -Outputs .\examples\viz
```

然后打开[示例报告面板](http://127.0.0.1:9001/dashboard)。`-Outputs` 指向已有目录，省略时新实例默认读取 `outputs`。要从示例配置切回默认配置，先 `stop`，再 `start`。

默认优先使用装有 EvalScope 的 `.venv`，其次查找 `.venv-web`。需要明确指定环境时，执行：

```powershell
.\scripts\service.bat restart -Venv .\.venv-web
```

`-Port`、`-Outputs` 和 `-Venv` 用于启动或重启。相对路径以仓库根目录为准，带空格的路径用双引号包住。

## 启动失败时

- **提示缺少 EvalScope 或 Web UI**：按[源码启动指南](../README_RUN.md)补齐对应虚拟环境的服务依赖，或重新构建前端。
- **提示端口不可用**：用 `.\scripts\service.bat start -Port 9001` 选择空闲端口。面板地址会随端口改变。
- **进程提前退出或健康检查超时**：在仓库根目录运行下面的命令查看最近一次启动的日志。启动最多等待约 60 秒；超时后可再次运行 `status`，也可以用 `stop` 停止仍在启动的进程。

```powershell
Get-Content .\.cache\evalscope-service\stderr.log -Encoding utf8 -Tail 40
Get-Content .\.cache\evalscope-service\stdout.log -Encoding utf8 -Tail 40
```
