# 黑鲨 PRS-A0 面板未显示：源码审查与对照验证

## 结论与边界

用户确认原厂游戏空间能够显示面板，米米的 NOTIFICATION/panel 请求返回非空但面板未出现。请求被接受不证明 MainService.onStartCommand 已执行、初始化成功或窗口添加成功。没有这台手机的宏 APK、原厂入口 APK 或系统日志，尚未定位内部根因，不宣称兼容修复。当前改动只修复诊断证据缺失，保持两个厂商协议不变。

## 实际调用链

|入口|调用链|原生 Intent|
|---|---|---|
|一键诊断 prepare|MainActivity.diagnosticTests → DiagnosticRun.run → MacroController.execute|显式 MainService，clickIcon:boolean=false；不启动游戏；finally stop|
|界面打开面板|MainActivity.runCommand → request → MacroSessionService 前台化 → execute|clickIcon:boolean=true|
|启动游戏|同上，execute 先 startActivity 游戏再启动原生服务|clickIcon:boolean=false|
|通知打开面板|PendingIntent.getBroadcast → MacroReceiver.onReceive → execute|clickIcon:boolean=true；无助手 Activity 跳转|

所有原生 Intent 都是 target/target.MainService，action=null，初始 flags=0，另一个 extra 为 gamePackage:String。内部通知 Intent 的 action=panel 不会透传给原生 Intent。minSdk29，因此均用 startForegroundService。框架可能在传输中增加自身标记，本报告记录调用前 flags。面板优先使用该游戏 lastProvider，prepare 使用当前选择组件，做对照时必须选择同一组件。

原版 analysis/jadx/sources/st/s2ti/macrohelper/utils/MacroUtils.java 对小米和黑鲨也使用这两个 extra，API26 以上同样调用 startForegroundService。这是助手实现证据，不是黑鲨 MainService 内部协议证据。没有系统组件 APK，不能断言复用协议必然正确或错误。

## 假设（按现有证据强弱）

1. 原厂游戏空间建立的状态或会话缺失：原厂成功而第三方失败支持此调查方向；需要 before/after services、activities、原厂日志和组件反编译验证。
2. 调用来源/前台环境影响面板显示：广播 Context 和 Activity/Service 不同；需同游戏同组件下的 UI-panel/通知-panel 对照，不能用不同手机或 prepare/panel 比较归因。
3. 黑鲨该版本读取其他参数或初始化条件：无系统 APK，仍未知。只在捕获或反编译确认后增加黑鲨独立参数/初始化分支；不得顺带改小米。
4. 声明权限、标准悬浮窗直接拒绝：现有反馈显示允许，且调用无异常，证据较弱；不等于排除厂商私有窗口策略。

不根据15/17ms差异判断；不以固定延迟、重试、偷偷拉起助手界面替代根因修复。

## 本次最小修改

导出每次实际调用的 API、Context 类型、组件、Action、Flags、白名单 extras 的类型及值、实际返回组件，以及调用时简短环境快照。异常时保留未返回标记；null 继续分类 NATIVE_NULL。服务运行和窗口显示保持未知，不用只能看到自身服务的查询结果误报原生服务未运行。旧用户观察显式提示按操作编号匹配。未加入任何新的协议参数或自动初始化操作。

## 同设备同游戏验证（用户操作，采集只读）

先安装本地诊断构建，保留已有数据。固定黑鲨组件、同一游戏包、横竖屏、系统设置。每次记录当前原厂游戏空间是否开启、是否刚运行过原生宏。测试之间通过同一正常停止流程恢复；不要把原厂成功后状态直接当作未初始化基线。必要时用相同重启流程重复两组，不清数据。

1. factory：在游戏中从原厂游戏空间打开面板，记录可见性。
2. mimi：从米米启动同一游戏，再点击通知打开面板，记录点击次数和可见性；直接复制报告，不再运行诊断覆盖它。
3. ui-panel：米米列表选择同一游戏的打开面板。它通过助手 Service 调用，不是直接 Activity 上下文；记录 UI 切换差异。
4. prepare：前台执行一键诊断，只验证 false 初始化调用，诊断自动停止。这不是面板显示测试，不能在诊断自动清理后用 panel 推断初始化有效。
5. 原厂打开后正常关闭面板，再从米米通知 panel；若此组恢复，优先查原厂初始化状态。不得把这一现象直接称为修复。

每组启动下面脚本后按提示在45秒内操作，保持结果界面以便 after 窗口快照：

```powershell
.\scripts\capture-macro-comparison.ps1 -Serial 手机序列号 -Label factory
.\scripts\capture-macro-comparison.ps1 -Serial 手机序列号 -Label mimi
.\scripts\capture-macro-comparison.ps1 -Serial 手机序列号 -Label ui-panel
.\scripts\capture-macro-comparison.ps1 -Serial 手机序列号 -Label prepare
```

输出 analysis/dynamic 下独立目录：完整及筛选 logcat、前后服务/活动/窗口/进程、包与 AppOps、命令退出码。脚本不清日志、不改权限、不停止手机服务，仅结束自身创建的本机 logcat 进程。完整日志可能包含其他应用信息，分享前检查并脱敏。logcat/dumpsys 可能不显示 Intent extras；缺失不是没有参数，应提取该版本宏 APK 和游戏空间组件继续反编译。

关注原厂启动了哪些服务、进程/调用 UID、Intent Action/可见 extras、窗口所属包与可见标志、addWindow 失败、进程崩溃和 WakePath 拒绝。窗口存在也不等于用户能看见或执行宏，仍保留人工观察。

## 验证清单

主机测试覆盖小米/黑鲨 prepare 和通知 panel 的显式组件、精确 extras、无额外 Action/Flags、返回组件及未知运行/窗口状态；原有生命周期、停止、更新、权限测试继续执行。真机待验：黑鲨 Android11 原厂/米米对照；小米 Android17 启动/通知面板/停止回归；诊断结束清理；异常、null 和非空结果分别准确呈现。没有设备连接时不将自动化测试冒充真机效果验证。

## 本地结果（2026-10-08）

111 项主机服务/诊断断言、11 项悬浮窗断言、14 项下载更新用例、15 项差分用例通过；采集脚本 PowerShell 解析通过。SDK36 编译、R8、zipalign、原签名验证通过。沙箱内 aapt2 崩溃，沙箱外原构建脚本成功。ADB devices 为空。产物 dist/MimiAutoComboLauncher-1.4.3.apk 为本地诊断验证版，未发布 GitHub，不表示黑鲨面板问题已经解决。
