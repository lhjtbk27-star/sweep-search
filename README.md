# 一扫即搜 SweepSearch

复刻 iOS 27.4 Safari 相机识图的自用小工具：拍照 / 相册 / 文件选图，可选填一句话，点搜索上传 Google Lens，结果在 App 内打开（可跳 Safari）。图片只在点搜索时上传，上传前压缩并去掉 EXIF 定位。PDF/文档不支持，只收图片。

核心模型与大纲见上一级目录 `核心模型与大纲-v1.md`。

## 构建（既有路线）

1. GitHub 建新仓库，把本目录全部文件放仓库根目录。
2. 把 `WORKFLOW-粘贴到GitHub.yml` 的内容粘贴为 `.github/workflows/build.yml`。
3. push 到 main 后自动构建，Release 里出未签名 IPA 直链（tag 前缀 `sweep-`），企业签后安装。

本地改图标：`python3 scripts/make_icon.py`（同时更新 `Resources/AppIcon.png.b64`，workflow 靠它还原图标）。

改名：`Sources/SweepSearchApp.swift` 的 `AppConfig.displayName` + `project.yml` 的 `CFBundleDisplayName`。

构建重试：run 1 因 macOS runner 容量不足未被分配（job cancelled，无代码错误），此提交重新触发构建。
run 2 同样因 runner 未分配被取消，再次重新触发。
run 3 同样因 runner 未分配被取消，再次重新触发。
run 4 同样因 runner 未分配被取消，再次重新触发。
run 5 同样因 runner 未分配被取消，再次重新触发。
run 6 同样因 runner 未分配被取消，再次重新触发。
run 7 同样因 runner 未分配被取消，再次重新触发。
