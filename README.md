# 青Kam（简易 iOS 版宽幅相机）

照着 Hassle Kam 的玩法做的简易 iOS 版：XPAN 65:24 宽幅 + 中画幅 4:3 + 胶片滤镜。
不是 Hassle Kam 官方版，也没用哈苏的商标和素材，界面和代码都是重新写的。

## 功能

- 三种画幅：**XPAN 65:24**（宽幅条）、**中画幅 4:3**、**16:9**，取景时框外变暗，所见即所得，成片按画幅居中裁切
- 六种胶片风格：原色、哈苏自然、胶片、黑白、黄金时刻、青橙电影（预览是近似效果，成片用 Core Image 真套滤镜）
- 镜头切换：0.5× / 1× / 长焦（手机有哪颗镜头就显示哪颗）
- EV 曝光补偿滑杆
- 相框开关：打开后成片带黑边和底部说明字（画幅 + 日期），像胶片相框
- 橙色快门按钮，拍完自动存相册，左下角显示上一张缩略图

## 暂时没有的

- RAW、导入 .cube LUT、手动 ISO/快门、视频、前置摄像头
- 想要哪个，告诉青清再加

## 怎么装到 iPhone

这边是 Linux，没有 Xcode，编不出能直接装的 .ipa，需要一台 Mac：

1. 解压后用 Xcode 打开 `QingKam.xcodeproj`
2. 左侧选中工程 → TARGETS 里选 `QingKam` → Signing & Capabilities
3. 勾选 Automatically manage signing，Team 选你的 Apple ID（没有就点 Add Account 登录，免费账号就行）
4. 如果提示 Bundle Identifier 已被占用，把 `com.qingqing.qingkam` 改成带你名字的一串，比如 `com.你的名字.qingkam`
5. iPhone 用数据线连 Mac，Xcode 顶部设备选你的 iPhone，点左上角 ▶ 运行
6. 第一次打开如果提示不受信任：iPhone 设置 → 通用 → VPN 与设备管理 → 信任你的 Apple ID

免费 Apple ID 签名有效期 7 天，过期后连 Mac 重新运行一次就行；有付费开发者账号则是一年。

没有 Mac 的话，走云编译：工程里带了 GitHub Actions 工作流（`.github/workflows/build-ipa.yml`），推到 GitHub 仓库的 main 分支（或打一个 `v1.0` 标签），GitHub 的 macOS 机器会自动编出未签名 `QingKam-unsigned.ipa` 并发到 Release v1.0。然后在 iPhone 上用 Getipa 打开这个仓库，一键转入 LCSign，用自己的证书签名安装；也可以下载 IPA 后用 AltStore / SideStore 签名安装。注意：GitHub 的 macOS runner 容量紧张时，编译任务可能排队较久甚至被取消，重新触发一次即可，不是代码问题。如果 Actions 里看到 “job was not acquired by Runner” 或 macOS arm64 runner capacity 相关报错，等一会儿再 Re-run all jobs，或往 main 推一个小提交重新触发。

## 系统要求

- iOS 16.0 及以上，iPhone
- 首次打开会要相机权限，拍第一张时会要相册添加权限，都允许即可

## 说明

这个工程没有在真机上编译验证过（制作环境没有 Xcode）。如果 Xcode 报错，把报错截图发给青清，直接帮你改。

<!-- v1.3 cloud build retrigger 2027-01-01: previous run cancelled waiting for macOS runner -->

<!-- v1.3 cloud build retrigger 2027-01-01 10:33 CST: run 53058161573 cancelled waiting for macOS runner -->

<!-- v1.3 cloud build retrigger 2027-01-01 20:32 CST: run 53136808361 cancelled waiting for macOS runner -->

<!-- v1.3 cloud build retrigger 2027-01-01 20:52 CST: run 53139340187 cancelled waiting for macOS runner -->
