# 小鸽的本地记账

这是一个面向 Redmi Note 12 Turbo 的离线记账 Flutter 应用。数据保存在手机本地 SQLite 数据库中，不需要登录或网络连接。

## 界面预览

下面的预览使用演示账单绘制，真实数据只保存在本地设备。

<p>
  <img src="docs/preview/accounts.svg" alt="账户页资产显隐预览" width="260">
  <img src="docs/preview/entry.svg" alt="记一笔页分类与数字面板预览" width="260">
  <img src="docs/preview/category-management.svg" alt="自定义分类 Emoji 和调整分类层级预览" width="260">
</p>

## 当前功能

- 首页按天显示账单，顶部可切换月份并查看收支、结余和预算
- 明细可按类别、备注或金额搜索，支持日期范围和收支类型筛选，并汇总匹配笔数与金额
- 点击首页收入或支出可查看当月账单，底部四个页面支持左右滑动切换
- 支出、收入和转账。记账页按组展开细分分类，备注可复用当前分类的常用内容
- 记账页底部面板可选账户、备注和日期。点击金额可展开支持四则运算的键盘
- 分类管理提供 Material 图标和自定义 Emoji。可移动分类层级，长按拖动调整同级分类顺序
- 现金、银行卡、微信零钱、支付宝及自定义普通资金账户
- 「我的 → 账户密码」可设置 6–12 位数字密码，保护账户页及余额。离开账户栏或切换到后台会重新上锁。账单和备份仍按常规流程访问
- 统计页可按月或按年预览收入、支出、结余、趋势与分类排行
- 左右滑动统计页的日期栏可切换月或年。点击收入、支出或分类可查看对应账单，支出排行显示较上一期的金额变化
- 月度总预算和分类预算
- 「我的」支持导出全部账单 CSV，以及导出和恢复完整 JSON 备份
- 可一次选择多个旧账 CSV，支持鲨鱼记账 GBK 导出文件

## 在 VS Code 预览

新电脑需要 Flutter SDK、JDK 21 和 Android Studio 的 SDK Manager。安装 Android SDK Platform 34、35、36，以及 Build-Tools、Platform-Tools、NDK 和 CMake。当前 Android 构建使用 NDK 28.2.13676358 和 CMake 3.22.1。Android Studio 的 Device Manager 可以创建模拟器。

1. 在 VS Code 打开包含 `pubspec.yaml` 的项目根目录，安装 Flutter 扩展。
2. 按 `Ctrl+Shift+P`，选择 `Flutter: Change SDK` 并指定 Flutter SDK 根目录。本机可选择项目中的 `flutter` 目录。
3. 在 Redmi Note 12 Turbo 的开发者选项中开启 USB 调试，连接电脑并在手机上授权。也可以在 Android Studio 的 Device Manager 中启动模拟器。
4. 在 VS Code 右下角选择手机、模拟器或 Windows，按 `F5` 启动「小鸽的账本」。修改 Dart 界面后，可以点击调试工具栏的热重载按钮查看效果。

终端中运行以下命令可检查环境、查看设备并运行应用。如果 Flutter 未加入 PATH，可把命令开头的 `flutter` 换成 `& './flutter/bin/flutter.bat'`。

```powershell
flutter doctor
flutter pub get
flutter devices
flutter run -d windows
```

Windows 原生桌面预览需要 Visual Studio 2022 或 Visual Studio Build Tools，并安装「使用 C++ 的桌面开发」工作负载。若 Flutter 提示 Windows 不支持符号链接，请在 Windows「设置 → 系统 → 高级 → 开发者选项」中启用「开发人员模式」，重新打开 VS Code；也可以用管理员身份启动 VS Code。随后在 VS Code 设备选择器中选 Windows 并按 `F5`，或运行 `flutter run -d windows`。Android 真机预览需要 USB 调试并在手机上授权。

如果 `flutter doctor` 提示找不到 JDK，运行 `flutter config --jdk-dir "JDK 21 的安装目录"`。本机下载的 JDK 位于 `%LOCALAPPDATA%\LocalLedger-build-tools` 下。

Windows 发布版可运行 `flutter build windows --release`，生成的程序位于 `build/windows/x64/runner/Release`。分享桌面版本时，需将该目录整体打包。

## 打包与安装

```powershell
flutter build apk --release --target-platform android-arm64
```

把 `build/app/outputs/flutter-apk/app-release.apk` 传到手机，从系统文件管理器打开。系统提示时，允许该文件管理器安装应用。开启 USB 调试后，也可以运行 `adb install -r build/app/outputs/flutter-apk/app-release.apk`。

当前发布包是 Android **arm64-v8a** 架构，适用于 Redmi Note 12 Turbo 以及绝大多数 64 位 Android 手机。系统版本要求由 Flutter 当前工具链决定，打包时以 lutter.minSdkVersion 为准。Android 设备可在「设置 → 关于手机」确认系统版本和处理器架构。纯 32 位设备不适用当前 arm64 安装包，后续需要单独构建 rmeabi-v7a 包。

项目默认用本机调试密钥签名，适合试装。长期自用可用 `keytool` 生成自己的发布密钥，再创建 `android/key.properties`，填入 `storeFile`、`storePassword`、`keyAlias` 和 `keyPassword`。`storeFile` 可使用正斜杠表示 Windows 绝对路径。请备份密钥和密码。

```powershell
keytool -genkeypair -keystore "$env:USERPROFILE/local-ledger-release.jks" -alias local-ledger -keyalg RSA -keysize 2048 -validity 10000
```

```properties
storeFile=C:/Users/你的用户名/local-ledger-release.jks
storePassword=生成密钥库时设置的密码
keyAlias=local-ledger
keyPassword=生成密钥时设置的密码
```

覆盖升级需沿用包名和签名密钥，并递增 `pubspec.yaml` 中 `+` 后的构建编号。更换签名前，先通过旧版本的「我的」导出 JSON 备份。安装新签名的版本后，可从该文件恢复账本。

## 导入旧账

在「我的 → 导入旧账 CSV」中可一次选择多个 CSV 文件。支持鲨鱼记账导出的 GBK 文件，字段为日期、收支类型、类别、账户、金额和备注；也支持本账本导出的 UTF-8 CSV。日期、金额、账户、类别和备注会保留。旧账的单级类别会并入为本账本的一级分类。

CSV 导入会把账单追加到当前账本，同一文件内容重复选择时会跳过。导入前会显示文件数、账单数、日期范围和收支金额。导入前后的 JSON 全量备份会保留类别、账户、预算等完整数据，恢复 JSON 会替换本机账本。

## 目录说明

- `lib/models.dart`：账单、账户、分类和预算模型
- `lib/data/database.dart`：SQLite 表结构、种子数据、备份与恢复
- `lib/state/app_state.dart`：本地状态和收支计算
- `lib/screens/`：明细、记账、统计、账户、我的页面
- `lib/widgets/`：账单明细组件
