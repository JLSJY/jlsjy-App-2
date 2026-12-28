# 千题渡（Qiantidu）—— 刷题与备考练习工具

> 让每一次作答由用户自己确认，让每一次更新都讲得明明白白。
>
> 本次以「**已有项目升级迭代**」参加大学生 Vibe Coding 创意征集：申报基线为线上 1.0.27 版本，本次练习判分与更新公告改进已随 1.0.28 及后续 Release 上线。

## 在线体验（点开即用，无需安装环境）

- **Web 交互演示版**：<https://jlsjy.github.io/jlsjy-App-2/web-demo/>
  - 免登录、点开即用（由仓库 `web-demo/` 目录通过 GitHub Pages 提供静态托管，纯静态无后端、无休眠与到期问题）
- **安卓真机安装包**：https://github.com/JLSJY/jlsjy-App-2/releases/latest/download/qiantidu.apk
- 演示说明：免登录、内置 2 套演示试卷共 36 题，打开后有「演示导览」一键直达核心亮点；详细操作与部署见 [`04-部署与访问说明.md`](04-部署与访问说明.md)。

## 参赛申报材料

- [本次升级迭代说明（02）](02-本次升级迭代说明.md)
- [技术文档与开发过程说明（03）](03-技术文档与开发过程说明.md)
- [部署与访问说明（04）](04-部署与访问说明.md)

## 项目简介

千题渡是一款面向学生备考场景的安卓刷题工具。题库由用户自主导入（文本、文档、端侧中文 OCR 拍照识字），支持练习、考试、背题三种模式与错题复习、收藏、笔记、AI 解析（自配 API Key），做题数据保存在本机，不强制登录、不依赖外部账号服务。

**本次迭代主要新增与改进：**
1. **练习模式不再「切题自动判分」**：只有点击「提交答案 / 确认答案」才判分；未提交的选项作为草稿保留，切走再回来仍可改选；答题卡新增琥珀色「已选未提交」标识；最后一题有未提交草稿时先弹确认框。考试模式规则完全不变。
2. **新增「更新公告」**：仓库 `changelog.json` 统一管理各版本改动，App 内「我的 → 版本更新 → 更新公告」随时查看（内置最近记录，离线可看）。
3. **更新弹窗更清晰**：「发现新版本」自动将 CI 默认占位文案替换为真实分条更新说明；「当前已是最新版本」也展示更新内容；修复镜像加速线路丢失更新说明的问题；覆盖安装、包名与签名校验逻辑保持不变。

## 功能截图

| 首页与演示试卷 | 练习模式：已选未提交草稿态 | 手动确认后判分与解析 |
|---|---|---|
| ![首页](docs/screenshots/01-home.png) | ![练习草稿](docs/screenshots/02-practice-draft.png) | ![判分解析](docs/screenshots/03-practice-judged.png) |

| 更新公告（按版本分条） | 发现新版本（分条更新说明） | 手机竖屏练习体验 |
|---|---|---|
| ![更新公告](docs/screenshots/04-changelog.png) | ![发现新版本](docs/screenshots/05-update-notice.png) | ![手机端练习](docs/screenshots/06-mobile-practice.png) |

## AI 协作开发

本项目由 AI 编程助手参与代码生成、修改、调试、测试与文档，人工负责产品方向、交互取舍、安全边界与最终发布确认。主要工具包括：

- **WorkBuddy**：需求分析、源码定位、代码生成与修改、自动化测试与文档起草。
- **DeepSeek Harness（DeepSeek 编程代理）**：发布包的回归测试、GitHub Actions 构建与 Release 核验、版本发布与集成修复。

完整开发过程、提示词示例与人工决策见 [03-技术文档与开发过程说明.md](03-技术文档与开发过程说明.md)。

## 技术栈

- **前端**：单文件原生 HTML5 / CSS3 / JavaScript（无前端框架构建依赖），运行状态机 + `localStorage` / 原生分块存储桥。
- **安卓原生**：Java、Android WebView、minSdk 26 / targetSdk 34、JDK 17。
- **主要库**：OkHttp 4.12.0（更新检查与下载）、ML Kit 中文文字识别 16.0.1（端侧 OCR）、androidx.core 1.13.1。
- **构建与发布**：`build.sh` 一键生成 Android Gradle 工程；GitHub Actions 云端编译签名并自动发布 GitHub Release（`versionCode` 取 `github.run_number`）。

## 本地运行步骤

### 方式 A：运行 Web 演示版（一条命令，无需 Android 环境）

```bash
python3 -m http.server 8080
```

浏览器打开 `http://localhost:8080/web-demo/` 即可完整体验（也可直接双击 `web-demo/index.html`）。

### 方式 B：构建安卓 APK

```bash
bash build.sh
```

需本地具备 JDK 17 与 Android SDK 34；执行后生成标准 Android Gradle 工程，再按脚本输出运行 `./gradlew assembleRelease`（需自行配置签名密钥）。也可直接 push 到 `main` 由 GitHub Actions 自动构建发布。

## 目录结构说明

```text
千题渡.html                 # App 核心前端（练习判分修复 + 更新公告）
build.sh                    # 安卓工程与原生 Java（MainActivity / UpdateService）生成脚本
build-apk.yml / .github/    # GitHub Actions 自动构建与 Release 发布配置
changelog.json              # 更新公告数据源（新增）
web-demo/                   # 免安装 Web 在线演示版（index.html + changelog.json）
docs/screenshots/           # 功能截图
index.html                  # GitHub Pages 入口，自动跳转到 web-demo/
.nojekyll                   # GitHub Pages 纯静态托管标记
README.md                   # 项目介绍与在线体验入口
02-本次升级迭代说明.md       # 本次参赛升级说明
03-技术文档与开发过程说明.md # 技术架构、AI 开发过程与人工决策
04-部署与访问说明.md         # 在线演示、部署与本地运行说明
```

## 数据安全与隐私

- API Key 由用户在 App 内自行填写并保存在本机，仓库与源码中**不包含任何硬编码密钥**。
- 安卓覆盖安装严格校验官方签名与包名，升级不清空题库、做题记录与配置。
