# 宋PLUS 养车记

比亚迪宋PLUS DM-i 车主自制的保养 / 维修记录与到期提醒工具。**数据只保存在手机本地，不联网、不上传**；Android 版是一个 WebView 壳 + 内置网页（离线可用），也可以直接用浏览器打开网页版。

> 非比亚迪官方应用，与比亚迪公司无关；“宋PLUS”“比亚迪”等商标归其权利人所有。

## 功能

- **车辆档案**：车型、车牌、提车日期、总里程、HEV 里程；里程随时可更新。
- **保养计划 / 到期清单**：内置 9 项周期规则（机油机滤、空调滤、空气滤、燃油滤、火花塞、制动液、冷却液、EHS 齿轮油、整车常规检查），按随车《保养服务手册》的保养周期表整理，可自行编辑；时间、总里程、HEV 里程三者以先到者为准。
- **三种提醒阈值**：提前天数、提前总里程、提前 HEV 里程分别设置。
- **保养与维修记录**：区分保养 / 维修（筛选、徽标、统计）；记录日期、里程、项目、费用、门店、备注，支持附加截图。
- **备份与迁移**：一键导出 / 导入 JSON 备份（含截图附件，打包进同一个文件）；支持导出 `.ics` 日历提醒。
- **截图识别导入**：手机上截取比亚迪 App「精诚养护档案」的长截图（记录列表 / 记录详情 / 结算单详情），在 App 内离线 OCR 识别并解析成记录，先预览、手动改错、勾选后再导入。识别引擎（Tesseract.js + 中英文语言包）已内置，无需联网。
- **返回两次退出**：在设置等页面按系统返回键（或右划返回）先回到首页，再返回一次彻底退出，不保留后台运行。

## 安装（Android）

1. 下载 [`release/songplus-care-v1.5.apk`](release/songplus-care-v1.5.apk)（或到 Releases 页面下载最新版）。
2. 传到手机后点击安装，按提示允许「安装未知来源应用」。
3. 要求 Android 7.0（API 24）及以上；首次打开按引导填写提车日期、当前里程和 HEV 里程。

**升级注意**：覆盖安装必须使用同一签名（官方发布的 APK 都由同一签名打包，可直接覆盖升级，数据保留）。如果自行重新打包、换了签名，需要先在旧版里「导出备份」→ 卸载旧版 → 安装新版 → 「导入备份」。

## 使用说明

- **首页**：显示最近一次保养 / 即将到期 / 已超期的项目，点击项目或「更新里程」可修改总里程与 HEV 里程；4 格统计显示保养 / 维修次数与累计花费。
- **计划页**：9 条周期的到期日期、到期里程与状态；可编辑每条规则的月数、里程、首保要求。
- **记录页**：新增保养 / 维修记录，或从精诚档案截图识别导入；可按全部 / 保养 / 维修筛选。
- **设置页**：提醒阈值、导出 / 导入备份、导出日历、车辆信息、关于。

### 截图识别导入

1. 在比亚迪 App「精诚养护档案」里对记录列表（长截图）、单条记录详情、结算单详情截图。
2. 打开本 App → 记录 →「从精诚档案截图识别导入」→ 选择一张或多张截图。
3. 等待离线识别（长图会自动分段），识别结果会列出日期、里程、费用、门店与保养项目，可逐项修改、勾选或取消，确认无误后导入。
4. 也可以同时选「记录详情 + 结算单」两张图，会自动按金额合并成一条记录。

> OCR 不是 100% 准确（数字、日期偶有误识，列表截图里没有费用与项目明细），所以**务必在预览里核对**后再导入。

## 作为网页 / PWA 使用（可选）

仓库根目录就是网页版：

- 直接用浏览器打开 `index.html`（`file://` 下离线 OCR 的 Web Worker 会受限，其余功能正常）。
- 或者把仓库发布为 GitHub Pages / 任意静态站点，通过 `https://` 访问即可获得完整 PWA 体验（可添加到主屏幕、离线可用）。不需要任何后端。

## 目录结构

```
.
├─ index.html                 单文件应用（界面、逻辑、OCR 解析全部在这里）
├─ sw.js                      Service Worker（网页版离线缓存）
├─ manifest.webmanifest       PWA 清单
├─ icons/                     应用图标
├─ ocr/                       离线 OCR 引擎与语言包（Tesseract.js）
├─ docs/manual_standard.json  随车保养手册周期表整理结果（参考用）
├─ sample/import_sample.json  备份文件格式示例（脱敏演示数据）
├─ android/
│  ├─ AndroidManifest.xml     APK 清单（版本号在这里改）
│  ├─ java/com/songplus/care/MainActivity.java   WebView 壳：本地资源拦截、文件选择、文件保存、返回键两次退出
│  ├─ res/                    图标与主题资源
│  └─ build_apk.sh            无 Gradle 的构建脚本
└─ release/                   构建产物（APK）
```

## 自行构建 APK

不依赖 Android Studio / Gradle，只需要：

- JDK 17
- Android SDK 的 `build-tools;34.0.0`（aapt2、d8、zipalign、apksigner）与 `platforms;android-34`（android.jar）
- Python 3（脚本用标准库把 `classes.dex` 写进 APK）
- Git Bash / Linux / macOS 均可

把工具按下面目录放好（或用环境变量指定）：

```
sdk/
├─ jdk/jdk-17.x.x/           # JDK 17
├─ bt/android-14/            # build-tools 34
└─ plat/android-34/android.jar
```

然后：

```bash
cd android
bash build_apk.sh
```

首次构建会自动生成签名文件 `android/songplus.keystore` 和密码文件 `android/songplus.keystore.pass`（都已被 `.gitignore` 忽略，**不要提交、注意备份**）；产物输出到 `release/songplus-care-v<版本号>.apk`。

可选环境变量：`ANDROID_SDK_ROOT`、`JDK_HOME`、`BUILD_TOOLS`、`PLATFORM_JAR`、`KEYSTORE`、`KEYSTORE_PASS`、`KEY_PASSWORD`、`KEY_ALIAS`。

改版本号：同时修改 `android/AndroidManifest.xml` 的 `versionCode`（每次发布 +1）、`versionName`，以及 `index.html` 设置页关于区域的版本号文字。

## 适配其他车型 / 年款

- 周期规则可在 App 内直接编辑；默认规则在 `index.html` 的 `defaultRules()` 中。
- 页面文案、首页提醒逻辑主要在 `viewHome()`、`computeDue()`；如用于其他车型，请按随车手册核对周期。
- 仪表 / 中控显示的是总里程与 HEV 里程，提醒同时按两者计算；若你的车型没有 HEV 里程，可把 HEV 相关项阈值设大或删改规则。

## 数据与隐私

- 所有记录存在浏览器 `localStorage`，截图存在 `IndexedDB`，**没有任何网络请求**（无统计、无账号、无云同步）。
- 唯一会把数据带出手机的操作，是你主动点击的「导出备份 / 导出日历」，文件保存在手机「下载」目录。
- 卸载 App、清除应用数据或浏览器数据会丢失记录，请定期导出备份。

## 已知限制

- OCR 偶发数字 / 日期误识；列表长截图只包含日期、里程、门店与次数，不含费用与项目明细。
- 截图识别默认按「保养」处理，维修记录需在预览里改成维修。
- 仅提供 Android APK；iPhone 车友可用浏览器打开网页版（无原生返回键逻辑）。

## 致谢与第三方

- [Tesseract.js](https://github.com/naptha/tesseract.js)（Apache-2.0）及 [tessdata_fast](https://github.com/tesseract-ocr/tessdata_fast)（Apache-2.0）离线 OCR；相关文件位于 `ocr/`，遵循其许可协议。
- 保养周期表整理自随车《保养服务手册》，仅供参考。

## 许可

本项目代码以 [MIT License](LICENSE) 开源。
