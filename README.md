# Claude Code Notifier

Claude Code 在后台需要你时，弹 Windows 原生 toast 通知提醒你。点击通知直接切回 Claude Code 窗口。

## 场景

| 通知 | 触发条件 |
|------|---------|
| 权限请求 | Claude Code 弹权限确认窗口时 |
| 等待输入 | Claude 完成任务后空闲 60 秒以上 |

## 原理

```
Hook 事件 → toast-*.ps1 → WinRT Toast API → 系统通知
                                        ↓ (点击)
                              claudecode:// 协议
                                        ↓
                              toast-switch.vbs → toast-switch.ps1
                                        ↓
                              找到 WindowsTerminal 窗口 → 切焦
```

## 安装

```powershell
.\setup.ps1
```

会自动完成：
1. 复制脚本到 `~/.claude/`
2. 编译 `toast-switch.dll`
3. 注册 `claudecode://` 协议处理器
4. 写入 Notification hook 配置到 `settings.local.json`

## 文件

- `toast-auth.ps1` — 权限请求通知
- `toast-idle.ps1` — 等待输入通知
- `toast-switch.ps1` — 点击通知后切换窗口
- `toast-switch.vbs` — 无窗口启动器（避免闪黑框）
- `toast-switch.dll` — 编译后的 Win32 API 调用（`setup.ps1` 第一次运行时生成）
- `settings.hooks.json` — hook 配置参考
