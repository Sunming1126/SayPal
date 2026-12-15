# SayPal

SayPal 是一款使用 Flutter 开发的 Android 和 iOS 英语口语练习 App。当前工程的前端从 iPhone 17 模拟器里保留的 `0.1.0 (3)` 调试包恢复。

## Android 真机外测与调试

Android Debug 默认连接 `https://onesay.top/saypal/voice`。从项目根目录构建 ARM64 外测包时，Release 需显式指定同一地址。默认使用 RTC。

```sh
flutter pub get
flutter build apk --release --target-platform android-arm64 --dart-define=SAYPAL_API_BASE_URL=https://onesay.top/saypal/voice
```

产物为 `build/app/outputs/flutter-apk/app-release.apk`。外测构建只传公开地址，不传 `SAYPAL_CHAT_TOKEN`，不要打包本机私有配置、云端密钥或签名材料。当前 Gradle 的 Release 仍使用调试签名，仅供受控测试。上架前需另配正式签名。

- 仅当 Android 使用上述完整地址且没有旧访问凭证时，应用才自动申请访客授权。Android Keystore 为本次安装生成 P-256 密钥，私钥留在设备内。应用签署服务端的一次性挑战，换取有效期 30 分钟的访问令牌，仅在内存中缓存并按需续期。无需测试人员手动输入凭证。
- 访客授权只验证对安装密钥的持有，不验证账号、会员权益或 APK 来源。覆盖升级通常沿用原密钥，卸载重装会产生新身份。按安装身份设置的限额和禁用记录不会随新身份迁移，来源 IP 与全局限额仍然生效。
- 旧凭证优先使用。iOS 和自定义后端沿用原配置。Android Debug 可继续使用下文的模拟器导入脚本，Release 不读取调试凭证收件箱或调试安全存储。验证新流程时应使用没有导入旧凭证的安装。

### 服务端启用访客授权

1. 在 `backend/.env` 设置 `SAYPAL_GUEST_DB=/var/lib/saypal-guest/access.sqlite3`。仓库的 [Compose 配置](backend/compose.voice.yaml) 已把可写数据卷 `guest-voice` 挂到整个 `/var/lib/saypal-guest` 目录。更新容器时保留该卷，SQLite 的数据库和 WAL 文件保存访客授权、用量和禁用记录。RTC 房间状态保存在进程内。
2. 让 HTTPS 反向代理转发语音服务下的 `POST /auth/guest/challenge` 和 `POST /auth/guest/session`。默认按请求连接来源计数。仅在后端只能由可信代理访问，且代理会用真实客户端地址覆盖 `X-Real-IP` 时，才设置 `SAYPAL_GUEST_TRUST_PROXY=1`。直接信任外部传入的请求头会使按 IP 限流失效。
3. 保留服务端 `SAYPAL_CHAT_TOKEN` 以兼容旧客户端。从项目根目录执行 `docker compose -f backend/compose.voice.yaml up -d --build voice`。未设置 `SAYPAL_GUEST_DB` 时不注册访客接口，新安装无法自动授权。此时若连旧凭证也未设置，服务沿用本地开发的免凭证模式，仅可在隔离环境中使用。

访客按安装身份、来源 IP 和全局分别限流。下表为默认次数，每格依次列出每分钟和每个 UTC 自然日的上限。

| 请求 | 每次安装 | 每个来源 IP | 全部访客 |
| --- | ---: | ---: | ---: |
| 授权 | 12 / 160 | 60 / 800 | 300 / 5000 |
| 通用 API | 60 / 600 | 300 / 3000 | 900 / 12000 |
| RTC 启动 | 5 / 20 | 30 / 120 | 100 / 400 |
| 转写 | 12 / 100 | 60 / 600 | 180 / 2400 |

一次完整授权占两次授权请求。RTC 启动与转写也消耗通用 API 配额。达到配额时会返回 `429` 和 `Retry-After`。可通过 `SAYPAL_GUEST_RTC_START_DEVICE_DAY` 等变量调整，见 [guest_voice_store.py](backend/saypal/guest_voice_store.py)。每个服务进程还限制单个安装同时启动 2 个访客 RTC 任务，全部访客合计最多 16 个。

## 当前本机直接构建

本机 iOS Debug 构建已自动配置线上语音地址与测试访问凭证。你自行在 Flutter 或 Xcode 中选择设备并构建运行即可，无需每次传入 `--dart-define`。本次没有启动模拟器或 App。

凭证保存在被忽略、权限为 `600` 的 `ios/Flutter/SayPal.local.xcconfig`，仅由 Debug 配置引用；Release 和 Profile 不包含它。它是测试用客户端访问凭证，火山云端密钥仍只留在服务器。Debug 专用文件设置了完整的 `DART_DEFINES`；如要切换其他配置，先临时移走该文件，再自行传入构建参数。

iOS 和 Android 的线上语音默认走火山 RTC，使用豆包语音合成 2.0 的 Vivi 音色。麦克风音频和字幕在 RTC 房间实时传输，松手后才提交本轮，AI 音频由房间直接播放。请看 [线上检查记录](docs/ONLINE_CHECK.md)。登录按要求暂不处理。

进入「聊一聊」时建立连接，前台停留期间复用房间。切到其他标签或 App 进入后台时退出房间。Debug 日志中的 `SayPal RTC release`、`capture` 和 `reply` 分别记录松手到消息入列表、识别收尾、指令到字幕的耗时，只记录时长。

切到其他标签时，客户端预取一份「聊一聊」房间的短期令牌，回到页面时并行加入房间和启动 AI。`SayPal RTC startup` 日志显示各阶段达到就绪的时间。

换电脑或轮换凭证时，可在具备 `onesay-server` SSH 权限的电脑重新生成配置（不会启动 App）：

```sh
python3 tools/fetch_online_config.py
python3 tools/configure_ios_debug.py
```

Windows 上如需验证旧凭证兼容性，在本机 Android 模拟器安装并启动一次调试包后，运行
`python tools/provision_android_debug_voice.py emulator-5558`，其中设备编号用
`adb devices` 核对。脚本从本机的 `.local/saypal-online.json` 读取测试访问凭证。
重新启动 App 后，调试版将凭证导入系统安全存储并清除一次性文件。
随后用同签名的调试包覆盖安装，可以沿用该凭证。

## 离线演示与本机后端

使用 Flutter 3.44、Dart 3.12、Xcode 和 CocoaPods。模拟器构建沿用恢复包的 Bundle ID `com.caoyuming.saypal`，最低支持 iOS 15。要使用演示模式，先临时移走 `ios/Flutter/SayPal.local.xcconfig`，再自行运行下列命令：

```sh
cd /Users/zhaoqing/myprojects/SayPal
flutter pub get
flutter devices
flutter run -d "iPhone 17" --dart-define=SAYPAL_CHAT_TRANSPORT=demo
```

已经编译的安装包位于 `build/ios/iphonesimulator/Runner.app`。如果要重新编译，可以运行 `flutter build ios --debug --simulator --no-codesign`。真机签名需在 Xcode 里选择自己的开发团队和可用的 App ID。

## 启动本机语音后端

```sh
cd /Users/zhaoqing/myprojects/SayPal/backend
uv venv --python 3.12 .venv
uv pip install --python .venv/bin/python -r requirements.txt
cp -n .env.example .env
.venv/bin/python -m uvicorn saypal.app:app --host 127.0.0.1 --port 8000
```

另开终端访问 `http://127.0.0.1:8000/health`。`status: ok` 代表服务已启动。`configured` 和 `rtcConfigured` 分别表示 WebSocket 语音和 RTC 所需的环境变量是否齐全。真实语音需要把语音服务和火山方舟的凭证填入 `backend/.env`。

本机语音后端配置好后，可以在项目根目录运行：

```sh
flutter run -d "iPhone 17" \
  --dart-define=SAYPAL_CHAT_TRANSPORT=websocket \
  --dart-define=SAYPAL_API_BASE_URL=http://127.0.0.1:8000
```

如果独立的本机开发后端设置了 `SAYPAL_CHAT_TOKEN`，仅在受控调试环境配置对应凭证。不要将该调试包分发给外部测试人员。

## 恢复范围

- 从 Build 3 的 Dart Kernel 恢复了 102 个客户端 Dart 文件和 15 个内部包文件，并恢复了情景目录与原始插画。合入前的前端备份在 `.local/pre-build3-frontend`。
- `backend/` 包含语音服务和 RTC 网关。默认使用 Build 3 恢复的 RTC 链路，并适配两端共享的按住说话与字幕交互。
- 找回了登录和会员客户端代码。独立的账号与会员服务、原 Git 历史和线上服务密钥未随安装包或语音发布目录恢复。默认使用演示登录和会员服务。
