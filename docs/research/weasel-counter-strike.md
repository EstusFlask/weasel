# 小狼毫在 Counter-Strike 中的中文输入

查阅日期为 2026 年 12 月 17 日。最新稳定版是 **0.17.4**，本次检索时的 Nightly 是 **0.17.4.102**，对应上游 `master` 的 `fc26b97`。在上游议题、合并记录和发布说明里，没有找到确认 CS2 候选框或 CS:GO 中文输入失效已修复的记录。本机实测的稳定版和 Nightly 均可在 CS2 盲选并提交中文，候选窗不可见，预编辑串出现在屏幕左上角。同一场本地练习里，微软拼音显示了候选窗并成功提交中文。 [稳定版](https://github.com/rime/weasel/releases/tag/0.17.4) · [Nightly](https://github.com/rime/weasel/releases/tag/latest) · [上游提交](https://github.com/rime/weasel/commit/fc26b97b35d44a3bc425119378e4297b37a280ed)

补丁版复测得到了相同的结果。CS2 的 IME 枚举找到了小狼毫和微软拼音。本机构建的 `imemanager.dll` 还有一张用于匹配输入法名称的固定表，其中有「微软拼音」，缺少「小狼毫」。水杉输入法已用另一个表内名称「拼音输入法」实现游戏兼容开关，小狼毫可以用同一名称做对照。游戏侧也可以按候选接口接入第三方 TSF，或为未匹配的输入法保留系统候选 UI。见下文的[补丁版复测](#补丁版复测)和[小狼毫侧的兼容试验](#小狼毫侧的兼容试验)。

## 上游记录

| 范围 | 查到的现象和处理 |
| --- | --- |
| CS2 候选窗和预编辑 | Windows 10 22H2、Weasel 0.17.4.0 的用户报告称候选窗不显示，预编辑出现在左上角。维护者将其作为 Dota 2 旧问题的重复项关闭，被指向的问题仍处于开放状态。该报告没有记录能否靠数字键选字上屏。 [CS2 #1664](https://github.com/rime/weasel/issues/1664) · [Dota 2 #321](https://github.com/rime/weasel/issues/321) |
| CS 全屏失焦或卡住 | 标题使用 `csgo` 的 #1732 仍开放，首帖称第一次输入会退回桌面，未写明游戏构建号。2026 年 3 月有用户报告全屏窗口模式避免卡住，候选窗仍不显示。 [#1732](https://github.com/rime/weasel/issues/1732) · [全屏窗口模式复盘](https://github.com/rime/weasel/issues/1732#issuecomment-4100131770) |
| 旧版 CS:GO 无法提交中文 | #399、#455 曾被指向汇总议题 #285，其中也有无候选框且盲打失败的反馈。#285 的关闭发生在《英雄联盟》自身更新输入框架、贡献者复测之后。后续 #609 仍开放，#663 作为 #609 的重复项关闭。 [#399](https://github.com/rime/weasel/issues/399) · [#455](https://github.com/rime/weasel/issues/455) · [#285](https://github.com/rime/weasel/issues/285#issuecomment-701500920) · [关闭背景](https://github.com/rime/weasel/issues/285#issuecomment-746157764) · [#609](https://github.com/rime/weasel/issues/609) · [#663](https://github.com/rime/weasel/issues/663) |
| 旧版 CS:GO 修复提案 | 2021 年的 #627 自述实现了 CS:GO 中文输入，包含 IMM32、图形库、安装程序等更改。该 PR 已关闭，合并时间为空。 [#627](https://github.com/rime/weasel/pull/627) |

其他游戏的报告帮助界定症状。#1847 同时报告了 Dota 2 可以盲打和《卡拉彼丘》无法启用小狼毫。#1964 的报告者可以提交汉字，但候选窗不显示，并提出宿主让 `BeginUIElement` 把 `pbShow` 置为 `FALSE` 的解释。微软文档要求遇到 `FALSE` 时由宿主控制候选 UI，输入法应继续通过 `UpdateUIElement` 提供候选数据。当前 `CandidateList.cpp` 也在 `_pbShow` 为真时才创建自绘窗口。需要在 CS2 单独验证是否进入这条路径。 [#1847](https://github.com/rime/weasel/issues/1847) · [#1964](https://github.com/rime/weasel/issues/1964) · [Microsoft TSF 无 UI 模式](https://learn.microsoft.com/en-us/windows/win32/tsf/uiless-mode-overview) · [上游 CandidateList.cpp](https://github.com/rime/weasel/blob/fc26b97b35d44a3bc425119378e4297b37a280ed/WeaselTSF/CandidateList.cpp#L269-L318)

Nightly 在 0.17.4 后引入了 DirectComposition 候选窗口，并合并了宿主终止组合后的候选 UI 清理和图形资源生命周期修复。它们给全屏或首次输入异常提供了新的对照基线。相应 PR 里没有 CS2 复测结果。 [#1927](https://github.com/rime/weasel/pull/1927) · [#1956](https://github.com/rime/weasel/pull/1956) · [#1980](https://github.com/rime/weasel/pull/1980)

## 已合并的兼容性 PR

| 先例 | 可用于 CS2 的做法 |
| --- | --- |
| [#1122](https://github.com/rime/weasel/pull/1122/files) 只在 `output/data/weasel.yaml` 增加两行，为 `firefox.exe` 设置 `inline_preedit: true`，绕过 Firefox 设置页无法输入的问题。 | 现有应用级配置足以解决问题时，单应用 YAML 有明确的合并先例。 |
| [#1462](https://github.com/rime/weasel/pull/1462) 修复非行内模式的自动上屏和占位符行为，并移除上述 Firefox 条目。 | 从 Nightly 复现开始，可确定旧的兼容配置是否仍有价值。需要改 TSF 时，把缺陷缩到具体阶段，提供失败及恢复的证据。 [实际改动](https://github.com/rime/weasel/pull/1462/files) · [维护者验证](https://github.com/rime/weasel/pull/1462#issuecomment-5155139914) |
| [#1956](https://github.com/rime/weasel/pull/1956) 用事件先后顺序定位候选 UI 残留，只在 `Composition.cpp` 增加四行。 | 用可复查的 TSF 事件顺序和最小宿主说明问题，再用游戏结果确认用户可见效果。 |
| [#1835](https://github.com/rime/weasel/pull/1835) 的维护者要求把无强关联的改动拆成独立 PR。 | CS 兼容变更按一个可复现症状提交，测试启动安全属于本地验证流程。 |


## 如何在 CS2 上定位并验证

### 本机基线结果

在 Windows 10 22H2、CS2 build `27459479` 和小狼毫稳定版 `0.17.4.0`、Nightly `0.17.4.102.fc26b97` 上完成。系统注册的 64 位及 32 位 TSF DLL 均通过 SHA-256 对照，和已核验的 Nightly 安装包一致。经用户批准采用本机 Steam 离线测试，启动前由脚本检查 Steam 界面的离线状态和当前账号的离线配置，校验游戏签名，写死 `-insecure` 并读取实际游戏进程命令行复核。主机网卡仍联网。只进入远古遗迹（Ancient）的本地练习，公开组队关闭，记分板只有本机玩家。有效测试使用窗口模式启动参数，未对比独占全屏与无边框。[Steam 离线模式](https://help.steampowered.com/en/faqs/view/0E18-319B-E34B-B2C8) · [CS2 信任模式](https://help.steampowered.com/en/faqs/view/09A0-4879-4353-EF95)

| 测试 | 观察 |
| --- | --- |
| 记事本逐键输入 `nihao`，再按空格 | 候选窗出现，首选为「你好」。选择后，记事本编辑区的实际值为「你好」。 |
| CS2 按 `Y` 打开聊天，逐键输入 `nihao` | 屏幕左上角出现小的预编辑串 `ni hao`，候选窗未显示。 |
| CS2 按空格，随后按回车并打开聊天记录 | 「你好」先进入聊天输入框，随后作为一条已发送消息显示在本地聊天记录中。 |
| CS2 输入 `ceshi` 后按数字 `1` | 「测试」进入聊天输入框，数字键盲选同样可以提交。 |
| 相同本地练习内切换到微软拼音，输入 `nihao` | 预编辑串出现在聊天输入框中，纵向候选列表在输入框上方显示，首选为「你好」。按空格和回车后，聊天记录出现「你好」。 |
| Nightly，继承本机原配置及显式设置 `app_options/cs2.exe/inline_preedit: true` | 两次均在左上角看到 `ni hao`、看不到候选，按空格和回车后聊天记录出现「你好」。 |
| Nightly，显式设置 `app_options/cs2.exe/inline_preedit: false` | 左上角的拼音消失，候选仍不可见，按空格和回车后聊天记录出现「你好」。 |
| Nightly，原有配置，仅在这次 `cs2.exe` 进程的环境中加入 `SDL_IME_IMPLEMENTED_UI=none` | 仍只有左上角的拼音，候选窗未恢复。按空格和回车后聊天记录出现「你好」。 |

这次重现了 #1664 的候选窗缺失和预编辑错位。本机部署后的全局 `style/inline_preedit` 为 `true`，测试的应用级覆盖均已生效。原有 `weasel.custom.yaml` 已逐字节恢复并重新部署。两个应用级取值均未恢复候选窗，因此 #1122 所用的 YAML 改法不适用于这次复现。 [#1664](https://github.com/rime/weasel/issues/1664) · [#1122](https://github.com/rime/weasel/pull/1122/files)

### 脱离游戏的 SDL 对照

对 CS2 安装目录的 `SDL3.dll` 制作经过 SHA-256 核对的副本，加载到独立测试进程。库报告 `3.5.0`，修订为 `SDL-release-3.4.0-1183-ga8591d943`。对应 SDL Windows 实现可以在 `IMN_OPENCANDIDATE` 和 `IMN_CHANGECANDIDATE` 后通过 `ImmGetCandidateListW` 读取候选，向应用发送 SDL 候选事件。独立程序记录候选事件和 Windows 候选表大小，适合在没有运行 Steam 和 CS2 的环境中排查。 [SDL 修订](https://github.com/libsdl-org/SDL/commit/a8591d943) · [Windows IME 实现](https://github.com/libsdl-org/SDL/blob/a8591d943/src/video/windows/SDL_windowskeyboard.c#L919-L1003) · [SDL IME 显示设置](https://wiki.libsdl.org/SDL3/SDL_HINT_IME_IMPLEMENTED_UI)

| 独立窗口设置 | 输入 `nihao` 的结果 |
| --- | --- |
| `composition,candidates`，正常窗口并指定文字区域 | 小狼毫每次报告 8 个候选，微软拼音每次报告 9 个候选。两者按空格均向应用提交「你好」。 |
| `composition`，正常窗口 | 小狼毫自行显示候选并提交「你好」。指定文字区域时候选靠近该区域，省略时移到窗口左上方。 |
| `none`，无边框全屏，省略文字区域 | 左上角出现和游戏内相似的拼音条，下面正常显示小狼毫候选。 |
| `candidates`，无边框全屏，省略文字区域 | 左上角只有拼音条，外观与 CS2 复现相同。应用持续收到 8 个候选，测试程序只统计事件。 |

可用 64 位 Python 运行 [独立诊断脚本](sdl-ime-probe.py)。将下面的路径替换为可信的 Windows x64 SDL3 DLL 路径。在两个测试窗口里分别输入 `nihao` 并用空格提交。关闭窗口可结束测试，也可以等待 150 秒自动结束。程序记录长度、数量和固定测试词的匹配结果。

```powershell
$sdlDll = 'C:\Path\To\SDL3.dll'
py .\docs\research\sdl-ime-probe.py $sdlDll none "$env:TEMP\weasel-sdl-native.log" --fullscreen --no-area
py .\docs\research\sdl-ime-probe.py $sdlDll candidates "$env:TEMP\weasel-sdl-candidates.log" --fullscreen --no-area
```

同一 SDL 构建可收到小狼毫候选，省略文字区域也可以独立重现左上角的拼音。强制系统候选在独立窗口有效，给原版 CS2 进程传入同一设置时无效。游戏是否覆盖了 SDL 设置、游戏内是否收到候选、Windows 在该宿主下是否允许小狼毫显示自己的窗口，目前都没有运行时证据。

### 独立 TSF 宿主复现

基于微软 Windows Classic Samples 的 TsfPad Step 1，测试宿主注册 `ITfUIElementSink`，启动时请求支持 UI-less 的输入法，并让 `BeginUIElement` 回调将 `pbShow` 置为 `FALSE`。测试文本控件只改变 `GetTextExt` 的返回值。宿主用 TSF 的按键接口输入 `nihao` 并按空格，退出前检查编辑区是否确切等于「你好」。测试程序独立运行。 [TsfPad Step 1 原始样例](https://github.com/microsoft/Windows-classic-samples/tree/434f6002bdf9cf9829406c3ff2b33387982d6168/Samples/Win7Samples/winui/input/tsf/tsfapps/tsfpad-step1) · [TSF 无 UI 模式](https://learn.microsoft.com/en-us/windows/win32/tsf/uiless-mode-overview)

| 候选 UI 控制权 | `GetTextExt` | 原版更新次数 | 补丁版更新次数 | 补丁版空格前候选数 | 小狼毫弹窗 | 中文提交 |
| --- | --- | ---: | ---: | ---: | --- | --- |
| 宿主 | 正常坐标 | 10 | 10 | 8 | 隐藏 | 成功 |
| 宿主 | `TS_E_NOLAYOUT` | 0 | 10 | 8 | 隐藏 | 成功 |
| 宿主 | `S_OK` 和全零矩形 | 0 | 10 | 8 | 隐藏 | 成功 |
| 小狼毫 | 正常坐标 | 10 | 10 | 8 | 可见 | 成功 |
| 小狼毫 | `TS_E_NOLAYOUT` | 0 | 0 | 0 | 隐藏 | 成功 |

两版都完成了 `BeginUIElement` 和 `EndUIElement`。用 `TS_E_NOLAYOUT` 复测时换回官方 Nightly，更新次数再次降到 0。补丁版用 Visual Studio 2022、Windows SDK 10.0.26100.0 和 Boost 1.84.0 构建。对照只使用 TsfPad 的私有 DLL 绑定。

测试使用注册免安装 COM manifest，仅在 TsfPad 测试进程里加载指定的小狼毫 DLL。每轮核对本地 DLL 确实已加载，未改系统注册。复现时，将 [测试补丁](tsf-candidate-probe.patch) 应用到上面固定版本的 TsfPad Step 1 目录。用 Visual Studio 2022 的 x64 Native Tools 命令行在样例目录编译。

```bat
rc /nologo /fo TsfPad.res TsfPad.rc
cl /nologo /EHsc /DUNICODE /D_UNICODE /DWIN32 /Fe:TsfPadLabPrivate.exe CandidateLab.cpp TsfPad.cpp TextContainer.cpp TextEditor.cpp TextInputCtrl.cpp TextLayout.cpp TextStore.cpp TsfPad.res /link /SUBSYSTEM:WINDOWS /MANIFEST:EMBED /MANIFESTINPUT:weasel-test.manifest user32.lib gdi32.lib imm32.lib ole32.lib oleaut32.lib uuid.lib comdlg32.lib
```

在一个临时测试目录放入生成的 `TsfPadLabPrivate.exe`，将待测的 64 位小狼毫 DLL 复制为同目录的 `weasel-test.dll`。本机需运行小狼毫服务，并将小狼毫切到中文模式。以下变量只设在测试终端的进程内。对照时依次将 `WEASEL_LAB_EXTENT` 设为 `valid`、`unavailable` 和 `zero`。要允许小狼毫自绘候选，加上 `WEASEL_LAB_POPUP=1`。每次运行后读取该目录的 `extent.trace`。

```powershell
$env:WEASEL_LAB_AUTOTYPE = '1'
$env:WEASEL_LAB_EXTENT = 'unavailable'
Start-Process -FilePath '.\TsfPadLabPrivate.exe' -Wait
Get-Content -LiteralPath '.\extent.trace'
```

### 补丁范围和验收

独立宿主已确认一条候选更新失败路径。CS2 中的 `BeginUIElement`、`pbShow`、`GetTextExt` 和 `UpdateUIElement` 尚未直接观测。

- 本地补丁只改变宿主接管候选 UI 时的发布时间。Nightly 的 `9e3047c` 已扩大候选更新通知的触发范围，但 `DoEditSession` 仍先暂存候选数据，正常路径要等 `_SetCompositionPosition` 调用 `_FlushPendingUI`。补丁让 UI 接管方及时取得已生成的候选，小狼毫自绘仍等待有效坐标。 [候选通知变更](https://github.com/rime/weasel/commit/9e3047c880ce62a71d239d669a03310b6da9aa38) · [候选暂存路径](https://github.com/rime/weasel/blob/fc26b97b35d44a3bc425119378e4297b37a280ed/WeaselTSF/EditSession.cpp#L17-L67) · [Microsoft 的文字范围接口](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfcontextview-gettextext)
- 若宿主允许小狼毫绘制，检查候选窗创建结果及所有者窗口、坐标和显示生命周期，修复已证实的失败环节。若游戏侧实际收到有内容的候选事件却未显示，带同一 SDL 版本和微软拼音对照向 Valve 报告游戏聊天框的渲染问题。 [Weasel 候选 UI 路径](https://github.com/rime/weasel/blob/fc26b97b35d44a3bc425119378e4297b37a280ed/WeaselTSF/CandidateList.cpp#L201-L228) · [SDL 候选事件](https://wiki.libsdl.org/SDL3/SDL_TextEditingCandidatesEvent)

本地 [上游 PR 草稿](weasel-tsf-candidates-pr.md) 提供了「基线失败 → 单项改动后通过 → 换回原版再次失败」的证据，适用于独立宿主中的候选更新问题。 [候选 UI 修复先例 #1956](https://github.com/rime/weasel/pull/1956)

### x64 手动测试安装包

按用户确认的方案，提供过 Windows x64 测试安装包 `weasel-0.17.4.102.fc26b97-candidate-fix-x64-installer.exe`。安装包基于已核验的官方 Nightly，以 NSIS 3.11 重打包。解包比对确认 95 个应用负载文件中只有 `weaselx64.dll` 改变。又以包内提取的 DLL 跑过独立 TSF 测试，宿主在无布局时收到 10 次候选更新，空格提交了「你好」。本机已安装此测试包。

- 安装包 SHA-256 为 `971543A284BDA52BFE9EA8A2C08115753EEC534E4E8186C13D829F7BEEE63FE5`。
- 补丁的 x64 TSF DLL SHA-256 为 `4EFCBF07DACE5D0C4CF5DC72795507F9AD85A7952702E230F829D9C485F27908`。
- 测试时在本地练习聊天框逐键输入 `nihao`，分别记录候选是否可见、位置和按空格加回车后的聊天记录。可用原官方 Nightly 安装包回退。

### 补丁版复测

在同一台 Windows 10 22H2 主机对 CS2 build `27459479` 复测。启动前核对 Steam 离线模式与签名，启动参数写死 `-insecure` 并通过新进程的实际命令行再次核对。只进入远古遗迹本地练习。用模块清单确认 CS2 加载的 `C:\Windows\System32\weasel.dll` 的 SHA-256 与补丁包一致。

| 以 `nihao` 复测 | 小狼毫补丁版 | 微软拼音 |
| --- | --- | --- |
| 按空格前 | Windows 的 `CiceroUIWndFrame` 在屏幕左上角显示拼音，聊天框为空，游戏进程没有 `WeaselPanel` | 聊天框内显示拼音，聊天框上方显示 9 个候选，窗口枚举中没有可见的独立输入法候选窗 |
| 中文提交 | 按空格后聊天框出现「你好」 | 同机基线已确认能提交「你好」 |
| 原版 SDL 的事件队列日志 | 组合期间未记录预编辑或候选事件，提交后记录 2 个文字事件 | 显示候选时也未记录预编辑或候选事件 |

候选事件日志通过本轮进程的 `SDL_EVENT_LOGGING=1` 和标准错误重定向采集。SDL 此处在事件入队时记录，过滤前的事件及游戏自有路径不在这个日志的观测范围。独立探针使用同一构建的 SDL，能收到小狼毫候选。 [SDL 日志设置](https://wiki.libsdl.org/SDL3/SDL_HINT_EVENT_LOGGING) · [该构建的事件入队实现](https://github.com/libsdl-org/SDL/blob/a8591d943/src/events/SDL_events.c#L984-L1020) · [SDL Windows IME 路径变更](https://github.com/libsdl-org/SDL/commit/d9d7104feb8c8c286f62922582c0c0600589a88f)

CS2 加载了 Valve 签名的 `imemanager.dll`，文件 SHA-256 为 `12049AC9ED1D441FE54E8E9803777669682D9C471B7F670E3276671EBFF353C5`。内置 `ime_installed_names` 在同一进程列出两种输入法的 TSF 配置名称「小狼毫」和「微软拼音」。`ime_supported_info` 未产生可核对的运行时结果。对已签名的磁盘文件做只读分析，确认模块初始化时加载 144 项兼容条目，分类时将输入名称与条目作不区分大小写的比较，找不到兼容项的路径有 `Not Supported` 诊断。表中有当前系统返回的「微软拼音」，没有「小狼毫」或 Weasel 条目。这个证据支持游戏侧的兼容性限制，游戏源码和当次匹配分支的运行时日志均未取得。Dota 2 的公开报告也记录了同名模块按输入法名称分类、第三方 TSF 能提交但没有游戏内候选的现象。 [CxxIME 对照报告](https://github.com/ValveSoftware/Dota2-Gameplay/discussions/33909) · [Dota 2 小狼毫报告](https://github.com/ValveSoftware/Dota2-Gameplay/issues/35704)

通过 Windows 配置查询，两者均为简体中文 TSF 键盘配置，均声明支持 UI-less，且 `hklSubstitute` 为空。Windows 要求输入法尊重宿主对候选 UI 的控制权。复测证据和验收条件已整理到 [Valve 报告草稿](cs2-ime-valve-report.md)。 [Windows TSF 配置查询](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfinputprocessorprofilemgr-getprofile) · [TSF 候选 UI 控制权](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfuielementsink-beginuielement)

### 小狼毫侧的兼容试验

水杉输入法的已合并 PR #925 报告了同样的左上角 Windows 预编辑条。它提供两种处理方式。一种由自身进程显示候选，独占全屏时收起。另一种用游戏兼容表里的通用名称「拼音输入法」登记 TSF 配置，由 CS2 绘制预编辑和候选。该 PR 记录了开启兼容开关后在 CS2 真机打字通过，并将独占全屏、单码候选和鼠标选词列为单独的验证范围。本机 CS2 的匹配表也包含「拼音输入法」。同一张表含搜狗的名称和旧版文件名，搜狗官方日志也记录过游戏兼容性修正。当前版搜狗在这台机器上的实际候选绘制方式未经实测。 [水杉 PR #925](https://github.com/metasequoiaime/msime-windows/pull/925) · [搜狗官方更新记录](https://pinyin.sogou.com/changelog.php)

第一轮用已安装的 x64 补丁版做单变量对照。仅把小狼毫简体中文配置的 `Description` 从「小狼毫」暂改为「拼音输入法」。测试脚本明确指定原有服务和配置 GUID，同时核对 32 位和 64 位的注册表视图，支持恢复。已经用真实配置完成只读查询和两条 `-WhatIf` 路径，并用临时注册表项验证开关、重复执行及回退。用户随后报告改名后在 CS2 实测可用，32 位和 64 位视图均已查到「拼音输入法」。本机原名是「小狼毫」。代码在中文 Windows 界面返回「小狼毫」，其他界面返回 `Weasel`。 [默认名称实现](../../include/WeaselUtility.h#L190) · [配置注册入口](../../WeaselTSF/Register.cpp#L37)

本机在用户测试后再次核对，已安装 DLL 的哈希仍与候选更新补丁一致。此次成功证明改名对当前补丁版有效。官方原版只改名是否也够用，尚无对照结果。清风也发布了默认关闭的同名配置开关，并报告某些命名分支上屏后的首个退格会被游戏吞掉。小狼毫尚未核对这一按键行为。 [清风官方兼容说明](https://windinput.com/docs/settings/advanced#游戏兼容-0121-新增) · [清风兼容性实测](https://github.com/huanfeng/WindInput/blob/a99a7ad35701ff87dac6bd2057b0f594cd004d81/docs/design/game-compat-tsf-uielement.md)

1. 退出 CS2，在管理员 PowerShell 中从仓库运行 `.\test\SetWeaselCs2TestProfileName.ps1 -Action Enable`。预期两个视图均返回「拼音输入法」。
2. 继续使用 Steam 离线模式和固定 `-insecure` 的本地练习。记录游戏枚举的配置名称，并在同一聊天框输入 `nihao`。验收包括聊天框内预编辑、看得见候选、空格及数字选字均只上屏一次、翻页和 Esc 能正确更新或关闭候选。
3. 退出 CS2，在管理员 PowerShell 中运行 `.\test\SetWeaselCs2TestProfileName.ps1 -Action Restore`，确认名称恢复为「小狼毫」。再以原名复测可排除启动时状态变化造成的假阳性。

### 保留默认注册名的方案

| 做法 | 能做到什么 | 对小狼毫 PR 的影响 |
| --- | --- | --- |
| Valve 补上原名，或按 TSF 候选能力接管 | 保持「小狼毫」及 `Weasel`，候选继续由游戏绘制。加入两个现有名称是小改动，按能力检测可覆盖其他第三方输入法。 | 需要 Valve 修改。Dota 2 的独立输入法开发者报告了同一分类限制，另有小狼毫用户的改名对照。英雄联盟也曾在宿主更新后恢复小狼毫候选。 [Valve 侧对照](https://github.com/ValveSoftware/Dota2-Gameplay/discussions/33909) · [Dota 2 小狼毫对照](https://github.com/rime/weasel/issues/321#issuecomment-6541363623) · [英雄联盟复测](https://github.com/rime/weasel/issues/285#issuecomment-746157764) |
| 小狼毫自绘候选窗 | 保持原名，在窗口或无边框模式让小狼毫显示可选列表。有效光标位置可直接使用，否则只能把列表放在游戏窗口内的固定位置，行内预编辑和贴聊天框的位置取决于宿主提供的接口。 | 需要让维护者接受用户显式启用的宿主例外。Windows 的 UI-less 契约要求尊重宿主接管，不能用全局强制弹窗代替。Dota 2 有测试者看到候选恢复但全屏逐键闪烁，另有改版影响浏览器搜索建议的报告。水杉有按进程自绘和独占全屏抑制的实现，水杉 PR 中明确记录的 CS2 真机验证使用的是别名开关。 [TSF 契约](https://learn.microsoft.com/en-us/windows/win32/tsf/uiless-mode-overview) · [小狼毫提案 #1964](https://github.com/rime/weasel/issues/1964) · [全屏对照](https://github.com/rime/weasel/issues/321#issuecomment-4277343070) · [水杉实现和验证](https://github.com/metasequoiaime/msime-windows/pull/925) |
| 增加一个可选的简体兼容配置 | 保留系统里的「小狼毫」默认配置，在需要时手动选择另一个描述为「拼音输入法」的配置，使用同一小狼毫服务，目标仍是游戏绘制候选。 | Windows TSF 提供独立配置 GUID 的注册接口。这个方案仍依赖游戏按名称匹配，实机只验证过改现有描述。新增配置还要验证用户启用和切换、更新和卸载清理，以及默认输入法和现有语言列表。 [TSF 配置注册接口](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfinputprocessorprofilemgr-registerprofile) · [小狼毫安装器的配置处理](../../WeaselSetup/imesetup.cpp#L121) · [安装器状态保护提案 #1959](https://github.com/rime/weasel/pull/1959) |

自绘方案的最小验证可以复用 `CCandidateList` 已有的不激活候选窗，从 `app_options` 对一个宿主显式启用。每轮组合需要有效的本轮位置，宿主拒绝绘制与宿主没有给出光标坐标是两个不同条件。要以原名在窗口或无边框本地练习复测候选，检查数字和空格单次提交、取消和切出后隐藏，并在普通应用里确认候选及搜索建议。独占全屏需另行验收。小狼毫以前把候选绘制移到前端，记录的动机包括独立窗口遮挡和 DPI 坐标偏移，因此无需先改造服务端和 IPC。 [小狼毫候选窗实现](../../WeaselTSF/CandidateList.cpp#L286) · [候选窗迁移讨论 #110](https://github.com/rime/weasel/issues/110) · [Windows 文本视图坐标](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfcontextview-getscreenext)

读取候选元素不能作为游戏已绘制的判断条件。清风在 Dota 2 观察到，无论名称是否进入兼容路径，游戏都读取候选的标志、分页及文本。Windows 也允许注册本地化显示名，但本机微软拼音的原始 `Description` 为 `Microsoft Pinyin`，TSF 的 `GetLanguageProfileDescription` 查询和 CS2 的枚举都返回「微软拼音」。单独设置本地化资源能否在保留游戏匹配的同时保持原名，缺少支持证据。 [清风候选读取对照](https://github.com/huanfeng/WindInput/blob/a99a7ad35701ff87dac6bd2057b0f594cd004d81/docs/design/game-compat-tsf-uielement.md) · [Windows TSF 显示名设置](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfinputprocessorprofilesex-setlanguageprofiledisplayname) · [Windows TSF 描述查询](https://learn.microsoft.com/en-us/windows/win32/api/msctf/nf-msctf-itfinputprocessorprofiles-getlanguageprofiledescription)

上游有按应用限制兼容行为的 #1122 和按明确生命周期缺陷修复的 #1956。强制弹窗 #1964 仍是议题，水杉合并的 #925 是另一个项目的取舍。建议先用已证实的原名与兼容名对照提交问题证据，并在小狼毫现有议题讨论窗口模式下的自绘回退。默认改名会影响其他宿主展示的产品名称，宜作为本机临时方案记录。 [应用级兼容先例](https://github.com/rime/weasel/pull/1122) · [候选 UI 生命周期先例](https://github.com/rime/weasel/pull/1956)

## 把 CS2 测试的离线限制写进启动器

Valve 将 VAC 处罚条件与连接 VAC 安全服务器关联，并说明 CS2 的 insecure 模式禁止加入 VAC 安全服。CS:GO 的官方更新明确记录了 `-insecure`。CS2 的实际参数转发仍要在隔离环境中核验。Steam 离线模式用于使用已准备好的游戏并停用依赖 Steam 网络的功能。**可强制验证的安全条件是测试机在游戏启动前和整个运行期都无法到达外部服务器。** Valve 的公开文档对客户端内部是否初始化任何 VAC 组件没有给出承诺。[Valve VAC 说明](https://help.steampowered.com/en/faqs/view/571A-97DA-70E9-FF74) · [CS2 信任模式](https://help.steampowered.com/en/faqs/view/09A0-4879-4353-EF95) · [CS:GO 2017 更新](https://blog.counter-strike.net/2017/05/18665/) · [Steam 离线模式](https://help.steampowered.com/en/faqs/view/0E18-319B-E34B-B2C8)

- **启动前由宿主机强制隔离。** 使用固定 GUID 的专用 Hyper-V 测试 VM，准备好的 Steam 安装处于离线模式，VM 的虚拟网卡全部移除，不配置网卡直通、USB 网络设备或转发服务。控制器在每次启动前从宿主机查指定 VM 的网卡清单，成功读取且数量为零才放行。测试期间 VM 维持无网卡，测试账号和测试自动化均无权更改 Hyper-V 配置。用 VMConnect 基本会话操作游戏，用 PowerShell Direct 读取状态；两者都可在 guest 无网络的环境使用。若 VM 无法满足图形需求、离线 Steam 未就绪或隔离无法证明，游戏测试结果记为阻塞。[Hyper-V 网卡枚举](https://learn.microsoft.com/powershell/module/hyper-v/get-vmnetworkadapter) · [VMConnect](https://learn.microsoft.com/windows-server/virtualization/hyper-v/learn-more/hyper-v-virtual-machine-connect) · [PowerShell Direct](https://learn.microsoft.com/windows-server/virtualization/hyper-v/powershell-direct) · [CS2 系统要求](https://store.steampowered.com/app/730/CounterStrike_2/#sysreq)
- **唯一启动入口固定参数。** 宿主控制器为本轮创建并触发 VM 内的交互式任务。任务固定使用默认 Steam 安装路径、App ID `730` 和参数 `-applaunch 730 -insecure`。游戏内只进入本地练习。普通测试账号无权改宿主机上的启动入口或 VM 配置。入口拒收额外的游戏参数、程序路径、联网开关和通用命令。已有 CS 进程、并发请求、查询失败和启动超时都走拒绝分支。Steam 离线模式如要求先联网激活或启动，当前测试直接停止。[Steam 启动选项](https://help.steampowered.com/en/faqs/view/7D01-D2DD-D75E-2955) · [Steam 客户端命令行参数（Valve 开发者社区）](https://developer.valvesoftware.com/wiki/Command_line_options_(Steam)) · [CS2 App ID](https://store.steampowered.com/app/730/CounterStrike_2/) · [Windows 计划任务交互式会话](https://learn.microsoft.com/windows/win32/api/taskschd/ne-taskschd-task_logon_type)
- **启动后验证实际游戏进程。** 只认证新的、路径及会话符合预期的 `cs2.exe`。从 `Win32_Process.CommandLine` 读取实际命令行，按 Windows 参数边界解析。只有独立的 `-insecure` token（且没有冲突或联网指令）才可以交付测试会话。查不到进程、命令行或参数时，在仍然隔离的 VM 内结束启动并报错。进程核验是第二道检查，启动前的无网卡条件已覆盖启动至核验之间的窗口。以进程退出为本轮结束条件，快照在整个测试批次内维持离线。[Windows 进程元数据](https://learn.microsoft.com/windows/win32/cimwin32prov/win32-process) · [Windows 命令行解析](https://learn.microsoft.com/windows/win32/api/shellapi/nf-shellapi-commandlinetoargvw)

### 运行本地测试工具

入口是 [StartWeaselCs2Offline.ps1](../../test/StartWeaselCs2Offline.ps1)。控制器通过 PowerShell Direct 在 guest 注册仅本轮使用的交互式计划任务。宿主机上必须禁用 Hyper-V 增强会话，VM 的虚拟网卡和直通设备必须为零，guest 内也必须查不到物理或已启用连接的网卡。控制器通过宿主机注册表固定 VM GUID，持有独占锁直到本轮完成。实际 `cs2.exe` 参数只允许一个 `-insecure`，以及 Steam 可能添加的一次 `-steam`。启动阶段或运行中任一检查失败，控制器会尝试停止并注销 guest 的计划任务，并结束该测试会话中的 Steam 和 CS2。游戏运行期间要持续保持 VM 隔离。[启动器实现](../../test/WeaselCs2Offline.psm1) · [PowerShell Direct](https://learn.microsoft.com/windows-server/virtualization/hyper-v/powershell-direct) · [Hyper-V 直通设备检查](https://learn.microsoft.com/powershell/module/hyper-v/get-vmassignabledevice) · [Hyper-V 增强会话配置](https://learn.microsoft.com/powershell/module/hyper-v/set-vmhost)

1. 由管理员准备一台专用 Windows Hyper-V VM。使用默认 Steam 库中的原版 CS2 和离线可用的 Steam 环境。移除全部虚拟网卡和直通设备，关闭宿主机增强会话，保持这台测试 VM 离线。用 VMConnect 基本会话登录本地标准用户 `WeaselCs2`，退出 Steam 和游戏。使用另一个本地管理员账号做 PowerShell Direct 连接。测试用户只操作 guest 桌面，宿主机权限和凭据由管理员保管。
2. 在宿主机管理员权限的 Windows PowerShell 中固定已准备好的 VM ID。下面示例假定 VM 名为 `Weasel-CS2-Offline`；核对后只需写入一次。

   ```powershell
   $vm = Get-VM -Name 'Weasel-CS2-Offline' -ErrorAction Stop
   $vmKey = 'HKLM:\SOFTWARE\Rime\WeaselCs2Test'
   foreach ($key in @('HKLM:\SOFTWARE\Rime', $vmKey)) {
     if (-not (Test-Path -LiteralPath $key)) { New-Item -Path $key | Out-Null }
   }
   New-ItemProperty -LiteralPath $vmKey -Name VmId -PropertyType String -Value ($vm.Id.ToString())
   ```

3. 从宿主机上的管理员受控目录执行启动器。出现 `CS2 verified in the isolated guest` 后才开始本地练习。先测稳定版与 Nightly，再测 `inline_preedit` 的三个状态。结束时正常退出 CS2 并保存聊天截图或文字记录。若 Steam 要求在线继续，退出本轮测试。

   ```powershell
   .\test\StartWeaselCs2Offline.ps1 -GuestCredential (Get-Credential)
   ```

无需 VM 即可执行替身测试。用 Windows PowerShell 5.1 或 PowerShell 7 在新进程中运行 [TestWeaselCs2Offline.ps1](../../test/TestWeaselCs2Offline.ps1)。它验证网卡和参数拒绝路径、已有游戏进程保护、隔离条件变化后的清理以及有效参数路径，Steam 启动调用由替身接收。

```powershell
powershell.exe -NoProfile -NonInteractive -File .\test\TestWeaselCs2Offline.ps1
```

本机的 Hyper-V 管理组件处于禁用状态，真实入口已验证会在调用 Steam 前直接退出。Hyper-V 中的游戏启动及 Steam 参数转发仍待专用 VM 验证。上面的本机基线走的是用户批准的 Steam 离线启动路径。
