# DocLite · App Store Connect 建档速查（2026-12-20）

| 项 | 值 |
|---|---|
| App | DocLite（zh-Hans 展示名 `DocLite - 文件压缩`，en-US `DocLite: PDF & Photo Compress`） |
| Bundle ID | `com.qgg.doclite`（资源 `98D742C27N`） |
| SKU | `com-qgg-doclite` |
| ASC App ID | `6849862977` |
| App Info ID | `b487eeac-b2ab-414a-8572-237fabf746f8`（zh-Hans loc `fd2177f3-e98e-479c-8b25-41d1fad681e0`） |
| 版本 | `1.0.0`（version id `adfa5910-7bf4-4a69-9957-71f1fdd2c111`，zh-Hans verLoc `e298e008-5b41-4ae1-8e53-dc7a2a75d0eb`，`PREPARE_FOR_SUBMISSION`） |
| 内购 | `com.qgg.doclite.pro.lifetime`（IAP ID `6849863068`，NON_CONSUMABLE，familySharable=true，`$0.99`，175 地区，zh-Hans「DocLite Pro 终身版」+ en-US「DocLite Pro Lifetime」，state `MISSING_METADATA` 只差审核截图） |
| 描述文件 | `DocLite AppStore`（`IOS_APP_STORE`，ID `7J3KGW35F2`，UUID `5b2b8ea8-fdf9-4271-99da-72a4adecefde`，ACTIVE）→ `downloads/profiles/doclite.mobileprovision` |
| 构建 | **`1.0.0 (451)`**（build id `e48600e8-92d3-4d07-aeb5-96151d8190b9`，`VALID`，`usesNonExemptEncryption=false`，Delivery UUID 同，Actions run `50638654927`，日志 `work/asc-doclite/build-50638654927-ok.log`） |
| 价格 / 地区 | App 免费（$0.00，175/175 地区可用）；Pro 为 `$0.99` 非消耗型内购 |
| 分类 / 分级 / 权利 | PRODUCTIVITY（主）+ UTILITIES（次）；4+；`DOES_NOT_USE_THIRD_PARTY_CONTENT` |
| App Privacy | Data Not Collected（已 Publish） |
| App Compliance | Security Assessment：No → Active；AI Generated or Synthetic Content：No → Active（2026-12-20） |
| 元数据 | zh-Hans 名称 14 字符 / 副标题 25 / 关键词 65 / 推广 84 / 描述 1165 字符；en-US 名称 29 / 副标题 29 / 关键词 99 / 推广 150 / 描述 2511 字符 |
| Pages | https://qinjiasu.github.io/DocLite/（index / privacy-policy / support / icon.png / .nojekyll） |

## 流水线记录
- ValuesCalc commit `a4e300e`（`[skip ci]`）：签名包加入 `profiles/DocLite_AppStore.mobileprovision`（共 16 份描述文件），`release_all.sh` 加入 `DocLite → com.qgg.doclite` 并固定 `APPS.txt=DocLite` 时构建号 `451`；`c7bf164` 触发构建；`efc3139`（`[skip ci]`）复位 `APPS.txt=ValuesCalc`。
- TestFlight：新建 Internal Testers 组 `eaf35a6a-7be3-4780-8719-ebbe01e2e049`（hasAccessToAllBuilds=true，builds 回读含 451）；tester `suiyuangege@139.com`（id `99d97b63-b051-4710-92f5-90f872070c55`）`INVITED`；截图 `browser/doclite-testflight-451-2026-12-20-225554.png`。

## 送审前还差
1. 用户真机实测 TestFlight `1.0.0 (451)` 并交回 2–3 张截图（指定压缩 / 图片转 PDF / PDF 工具或付费墙）。
2. 上传 6.7" 截图（zh-Hans + en-US），补 IAP 审核截图（付费墙），把 build 451 与内购 `6849863068` 一并挂进 1.0.0 送审单提交。
