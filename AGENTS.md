# 小鸽的账本协作说明

## 项目与数据

- 这是用 Flutter 和 Dart 开发的本地记账应用，支持 Android 和 Windows。Android 真机验收以 Redmi Note 12 Turbo 为主。
- 界面和导航在 `lib/screens/`，账本状态在 `lib/state/app_state.dart`，SQLite 存储和导入逻辑在 `lib/data/`，自动测试在 `test/`。
- 金额以整数分存储。转账影响账户余额，收支统计只计算收入和支出。旧账 CSV 采用追加导入，并按文件内容判重。完整 JSON 备份恢复会替换当前账本。
- `data_history/` 存放原始账单，只在本机使用。提交前检查暂存清单，排除私人账单、数据库、备份、密钥、SDK 和构建产物。

## 开发与发布

- 从包含 `pubspec.yaml` 的项目根目录运行命令。执行 `flutter test`，并按改动范围在 Windows 或 Android 上验证关键交互。Windows 可用 `flutter run -d windows` 预览。
- Android 使用 `flutter build apk --release --target-platform android-arm64` 打包。交付手机安装时使用 `build/app/outputs/flutter-apk/app-release.apk`。Gradle 原始产物在同级的 `apk/` 目录，重新构建时会生成。
- 发版时更新 `pubspec.yaml` 的版本名和构建编号。覆盖安装时沿用应用包名及签名。工具链配置和签名步骤见 [README](README.md)。

## 协作与 Git

- 默认用中文沟通，代码注释和提交说明用中文，文档按 UTF-8 读写。本地 Python 默认使用 Conda 的 `cyg` 环境。
- 每次代码修改并验证后，将对应提交推送到 [Accounting 仓库](https://github.com/chenyige1/Accounting)。按任务范围暂存文件。Git 结构参考 [团队模板](https://github.com/AGI-FBHC/template)。
- 删除本地内容前须获得用户授权。清理构建产物前核对路径及要保留的安装包。
