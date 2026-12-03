# SayPal 线上检查

## 2026-12-03 视频课后通话双向语音修复

旧通话服务能播出预设问题并识别学生回答，但在生成回答时返回 `1004002 / InvalidEndpoint.ClosedEndpoint`。课后通话现由 SayPal 的 RTC 2025-06-01 网关启动，使用可用的方舟模型。保留原课程内容、访客标识和练习报告入口。访客 RTC 凭证由网关直接签发。

Android 第 31 版在 `SayPal_QA` 模拟器自然播完《我的学校》后自动进入通话。注入两句英语，均收到识别字幕、AI 下一题及独立的语音播放结束事件。视频结束至 RTC 入房约 3.0 秒，至 AI 开始播放约 7.0 秒。公网 Web RTC 复测另确认了开场及两轮回复均有声音电平、无智能体错误，挂断接口返回 200。

原第 30 版安装包在同一模拟器从跳过视频入口进入，完成相同的两轮问答，确认了远端音频订阅、解码、首帧、三次播放结束与挂断 HTTP 200。模拟器宿主端录音采集未得到有效样本，音量由公网 Web RTC 测试单独确认。

线上目录为 `/opt/saypal/voice/shared/oral-practice-cn-guest/tutoring-rtc-20261203T074748Z`。使用 `ORAL_PRACTICE_TUTORING_RTC=1` 启用迁移后的通话入口，回滚容器为 `saypal-oral-practice-cn-guest-rollback-20261203T074748Z`。

## 2026-12-03 视频课后通话

第 30 版课后通话走独立的 `oral-practice-cn-api`。公网 Web RTC 测试中，旧端到端语音请求返回 HTTP 200，测试房间未收到 AI 入房或发布音频流事件。同一课程切换到三段式语音后，AI 成功入房并发布音频。

线上入口把旧版的端到端启动请求转换为三段式，课后通话服务同时复用到课程源站的 HTTP 连接。上线后用第 30 版的请求格式验证了访客建房、AI 入房、有声的远端音频和结束通话。另两组访客凭证请求中，新访客分别耗时 4.2 秒和 1.5 秒，重复访客分别耗时 0.95 秒和 0.73 秒。客户端内部入房耗时和双向通话待 Android 真机验证。

旧服务容器保留为 `saypal-oral-practice-cn-guest-rollback-20261203T070744Z`，原 Nginx 配置保存在新发布目录的 `nginx.previous.conf`。

## 2026-12-03 主聊天迁移新账号

旧主聊天 RTC 应用的云端状态为 6（欠费关停），Android 实际入房返回 -1000。服务端启动接口返回成功不足以证明客户端可用。

主聊天已部署至 `/opt/saypal/voice/releases/20261203-ai-account`，使用新账号的 AI 音视频互动应用及 `2025-06-01` 接口。方舟配置使用 `ModelName` 和仅存在于服务器环境中的 `APIKey`，模型为 `doubao-seed-2-0-mini-260428`。旧镜像、发布目录和权限为 600 的环境备份均保留。视频课后通话的两个独立容器未修改。

当前 `RTC_SPEECH_AUTH_MODE=public`，使用公共流式语音识别 2.0 与语音合成 2.0（Vivi 音色），不会向 RTC 发送旧账号的语音鉴权凭证。这些语音资源按 AI 音视频互动规则计费，不抵扣独立豆包语音的 20 小时识别资源包。未设置 public 时仍保留原有独立语音凭证配置，旧版接口行为保持兼容。

Android 模拟器安装并运行 `0.1.0 (29)` 测试包，两轮注入合成英语均识别为 `My school is big and beautiful.` 并收到相关英文回复。SDK 记录客户端和 AI 成功入房、首个远端音频帧、回复合成及播放完成阶段。顺序采集模拟器扬声器输出得到 1,318,629 个 PCM 样本，峰值 852，其中 33,799 个样本绝对值大于 100，确认有声输出。松手至首条回复字幕的两次样本约为 3.33 秒和 2.64 秒，不能据此推断长期性能。并行录取和注入会使本机模拟器测试通道超时，最终验证采用先注入、松手后再采集的顺序流程。

9 项后端测试和 17 项 Flutter 测试通过；Flutter 分析无 error/warning，24 条风格 info。公网健康检查 200。Android 手机实际录音与扬声器体验、iOS 设备仍待验收。本轮没有修改 iOS 配置。

## 2026-11-26 RTC 冷启动优化

线上发布目录为 `/opt/saypal/voice/releases/20261126-rtc-startup`，回滚镜像为 `saypal-voice:rollback-before-rtc-startup`。新客户端跨房间复用 HTTPS，后端复用火山 OpenAPI 连接池。客户端入房与 `StartVoiceChat` 并行，仍在两者成功且收到 AI 入房回调后开放对话。离开「聊一聊」时只预取一份短期令牌，回到页面时再入房和启动 AI。Debug 日志分别记录取令牌、客户端入房、启动请求返回、AI 入房和就绪时间。

两次公网 Web RTC 测试均收到最终字幕和有声信号，并成功停止任务。完整冷启动到 AI 就绪为 2.49 秒，复用 HTTPS 时预取请求耗时 0.27 秒，随后使用已取令牌到 AI 就绪为 1.16 秒。此前串行方案的两次样本为 5.86 和 6.51 秒。这些都是 Web SDK 样本，App 实际建房时间仍待 iOS 和 Android 设备测量。另测先完成 `StartVoiceChat` 再延迟客户端入房，最终字幕、音频与停止任务均通过。线上切换前后 LifePages、Nginx 和其他容器状态一致。

## 2026-11-26 RTC 首条回复计时

使用火山引擎 Web RTC SDK，在两个独立线上房间发送同一条合成文字。冷启动至 AI 就绪分别为 6.51 秒和 5.86 秒。房间就绪后，RTC 文本指令至首条确定字幕分别为 552 毫秒和 489 毫秒，至首段有声信号分别为 1.04 秒和 1.05 秒。两个会话结束后均调用停止接口。这次探测从文本指令开始计 AI 回复时间，移动端的录音尾帧和识别收尾待设备测量。

## 2026-11-26 切回 RTC

线上 RTC 网关已部署至 `/opt/saypal/voice/releases/20261126-rtc-primary`，使用 `seed-tts-2.0` 和 Vivi 2.0。公网鉴权、创建会话、启动、文本指令和停止均通过。火山引擎 Web RTC SDK 加入线上测试房间后，发送文本指令并收到最终 AI 字幕与带声音信号的远端音频。部署前后 LifePages、Nginx 和其他容器的状态一致。回滚镜像为 `saypal-voice:rollback-before-rtc-primary`。

iOS 和 Android 的联网构建默认使用 RTC。显式指定 `websocket` 的旧本机配置仍会覆盖默认值。9 项 Flutter 测试通过，包含实时字幕、松手提交、多句回复、情景进度与翻译。iOS 和 Android 设备录音及扬声器播放待验收。

## 2026-11-25 线上记录

检查日期：2026-11-25。依据本轮真实 HTTP/WebSocket 请求及服务器内直接上游诊断；未启动模拟器、未安装或启动 App、未使用麦克风。登录检查已按用户要求搁置。

### 语音合成修复

线上 SayPal 已切换至 `/opt/saypal/voice/releases/20261125-tts-v3`。后端使用原有的 `RTC_TTS_APP_ID` 和 `RTC_TTS_ACCESS_TOKEN` 调用豆包语音 V3，资源为 `seed-tts-2.0`，音色为 Vivi 2.0。公网 WebSocket 文字回合收到 3 段对应的 MP3，共 48,135 字节，全部完成。部署前后 LifePages、Nginx 和其他运行中的容器状态一致。回滚镜像为 `saypal-voice:rollback-before-tts-v3`，原发布目录为 `/opt/saypal/voice/releases/20260910T054713Z`。

切换后，从本机通过公网 WebSocket 发送一段合成英语 PCM，服务识别为 `Hello. I like apples.`，返回 4 段与文字逐一对应的 MP3。所有片段均通过 FFmpeg 解码，共 6.34 秒。此检查覆盖服务端语音往返，设备上的录音和播放仍待验收。

以下保留切换前的检查记录。

### 默认构建配置

- iOS Debug 自动注入 `SAYPAL_API_BASE_URL`、`SAYPAL_CHAT_TRANSPORT`、`SAYPAL_CHAT_TOKEN`。Xcode 实际构建设置读取成功，三个键均存在，未输出值。
- Release/Profile 实际构建设置不包含上述凭证。
- 线上地址：`https://onesay.top/saypal/voice`。客户端使用 WebSocket，不设置旧版 RTC HTTP 实现的启动参数。
- `.local/saypal-online.json` 与 `ios/Flutter/SayPal.local.xcconfig` 均为本机私有配置、权限 `600`、已加入忽略规则。后者仅在 Debug 中引用。
- 本轮验证了 Xcode 配置解析，尚未重新编译或进行设备验收。

### 基础功能

| 项目 | 实际结果 |
| --- | --- |
| 公网健康与客户端鉴权 | 健康检查 200；缺少或错误凭证的 HTTP/WebSocket 请求均被 403 拒绝；有效凭证可建立 WebSocket |
| AI 文字对话 | 自由对话、内置角色扮演、自定义角色扮演、中译英、英文问答均收到文字回复及结束事件 |
| 练习进度 | 角色扮演返回 `practice_progress`，两类主题练习返回 `tutor_progress` |
| AI 自定义情景 | 真实生成请求 200，返回三个目标 |
| 翻译 | 首轮出现一次 502；容器内复测成功，随后公网连续三次 200 且译文非空；不能据此声称长期稳定 |
| 语音合成 | **失败**。各模式均无音频；直接上游请求返回 HTTP 403 / code 3001：`[resource_id=volc.tts.default] requested resource not granted` |
| 语音识别 | **通过合成输入测试**。使用已验证非空且有信号的 55,252 字节 PCM，收到 4 个 partial 事件及正确最终文本 `Hello. I like apples.`，随后收到 AI 文字回复。首轮空输入造成的 `45000002` 结论已撤回；尚未进行设备麦克风验收 |
| RTC 生命周期 | bootstrap/start/stop 均 200，测试任务已停止；没有加入 RTC 房间接收音频，不能视为音频链路验收通过 |
| 课程视频 | 三个主题课程的 `videoUrl`、`vttUrl` 均为空，当前为“视频准备中”占位 |

页面、档案、生词本、学习记录的原恢复检查记录存在于前序任务。本轮未启动 App 重做这些界面或持久化验收。

### 机器检查

- Dart 分析：无 error/warning，16 条既有风格 info；由于默认分析器将 info 计入退出条件，命令退出码为 1。
- 本轮重新运行了原任务的后端隔离测试：未配置状态、鉴权、翻译、情景生成、自由文字/PCM 输入及全部练习模式通过。使用的是替身上游，不能替代真实 ASR/TTS 验收。
- 新增 Python 工具语法检查通过。
- 真实请求脱敏结果位于 `.local/online-check.json`、`.local/asr-check.json`、`.local/translation-check.json`、`.local/build-settings-check.json`。这些文件均未包含凭证值。

### 服务器边界

本轮未修改线上文件、未部署、未重启容器或其他服务。只访问现有 SayPal 接口及在容器内进行小量合成数据探测；RTC 测试任务已调用 stop。语音合成的资源授权问题仍待修复，不能将当前基础功能整体标记为正常。
