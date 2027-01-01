🌐 [English](api.md) | [中文](api_zh.md)

---

# Retentio API 指南

本指南是 Retentio REST API 的契约文档：端点、请求体与响应。

## 目录

- [前提条件](#前提条件)
- [API 接口参考](#api-接口参考)
- [1. 身份验证](#1-身份验证)
  - [创建用户](#创建用户)
  - [登录](#登录)
  - [授权](#授权)
  - [登出](#登出)
  - [忘记密码](#忘记密码)
  - [重置密码](#重置密码)
  - [验证邮箱](#验证邮箱)
  - [重发验证邮件](#重发验证邮件)
  - [修改邮箱](#修改邮箱)
  - [修改显示名称](#修改显示名称)
  - [注销账号](#注销账号)
- [1.1 用户资料](#11-用户资料)
- [2. 卡组](#2-卡组)
  - [创建卡组](#创建卡组)
  - [获取单个卡组](#获取单个卡组)
  - [获取所有卡组](#获取所有卡组)
  - [更新卡组](#更新卡组)
  - [删除卡组](#删除卡组)
  - [推迟复习](#推迟复习)
  - [卡组共享（概述）](#卡组共享概述)
  - [列标签列表](#列标签列表)
  - [卡组目录](#卡组目录)
  - [发布卡组](#发布卡组)
  - [发布预览（未发布的更改）](#发布预览未发布的更改)
  - [导入已发布卡组](#导入已发布卡组)
  - [获取导入更新（差异）](#获取导入更新差异)
  - [同步导入卡组](#同步导入卡组)
  - [共享：卡组与词条扩展行为](#共享卡组与词条扩展行为)
  - [导入 overlay 与贡献](#导入-overlay-与贡献)
    - [私有 overlay 词条变更](#私有-overlay-词条变更)
    - [提交贡献（导入者）](#提交贡献导入者)
    - [作者贡献收件箱](#作者贡献收件箱)
- [3. 词条](#3-词条)
  - [添加词条](#添加词条)
  - [获取所有词条](#获取所有词条)
  - [获取单个词条](#获取单个词条)
  - [更新词条](#更新词条)
  - [删除词条](#删除词条)
- [4. 标签](#4-标签)
  - [创建标签](#创建标签)
  - [列出你的标签](#列出你的标签)
  - [按卡组或词条筛选标签（选择器）](#按卡组或词条筛选标签选择器)
  - [获取单个标签](#获取单个标签)
  - [更新标签](#更新标签)
  - [删除标签](#删除标签)
  - [将标签关联到卡组](#将标签关联到卡组)
  - [从卡组移除标签](#从卡组移除标签)
  - [列出卡组上的标签](#列出卡组上的标签)
  - [将标签关联到词条](#将标签关联到词条)
  - [从词条移除标签](#从词条移除标签)
  - [列出词条上的标签](#列出词条上的标签)
  - [列出拥有某标签的所有词条](#列出拥有某标签的所有词条)
- [5. 卡片](#5-卡片)
  - [为已有词条添加一张卡（如反向卡）](#为已有词条添加一张卡如反向卡)
  - [获取下一张最紧急卡片](#获取下一张最紧急卡片)
  - [复习卡片](#复习卡片)
  - [隐藏卡片](#隐藏卡片)
  - [删除卡片](#删除卡片)
  - [获取卡片统计](#获取卡片统计)
  - [按日复习统计](#按日复习统计)
- [6. 媒体（音频 / 图片）](#6-媒体音频--图片)
  - [上传媒体](#上传媒体)
  - [列出媒体](#列出媒体)
  - [获取媒体元数据](#获取媒体元数据)
  - [下载媒体](#下载媒体)
  - [删除媒体](#删除媒体)
  - [在词条中使用媒体](#在词条中使用媒体)
- [7. 质量](#7-质量)
  - [质量目录](#质量目录)
  - [质量统计](#质量统计)
  - [词条质量](#词条质量)
  - [贡献（与质量相关）](#贡献与质量相关)
- [错误响应参考](#错误响应参考)
- [响应示例速查](#响应示例速查)
- [后续步骤](#后续步骤)

---

## 前提条件

- 基础 URL：
  - **本地**: <http://localhost:8080>
  - **生产环境**: <https://api.retentio.app:8443>
- 任意 HTTP 客户端均可（curl、HTTPie、Postman 等）。

> **时间戳规范：** API 中所有时间戳均使用 **UTC** 时区。
> ISO 8601 字符串使用 `Z` 后缀（例如 `2026-02-08T12:00:00Z`）。
> Unix 时间戳为自 Unix 纪元（1970-01-01T00:00:00Z）以来的秒数。
> 客户端需自行进行本地时间的转换。例外：词条 `created_at` 为**微秒**
>（用于词条排序，包括同一请求中添加的多行）。
>
> **ID 格式：** 卡组、词条、卡片与**标签** ID 均为随机 **小写字母数字** 字符串（无下划线或连字符）。后端生成：**deck_id** 12 位；**fact_id**、**card_id**、**tag_id** 各 8 位。媒体 ID（如 `[audio:id]` 中的 id）为 10 位。本指南中的示例 ID 均符合上述长度。

---

## API 接口参考

| 接口                                          | 方法   | 说明                                                                                                                                                 |
| --------------------------------------------- | ------ | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/auth/register`                              | POST   | 注册用户                                                                                                                                             |
| `/auth/login`                                 | POST   | 登录                                                                                                                                                 |
| `/auth/logout`                                | POST   | 登出（使令牌失效）                                                                                                                                   |
| `/auth/forgot-password`                       | POST   | 请求密码重置（发送邮件链接；见[忘记密码](#忘记密码)）                                                                                                 |
| `/auth/reset-password`                        | POST   | 使用令牌重置密码                                                                                                                                     |
| `/auth/verify-email`                          | POST   | 使用验证邮件中的令牌验证邮箱                                                                                                                         |
| `/auth/resend-verification`                   | POST   | 重发验证邮件（防枚举）                                                                                                                               |
| `/api/profile/email`                          | PATCH  | 发起修改邮箱（请求体：`email`、`password`）；打开发往新邮箱的链接后生效。见 [修改邮箱](#修改邮箱)。 |
| `/api/profile/display-name`                   | PATCH  | 设置或清除公开显示名称（请求体：`display_name`）。见 [修改显示名称](#修改显示名称)。 |
| `/api/profile`                                | GET    | 获取当前用户资料                                                                                                                                     |
| `/api/profile`                                | DELETE | 注销当前账号（body：`password`）。先删除账号键（使 JWT 立即失效），再删除未发布的源卡组和导入卡组；已发布的源卡组会匿名化（owner 设为 `deleted`）。密码错误限流：5 次 / 15 分钟。见 [注销账号](#注销账号)。 |
| `/api/decks`                                  | POST   | 创建卡组。请求体：`name`、**`fields`**（≥1 列名，必填）、**`rate`**（必填，1–1000）、可选 **`tags`**。                                                    |
| `/api/decks`                                  | GET    | 获取所有卡组                                                                                                                                         |
| `/api/decks/{id}`                             | GET    | 获取卡组详情。源卡组含 `visibility`、`published_version`；导入卡组含 `source_deck_id`、`source_version`、`imported_at`。                             |
| `/api/decks/{id}`                             | PATCH  | 更新卡组。源卡组：首次发布前可改 `visibility`。导入卡组：**仅可改 `rate`**（不可改 `name`、`fields`、`field_tags`、`visibility`）。                              |
| `/api/decks/{id}`                             | DELETE | 删除卡组。源卡组若 `published_version > 0` → **409**。导入卡组删除时撤销媒体授权。                                                                 |
| `/api/decks/import`                           | POST   | **（共享）** 从已发布的公开源卡组创建导入学习副本。请求体：`source_deck_id`。**201**。                                                               |
| `/api/field-tags` | GET | 列出按名称提供的列标签。**无需登录。** 见[列标签列表](#列标签列表)。 |
| `/api/decks/catalog`                          | GET    | **（共享）** 列出可导入的公开已发布源卡组。**无需登录。** 查询：`limit`、`offset`，可选 `query`（名称、描述、所有者、卡组标签名）。QA 已验证的卡组优先，再按最新发布时间排序。`POST /api/decks/import` 导入仍需 JWT。 |
| `/api/decks/catalog/{id}`                     | GET    | **（共享）** 按源卡组 ID 获取一条公开已发布目录记录（字段与列表行相同，另含 `contributors`：作者已接受其贡献的导入者，最多 10 人，按被接受次数从多到少、再按名字排序；`contributor_count` 为总人数；`contributor_counts` 为所列每人按类别统计的被接受贡献数：`total` 为总数（同一贡献重复接受只计一次），`new_clips`（为原本无音频的条目新增音频，或带音频的新词条）、`replaced_clips`（替换已有音频）、`text_edits`（修改文本）、`new_facts`（新词条）、`qa_reviews`（QA 审核）、`qa_facts`（作者接受这些 QA 审核时签署的词条数，一个覆盖 400 个词条的审核在 `qa_reviews` 计 1、在此计 400；词条修改后在之后的审核中再次签署会再计一次；该类别上线前接受的审核不计入）、`reports`（被作者标记为已解决即已修复的报告；被忽略的报告不计）、`other`（标签、字段名、简介、模板，以及只改图片/视频或删除音频的修改），一次修改可同时计入多个类别，为 0 的类别省略；计数功能上线前的接受不计入，无计数的名字不出现在其中。**无需登录。** 不可导入时 **404**。 |
| `/api/decks/{id}/publish`                     | POST   | **（共享）** 作者：将工作副本快照为下一 `published_version`。首次发布须 `visibility: "public"`。**200**。                                            |
| `/api/decks/{id}/publish-preview`             | GET    | **（共享）** 作者：工作副本相对上次发布的差异（计数；`?detail=1` 含 id/预览）。仅源卡组。**200**。 |
| `/api/decks/{id}/updates`                     | GET    | **（共享）** 导入者：对比钉住的 `source_version` 与源卡组最新发布（含 overlay / `aligned` / `card_template_changes`）。仅导入卡组。 |
| `/api/decks/{id}/sync`                        | POST   | **（共享）** 导入者：推进钉住快照（可选 `target_version`，可选按词条 `decisions[]`）。仅导入卡组。**200**。 |
| `/api/decks/{id}/contributions/facts/{factId}/edit` | POST | **（共享）** 导入者：将当前私有 overlay 提交为 `fact_edit`。**201**。见 [导入 overlay 与贡献](#导入-overlay-与贡献)。 |
| `/api/decks/{id}/contributions/facts/{factId}/add` | POST | **（共享）** 导入者：将 `local_facts` 词条提交为 `fact_add`。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/tags` | POST | **（共享）** 导入者：提交词条标签增删为 `fact_tag_update`。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/templates` | POST | **（共享）** 导入者：提交卡片模板为 `template_add`。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/report` | POST | **（共享）** 导入者：仅留言的 `report`（不可 accept）。**201**。 |
| `/api/decks/{id}/contributions/deck-tags`     | POST   | **（共享）** 导入者：提交卡组标签增删为 `deck_tag_update`。**201**。 |
| `/api/decks/{id}/contributions/fields/rename` | POST   | **（共享）** 导入者：提交等长 `proposed_fields`（可附 `proposed_field_tags`）为 `field_rename`。**201**。 |
| `/api/decks/{id}/contributions/description` | POST   | **（共享）** 导入者：提交 `proposed_description` 为 `description_edit`。**201**。 |
| `/api/decks/{id}/contributions/qa-review`     | POST   | **（共享）** 导入者：请作者采纳自己的 QA 校验，类型 `qa_review`。**201**。见 [QA 校验审核请求](#qa-校验审核请求)。 |
| `/api/decks/{id}/contributions`               | GET    | **（共享）** 作者在**源**卡组上的贡献收件箱。查询：`status`、`type`、`reporter`、`fact_id`、`media_type`、`limit`、`offset`。 |
| `/api/decks/{id}/contributions/{contributionId}` | PATCH | **（共享）** 作者：将状态设为 `open` / `resolved` / `dismissed`。 |
| `/api/contributions/mine` | GET | **（共享）** 贡献者：你在所有卡组中按类别的计数，以及作者对你贡献的处理结果（最新 50 条）。 |
| `/api/contributions/mine/seen` | POST | **（共享）** 贡献者：将 `seen_until` 之前的结果标为已读。 |
| `/api/decks/{id}/contributions/{contributionId}/accept` | POST | **（共享）** 作者：接受进工作副本（之后仍需发布）。**200**。 |
| `/api/decks/{id}/contributions/{contributionId}/qa-review` | GET | **（共享）** 作者：查看 `qa_review` 中每项校验的实时状态。 |
| `/api/decks/{id}/contributions/{contributionId}/media/{attachmentId}` | GET | **（共享）** 作者：下载不可变贡献附件字节。 |
| `/api/decks/{id}/facts/{operation}`           | POST   | 添加词条：operation 为 append/prepend/shuffle/spread。请求体：facts（必填）、可选 template，以及每项词条可选 **`tags`** 或 **`tag_ids`**（同一条词条上互斥；`tags` 为名称、不存在则自动创建，`tag_ids` 为已有 ID）。列名在卡组上维护（`PATCH /api/decks/{id}` → `fields`），不在每条词条上。为已有词条添加一张卡请使用 POST `/api/decks/{id}/card`。**导入**卡组：写入私有 overlay + `local_facts`（不创建贡献）。 |
| `/api/decks/{id}/facts`                       | GET    | 获取词条（分页）：默认 `limit` **50**、`offset` **0**；`limit` 最大 **200**。可选 `sort`：`id`（默认）或 `created_at`（最早在前、最新在后；时间相同或无 `created_at` 时按 id）；其他值 **400**。可选 `preview=true`：低开销返回最早的 `limit` 条词条。`meta` 含 `count`、`has_more`、`limit`、`offset`、`sort`、`total`。该字段上线后新建的词条带 `created_at`（Unix 微秒）。 |
| `/api/decks/{id}/facts/ids`                   | GET    | 按升序返回完整词条 id 列表（`data.fact_ids`）；**不分页**（忽略 `limit` / `offset`）。`meta`：`total`。不读取词条内容与标签，因此词条记录缺失或无法解析的 id 仍会列出。用于逐条按需获取词条的 QA 流程。可选 `unverified_columns=0,2` 只列出这些列中仍需人工签署的词条 — 见 [质量统计](#质量统计)。 |
| `/api/decks/{id}/facts/{factId}`              | GET    | 获取单个词条                                                                                                                                         |
| `/api/decks/{id}/facts/{factId}`              | PATCH  | 仅更新词条 `entries`（列名在卡组上改）。**导入**卡组：仅写私有 overlay（不创建贡献）。                                                                                         |
| `/api/decks/{id}/facts/{factId}`              | DELETE | 删除词条。**导入**卡组：软隐藏快照词条或删除仅本地词条（不创建贡献）。                                                                                                                       |
| `/api/decks/{id}/facts/{factId}/quality`      | PUT    | 整条替换写入词条编辑质量分。卡组所有者（源或导入）；导入须为钉住快照中的词条。见 [7. 质量](#7-质量)。 |
| `/api/decks/{id}/facts/{factId}/quality`      | GET    | 获取词条质量记录；无记录时 **404**。 |
| `/api/decks/{id}/facts/{factId}/quality`      | DELETE | 清除词条质量记录（无记录时仍成功）。 |
| `/api/decks/{id}/quality`                     | GET    | **（质量目录）** 列出带质量记录的词条，仅保留匹配条目。查询：`max_score`、`entry`、`aspect`、`model`、`limit`、`offset`。`meta`：`effective_score`、`total_entries`、`has_more`、`limit`、`offset`（无 `count`/`total`）。见 [质量目录](#质量目录)。 |
| `/api/decks/{id}/quality/stats`               | GET    | 人工核验计数与 QA 续读游标。见 [质量统计](#质量统计)。 |
| `/api/decks/{id}/card`                        | GET    | 获取最紧急卡片。可选查询：`tag_id`，仅在当前卡组中从带该标签的词条对应卡片里选取下一张。                                                           |
| `/api/decks/{id}/card`                        | POST   | 为已有词条添加一张卡（如反向卡）。请求体：fact_id、template，可选 operation。                                                                        |
| `/api/decks/{id}/card`                        | PATCH  | 更新卡片间隔或可见性（按 card_id）                                                                                                                   |
| `/api/decks/{id}/cards`                       | GET    | 获取卡片统计（嵌套 `stats`，形状与 GET /api/decks/{id} 相同）及 `cards` 数组。可选查询：`tag_id`，按当前卡组中该标签对应词条过滤卡片；`stats_only=true` 时省略 `cards`。 |
| `/api/decks/{id}/reviews/by-day`              | GET    | 最近 `days` 个 UTC 日历日的稠密复习次数序列（默认 **7**，最大 **366**）。无数据的日期 `count` 为 0。见 [按日复习统计](#按日复习统计)。 |
| `/api/decks/{id}/cards/{cardId}`              | DELETE | 删除单张卡片（词条及其他卡片不变）                                                                                                                   |
| `/api/decks/{id}/postpone`                    | GET, POST | 预览并执行中断学习后的时间跳过。见 [推迟复习](#推迟复习)。 |
| `/api/tags`                                   | POST   | 创建标签（`name`、可选 `description`）。成功时 **201**。                                                                                             |
| `/api/tags`                                   | GET    | 列出当前用户全部标签。每条含 `deck_count`、`fact_count`、`used_on`。可选查询：`used_on=deck`（卡组选择器，含未使用）、`used_on=deck&deck_id={id}`（仅该卡组已关联）、`used_on=fact&deck_id={id}`（词条选择器；可选 `unused=exclude` / `unused=only`）。不带 `deck_id` 的 `used_on=fact` → **400**。 |
| `/api/tags/{tagId}`                           | GET    | 获取单个标签                                                                                                                                         |
| `/api/tags/{tagId}`                           | PATCH  | 部分更新标签 `name` / `description`                                                                                                                  |
| `/api/tags/{tagId}`                           | DELETE | 删除标签及其所有卡组/词条关联                                                                                                                        |
| `/api/tags/{tagId}/facts`                     | GET    | 列出带该标签的词条（`deck_id` + `fact_id`，跨卡组）                                                                                                  |
| `/api/decks/{id}/tags/{tagId}`                | PUT    | 将已有标签关联到卡组（无请求体）                                                                                                                     |
| `/api/decks/{id}/tags/{tagId}`                | DELETE | 从卡组移除标签                                                                                                                                       |
| `/api/decks/{id}/tags`                        | GET    | 列出卡组上的标签                                                                                                                                     |
| `/api/decks/{id}/facts/{factId}/tags/{tagId}` | PUT    | 将已有标签关联到词条（无请求体）                                                                                                                     |
| `/api/decks/{id}/facts/{factId}/tags/{tagId}` | DELETE | 从词条移除标签                                                                                                                                       |
| `/api/decks/{id}/facts/{factId}/tags`         | GET    | 仅列出某词条上的标签                                                                                                                                 |
| `/api/media`                                  | POST   | 上传媒体（音频/图片）                                                                                                                                |
| `/api/media`                                  | GET    | 列出用户媒体（同步清单）                                                                                                                             |
| `/api/media/{id}/meta`                        | GET    | 获取媒体元数据（不含文件体）                                                                                                                         |
| `/api/media/{id}`                             | GET    | 下载媒体文件                                                                                                                                         |
| `/api/media/{id}`                             | DELETE | 删除媒体                                                                                                                                             |

---

## 1. 身份验证

### 创建用户

**接口:** `POST /auth/register`

```json
{
  "email": "swagger@example.com",
  "password": "123456",
  "username": "swagger"
}
```

`username` 只能包含任意文字的字母和数字、`_` 和 `-`（**400**）；此规则之前创建的账号不受影响。用户名已被占用返回 **409**。

注册不会立即创建账号。服务端会发送验证链接，账号在打开该链接时创建（`POST /auth/verify-email`）。在开发环境且未设置
`RESEND_API_KEY` 时（没有可投递链接的邮件服务），注册会立即创建已验证的账号。已被占用的邮箱同样返回 **201**，该邮箱
所有者会收到“You already have a Rete account”邮件。同一邮箱每 60 秒最多发送一封注册邮件。这样注册接口不会泄露哪些
邮箱已有账号。客户端不应在注册后立即登录：先提示“请查收邮件”，验证后再登录。见
[signup-verify-before-create.md](signup-verify-before-create.md)。

可选字段 `"client": "app"`（不区分大小写）表示请求来自移动应用。此时邮件链接为
`{APP_BASE_URL}/app/verify-email?token=…`，该路径由应用声明为应用链接，安装了应用时会在应用内完成验证。不传该字段时，链接为
`{APP_BASE_URL}/verify-email?token=…`，留在网页。`POST /auth/resend-verification` 和 `PATCH /api/profile/email` 支持同一字段。

可选字段 `"send_code": true` 会在邮件中附上 6 位验证码，并在响应 `data` 中返回 `signup_id`。将两者提交到
[验证邮箱](#验证邮箱)即可创建账号，无需打开链接。邮箱已被占用时同样返回 `signup_id`，但没有任何验证码与之匹配。使用
`send_code` 时，60 秒内重复注册返回 **429**，而不是不发邮件的 **201**；邮件发送失败时返回 **500**
`Error creating user`。需要新验证码时请重新注册，新验证码只对新的
`signup_id` 有效。账号被直接创建时（开发环境且无邮件服务）不返回 `signup_id`。

可选字段 `"language"` 设置邮件语言：`en`、`zh` 或 `ja`，可带地区（如 `zh-CN`），并随账号保存。
`POST /auth/forgot-password`、`POST /auth/resend-verification` 和 `PATCH /api/profile/email` 支持同一字段，仅对该次邮件
生效。不传或传其他语言时，邮件使用账号保存的语言，若没有则使用英文。“账号已存在”邮件优先使用账号所有者保存的语言。

### 登录

**接口:** `POST /auth/login`

`username` 可填用户名或账号邮箱（不区分大小写）。用户名不能含 `@`，因此含 `@` 的输入按邮箱查找。账号不存在与密码错误
返回相同的 **401** `Invalid credentials`，且执行相同的 bcrypt 计算。

```json
{
  "password": "123456",
  "username": "swagger"
}
```

**响应:**

```json
{
  "data": {
    "token": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9..."
  },
  "meta": {
    "expires": "2026-02-14T05:05:20Z"
  }
}
```

### 授权

除公开目录列表与详情（`GET /api/decks/catalog`、`GET /api/decks/catalog/{id}`）可不带 token 外，每个 `/api/*` 请求都需携带登录响应中的 token：

```http
Authorization: Bearer <token>
```

### 登出

**接口:** `POST /auth/logout`

需要 `Authorization: Bearer <token>` 请求头。使令牌失效，之后无法再使用。

**响应:**

```json
{
  "data": {
    "msg": "Logged out successfully"
  },
  "meta": null
}
```

### 忘记密码

**接口:** `POST /auth/forgot-password`

```json
{
  "email": "swagger@example.com",
  "language": "zh"
}
```

`language` 为可选字段，见 [创建用户](#创建用户)。

**响应（生产 / 已配置 Resend）：**

```json
{
  "data": {
    "msg": "If the email exists, a reset link has been sent"
  },
  "meta": null
}
```

**响应（仅开发环境且未设置 `RESEND_API_KEY`）：**

```json
{
  "data": {
    "reset_token": "a3f8b2c1d4e5f6..."
  },
  "meta": {
    "expires_in": "15m0s"
  }
}
```

> 重置令牌在 15 分钟后过期。配置 Resend 后，链接由 `noreply@retentio.app` 发送，响应中**不**返回 `reset_token`。详见 [`docs/email-resend.md`](email-resend.md)。

### 重置密码

**接口:** `POST /auth/reset-password`

```json
{
  "token": "a3f8b2c1d4e5f6...",
  "new_password": "mynewpassword"
}
```

**响应:**

```json
{
  "data": {
    "msg": "Password reset successfully"
  },
  "meta": null
}
```

> 重置后，请使用新密码登录。重置令牌为一次性使用，不能重复使用。
> 重置链接证明用户拥有该邮箱，因此重置成功也会将邮箱标记为已验证。发往账号已不再使用的邮箱的链接返回 **400**
> `Invalid or expired reset token`。

### 验证邮箱

**接口:** `POST /auth/verify-email`

```json
{
  "token": "a3f8b2c1d4e5f6..."
}
```

**响应:**

```json
{
  "data": {
    "msg": "Email verified successfully"
  },
  "meta": null
}
```

也可以用邮件中的验证码完成注册，提交注册时返回的 `signup_id`：

```json
{
  "signup_id": "9c41d07be2a8...",
  "code": "012345"
}
```

响应相同。验证码 15 分钟内有效，只能使用一次。验证码错误或过期返回 **400** `Invalid or expired code`。同一
`signup_id` 尝试 5 次，或同一邮箱一小时内尝试 50 次后，验证码返回 **429**，但链接仍可使用；新验证码可重新尝试 5 次。

注册邮件中的令牌会创建账号（已验证）；修改邮箱邮件中的令牌会应用该修改。若用户名或邮箱已被其他注册抢先占用，返回
**409** `Username already exists; sign up again with another username` 或 **409**
`An account with this email already exists`。

> 软验证：验证前仍可登录，大部分接口可用。发布卡组与提交贡献在邮箱验证前返回 **403**，
> `"code": "email_not_verified"`（见 [需要邮箱验证](#需要邮箱验证)）。已配置 Resend 时注册会发送验证邮件；
> `ENV=development` 且无 `RESEND_API_KEY` 时，新账户直接创建为已验证。
> 发往账户已不再使用的旧邮箱的链接（见 [修改邮箱](#修改邮箱)）返回 **400** `Invalid or expired verification token`。

### 重发验证邮件

**接口:** `POST /auth/resend-verification`

```json
{
  "email": "swagger@example.com",
  "client": "app",
  "language": "zh"
}
```

`client` 和 `language` 为可选字段，见 [创建用户](#创建用户)。

**响应:**

```json
{
  "data": {
    "msg": "If the email exists and is unverified, a verification link has been sent"
  },
  "meta": null
}
```

> 始终返回 **200**（防枚举）。同一邮箱约 60 秒内限流。

### 修改邮箱

**接口:** `PATCH /api/profile/email`

需携带 `Authorization: Bearer <token>` 请求头。用于登录状态下修正填错的邮箱。

```json
{
  "email": "new@example.com",
  "password": "123456",
  "client": "app",
  "language": "zh"
}
```

`client` 和 `language` 为可选字段，见 [创建用户](#创建用户)。

**响应:**

```json
{
  "data": {
    "username": "swagger",
    "email": "old@example.com",
    "email_verified": true,
    "pending_email": "new@example.com"
  },
  "meta": null
}
```

- 邮箱会去除首尾空格并转为小写。此时尚未修改：`email` 与 `email_verified` 仍为当前值。
- 确认链接发往新邮箱。打开链接（`POST /auth/verify-email`）后账户切换为新邮箱且已验证；此后发往旧邮箱的验证与
  重置链接失效。若该邮箱已先被其他账户占用，验证返回 **409** `An account with this email already exists`。
- 仅最新一次请求的链接有效：新的请求、密码重置或再次修改邮箱都会使旧链接返回 **400**
  `Invalid or expired verification token`。
- 已被占用的邮箱同样返回 **200**；其所有者会收到 "You already have a Rete account" 邮件。
  注册与修改邮箱共用同一限制：每个邮箱约 60 秒最多一封邮件。
- 密码确认失败与 [注销账号](#注销账号) 共用限流：每个用户名 **15 分钟内 5 次** → **429** `Too many attempts. Try again later.`
- 新邮箱与当前邮箱相同时返回 **400**。

### 修改显示名称

**接口：** `PATCH /api/profile/display-name`

需在请求头中携带 `Authorization: Bearer <token>`。设置代替用户名公开显示的名称（目录作者、贡献者致谢、贡献收件箱）。
`GET /api/profile` 以 `display_name` 返回（未设置时为 `""`）。

```json
{
  "display_name": "Alice Tanaka"
}
```

**响应：**

```json
{
  "data": {
    "username": "user8k2m4x9q1z",
    "display_name": "Alice Tanaka"
  },
  "meta": {
    "msg": "Display name updated"
  }
}
```

- 去除首尾空格后须为 2–32 个字符；中间可含空格。不能含其他空白、控制字符或不可见格式字符（零宽、双向控制），
  也不能以 `@` 开头。
  `display_name` 为空则清除，客户端重新显示用户名。
- 不区分大小写唯一。若已被其他用户用作显示名称或用户名，或为 `deleted`，或形如自动生成的用户名
  （`user` + 10 个小写字母或数字），返回 **409** `Display name is already taken`。可使用自己的用户名（任意大小写）。
- 注册时若用户名已是他人的显示名称，返回 **409** `Username already exists`。删除账户会释放该名称。
- 替换或清除显示名称会开始 7 天冷却期。冷却期内再次修改返回 **429**
  `Display name can be changed once every 7 days`，并带 `Retry-After` 响应头（秒）。首次设置名称、重复保存同一名称以及
  仅修改大小写始终允许，且不会开始冷却期；清除名称后再次设置需等待冷却期结束。

---

### 注销账号

**接口：** `DELETE /api/profile`

需在请求头中携带 `Authorization: Bearer <token>`。确认密码后永久删除当前账号。用于应用内注销账号（如 Apple App Store 审核指南 5.1.1(v)）。

```json
{
  "password": "123456"
}
```

**响应：**

```json
{
  "data": {
    "msg": "Account deleted successfully",
    "username": "swagger",
    "deleted_decks": 3,
    "anonymized_published_decks": 1
  },
  "meta": null
}
```

成功时服务端会：

- 先删除账号键（`user:{username}`、邮箱索引、显示名称索引、验证冷却、删除尝试计数）。`JwtAuthMiddleware` 会检查用户键是否存在，因此即使后续内容清理失败，账号也会立即失效。
- 删除该用户的所有**导入**卡组和所有**未发布**的源卡组（`published_version == 0`），包括其词条、卡片、标签关联和用户自有媒体。
- **匿名化已发布的源卡组**（`published_version > 0`）：保留卡组、快照和目录条目，但 `owner` 设为 `deleted`，并从该用户的卡组集合中移除。导入者继续学习其钉住的快照。仍被匿名卡组引用的媒体会改归 `deleted` 所有，而不是删除。
- 清理残留的标签、用户媒体索引和每日计数。
- 将当前 JWT 加入黑名单（与 [登出](#登出) 机制相同），该 token 无法再使用。

说明：

- 非幂等：使用同一 token 再次调用返回 **401**（token 已拉黑 / 用户已不存在）。
- 密码确认失败按用户名限流：**5 次 / 15 分钟** → **429** `Too many delete attempts. Try again later.`（限流窗口内正确密码也会被拒绝）。该计数与 [修改邮箱](#修改邮箱) 共用。
- 若删除账号键后内容清理失败（**500**），账号保持失效且 token 已拉黑，客户端无法重试。孤立的卡组/媒体可能残留，直到运维对账任务（不属于本 API）清理 `owner` 已无 `user:{username}` 键的卡组。宁可留下孤立内容，也不保留卡组已被删除的活跃账号。
- `deleted` 是保留用户名，不可注册。
- 之后可以用相同的邮箱或用户名重新注册；已匿名化的已发布卡组**不会**重新关联到新账号。

---

## 1.1 用户资料

**接口：** `GET /api/profile`

需在请求头中携带 `Authorization: Bearer <token>`。返回当前用户的资料（用户名、邮箱、`email_verified`、`display_name`）。

---

## 2. 卡组

### 卡组、词条与卡片（关系）

**卡组（deck）** 是学习容器：元数据（`name`、`fields`、`rate`、所有者）加上两个成员列表——哪些**词条（facts）**属于该卡组、哪些**卡片（cards）**用于复习。**词条**保存词汇内容（`entries`：文本及可选媒体 id）。**卡片**是可调度的复习单元：每张卡通过 `fact_id` 指向一条词条，并保存 **template**（哪些 entry 索引在正面/背面）以及间隔重复状态（`due_date`、`last_review`、`hidden`）。

列名（如 `English`、`Japanese`）仅存在于**卡组**的 `fields` 上。词条不存列名；entry 索引 `0` 为第一列，`1` 为第二列，依此类推。

| 概念 | 作用 | 典型 API |
|--------|------|-------------|
| **卡组** | 容器 + 列结构 + 每日 `rate` | `POST/GET/PATCH/DELETE /api/decks/{id}` |
| **词条** | 学习内容（entries） | `POST …/facts/{operation}`、`GET/PATCH/DELETE …/facts/{factId}` |
| **卡片** | 某词条的一种可复习方向/布局 | 添加词条时默认创建，或 `POST …/card`；复习经 `GET/PATCH …/card` |

#### 数量关系

- 一个卡组 → 多条词条（集合成员）。
- 一个卡组 → 多张卡片（集合成员）。
- 卡组内一条词条 → **一张或多张**卡片（默认一张；**兄弟卡** = 同一词条、不同 `template`，如反向卡）。
- 一张卡片 → 恰好一个 `fact_id`（须仍在卡组词条集合中）。

#### 生命周期（源卡组）

1. 创建卡组 → 词条/卡片集合为空。
2. 添加词条 → 新建 `fact:{id}` 行 + 每条词条一张或多张卡 + `SADD` 进卡组集合。
3. 学习 → `GET …/card` 选取卡组中最紧急的卡片；响应合并卡片 + 词条 + template。
4. 删除词条 → 删除该词条及卡组中所有引用它的卡片。
5. 删除卡片 → 仅删该卡；词条及同词条的其他卡片保留。

**导入卡组（[卡组共享](#卡组共享概述)）：** 词条从钉住快照解析，可有私有 **overlay**；卡组元数据大多来自快照——导入者仅可对导入卡组 **`PATCH` `rate`**（名称/列结构跟随快照）。导入者仍拥有**独立的卡片集合**，卡片 `PATCH` / 隐藏 / 删除行为与自有卡组相同。导入卡组上的标签以导入者为键——见 [4. 标签](#4-标签)。

---

### 创建卡组

**接口:** `POST /api/decks`

```json
{
  "fields": ["English", "Japanese"],
  "name": "English Japanese IELTS Deck",
  "description": "雅思口语核心词汇",
  "rate": 20,
  "tags": ["IELTS", "vocabulary"]
}
```

可选 **`description`** — 卡组简介（发布后也供目录中的导入者查看）。最多 **500** 字符；省略或 `""` 表示无简介。含无效控制字符 → **400**。

#### 可选标签（创建时）

请求可通过 **二选一** 的方式附带卡组标签（不可同时使用）：

| 字段 | 类型 | 适用场景 |
|------|------|----------|
| **`tags`** | 标签**名称**（`string[]`） | 批量导入 / 脚本 — 不存在的名称会自动创建 |
| **`tag_ids`** | 已有标签 **ID**（`string[]`） | TagPicker UI — 标签须已存在（`POST /api/tags`） |

两者都省略或传 `[]` 表示无标签。同时传 **`tags` 与 `tag_ids`** → **400** `provide either tags or tag_ids, not both`。

##### `tags`（名称）

| 行为 | 说明 |
|------|------|
| **校验** | 与 [`POST /api/tags`](#创建标签) 名称规则相同。非法名称 → **400**。 |
| **复用** | 按规范化名称匹配当前用户已有标签并复用。 |
| **创建** | 不存在的名称自动创建；计入**每用户 1000 个标签**上限。 |
| **去重** | 同一次请求内重复名称（如 `"Noun"` 与 `" noun "`）合并为一条关联。 |

##### `tag_ids`（已有 ID）

| 行为 | 说明 |
|------|------|
| **校验** | 每个 id 须非空；未知 id → **404** `tag not found`。 |
| **归属** | 标签须属于当前用户。 |
| **创建** | 不会自动创建标签。 |
| **去重** | 同一次请求内重复 id 合并为一条关联。 |

##### 两种形式共通

| 行为 | 说明 |
|------|------|
| **上限** | 解析后同一卡组最多 **100** 个不同卡组级标签 → **400** `maximum tags per deck reached`。 |
| **存储** | 标签不写入卡组 JSON；创建后用 [`GET /api/decks/{id}/tags`](#列出卡组上的标签) 查看。 |
| **创建响应** | 仅返回 `deck_id`，不含标签对象。 |

> **理解 `rate`（速率）：**
>
> 速率控制**每天引入多少张新卡片**。系统会将新卡片均匀分布在一天中：
>
> - `间隔 = 86400 秒（1 天）/ rate`
> - 示例：`rate: 20` → 每 **72 分钟**引入一张新卡片（86400 / 20 = 4320 秒）
> - 示例：`rate: 10` → 每 **144 分钟**引入一张新卡片（86400 / 10 = 8640 秒）
>
> 速率越高，每天引入的新卡片越多；速率越低，学习节奏越平缓。

**响应:**

```json
{
  "data": {
    "deck_id": "a1b2c3d4e5f6"
  },
  "meta": {
    "msg": "Deck created successfully"
  }
}
```

> 📝 保存 `deck_id` - 后续步骤需要用到。
> **`fields`：** 必填 — 至少一个列名（与学习时 `entries` 下标顺序一致）。空数组 → **400** `fields must contain at least one column name`。
> **`field_tags`：** 可选 — 每列一个匹配标签，顺序与 `fields` 一致（如 `["ja", "en"]`）。只有文本与标签都相同的单元才共享已验证音频，因此可用标签区分看起来相同的文本，例如语言（`ja`、`zh-tw`）或方言。空字符串表示该列不标注；未标注的列之间仍按原方式匹配，且不会匹配已标注的列。标签会去除空白并转为小写，必须为空或由 1–32 个字母、数字或中间连字符组成。长度与 `fields` 不一致或标签无效 → **400**。与卡组、词条的 `tags` 不同，它们是没有 ID 的普通字符串，拼写错误会让匹配悄悄失效。
> **`rate`：** 必填 — 整数 1–1000。省略 → **400**。
> 之后在**源卡组**上重命名列名请用 **`PATCH /api/decks/{id}`** 传非空 `fields` 数组（**整体替换**）。PATCH 只改列名：词条的 `entries` 不变，因此列的标签跟随其位置和数据。省略 `field_tags` 则标签不变；要修改标签请发送 `field_tags`。
> **为什么卡组没有 template？** 模板不存储在卡组上。添加词条时可传入可选参数 `template`（详见下方 [添加词条](#添加词条)）。默认每词条**一张卡**（正面第一条、背面其余）。若要生成**兄弟卡**（同一词条的多张卡），需传入三维 template，见下文。

---

### 获取单个卡组

**接口:** `GET /api/decks/{id}`

**参数:**

- `id`: `a1b2c3d4e5f6`（您的卡组 ID）
- `utc_offset`（查询参数，可选）：`stats.total_reviews_today` 使用的时区，见 [按日复习统计](#按日复习统计)

**响应:**

```json
{
  "data": {
    "id": "a1b2c3d4e5f6",
    "name": "English Japanese IELTS Deck",
    "description": "雅思口语核心词汇",
    "owner": "swagger",
    "fields": ["English", "Japanese"],
    "rate": 20,
    "stats": {
      "cards_count": 0,
      "facts_count": 0,
      "unseen_cards": 0,
      "reviewed_cards": 0,
      "remembered_cards": 0,
      "due_cards": 0,
      "hidden_cards": 0,
      "new_cards_today": 0,
      "last_reviewed_at": 0,
      "total_reviews": 0,
      "total_reviews_today": 0
    },
    "created_at": "2026-02-08T12:00:00Z",
    "updated_at": "2026-02-08T12:00:00Z",
    "visibility": "public",
    "published_version": 2
  },
  "meta": {
    "msg": "Deck retrieved successfully"
  }
}
```

**源卡组（作者）** — 当你拥有 canonical 卡组时的可选字段：

| 字段 | 说明 |
| ----- | ----------- |
| `visibility` | `private`（默认）或 `public`。发布后决定谁可导入。 |
| `published_version` | 最新已发布快照版本。`0` = 从未发布。 |
| `description` | 可选简介（为空时省略）。导入卡组上取自钉住的源快照（同步时更新）。 |
| `field_tags` | 列匹配标签，按 `fields` 顺序每列一个（没有任何列打标签时省略）。卡组列表同样返回。 |

**导入卡组（订阅者）** — 当设置了 `source_deck_id` 时的可选字段：

| 字段 | 说明 |
| ----- | ----------- |
| `source_deck_id` | 作者源卡组 ID（12 位）。 |
| `source_version` | 钉住的快照版本，用于读取词条/媒体。 |
| `imported_at` | 创建导入时的 ISO 8601 时间戳。 |
| `field_tags` | 取自钉住的已发布版本的作者列标签（没有时省略）。只读；新的标签随同步到达。 |

### 获取所有卡组

**接口:** `GET /api/decks`

**查询参数（可选）：** `utc_offset` — `stats.total_reviews_today` 使用的时区，见 [按日复习统计](#按日复习统计)。

**响应:**

```json
{
  "data": {
    "decks": [
      {
        "id": "a1b2c3d4e5f6",
        "name": "English Japanese IELTS Deck",
        "owner": "swagger",
        "fields": ["English", "Japanese"],
        "rate": 20,
        "stats": {
          "cards_count": 0,
          "facts_count": 0,
          "unseen_cards": 0,
          "reviewed_cards": 0,
          "remembered_cards": 0,
          "due_cards": 0,
          "hidden_cards": 0,
          "new_cards_today": 0,
          "last_reviewed_at": 0,
          "total_reviews": 0,
          "total_reviews_today": 0
        },
        "qa_verified": false,
        "created_at": "2026-02-08T12:00:00Z",
        "updated_at": "2026-02-08T12:00:00Z"
      }
    ]
  },
  "meta": {
    "total": "1",
    "msg": "All Decks associated with this user retrieved successfully"
  }
}
```

> **理解 `meta`（元数据）：**
>
> | 字段            | 说明                   |
> | --------------- | ---------------------- |
> | `total`（总数） | 当前用户拥有的卡组总数 |
> | `msg`（消息）   | 状态信息               |

<!-- -->

> **理解 `stats`（统计信息）：**
>
> | 字段                               | 说明                                           |
> | ---------------------------------- | ---------------------------------------------- |
> | `cards_count`（卡片总数）          | 卡组中的卡片总数                               |
> | `facts_count`（词条总数）          | 卡组中的词条总数                               |
> | `unseen_cards`（未学习卡片）       | 从未复习过的新卡片数量                         |
> | `reviewed_cards`（已学习卡片）     | 已学习过至少一次的卡片数量                     |
> | `remembered_cards`（已记住卡片）   | 已隐藏或间隔不少于 28 天的卡片数量             |
> | `due_cards`（待复习卡片）          | 当前待复习的卡片数量（due_date <= 当前时间）   |
> | `hidden_cards`（已隐藏卡片）       | 被用户隐藏的卡片数量                           |
> | `new_cards_today`（今日新增卡片）  | 今天添加的卡片数量（从午夜开始计算）           |
> | `last_reviewed_at`（上次复习时间） | 最近一次复习的 Unix 时间戳（未复习过则为 `0`） |
> | `total_reviews`（累计复习次数）    | 该卡组的历史复习次数                           |
> | `total_reviews_today`（今日复习次数） | 该卡组自 UTC 午夜以来的复习次数             |
>
> 与上面的卡片计数不同，`total_reviews` / `total_reviews_today` 统计的是**复习动作**：每次通过 `PATCH /api/decks/{id}/card` 更新间隔计 1 次。隐藏卡片不算复习；此功能上线前的复习不会回填，计数从 `0` 开始。即使 `tag_id` 缩小了其他统计范围，这两个计数始终是整个卡组的。
>
> `remembered_cards` 是 `reviewed_cards` 的子集；间隔为 `due_date - last_review`，逾期卡片仍计入。仍在学习中的卡片数：`reviewed_cards - remembered_cards`。
>
> `new_cards_today` 以 **UTC** 午夜为界；`total_reviews_today` 默认也是，除非设置了 `utc_offset`（见 [按日复习统计](#按日复习统计)）。按日复习桶见 `deck:{id}:reviews_by_day`；可用 [按日复习统计](#按日复习统计)（`GET /api/decks/{id}/reviews/by-day?days=7`）读取稠密序列。
>
> 当卡组至少有一个 text/audio 方面且全部由可信签署人人工核验时，**`qa_verified`** 为 `true`。可信签署人为所有者，
> 导入卡组上还包括源作者（导入卡组的本地词条不计入）。最多缓存 10 分钟；质量写入、词条增删改与同步会立即刷新。
>
> 统计信息是实时计算的。对于刚创建的空卡组，所有值都为 `0`。
> 添加词条后，`cards_count` 和 `unseen_cards` 会增加。
> 随着复习的进行，`reviewed_cards` 会增长，`unseen_cards` 会减少。
>
> 默认每词条一张卡（见 [模板：默认与兄弟卡](#模板默认与兄弟卡)）。若需为某词条再增加一张卡（如反向卡），请调用 `POST /api/decks/{id}/card`，body 传 `{"fact_id": "<factId>", "template": [[1], [0]]}`。若该 template 已存在则返回 400。
>
> 客户端计算学习进度百分比：`reviewed_cards / cards_count * 100`。
>
> 列表项与 [获取单个卡组](#获取单个卡组) 使用相同的可选共享字段（源卡组含 `visibility` / `published_version`；导入卡组含 `source_deck_id` / `source_version` / `imported_at`）。

### 更新卡组

**接口:** `PATCH /api/decks/{id}`

**参数:**

- `id`: `a1b2c3d4e5f6`（您的卡组 ID）

**请求体:**

```json
{
  "name": "更新后的卡组名称",
  "description": "用于目录与导入者的新简介",
  "fields": ["English", "Japanese"],
  "rate": 30,
  "visibility": "public"
}
```

> **源卡组：** 除 `name` 外，其余键均为可选。**`description`** 可设置或清空（`""`）；最多 **500** 字符。仅修改描述后需再次 **`POST /publish`** 才会出现在目录快照中。**每次请求 `name` 必填。**
> **`visibility`**（`private` \| `public`）仅适用于**源卡组**，且仅在 `published_version == 0` 时可改。首次成功发布后可见性**不可变**（省略或传当前值；传不同值 → **400**）。
> 在**源卡组**上，若 **`fields`** 以**非空**数组发送，则**整体替换**列名列表（长度 ≥ 1 即可）。省略 `fields` 或传空数组则列名不变。
> **`field_tags`**（仅源卡组）设置各列的匹配标签，每列一个。省略则保留原标签；传 `[]` 清除。已有标签的卡组若 `fields` 长度变化，须在同一请求中同时发送 `field_tags`，否则 → **400** `field_tags must have one entry per column`。重新标注会把该卡组的单元移动到共享内容索引中的新键；之后请再 **`POST /publish`**，让已发布快照带上新标签。
> 提供 **`rate`** 时须在 1–1000 之间。
>
> **导入卡组**（已设置 `source_deck_id`）：仅 **`rate`** 可改。**每次 PATCH 必须带 `rate`**（例如仅 `{ "rate": 30 }`）。**不得**发送 **`name`**、**`description`** 或 **`fields`**（即使与当前值相同）→ **400** `cannot change name on an imported deck` / `cannot change description on an imported deck` / `cannot change fields on an imported deck`。非空 **`visibility`** → **400**。卡组标题、描述与列结构来自钉住的快照，并在 [同步](#同步导入卡组) 时从作者侧刷新。

当请求体中的 **`rate`** 存在且与卡组当前 **`rate`** **不同** 时，服务器对**未学习**卡片（`DueDate - LastReview == 1`）做**仅调整间隔（gap）**的重排：未学习行按**引入顺序**（`DueDate` 升序，再 `card_id`）排列；该顺序中**第一张**（最早到期）保留时间戳；其后每张未学习的 `DueDate` 相对前一张未学习卡按 **`86400 / 新 rate`** 秒递增（与新增卡片引入间隔定义一致）。**已学习**卡片不变。卡组 JSON 与卡片键在**同一** Redis 事务中更新。省略 `rate` 或 `rate` 未变则不重写卡片时间戳。

设计说明见 [done-rate-change-update.md](done-rate-change-update.md)。

**响应:**

```json
{
  "data": {
    "deck_id": "a1b2c3d4e5f6"
  },
  "meta": {
    "msg": "Deck updated successfully",
    "updated_at": "2026-02-08T13:00:00Z"
  }
}
```

### 删除卡组

**接口:** `DELETE /api/decks/{id}`

**参数:**

- `id`: `a1b2c3d4e5f6`（您的卡组 ID）

> 永久删除卡组及其关联词条与卡片（导入卡组仅删除导入方拥有的键；版本化快照与作者工作副本不删除）。

| 卡组类型 | 删除行为 |
| --------- | ---------------- |
| **源卡组**，`published_version == 0` | 允许（**200**）。 |
| **源卡组**，`published_version > 0` | **409** — `published decks cannot be deleted`。 |
| **导入卡组** | 允许（**200**）。 |

**响应:**

```json
{
  "data": {
    "deck_id": "a1b2c3d4e5f6"
  },
  "meta": {
    "msg": "Deck deleted successfully"
  }
}
```

### 推迟复习

中断学习一段时间后，将复习计划后移，相当于其中若干天没有过去。间隔与 `rate` 不变，且无法撤销。完整设计见 [WIP-postpone-reviews.md](WIP-postpone-reviews.md)。

#### 预览

**接口：** `GET /api/decks/{id}/postpone`

```json
{
  "data": {
    "latest_review": 1765360800,
    "queue_start": 1765368000,
    "step_hours": 1,
    "break_steps": 2,
    "max_steps": 2,
    "options": [
      { "due_reviews": 675, "due_new": 41, "oldest_due_days": 12 },
      { "due_reviews": 642, "due_new": 31, "oldest_due_days": 12 },
      { "due_reviews": 610, "due_new": 21, "oldest_due_days": 11 }
    ]
  },
  "meta": { "msg": "ok" }
}
```

- 时间按每步 `step_hours` 小时跳过。`options[s]` 为跳过 `s` 步后的卡组情况，`s` 从 0 到 `max_steps`。不计隐藏卡片。
- `due_reviews` 为到期的已学卡片数，`due_new` 为到期的未学卡片数。
- `oldest_due_days` 为最早到期的已学卡片已逾期的整天数；没有到期的已学卡片时为 `null`。
- `latest_review`（Unix 秒）为该卡组最近一次复习时间；从未复习过时为 `null`，此类卡组没有可跳过的时间：`max_steps` 为 0。
- `queue_start`（Unix 秒）为未隐藏的未学卡片中最早的到期时间；没有时为 `null`。
- `break_steps` 为距 `latest_review` 的完整步数，跳过这么多步即去除整个中断期。
- `max_steps` 等于 `break_steps`：最多只能跳过整个中断期。

#### 执行

**接口：** `POST /api/decks/{id}/postpone`

```json
{ "steps": 2, "latest_review": 1765360800, "queue_start": 1765368000 }
```

- `steps`：1 到 `max_steps` 的整数。仍接受旧版应用发送的更大值，上限为仍有约一天的量（`rate` 张）到期；当已学卡片无法移动这么远时，必须提供 `queue_start`。
- `latest_review`：预览返回的值。若此后卡组已被复习或推迟，服务端返回 **409** 且不做任何更改，因此重试不会重复跳过同一段时间。对于从未复习过的卡组，旧版应用会省略该值，此时必须提供 `queue_start`。
- `queue_start`（可选）：预览返回的值，检查方式相同。带有 `postponed_at` 时不检查，因为之后添加的事实可能已重新安排未学卡片。
- `postponed_at`（可选，Unix 秒）：用户执行跳过的时间，用于离线排队的请求。服务端按该时间移动卡片并计算 `max_steps`；此后添加的新卡片不会移动。晚于服务端时间的值会被替换为服务端时间；早于或等于 `latest_review` 时返回 **400**。默认为服务端时间。

```json
{
  "data": { "steps": 2, "now": 1765540800 },
  "meta": { "msg": "Reviews postponed successfully" }
}
```

- `now`（Unix 秒）是移动卡片时使用的时间：采用了 `postponed_at` 时为该值，否则为服务端时间。客户端可据此以相同方式移动本地副本。

[获取下一张最紧急卡片](#获取下一张最紧急卡片) 通过 `meta.postpone_suggested` 告知客户端何时提示用户。

#### 积压的新卡片

到期的未学卡片最多保留一天的量，即 `rate` 张。超过时，服务端把该卡组所有未学卡片后移最少的整小时数，使到期的不超过 `rate` 张，顺序和间距不变。已学卡片不移动。此操作没有单独的接口：它在 [获取下一张最紧急卡片](#获取下一张最紧急卡片) 时执行，也在保存未学卡片的第一次复习之前，按其 `last_review` 的时间执行，且不包括此后创建的卡片。由于卡片按整小时移动，如果整个队列都在最近一小时内到期，则最多一小时内到期的卡片可能多于 `rate` 张。

---

## 卡组共享（概述）

用户间卡组共享让**作者**发布卡组版本化快照，其他用户可**导入**个人学习副本。每次导入是导入者拥有的**新卡组**，拥有独立卡片与调度；词条经钉住快照解析，并可有私有 **overlay**。显式**贡献**将提议发给作者——见 [导入 overlay 与贡献](#导入-overlay-与贡献) 与 [import-local-overlays-contributions.md](import-local-overlays-contributions.md)。

完整设计见 [deck-sharing-feature.md](deck-sharing-feature.md)。

### 概念

| 术语 | 含义 |
| ---- | ------- |
| **源卡组** | 作者工作副本（`source_deck_id` 为空）。可对词条/媒体完整增删改。 |
| **发布** | 将工作副本快照为不可变 `v1`、`v2`、…（`published_version`）。 |
| **导入卡组** | 导入者拥有的新卡组；含 `source_deck_id` + 钉住的 `source_version`。 |
| **工作副本** | 实时 `fact:{id}` / `media:{id}` — 发布前仅作者可见。 |
| **快照** | `deck:{src}:snapshot:v{N}` 清单 + 版本化 `fact:{id}:v{N}` / `media:{id}:v{N}`。 |

**规则：**

- 首次发布须 **`visibility: "public"`**（导入要求源卡组已发布且公开）。
- 首次发布后**可见性不可改**，**源卡组不可删除**（**409**）。
- 作者对工作副本的编辑在再次发布前对导入者**不可见**。
- 导入者通过 `GET …/updates` + `POST …/sync` **主动**接受更新（无自动同步）。
- 再次发布采用**写时复制**：仅内容变化的词条/媒体获得新版本；未变行复用旧版本（更新差异仅列出真实变更）。

多数共享接口需 **`Authorization: Bearer <token>`**（与其他 `/api` 路由相同）。**例外：** **`GET /api/decks/catalog`** 与 **`GET /api/decks/catalog/{id}`** 无需登录即可浏览；[导入](#导入已发布卡组) 仍需有效 JWT。

---

### 列标签列表

**接口：** `GET /api/field-tags`

**权限：** 任何人（无需 `Authorization` 头）。

**用途：** 按名称提供的列标签（`field_tags`），使客户端与日后的搜索对标签含义保持一致。`kind` 表示标签描述的内容；目前所有条目均为 `language`，按母语使用人数排序，客户端应忽略不认识的类型。`en`、`zh`、`ja` 为对应界面语言下的名称；`native` 为该语言使用者的自称。普通话按书写系统分为两个标签（`zh-cn`、`zh-tw`）。列也可以使用未列出的标签。

```json
{
  "data": {
    "field_tags": [
      { "tag": "ja", "kind": "language", "en": "Japanese", "zh": "日语", "ja": "日本語", "native": "日本語" }
    ]
  },
  "meta": { "msg": "ok" }
}
```

---

### 卡组目录

**接口：** `GET /api/decks/catalog`

**调用方：** 任何人（无需 `Authorization` 头）。从目录 [导入](#导入已发布卡组) 前须登录。

**用途：** 在调用 [导入已发布卡组](#导入已发布卡组) 之前，浏览可**导入**的源卡组（已发布、公开、非导入行）。结果中 **QA 已验证的卡组优先**（`qa_verified`），各组内再按**最新发布时间**排序（Redis `catalog:decks` ZSET，每次成功发布后更新）。

**查询参数：**

| 参数 | 默认 | 说明 |
| --------- | ------- | ----------- |
| `limit` | `50` | 每页条数（最大 **200**）。 |
| `offset` | `0` | 跳过条数。 |
| `query` | *（空）* | 可选；对**卡组名**、**描述**、**所有者用户名**、最新快照中的**卡组标签名**做不区分大小写的子串匹配。 |

示例：`GET /api/decks/catalog?limit=20&offset=0&query=JLPT`

**成功（200）：**

```json
{
  "data": {
    "decks": [
      {
        "id": "a1b2c3d4e5f6",
        "name": "JLPT N5 Core",
        "description": "JLPT N5 核心词汇",
        "owner": "alice",
        "fields": ["English", "Japanese"],
        "published_version": 3,
        "fact_count": 120,
        "card_count": 240,
        "deck_tag_names": ["JLPT N5", "verbs"],
        "published_at": "2026-05-22T12:00:00Z",
        "qa_verified": true,
        "import_count": 42,
        "importer_count": 37
      }
    ]
  },
  "meta": {
    "msg": "ok",
    "count": "1",
    "total": "1",
    "limit": "50",
    "offset": "0",
    "has_more": "false"
  }
}
```

| 字段 | 含义 |
| ----- | ------- |
| `id` | 源卡组 ID — 作为 `source_deck_id` 传给 `POST /api/decks/import`。 |
| `name`, `description`, `fields` | 来自最新已发布快照清单（`description` 为空时省略）。 |
| `owner` | 作者用户名。 |
| `owner_display_name` | 作者设置的显示名称（未设置时省略）；应代替 `owner` 显示。 |
| `published_version` | 源卡组上的最新发布版本号。 |
| `fact_count` | 该快照中的词条数。 |
| `card_count` | 该快照的卡片数：每个词条按其保存的卡片模板各计一张，没有模板的词条计一张。若某个模板已不适用于其词条，导入生成的卡片可能更少。 |
| `deck_tag_names` | 快照中的卡组标签名（无标签时可省略）。 |
| `published_at` | 该快照创建的 UTC 时间。 |
| `import_count` | 累计成功导入次数。删除导入卡组不会减少，重新导入会再次计数。 |
| `importer_count` | 当前持有该卡组导入副本的用户数（导入者删除导入卡组或注销账号时减少）。 |

**收录条件**（与导入资格相同）：

- 仅源卡组（`source_deck_id` 为空）。
- `visibility` 为 **`public`**。
- `published_version > 0`。

未发布或非公开的卡组不会出现；即使已发布，私有卡组也不会出现在目录中。

**错误：**

| 状态码 | 典型原因 |
| ------ | ------------- |
| **500** | 列出目录失败（`Error listing catalog decks`）。 |

#### 获取单条目录记录

**接口：** `GET /api/decks/catalog/{id}`

**调用方：** 任何人（无需 `Authorization` 头）。

**用途：** 按**源卡组 ID** 加载**一条**可导入的目录记录 — 字段与列表行相同（`id`、`name`、`description`、`owner`、`fields`、`published_version`、`fact_count`、`card_count`、`deck_tag_names`、`published_at`、`qa_verified`、`import_count`、`importer_count`）。用于目录详情页或直接链接，无需翻页扫描整个列表。

**路径参数：** `{id}` — 源卡组 ID（与 `POST /api/decks/import` 的 `source_deck_id` 相同）。

示例：`GET /api/decks/catalog/a1b2c3d4e5f6`

**成功（200）：**

```json
{
  "data": {
    "id": "a1b2c3d4e5f6",
    "name": "JLPT N5 Core",
    "description": "JLPT N5 核心词汇",
    "owner": "alice",
    "owner_display_name": "Alice Tanaka",
    "fields": ["English", "Japanese"],
    "published_version": 3,
    "fact_count": 120,
    "card_count": 240,
    "deck_tag_names": ["JLPT N5", "verbs"],
    "published_at": "2026-05-22T12:00:00Z",
    "qa_verified": true,
    "import_count": 42,
    "importer_count": 37,
    "contributors": ["carol", "bob"],
    "contributor_count": 2,
    "contributor_counts": {
      "carol": { "total": 3, "new_clips": 2, "text_edits": 1 },
      "bob": { "total": 1, "qa_reviews": 1, "qa_facts": 12 }
    },
    "contributor_display_names": { "carol": "Carol M." }
  },
  "meta": {
    "msg": "ok"
  }
}
```

**`contributors`**（仅详情）列出最多 10 位导入者：作者**接受**过其贡献（任意类型：编辑、新词条、标签、QA 审核）或**已解决**过其举报的人；按被接受贡献数从多到少排序，再按名称排序。**`contributor_count`** 为总人数。**`contributor_counts`** 将每个列出的名称映射为其被接受贡献的分类计数：**`total`** 每条被接受的贡献只计一次（即使再次接受）；**`new_clips`**（为原本没有音频的 entry 添加音频的编辑，或带音频的新词条）、**`replaced_clips`**（替换已有音频的编辑）、**`text_edits`**（修改文本的编辑）、**`new_facts`**（新词条）、**`qa_reviews`**（QA 审核）、**`qa_facts`**（作者接受这些 QA 审核时签署的词条数，因此一次覆盖 400 个词条的审核在 `qa_reviews` 记 1、在此记 400；词条变更后在之后的审核中再次签署会再计一次；该类别上线前接受的审核不计）、**`reports`**（作者标为 `resolved`，即已修复的举报；被忽略的举报不计）以及 **`other`**（标签、字段名、描述、模板，以及仅修改图片/视频或删除音频的编辑）表示改了什么，因此一条编辑可能计入多个类别。没有被接受记录的类别省略。计数上线前的接受不计，因此仅由这类接受获得署名的名称没有条目；列出的名称都没有计数时省略该字段。所有者与已删除账号从不列出，删除账号会移除其署名。详情中 **`contributor_count`** 总是存在（尚无人获得署名时为 `0`），**`contributors`** 为空时省略；仅在无法读取署名时两者都省略。署名在接受时记录；该字段上线前的接受会在首次读取详情时回填（仅名称，不含计数）。**`contributor_display_names`** 将列出的名称映射为其设置的显示名称（都未设置时省略）。其余字段含义见[列表](#卡组目录)表格。当**作者**已人工核验源卡组**当前**词条的所有 text/audio 方面时，**`qa_verified`** 为 `true`；导入者的签署从不计入。作者的卡组是事实来源，因此删除词条不会关闭该标记，而未核验的新增会在下次发布前就关闭它（最多缓存 10 分钟；作者的写入会立即刷新）。**`description`** 来自最新已发布快照；若快照中为空，服务器回退到源卡组上存储的描述。

**收录条件：** 与列表相同 — 仅公开、已发布的源卡组。私有、未发布或导入行 → **404**。

**错误：**

| 状态码 | 典型原因 |
| ------ | ------------- |
| **404** | `Deck not found in catalog` — ID 不存在、非公开、未发布或为导入行。 |
| **500** | 加载目录记录失败（`Error loading catalog deck`）。 |

---

### 发布卡组

**接口：** `POST /api/decks/{id}/publish`

**调用方：** **源**卡组所有者（非导入行）。

**请求体：**

```json
{
  "visibility": "public"
}
```

| 情况 | 请求体中的 `visibility` |
| ---- | -------------------- |
| **首次发布**（`published_version == 0`） | **必填** — 须为 `"public"`。 |
| **再次发布**（`published_version > 0`） | 可省略，或传与存储值完全相同；不同值 → **400** `cannot change visibility after publishing`。 |

**成功（200）：**

```json
{
  "data": {
    "published_version": 2,
    "visibility": "public"
  },
  "meta": {
    "msg": "published"
  }
}
```

**服务端行为：** `published_version` 递增，写入 `deck:{id}:snapshot:v{N}`，写时复制版本化词条/媒体，首次发布时更新卡组 `visibility`。

**错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **400** | `first publish requires visibility public`、`invalid visibility`、`cannot change visibility after publishing`、`cannot publish an imported deck` |
| **403** | `Not authorized` |
| **404** | `Deck not found` |
| **409** | `no changes to publish`（工作副本与上一快照相同） |

---

### 发布预览（未发布的更改）

**接口：** `GET /api/decks/{id}/publish-preview`

**调用方：** **源**卡组所有者（非导入行）。

**用途：** 将作者的**工作副本**与上次发布的快照比较。客户端用它提示“有未发布的更改”，并在 `POST /publish` 前显示汇总。
见 [publish-preview-and-update-indicators.md](publish-preview-and-update-indicators.md)。

**查询参数：** 可选 `detail=1`（或 `true`）— 包含词条 id/预览行与 `media_changes`。

**成功（200）— 计数（默认）：**

```json
{
  "data": {
    "published_version": 3,
    "has_unpublished_changes": true,
    "facts": { "added": 1, "edited": 3, "removed": 0 },
    "media": { "added": 2, "updated": 1, "deleted": 1 },
    "tags": {
      "deck": { "added": 1, "removed": 0 },
      "facts": { "added": 4, "removed": 2, "facts_changed": 3 }
    },
    "card_templates_changed": 1,
    "meta_changed": false
  },
  "meta": { "msg": "ok" }
}
```

对已发布过的卡组，`has_unpublished_changes` 与 `POST /publish` 是否会成功一致：`false` 表示再次发布会返回 **409**
（无更改）。从未发布的卡组（`published_version == 0`）没有可比较的快照，因此得到空预览（`has_unpublished_changes: false`，
计数为零），但其首次 `POST /publish` 仍会成功。

卡组 **name**、**description**、**fields**、**field_tags** 和/或 **rate** 与上次清单不同时，`meta_changed` 为 true。所有卡组元数据都计入
发布指纹，因此仅修改元数据也会使 `has_unpublished_changes: true`，且 `POST /publish` 会成功。

**错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **400** | `publish preview is only available for source decks` |
| **403** | `Not authorized` |
| **404** | `Deck not found` |

---

### 导入已发布卡组

**接口：** `POST /api/decks/import`

**调用方：** 任意已认证用户（无需拥有源卡组）。可通过 [卡组目录](#卡组目录) 获取 `source_deck_id`，或直接使用已知的源卡组 ID。

**请求体：**

```json
{
  "source_deck_id": "a1b2c3d4e5f6"
}
```

`source_deck_id` 必填（为空 → **400** `source_deck_id is required`）。

**成功（201）：**

```json
{
  "data": {
    "id": "z9y8x7w6v5u4",
    "source_deck_id": "a1b2c3d4e5f6",
    "source_version": 3,
    "imported_at": "2026-05-22T12:00:00.000000000Z"
  },
  "meta": {
    "msg": "imported"
  }
}
```

学习与 `GET/POST …/updates`、`…/sync` 请使用 **`data.id`** 作为导入卡组 ID。

**源卡组要求：**

- 卡组存在。
- `published_version > 0`。
- `visibility` 为 **`public`**（有效可见性）。
- 源卡组本身不是导入行（`cannot import an imported deck`）。
- 导入者不是源卡组所有者（`cannot import your own deck`）。
- 导入者尚未拥有该源卡组的导入副本（`deck already imported`）。

**错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **404** | `source deck not found` |
| **403** | `source deck is not importable`、`source deck has not been published`、`cannot import an imported deck`、`cannot import your own deck` |
| **409** | `deck already imported` |
| **400** | 其他校验失败 |

---

### 导入更新流程（预览 + 应用）

导入后，在同一 **`{importId}`** 上使用两个接口与作者的发布保持同步：

1. **`GET /api/decks/{importId}/updates`** — 预览变更（只读差异：钉住的 `source_version` → 源卡组最新 `published_version`）。
2. **`POST /api/decks/{importId}/sync`** — 应用变更（将导入卡组变更到目标快照）。

**典型流程：**

| 步骤 | 操作 |
| ---- | ------ |
| 1 | `GET …/updates` — 展示 `added_facts`、`removed_facts`、`edited_facts`、`media_changes`、`card_template_changes`（以及 overlay 的 `aligned` / `default_action`）。 |
| 2 | 若 `source_version == latest_version`，则停止（已是最新；差异数组为空）。 |
| 3 | 若导入者确认接受，则 `POST …/sync`，**请求体为空**、`{ "target_version": 0 }`，和/或按词条 `decisions[]`（`accept` \| `keep`）。 |

**无需将 GET 响应中的 `latest_version` 传入 sync。** 当 `target_version` 省略或为 `0` 时，服务端会将导入卡组推进到源卡组当前 `published_version`（与 updates 响应中的 `latest_version` 相同）。

**仅在同步到某一中间发布版本**（而非最新版）时才需显式传入 **`target_version`** — 例如钉住版本为 3、作者已发布 5，但只想同步到 4，则发送 `{ "target_version": 4 }`。须满足 `source_version < target_version <= source.published_version`。注意：`GET …/updates` 始终比较钉住版本 → **最新**发布；无法预览仅同步到中间版本的差异。

---

### 获取导入更新（差异）

**接口：** `GET /api/decks/{importId}/updates`

**调用方：** **导入**卡组所有者。

**请求：** 无请求体。

**摘要（`?summary=true`）：** 不含词条正文的轻量响应：`source_version`、`latest_version`、`added_fact_ids`、`removed_fact_ids`、`edited_fact_ids`、`media_change_count`、`card_template_change_count`、`change_summary`、简介变更，以及 `added_card_count` / `removed_card_count` / `edited_card_count`（这些词条在最新快照中的卡片数，删除的按钉住的快照计：每个保存的卡片模板一张，没有模板的词条计一张）。

**成功（200）：** 从导入卡组钉住的 `source_version` 到源卡组最新 `published_version` 的差异。包含新增/删除行的完整词条正文、overlay 元数据（`has_local_overlay`、`local`、`aligned` / `default_action`）以及 `card_template_changes`。

```json
{
  "data": {
    "source_version": 3,
    "latest_version": 4,
    "added_facts": [
      {
        "fact_id": "local001",
        "fact": {
          "id": "local001",
          "entries": [
            { "text": "Orange" },
            { "text": "オレンジ" }
          ]
        },
        "has_local_overlay": true,
        "local": true,
        "aligned": true
      }
    ],
    "removed_facts": [
      {
        "fact_id": "fact0002",
        "fact": {
          "id": "fact0002",
          "entries": [
            { "text": "Banana" },
            { "text": "バナナ" }
          ]
        },
        "has_local_overlay": true,
        "local": true,
        "default_action": "keep"
      }
    ],
    "edited_facts": [
      {
        "fact_id": "fact0001",
        "before": {
          "id": "fact0001",
          "entries": [
            { "text": "Apple", "audio": "sourceaud1" },
            { "text": "リンゴ" }
          ]
        },
        "after": {
          "id": "fact0001",
          "entries": [
            { "text": "Apple", "audio": "authaud001" },
            { "text": "りんご" }
          ]
        },
        "has_local_overlay": true,
        "local": true,
        "aligned": true
      }
    ],
    "media_changes": [
      {
        "media_id": "pron123456",
        "before_hash": "sha256:abc…",
        "after_hash": "sha256:def…",
        "before_bytes": 12345,
        "after_bytes": 23456
      }
    ],
    "card_template_changes": [
      {
        "fact_id": "fact0001",
        "added_templates": [[[1], [0]]],
        "removed_templates": []
      }
    ],
    "change_summary": ""
  },
  "meta": {
    "msg": "ok"
  }
}
```

已是最新时：`source_version == latest_version`，差异数组为空。

| 字段 | 含义 |
| ----- | ------- |
| `aligned` | overlay（或本地词条）已与发布目标一致 — 默认同步动作为 **accept**（清除 overlay / 从 `local_facts` 毕业）。 |
| `default_action` | 带本地 overlay 的删除：通常为 `"keep"`，除非导入者选择 `accept`，否则保留私有副本。 |
| `card_template_changes` | 钉住版本与最新版之间源卡组新增/移除的模板；同步**不会**因模板移除而删除导入者卡片。 |

`edited_facts` 仅列出**版本化内容**在快照间不同的词条（非卡组内全部词条）。

**错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **400** | `updates are only available for imported decks`，或源卡组缺失 |
| **403** | `Not authorized` |
| **404** | `Deck not found` |

---

### 同步导入卡组

**接口：** `POST /api/decks/{importId}/sync`

**调用方：** 导入卡组所有者。

**请求体（可选）：**

```json
{
  "target_version": 4,
  "decisions": [
    { "fact_id": "fact0001", "action": "accept" },
    { "fact_id": "fact0002", "action": "keep" }
  ]
}
```

| 字段 | 行为 |
| ----- | -------- |
| 省略或 `target_version: 0` | 推进到源卡组当前 `published_version`。**预览 → sync 流程的默认方式** — 无需从 `GET …/updates` 传入 `latest_version`。 |
| `target_version` | 须满足 `source_version < target_version <= source.published_version`。仅用于落到某一中间发布版本，而非最新版。 |
| `decisions[]` | 可选按词条 `action`：`"accept"` 或 `"keep"`。未列出的词条使用 updates 差异中的默认值（`aligned` → accept；带 overlay 的删除 → keep）。 |

**成功（200）：**

```json
{
  "data": {
    "source_version": 4
  },
  "meta": {
    "msg": "synced"
  }
}
```

**服务端行为：** 提升钉住版本；按目标清单重建导入词条集；按 decisions 保留私有 overlay / `local_facts` / `hidden_facts`；仅当导入者对删除执行 **accept** 时才移除对应导入者卡片；为新接受的词条添加卡片。同时将目标快照清单中的 **`name`**、**`fields`** 写入导入卡组行。**`rate`** 属于导入者自有的学习节奏，同步**不会**覆盖它（导入者此前通过 PATCH 设置的 `rate` 会保留）。模板移除不会删除导入者拥有的卡片。

**错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **400** | `not an imported deck`、`invalid target version` 等 |
| **403** | `Not authorized` |
| **404** | `Deck not found` |

---

### 共享：卡组与词条扩展行为

#### 导入卡组的 PATCH 卡组

| 字段 | 导入卡组 |
| ----- | ----------- |
| **`rate`** | **必填。** 唯一可改的卡组字段。须在 1–1000 之间。修改 `rate` 时对**未学习**卡片的重排规则与源卡组相同（见 [更新卡组](#更新卡组)）。 |
| **`name`** | 锁定（来自快照 / 同步）。必须**省略**（非空值 → **400** `cannot change name on an imported deck`）。 |
| **`fields`** | 锁定。必须**省略**（非空数组 → **400** `cannot change fields on an imported deck`）。 |
| **`visibility`** | 不适用。非空值 → **400** `cannot change visibility on an imported deck`。 |

导入卡组 PATCH 时省略 **`rate`** → **400** `Rate is required for imported deck updates`。

#### 导入卡组上的词条

| 方法 | 路径 | 导入卡组 |
| ------ | ---- | ------------- |
| GET | `/api/decks/{id}/facts`、`…/facts/{factId}`、下一张卡 | 钉住快照 `entries`，若有私有 overlay 则优先 overlay。 |
| POST / PATCH / DELETE | 词条相关路由 | 私有 overlay / `local_facts` / 隐藏（不通知作者）。 |

完整请求/响应示例见 [私有 overlay 词条变更](#私有-overlay-词条变更)。

#### 贡献（导入者 → 作者）

资源级贡献路由已取代已删除的 `/feedback` API。保存 overlay **不会**创建贡献 — 导入者必须调用显式提交路由。完整 API 与示例：[导入 overlay 与贡献](#导入-overlay-与贡献)。设计文档：[import-local-overlays-contributions.md](import-local-overlays-contributions.md)。

#### 导入卡组上的卡片

与普通自有卡组相同：`GET/POST/PATCH/DELETE` 卡片路由可用；调度与模板由导入者自行管理。

#### 导入者的媒体

- 导入者可通过 `GET /api/media/{id}?v=<version>` 下载作者已发布的媒体。
- 返回**版本化**二进制，非作者工作副本。
- 非所有者必须提供 `v`，且 `v` 必须为正整数。
- 导入者可用 `POST /api/media` 且 `deck_id={importId}` 上传**自己的**媒体，用于私有 overlay / 贡献。
- 导入者不能上传或删除他人工作副本媒体。

#### 导入卡组上的标签

标签关联以**导入者**为键（与作者独立）。详见 [4. 标签](#4-标签)。

---

### 导入 overlay 与贡献

私有 **overlay** 允许导入者在导入卡组上编辑词条而不改动作者快照。**贡献**是另一步、显式的「发给作者」操作，走资源级路由。在**导入**卡组 id 上提交；在**源**卡组 id 上列出 / accept / 改状态 / 预览媒体。

以下示例使用源卡组 `srcdeck12345`、导入卡组 `impdeck12345`、快照词条 `fact0001`。各路由需导入者或作者的 `Authorization: Bearer <token>`（视角色而定）。

**规则：**

- overlay 写入（POST/PATCH/DELETE 词条）从不创建或更新贡献。
- 提交请求体不含 `type` — 服务端由路由推导内部 `type`。
- 接受贡献仅更新作者**工作副本**；作者仍须 [发布](#发布卡组) 后，导入者才能通过 updates/sync 看到变更。

| 内部 `type` | 提交路由（导入卡组 id） |
| --------------- | ------------------------ |
| `fact_edit` | `POST …/contributions/facts/{factId}/edit` |
| `fact_add` | `POST …/contributions/facts/{factId}/add` |
| `fact_tag_update` | `POST …/contributions/facts/{factId}/tags` |
| `deck_tag_update` | `POST …/contributions/deck-tags` |
| `template_add` | `POST …/contributions/facts/{factId}/templates` |
| `field_rename` | `POST …/contributions/fields/rename` |
| `description_edit` | `POST …/contributions/description` |
| `report` | `POST …/contributions/facts/{factId}/report`（仅收件箱；不可 accept） |
| `qa_review` | `POST …/contributions/qa-review`（作者采纳导入者的 QA 校验） |

#### 私有 overlay 词条变更

与 [3. 词条](#3-词条) 相同的词条接口；在导入卡组上仅写入私有状态。

##### 添加私有词条

**接口：** `POST /api/decks/{importId}/facts/{operation}`

**调用方：** 导入卡组所有者。

**请求：**

```json
{
  "facts": [
    {
      "entries": [
        { "text": "Orange" },
        { "text": "オレンジ" }
      ],
      "tags": ["food"]
    }
  ],
  "template": [
    [[0], [1]],
    [[1], [0]]
  ]
}
```

**成功（200）：**

```json
{
  "data": {
    "fact_length": 1,
    "fact_ids": ["k3x9q2ab"]
  },
  "meta": {
    "msg": "operation appended facts successfully, added 1 facts"
  }
}
```

词条写入导入卡组的私有 overlay + `local_facts`；`fact_ids` 即新增本地词条的 ID。

##### 更新私有 overlay

**接口：** `PATCH /api/decks/{importId}/facts/{factId}`

**请求：**

```json
{
  "entries": [
    { "text": "Apple", "audio": "impaud0001" },
    { "text": "りんご" }
  ]
}
```

**成功（200）：**

```json
{
  "data": {
    "fact_id": "fact0001"
  },
  "meta": {
    "msg": "Fact updated successfully"
  }
}
```

##### 删除或隐藏私有词条

**接口：** `DELETE /api/decks/{importId}/facts/{factId}`

**成功（200）：**

```json
{
  "data": {
    "fact_id": "fact0001"
  },
  "meta": {
    "msg": "Fact deleted successfully"
  }
}
```

快照词条为私有软隐藏；仅本地词条从导入卡组移除。不通知作者，也不改动已提交的贡献。

##### 列出 / 获取解析后的词条

**接口：** `GET /api/decks/{importId}/facts?limit=50&offset=0`

**成功（200）：** overlay → 快照解析；包含 `local_facts`；省略 `hidden_facts`。导入者新增的词条（`local_facts`）带
`"local": true`（否则省略），`GET /api/decks/{importId}/facts/{factId}` 同样如此：这类词条的编辑应以 `fact_add`
（而非 `fact_edit`）提交给作者。

```json
{
  "data": {
    "facts": [
      {
        "id": "fact0001",
        "entries": [
          { "text": "Apple", "audio": "impaud0001" },
          { "text": "りんご" }
        ],
        "tags": []
      },
      {
        "id": "local001",
        "entries": [
          { "text": "Orange" },
          { "text": "オレンジ" }
        ],
        "tags": [
          { "id": "tag00001", "name": "food", "description": "" }
        ],
        "local": true
      }
    ]
  },
  "meta": {
    "msg": "Facts retrieved successfully",
    "count": 2,
    "has_more": false,
    "limit": 50,
    "offset": 0,
    "total": 2
  }
}
```

**接口：** `GET /api/decks/{importId}/facts/{factId}`

```json
{
  "data": {
    "fact": {
      "id": "fact0001",
      "entries": [
        { "text": "Apple", "audio": "impaud0001" },
        { "text": "りんご" }
      ],
      "tags": []
    }
  },
  "meta": {
    "msg": "Fact retrieved successfully"
  }
}
```

含 overlay 元数据的 updates/sync：[获取导入更新（差异）](#获取导入更新差异) 与 [同步导入卡组](#同步导入卡组)。

#### 提交贡献（导入者）

所有提交路由使用**导入**卡组 id，返回 **201**，信封形状相同（`contribution_id`、`source_deck_id`、`type`、`status`，可选 `fact_id`）。

##### 词条编辑（当前 overlay）

**接口：** `POST /api/decks/{importId}/contributions/facts/{factId}/edit`

须已有且与钉住快照不同的私有 overlay。可选请求体：`entry_index`、`message`。服务端将当前 overlay 条目冻结为 `proposed_entries`（客户端无需重传条目）。

**请求：**

```json
{
  "entry_index": 0,
  "message": "Replaced the incorrect pronunciation"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0001",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "fact_edit",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

先通过 `POST /api/media` 且 `deck_id={importId}` 上传私有音视频/图片，再把媒体 id 写入 overlay，然后提交。

##### 词条新增（本地词条）

**接口：** `POST /api/decks/{importId}/contributions/facts/{factId}/add`

`{factId}` 必须在 `local_facts` 中。可选 `message`。

贡献的 `add_tags` 为提交时导入者在该词条上的标签名；接受后在源卡组创建该词条并带上这些标签（作者没有同名标签时按名称创建）。
作者那边还没有这个词条，无法接收 `fact_tag_update`，所以本地词条的标签改动后请重新提交 `fact_add`：它会刷新未处理贡献的词条内容和标签。

**请求：**

```json
{
  "message": "This common word is missing"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0006",
    "source_deck_id": "srcdeck12345",
    "fact_id": "newfact001",
    "type": "fact_add",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

接受时作者收到**相同**的 `fact_id`（无重映射）。

##### 卡组标签

**接口：** `POST /api/decks/{importId}/contributions/deck-tags`

**请求：**

```json
{
  "add_tags": ["beginner", "travel"],
  "remove_tags": ["advanced"],
  "message": "These names better describe the deck"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0002",
    "source_deck_id": "srcdeck12345",
    "type": "deck_tag_update",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### 词条标签

**接口：** `POST /api/decks/{importId}/contributions/facts/{factId}/tags`

`{factId}` 必须在固定快照中。`local_facts` 中的词条返回 **400**
`fact is in local_facts: its tags go with fact_add`：请改为重新提交其 `fact_add`。

**请求：**

```json
{
  "add_tags": ["noun", "food"],
  "remove_tags": ["verb"],
  "message": "Apple is a noun, not a verb"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0003",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "fact_tag_update",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### 卡片模板新增

**接口：** `POST /api/decks/{importId}/contributions/facts/{factId}/templates`

**请求：**

```json
{
  "template": [[1], [0]],
  "message": "A reverse card would be useful"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0004",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "template_add",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### 字段重命名

**接口：** `POST /api/decks/{importId}/contributions/fields/rename`

`proposed_fields` 须与钉住卡组 `fields` 等长。`proposed_field_tags`（可选）建议列标签，每列一个（`""` 表示不标注，格式同 `field_tags`）；省略表示不建议改标签。名称或标签须与钉住版本不同；只建议标签时请发送当前列名。同一导入者的后续建议会按列并入尚未处理的建议。采纳时仅在名称有改动时应用名称，标签仅应用于有改动的列。建议过标签的贡献在列表中另含 `proposed_field_tags` / `reported_field_tags`。

**请求：**

```json
{
  "proposed_fields": ["Word", "Translation"],
  "message": "Use clearer field labels"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0005",
    "source_deck_id": "srcdeck12345",
    "type": "field_rename",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

##### 卡组描述

**接口：** `POST /api/decks/{importId}/contributions/description`

`proposed_description` 会去除首尾空白，必填，最多 500 字符，且须与钉住快照的描述不同。作者接受后替换源工作副本描述；发布与同步后传播。

**请求：**

```json
{
  "proposed_description": "Everyday Japanese verbs with audio",
  "message": "Mention the audio"
}
```

**成功（201）：** 结构同字段重命名，`"type": "description_edit"`。

##### 仅留言举报

**接口：** `POST /api/decks/{importId}/contributions/facts/{factId}/report`

**请求：**

```json
{
  "message": "The explanation is misleading, but I do not have a replacement yet"
}
```

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0007",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "type": "report",
    "status": "open"
  },
  "meta": {
    "msg": "contribution submitted"
  }
}
```

举报会出现在作者收件箱，但**不可 accept**（`report cannot be accepted` → 用 PATCH resolve/dismiss）。

**典型提交错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **400** | `overlay required: fact has no private overlay`、`overlay must differ from snapshot`、`fact_id must be in local_facts`、`add_tags or remove_tags is required`、`proposed_fields length must match pinned fields`、`message is required` 等 |
| **403** | `Not authorized`、`contributions are only available on imported decks` |
| **404** | `deck not found`、`fact not found`、`source deck not found` |

#### 我的贡献（贡献者）

让贡献者看到自己贡献的处理结果，方便客户端向其致谢。

##### 获取我的贡献

**端点：** `GET /api/contributions/mine`

**调用者：** 任意已登录用户（仅本人贡献）。

**成功（200）：**

```json
{
  "data": {
    "counts": { "total": 3, "new_clips": 2, "reports": 1 },
    "outcomes": [
      {
        "contribution_id": "cont0001",
        "source_deck_id": "srcdeck12345",
        "deck_name": "JLPT N5 Core",
        "type": "report",
        "status": "resolved",
        "fact_preview": "りんご",
        "by": "alice",
        "at": "2026-11-29T20:00:00.123Z",
        "seen": false
      }
    ],
    "unseen": 1,
    "unseen_by_deck": { "srcdeck12345": 1 }
  },
  "meta": { "msg": "ok" }
}
```

**`counts`** 为用户在所有被署名卡组中按类别（同 `contributor_counts`）的计数之和。**`outcomes`** 按时间倒序列出作者最近 50 次处理其贡献的结果：`status` 为 `accepted`、`resolved` 或 `dismissed`，同一贡献的同一状态最多记录一次（以相同方式再次处理不再记录；误忽略后又修复则两条都会记录）。`at` 精确到毫秒。**`fact_preview`** 为提议或被报告词条的第一段文本（最多 80 字符，无则省略）。**`seen`** / **`unseen`** 依据下方的已读标记。删除账号时一并删除结果与标记，已删除的账号不再获得署名、计数或结果。

##### 标记为已读

**端点：** `POST /api/contributions/mine/seen`

**请求体：** `{ "seen_until": "2026-11-29T20:00:00.123Z", "source_deck_id": "srcdeck12345" }` —— `seen_until` 为客户端已展示的最新结果的 `at`，期间新到的结果仍为未读。带 `source_deck_id`（某个卡组自己的贡献箱）时只标记该卡组的结果；不带时标记所有卡组。早于当前标记的时间会被忽略，晚于当前时间的按当前时间处理；用户没有任何结果属于该 `source_deck_id` 时请求会被忽略。任一标记覆盖的结果即为已读；**`unseen_by_deck`** 按源卡组统计未读数（为 0 的卡组省略）。

**成功（200）：** `{ "meta": { "msg": "ok" } }`。缺少时间或请求体无效时返回 **400** `seen_until required`。

#### 作者贡献收件箱

所有作者路由使用**源**卡组 id（`srcdeck12345`）。

##### QA 校验审核请求

**接口：** `POST /api/decks/{importId}/contributions/qa-review`

**调用方：** 导入卡组所有者。**请求体：** 可选 `{ "message": "…" }`。

请作者采纳调用者的 QA 校验，使其计入目录徽章。服务端收集调用者在导入卡组 QA 词条（不含本地词条）上的人工校验：须带内容
`fingerprint`，且与作者**当前**内容一致；该列表在提交时冻结。每个导入者每个卡组最多一个未处理请求，再次调用会刷新它（重新收集，
更新 `updated_at`）。导入者每次保存人工校验（在导入卡组上 `PUT …/facts/{factId}/quality`）后，服务端也会自动执行此操作，
因此无需调用本接口作者收件箱也会保持最新；客户端仍可调用，例如用于显示汇总。同一导入者此前被作者忽略的字段不会再次提交（内容变更后重新校验则会再次提交），因此忽略后调用可能返回 `nothing to review`。无可转交的校验 → **400** `nothing to review`；调用者是源卡组作者 → **400**
`cannot request review of your own deck`。成功响应 **201**，`data.qa_review` 为 `{ "facts", "aspects" }`。设计说明：
[`qa-review-requests.md`](qa-review-requests.md)。

**成功（201）：**

```json
{
  "data": {
    "contribution_id": "cont0009",
    "source_deck_id": "srcdeck12345",
    "type": "qa_review",
    "status": "open",
    "qa_review": { "facts": 120, "aspects": 240 }
  },
  "meta": { "msg": "contribution submitted" }
}
```

| 状态码 | `msg` |
| ------ | ----- |
| **400** | `nothing to review`（无可转交的校验）、`cannot request review of your own deck`、`contributions are only available on imported decks`、`message must be between 1 and 2000 characters` |

**预览（作者）：** `GET /api/decks/{sourceId}/contributions/{contributionId}/qa-review` 实时评估每项冻结的校验：`ready`
（内容一致且作者尚未校验）、`changed`（作者内容已变或条目已删）、`verified`（作者已校验）、`removed`（词条已不在卡组）。
返回 `summary` 计数和按词条分组的 `facts`（`fact_id`、`preview`、`aspects`）。适用于任何状态。其他贡献类型 → **400**。

```json
{
  "data": {
    "summary": { "ready": 230, "changed": 6, "verified": 4, "removed": 0 },
    "facts": [
      {
        "fact_id": "fact0001",
        "preview": "Apple",
        "aspects": [
          { "entry": 0, "aspect": "text", "status": "ready" },
          { "entry": 0, "aspect": "audio", "status": "changed" }
        ]
      }
    ]
  },
  "meta": { "msg": "ok" }
}
```

**接受：** [接受贡献](#接受贡献) 以作者名义签署所有 `ready` 项，其余跳过；响应的 `qa_review` 增加 `signed_aspects`、
`signed_facts`（至少签署了一个字段的不同词条数，计入提交者的 `qa_facts`）与 `skipped_aspects`。已接受的 `qa_review` 再次接受 → **400** `cannot modify accepted contribution`。收件箱行带 `qa_review` 汇总，不含 `fact_id`。

##### 列出贡献

**接口：** `GET /api/decks/{sourceId}/contributions`

**调用方：** 源卡组所有者。

**查询参数**（均可选；AND 组合）：

| 参数 | 说明 |
| --------- | ----------- |
| `status` | `open`、`resolved`、`dismissed`、`accepted` |
| `type` | `fact_edit`、`fact_add`、`fact_tag_update`、`deck_tag_update`、`template_add`、`field_rename`、`description_edit`、`report` |
| `reporter` | 精确用户名 |
| `fact_id` | 精确词条 id |
| `media_type` | 派生过滤（如 `audio`） |
| `limit` / `offset` | 分页（默认/上限与其他列表路由相同） |

**示例：** `GET /api/decks/srcdeck12345/contributions?status=open&type=fact_edit&media_type=audio&reporter=bob&fact_id=fact0001&limit=50&offset=0`

**成功（200）：**

```json
{
  "data": {
    "contributions": [
      {
        "id": "cont0001",
        "source_deck_id": "srcdeck12345",
        "import_deck_id": "impdeck12345",
        "fact_id": "fact0001",
        "reporter": "bob",
        "reporter_display_name": "Bobby",
        "source_version": 3,
        "type": "fact_edit",
        "message": "Replaced the incorrect pronunciation",
        "entry_index": 0,
        "reported_fact": {
          "id": "fact0001",
          "entries": [
            { "text": "Apple", "audio": "sourceaud1" },
            { "text": "リンゴ" }
          ]
        },
        "proposed_entries": [
          { "text": "Apple", "audio": "impaud0001" },
          { "text": "りんご" }
        ],
        "media_changes": [
          { "type": "audio", "action": "edit", "entry_index": 0 }
        ],
        "media_attachments": [
          {
            "attachment_id": "attach01",
            "source_media_id": "impaud0001",
            "references": [{ "entry_index": 0, "field": "audio" }],
            "filename": "apple.mp3",
            "mime": "audio/mpeg",
            "size": 51200,
            "checksum": "sha256:abc123",
            "preview_path": "/api/decks/srcdeck12345/contributions/cont0001/media/attach01"
          }
        ],
        "status": "open",
        "created_at": "2026-07-17T20:00:00Z",
        "updated_at": "2026-07-17T20:00:00Z",
        "edit": {
          "deck_id": "srcdeck12345",
          "fact_id": "fact0001",
          "get_fact_path": "/api/decks/srcdeck12345/facts/fact0001",
          "patch_fact_path": "/api/decks/srcdeck12345/facts/fact0001"
        }
      }
    ]
  },
  "meta": {
    "msg": "ok",
    "count": 1,
    "total": 1,
    "limit": 50,
    "offset": 0,
    "has_more": false
  }
}
```

`reporter_display_name` 为提交者设置的显示名称（未设置时省略）；PATCH 与 accept 响应同样包含。列表项字段随 `type` 变化（例如标签贡献含 `add_tags` / `remove_tags` / `reported_tags`；字段重命名含 `proposed_fields` / `reported_fields`）。

##### 预览贡献媒体

**接口：** `GET /api/decks/{sourceId}/contributions/{contributionId}/media/{attachmentId}`

**调用方：** 源卡组所有者。

`attachmentId` 为冻结附件 ID，或提议条目中的媒体 ID；其他 ID 返回 `404`。

返回**二进制**媒体（非 JSON）：

```http
HTTP/1.1 200 OK
Content-Type: audio/mpeg
Content-Length: 51200
ETag: "sha256:abc123"

<audio bytes>
```

##### 接受贡献

**接口：** `POST /api/decks/{sourceId}/contributions/{contributionId}/accept`

**调用方：** 源卡组所有者。**请求体：** 无。

将已存提议应用到作者工作副本，并将 `status` 设为 `accepted`。作者仍须发布后导入者才能看到变更。

**成功（200）— fact_edit 示例：**

```json
{
  "data": {
    "id": "cont0001",
    "source_deck_id": "srcdeck12345",
    "fact_id": "fact0001",
    "reporter": "bob",
    "import_deck_id": "impdeck12345",
    "source_version": 3,
    "type": "fact_edit",
    "message": "Replaced the incorrect pronunciation",
    "entry_index": 0,
    "status": "accepted",
    "reported_fact": {
      "id": "fact0001",
      "entries": [
        { "text": "Apple", "audio": "sourceaud1" },
        { "text": "リンゴ" }
      ]
    },
    "proposed_entries": [
      { "text": "Apple", "audio": "impaud0001" },
      { "text": "りんご" }
    ],
    "media_attachments": [
      {
        "attachment_id": "attach01",
        "source_media_id": "impaud0001",
        "references": [{ "entry_index": 0, "field": "audio" }],
        "filename": "apple.mp3",
        "mime": "audio/mpeg",
        "size": 51200,
        "checksum": "sha256:abc123",
        "available": false
      }
    ],
    "accepted_media_mapping": {
      "impaud0001": {
        "author_media_id": "authaud001",
        "checksum": "sha256:abc123"
      }
    },
    "working_copy_updated": true,
    "created_at": "2026-07-17T20:00:00Z",
    "updated_at": "2026-07-17T20:05:00Z",
    "accepted_at": "2026-07-17T20:05:00Z"
  },
  "meta": {
    "msg": "contribution accepted"
  }
}
```

**成功（200）— deck_tag_update 示例：**

```json
{
  "data": {
    "id": "cont0002",
    "source_deck_id": "srcdeck12345",
    "import_deck_id": "impdeck12345",
    "reporter": "bob",
    "source_version": 3,
    "type": "deck_tag_update",
    "message": "These names better describe the deck",
    "reported_tags": ["advanced", "vocabulary"],
    "add_tags": ["beginner", "travel"],
    "remove_tags": ["advanced"],
    "status": "accepted",
    "working_copy_updated": true,
    "created_at": "2026-07-17T20:00:00Z",
    "updated_at": "2026-07-17T20:05:00Z",
    "accepted_at": "2026-07-17T20:05:00Z"
  },
  "meta": {
    "msg": "contribution accepted"
  }
}
```

##### 解决或驳回（不接受）

**接口：** `PATCH /api/decks/{sourceId}/contributions/{contributionId}`

**请求：**

```json
{
  "status": "dismissed"
}
```

允许的状态：`open`、`resolved`、`dismissed`。含媒体的行在终态清理后不能回到 `open`（`cannot reopen media-bearing contribution after cleanup`）。

**成功（200）：**

```json
{
  "data": {
    "id": "cont0001",
    "source_deck_id": "srcdeck12345",
    "import_deck_id": "impdeck12345",
    "fact_id": "fact0001",
    "reporter": "bob",
    "source_version": 3,
    "type": "fact_edit",
    "message": "Replaced the incorrect pronunciation",
    "entry_index": 0,
    "reported_fact": {
      "id": "fact0001",
      "entries": [
        { "text": "Apple", "audio": "sourceaud1" },
        { "text": "リンゴ" }
      ]
    },
    "proposed_entries": [
      { "text": "Apple", "audio": "impaud0001" },
      { "text": "りんご" }
    ],
    "media_attachments": [
      {
        "attachment_id": "attach01",
        "source_media_id": "impaud0001",
        "references": [{ "entry_index": 0, "field": "audio" }],
        "filename": "apple.mp3",
        "mime": "audio/mpeg",
        "size": 51200,
        "checksum": "sha256:abc123",
        "available": false
      }
    ],
    "status": "dismissed",
    "created_at": "2026-07-17T20:00:00Z",
    "updated_at": "2026-07-17T20:05:00Z",
    "resolved_at": "2026-07-17T20:05:00Z",
    "edit": {
      "deck_id": "srcdeck12345",
      "fact_id": "fact0001",
      "get_fact_path": "/api/decks/srcdeck12345/facts/fact0001",
      "patch_fact_path": "/api/decks/srcdeck12345/facts/fact0001"
    }
  },
  "meta": {
    "msg": "contribution updated"
  }
}
```

**典型作者收件箱错误：**

| 状态码 | 典型 `msg` |
| ------ | ------------- |
| **400** | `invalid type filter`、`invalid status filter`、`invalid status`、`report cannot be accepted` 等 |
| **403** | `Not authorized`、`contribution inbox is only available on source decks` |
| **404** | `Deck not found`、`contribution not found` |
| **409** | `cannot reopen media-bearing contribution after cleanup`、`fact already exists` 等 |

---

## 3. 词条

编辑**质量**与导入者**贡献**见 [7. 质量](#7-质量)。

### 添加词条

**接口:** `POST /api/decks/{id}/facts/{operation}`

> **导入卡组：** 词条变更写入**私有 overlay**。作者新内容请 [同步导入卡组](#同步导入卡组)；提交贡献见 [导入 overlay 与贡献](#导入-overlay-与贡献)。

**参数:**

- `id`: `a1b2c3d4e5f6`（您的卡组 ID）
- `operation`: `append`

**请求体：** 对象，含必填 **`facts`** 数组与可选 **`template`**。每条词条项含必填 **`entries`** 与可选 **`tags`** 或 **`tag_ids`**（同一条词条上不可同时传）。每条 **entry** 为对象，含可选 `text`、`audio`、`image`、`video`、`json`（整条词条至少有一项有内容）。**不在每条词条上传 `fields`** — 列名使用 **`GET /api/decks/{id}`**（或 `PATCH` 卡组）中的 `fields`，与学习时下一张卡各 entry 的 `field` 标签对应。服务端为每个词条生成唯一 ID，并根据 `template` 创建一张或多张卡片（见下方 **模板：默认与兄弟卡**）。

#### 可选标签（按词条）

**`facts`** 中每一项可按需附带标签，**二选一**（同一条词条上不可同时传）：

| 字段 | 类型 | 适用场景 |
|------|------|----------|
| **`tags`** | 标签**名称**（`string[]`） | 批量导入 / 脚本 — 缺失名称会自动创建 |
| **`tag_ids`** | 已有标签 **ID**（`string[]`） | TagPicker UI — 标签须已存在（`POST /api/tags`） |

两者都省略或传 `[]` 表示该词条无标签。**同一条**词条同时传 **`tags` 与 `tag_ids`** → **400** `provide either tags or tag_ids, not both`。

##### `tags`（名称）

| 行为 | 说明 |
|------|------|
| **作用范围** | 按**本条词条**生效（同一批中 A 可有标签、B 可无）。 |
| **校验** | 与 [`POST /api/tags`](#创建标签) 名称规则相同（字母、数字、空格、`-`、`'`；最长 50 字符）。非法名称 → **400**。 |
| **复用** | 名称经规范化后若已存在于当前用户，则复用该标签。 |
| **创建** | 不存在的名称会为当前用户自动创建并关联到新词条；计入**每用户 1000 个标签**上限。该卡组内词条标签的去重总数最多 **200** → **400** `maximum fact tags per deck reached`。 |
| **去重** | **同一条**词条内重复名称（如 `"Noun"` 与 `" noun "`）合并为一条关联。 |

##### `tag_ids`（已有 ID）

| 行为 | 说明 |
|------|------|
| **校验** | 每个 id 须非空；未知 id → **404** `tag not found`。 |
| **归属** | 标签须属于当前用户。 |
| **创建** | 不会自动创建标签。 |
| **去重** | **同一条**词条内重复 id 合并为一条关联。 |

##### 两种形式共通

| 行为 | 说明 |
|------|------|
| **存储** | 标签**不**写入 Redis 中 `fact:{id}` 的 JSON；关联单独存储，仅在 GET 时返回。 |
| **添加响应** | `POST …/facts/{operation}` 返回 `fact_length` 与 `fact_ids`，**不**返回标签对象。创建成功后请用 [`GET /api/decks/{id}/facts`](#获取所有词条) 或 [获取单个词条](#获取单个词条) 查看 `tags`。 |
| **更新** | [`PATCH /api/decks/{id}/facts/{factId}`](#更新词条) **不接受** `tags` 或 `tag_ids`；请用 [词条标签 `PUT`/`DELETE`](#将标签关联到词条) 或在添加时传入标签。 |

```json
{
  "facts": [
    { "entries": [{ "text": "Apple" }, { "text": "りんご" }], "tags": ["food", "noun"] },
    { "entries": [{ "text": "Book" }, { "text": "本" }], "tag_ids": ["Kt8QmNz2"] },
    { "entries": [{ "text": "Water" }, { "text": "水" }], "tags": ["noun"] },
    { "entries": [{ "text": "School" }, { "text": "学校" }] }
  ]
}
```

带媒体与多条例句（每句可有独立音频）示例：

```json
{
  "entries": [
    { "text": "School" },
    { "text": "学校" },
    { "audio": "pron123" },
    { "image": "img456" },
    { "video": "vid789" },
    { "text": "I go to school every day.", "audio": "ex1aud" },
    { "text": "School starts at nine.", "audio": "ex2aud" }
  ]
}
```

将上述对象放入完整请求的 `"facts": [ … ]` 中。请通过 **`PATCH /api/decks/{id}`** 确保卡组 `fields` 有 **七个** 与上述七个 entry 顺序一致的列名，以便学习时标签正确。

#### 模板：默认与兄弟卡

**模板**定义一张卡如何展示词条的条目：**正面**（问题）和**背面**（答案），各为一组条目索引。

- **一张卡**由**二维**值表示：`[[正面索引], [背面索引]]`。  
  例：`[[0], [1]]` 表示正面为第 0 条、背面为第 1 条。  
  例：`[[0], [1, 2, 3]]` 表示正面为第 0 条、背面为第 1、2、3 条。

- **省略 `template` 时的默认行为：**  
  每个词条生成**一张卡**，布局为：正面 = 第 `0` 条，背面 = 其余 `[1, 2, …]`。因此简单「第一条为问题、其余为答案」时无需传 `template`。

- **兄弟卡**指同一词条的**多张**卡（如「词→译」和「译→词」）。若在添加词条时一次性生成，需传入**三维** `template`：即**二维模板的数组**。服务端会为请求中的**每个词条**按该数组中的每个二维模板各生成一张卡。  
  例：对 3 条目的词条，每个词条生成 3 张卡（第 0 条→其余、第 1 条→其余、第 2 条→其余）：

```json
{
  "template": [
    [[0], [1, 2]],
    [[1], [0, 2]],
    [[2], [0, 1]]
  ]
}
```

因此：**二维** = 一张卡（一种正/背面划分）；**三维** = 每词条多张卡（兄弟卡）。若只传一个二维模板（如仅反向 `[[1], [0]]`），API 也接受：会视为「仅含一个模板」的数组，即每个词条一张反向卡。

示例：每个词条两张兄弟卡（正常 + 反向）：

```json
{
  "template": [
    [[0], [1]],
    [[1], [0]]
  ]
}
```

每个词条会得到正面=0/背面=1 与正面=1/背面=0 各一张。若只想为部分词条增加反向卡，可稍后对单个词条调用 `POST /api/decks/{id}/card` 添加。

> **理解请求体：**
>
> - **`entries`**：entry 对象数组。每个 entry 含可选 `text`、`audio`、`image`、`video`、`json`（整条词条至少有一项有内容）。第 `i` 个 entry 与卡组 **`fields[i]`** 对应（见 **获取下一张最紧急卡片**）。在同一 entry 中同时写文本与音频（如 `{ "text": "I go to school.", "audio": "ex1id" }`）可明确该音频对应该句。
> - **`tags`** / **`tag_ids`**（可选，按词条）：`tags` 为标签**名称**数组；`tag_ids` 为已有标签 ID 数组；同一条词条上二选一。无标签时可省略。详见上文 [可选标签（按词条）](#可选标签按词条)。
> - **`template`**（可选）：省略或为空时，每个词条生成**一张卡**，默认布局 `[[0], [1, 2, ...]]`。若提供，须为**三维**数组：二维模板的列表。**每个**词条会按该列表中的每个二维模板各生成一张卡（兄弟卡）。每个二维模板须对当前所有词条有效（条目数一致）；索引须在范围内、互不重复且覆盖全部条目。

**响应:**

```json
{
  "data": {
    "fact_length": 20,
    "fact_ids": ["fact0001", "fact0002", "…"]
  },
  "meta": {
    "msg": "operation appended facts successfully, added 20 facts"
  }
}
```

`fact_ids` 按请求顺序列出新词条的 ID（导入卡组即新增的 `local_facts`），客户端无需列出卡组即可编辑、打标签或删除它们。
响应**不会**返回标签关联；若需要每条词条的 `tags`，请在创建成功后调用 **GET** 词条列表或单个词条接口。

### 获取所有词条

**接口：** `GET /api/decks/{id}/facts`

**查询参数（可选）：** `limit`（默认 **50**，最大 **200**）、`offset`（默认 **0**）、`sort`（默认 **`id`**）。省略时使用默认值；**`meta` 回显 `limit`、`offset` 与 `sort`**，并含 `count`、`has_more`、`total`。

| 名称 | 说明 |
|------|------|
| `limit` | 每页条数。非法或非正数→默认；超过最大→**200**。 |
| `offset` | 排序后（见 `sort`）跳过的条数。负数→**0**。 |
| `sort` | **`id`**（升序）或 **`created_at`**（最早在前、最新在后；时间相同或无 `created_at` 时按 `id`）。其他值→**400**。 |
| `preview` | **`true`** 返回卡组最早的 `limit` 条词条（按 `created_at` 排序），用于快速预览。服务器会记住这些词条的 id，因此除某卡组的首次调用、以及增删词条后的首次调用外，开销只取决于 `limit`，与卡组大小无关。忽略 `offset` 与 `sort`；词条不含 `tags` 与 `local`，`data` 不含 `media_versions`，`meta` 只有 `msg`、`count` 与 `limit`。 |

**请求示例**（首页；省略查询串则使用默认 `limit` 与 `offset`）：

```http
GET /api/decks/{id}/facts?limit=50&offset=0
Authorization: Bearer <token>
```

**响应示例**（两条例词、首页；URL 不传参数时 `meta` 同样为默认 `limit`/`offset`）：

```json
{
  "data": {
    "facts": [
      {
        "id": "b00k1ab2",
        "entries": [{ "text": "Book" }, { "text": "本" }],
        "tags": []
      },
      {
        "id": "x9k2m4np",
        "entries": [{ "text": "Apple" }, { "text": "りんご" }],
        "created_at": 1763846400000000,
        "tags": [
          { "id": "a1b2c3d4", "name": "food", "description": "" },
          { "id": "f6e5d4c3", "name": "noun", "description": "Parts of speech" }
        ]
      }
    ]
  },
  "meta": {
    "msg": "Facts retrieved successfully",
    "count": 2,
    "has_more": false,
    "limit": 50,
    "offset": 0,
    "sort": "id",
    "total": 2
  }
}
```

**`created_at`** 为 Unix **微秒**，在词条创建时写入（同一请求添加的多条保持请求顺序）；该字段上线前创建的词条不返回此字段。

每个词条均包含 **`tags`**：`{ "id", "name", "description" }` 对象数组；无标签时为 `[]`。同一词条可有**多个**标签；列表与详情接口中标签按 **name** 排序。标签不存放在 Redis 的 `fact:{id}` JSON 内，由服务端按用户维度的关联键解析。

**导入卡组：** `data` 还包含 **`media_versions`**，将本页词条中的每个媒体 id 映射到其钉住的快照版本（下载地址为
`/api/media/{mediaId}?v={version}`）。不在映射中的 id（如本地词条的媒体）不带 `v` 获取。自有卡组，以及快照清单不可用的
导入卡组，省略该字段。

```json
{ "media_versions": { "eloc-x9k2m4np-0-16762-1787232390671": 15 } }
```

### 获取单个词条

**接口：** `GET /api/decks/{id}/facts/{factId}`

**响应示例：**

```json
{
  "data": {
    "fact": {
      "id": "x9k2m4np",
      "entries": [{ "text": "Apple" }, { "text": "りんご" }],
      "tags": [
        { "id": "a1b2c3d4", "name": "food", "description": "" },
        { "id": "f6e5d4c3", "name": "noun", "description": "Parts of speech" }
      ]
    }
  },
  "meta": { "msg": "Fact retrieved successfully" }
}
```

### 更新词条

**接口：** `PATCH /api/decks/{id}/facts/{factId}`

> **导入卡组：** 词条变更写入**私有 overlay**（不改作者快照）。作者新内容请 [同步导入卡组](#同步导入卡组)；向作者提议请提交**贡献**——见 [导入 overlay 与贡献](#导入-overlay-与贡献)。

**参数：** `id`（卡组 ID）、`factId`（词条 ID，来自 GET 词条或添加词条）。

**请求体：** 仅可选 **`entries`** — entry 对象数组，含可选 `text`、`audio`、`image`、`video`、`json`。提供时替换该词条 entries。重命名或重排列名请用 **`PATCH /api/decks/{id}`** 的 `fields`（非本接口）。

```json
{
  "entries": [{ "text": "Apple" }, { "text": "りんご" }]
}
```

**响应：**

```json
{
  "data": { "fact_id": "x9k2m4np" },
  "meta": { "msg": "Fact updated successfully" }
}
```

### 删除词条

**接口：** `DELETE /api/decks/{id}/facts/{factId}`

> **导入卡组：** 词条变更写入**私有 overlay**（见 [导入 overlay 与贡献](#导入-overlay-与贡献)）。

**参数：** `id`（卡组 ID）、`factId`（词条 ID）。

永久删除该词条及其衍生出的所有卡片。

**响应：**

```json
{
  "data": { "fact_id": "x9k2m4np" },
  "meta": { "msg": "Fact deleted successfully" }
}
```

---

## 4. 标签

标签按**用户**隔离：先用 `POST /api/tags` 创建，再通过 **`PUT`**（无 JSON 请求体）挂到**卡组**和/或**词条**上。也可在同一请求中传入可选 **`tags`**（名称）或 **`tag_ids`**（已有 ID）：

- **[创建卡组](#创建卡组)**（`POST /api/decks`）— 见 [可选标签（创建时）](#可选标签创建时)。
- **[添加词条](#添加词条)**（`POST /api/decks/{id}/facts/{operation}`）— 每条词条项可带 `tags` 或 `tag_ids`（同条互斥）；见 [可选标签（按词条）](#可选标签按词条)。

在创建卡组或添加词条的请求中，仅当客户端传入 **`tags`**（名称模式）时，服务端会创建缺失的标签并在该请求中完成关联；若传入 **`tag_ids`**，则须为已有标签 ID（可先 `POST /api/tags` 创建），服务端不会自动创建。已有标签也可通过上文 **`PUT`**（无 JSON 请求体）挂到卡组或词条。同一标签可关联多个卡组、多个词条。键空间与命名规则见 **[标签系统设计文档](tagging-system.md)**。

**限制：** 每用户最多 **1000** 个不同标签；单个卡组最多 **100** 个卡组级标签；该卡组内词条标签去重总数最多 **200**。标签**名称**允许 Unicode 字母与数字、空格、连字符 `-`、撇号 `'`；首尾空白会去掉，连续空白合并为一个。唯一性按**规范化**结果校验（去首尾空白 → 合并空白 → 小写）。**`tag_id`** 为 8 位小写字母数字。

错误响应为 `{ "msg": "..." }`（例如 **409** `tag name already exists`，**400** 校验失败或超出限制）。

### 创建标签

**接口：** `POST /api/tags`

```json
{
  "name": "Food Recipes",
  "description": "Cooking vocabulary"
}
```

**响应（201）：**

```json
{
  "data": {
    "tag": {
      "id": "Kt8QmNz2",
      "name": "Food Recipes",
      "description": "Cooking vocabulary"
    }
  },
  "meta": { "msg": "Tag created successfully" }
}
```

### 列出你的标签

**接口：** `GET /api/tags`

**说明：** `data.tags` 为你拥有的全部标签（最多 1000 个）。顺序为 **tag id 字典序**，不是按 `name` 排序——若需按名称展示请在客户端排序。

列表项在原有 `id`、`name`、`description` 基础上**新增**以下字段（向后兼容，旧客户端可忽略）：

| 字段 | 类型 | 说明 |
|------|------|------|
| `deck_count` | int | 关联的卡组数量 |
| `fact_count` | int | 关联的词条数量（跨全部卡组） |
| `used_on` | string[] | `deck_count > 0` 时含 `"deck"`；`fact_count > 0` 时含 `"fact"`；无关联时为 `[]` |

`POST /api/tags`、`GET /api/tags/{tagId}` 及卡组/词条关联接口的响应仍为 `{ id, name, description }`。

```json
{
  "data": {
    "tags": [
      {
        "id": "Kt8QmNz2",
        "name": "GRE",
        "description": "",
        "deck_count": 2,
        "fact_count": 0,
        "used_on": ["deck"]
      },
      {
        "id": "p4q5r6s7",
        "name": "verb",
        "description": "词性",
        "deck_count": 0,
        "fact_count": 48,
        "used_on": ["fact"]
      },
      {
        "id": "z9y8x7w6",
        "name": "Japanese",
        "description": "JLPT prep",
        "deck_count": 1,
        "fact_count": 12,
        "used_on": ["deck", "fact"]
      },
      {
        "id": "a1b2c3d4",
        "name": "new-tag",
        "description": "",
        "deck_count": 0,
        "fact_count": 0,
        "used_on": []
      }
    ]
  },
  "meta": { "msg": "Tags retrieved successfully" }
}
```

### 按卡组或词条筛选标签（选择器）

在 `GET /api/tags` 上使用可选 **`used_on`** / **`deck_id`** / **`unused`** 收窄列表；标签仍是每用户一份共享库。省略 `used_on` 返回全部标签（标签管理）。

| Endpoint | Role | Unused? |
|----------|------|---------|
| `?used_on=deck` | 卡组**选择器**（用户范围） | Yes |
| `?used_on=deck&deck_id={id}` | **已挂在该卡组**的标签（清单） | No |
| `?used_on=fact&deck_id={id}` | 词条**选择器**（该卡组） | Yes（默认） |
| `?used_on=fact&deck_id={id}&unused=exclude` | 仅该卡组词条上已使用的标签 | No |
| `?used_on=fact&deck_id={id}&unused=only` | 仅全局未使用标签 | Only unused |
| `?used_on=fact` | — | N/A (**400**) |

- 仅卡组使用的标签：出现在 `?used_on=deck`，不出现在 `?used_on=fact&deck_id=…`。
- 仅词条使用的标签：出现在对应卡组的 `?used_on=fact&deck_id={id}`，不出现在 `?used_on=deck`。
- **`unused`** 仅在 `used_on=fact` 且带 `deck_id` 时有效。无效 `used_on` / `unused` → **400**（`invalid used_on filter` / `invalid unused filter`）。误用 `unused` → **400** `unused is only valid with used_on=fact and deck_id`。

**示例（卡组选择器）：**

```http
GET /api/tags?used_on=deck HTTP/1.1
Authorization: Bearer <token>
Accept: application/json
```

**单个卡组 / 词条上的精确关联：**

| 目的 | 接口 |
|------|------|
| 某卡组上的标签 | `GET /api/decks/{id}/tags` |
| 某词条上的标签 | `GET /api/decks/{id}/facts/{factId}/tags` |
| 跨卡组：带某标签的全部词条 | `GET /api/tags/{tagId}/facts` |
| 批量词条（含嵌套 `tags`） | `GET /api/decks/{id}/facts` |

### 获取单个标签

**接口：** `GET /api/tags/{tagId}`

**响应：** `data.tag` 下为 `{ id, name, description }`，并带 `meta.msg`。`deck_count`、`fact_count`、`used_on` 仅在 `GET /api/tags` 列表项中返回。

### 更新标签

**接口：** `PATCH /api/tags/{tagId}`

可选字段（不改的字段请省略）：

```json
{
  "name": "Renamed Tag",
  "description": "Updated note"
}
```

**响应：** `data.tag` 为更新后的标签。

### 删除标签

**接口：** `DELETE /api/tags/{tagId}`

删除该标签、其名称索引，以及所有**卡组**与**词条**上的关联。

**响应：**

```json
{
  "data": { "decks_untagged": 3 },
  "meta": { "msg": "Tag deleted successfully" }
}
```

（`decks_untagged` 表示删除前在正向索引上曾带有该标签的卡组数量。）

### 将标签关联到卡组

**接口：** `PUT /api/decks/{id}/tags/{tagId}`

无请求体。须拥有该卡组与该标签。已关联时再次 `PUT` 为幂等。

**响应：** `data.tags` 为**本次关联之后**该卡组上的**全部**标签（与 `GET /api/decks/{id}/tags` 形状相同）。示例：卡组上已有两个标签，再关联第三个：

```json
{
  "data": {
    "tags": [
      { "id": "a1b2c3d4", "name": "GRE", "description": "" },
      { "id": "m9n8p7q6", "name": "Verbal", "description": "" },
      { "id": "Kt8QmNz2", "name": "Vocabulary", "description": "Core words" }
    ]
  },
  "meta": { "msg": "Tags updated successfully" }
}
```

### 从卡组移除标签

**接口：** `DELETE /api/decks/{id}/tags/{tagId}`

**响应：** 与 `PUT` 相同信封，`data.tags` 为移除后剩余标签。

### 列出卡组上的标签

**接口：** `GET /api/decks/{id}/tags`

**响应：** 与 `PUT`/`DELETE` 的 `data.tags` 相同。多标签示例：

```json
{
  "data": {
    "tags": [
      { "id": "a1b2c3d4", "name": "GRE", "description": "" },
      { "id": "m9n8p7q6", "name": "Verbal", "description": "" },
      { "id": "Kt8QmNz2", "name": "Vocabulary", "description": "Core words" }
    ]
  },
  "meta": { "msg": "Tags retrieved successfully" }
}
```

### 将标签关联到词条

**接口：** `PUT /api/decks/{id}/facts/{factId}/tags/{tagId}`

无请求体。标签须已存在（`POST /api/tags`）。词条须属于该卡组。

**响应：** `PUT` 后该词条的完整标签列表（可有多个标签）：

```json
{
  "data": {
    "tags": [
      { "id": "Kt8QmNz2", "name": "verb", "description": "Part of speech" },
      { "id": "r5s6t7u8", "name": "hard", "description": "" }
    ]
  },
  "meta": { "msg": "Tags updated successfully" }
}
```

### 从词条移除标签

**接口：** `DELETE /api/decks/{id}/facts/{factId}/tags/{tagId}`

**响应：** 同 `PUT`（`data.tags` 为该词条剩余标签）。

### 列出词条上的标签

**接口：** `GET /api/decks/{id}/facts/{factId}/tags`

**响应：** 与 `data.tags` 形状相同（可不拉取完整词条仅取标签）。两标签示例：

```json
{
  "data": {
    "tags": [
      { "id": "Kt8QmNz2", "name": "verb", "description": "Part of speech" },
      { "id": "r5s6t7u8", "name": "hard", "description": "" }
    ]
  },
  "meta": { "msg": "Tags retrieved successfully" }
}
```

### 列出拥有某标签的所有词条

**接口：** `GET /api/tags/{tagId}/facts`

**响应：** 你所有卡组中带该标签的词条，常有多条：

```json
{
  "data": {
    "facts": [
      { "deck_id": "dk7xm2n9pq4w", "fact_id": "f4k2m9x1" },
      { "deck_id": "dk7xm2n9pq4w", "fact_id": "n3p4q5r6" },
      { "deck_id": "ab12cd34ef56", "fact_id": "s7t8u9v0" }
    ]
  },
  "meta": { "msg": "Facts retrieved successfully" }
}
```

---

## 5. 卡片

### 为已有词条添加一张卡（如反向卡）

默认**每词条一张卡**。若要为某词条再增加一张卡（如反向卡：先显示背面再显示正面），请使用 **POST /api/decks/{id}/card**，请求体传 `fact_id` 与 `template`。此接口与「添加词条」分开。

**接口:** `POST /api/decks/{id}/card`

**参数:**

- `id`: 卡组 ID

**请求体:**

```json
{
  "fact_id": "x9k2m4np",
  "template": [[1], [0]]
}
```

- **`fact_id`**（必填）：词条 ID（来自 `GET /api/decks/{id}/facts` 或添加词条后的数据）。
- **`template`**（必填）：`[[正面索引], [背面索引]]`，指定卡片如何展示词条各列。两列词条：`[[0],[1]]` = 正面第 0 列、背面第 1 列；`[[1],[0]]` = 反向。索引须在 `0..(n-1)` 内、互不重复且覆盖所有列。若该 fact 下已有卡片使用相同 template 则返回 400。
- **`operation`**（可选）：`append`、`prepend`、`shuffle` 或 `spread`，表示新卡在未复习卡中的位置，默认为 `append`。

**响应:**

```json
{
  "data": {
    "card_id": "n3w4c5a6"
  },
  "meta": {
    "msg": "Card added successfully"
  }
}
```

---

### 获取下一张最紧急卡片

**接口:** `GET /api/decks/{id}/card`

**查询参数（可选）：**

| 参数     | 说明 |
|----------|------|
| `tag_id` | 标签 ID。提供后，仅在当前卡组中、其 `fact_id` 对应到该标签词条的卡片范围内进行“下一张”选择。 |
| `mode`   | `due`、`ahead`、`again` 或 `unseen`：要学习哪些卡片，见 [学习模式](#学习模式)。可与 `tag_id` 组合。省略时返回最紧急的卡片，即使它尚未到期。 |

示例：`GET /api/decks/{id}/card?tag_id=Kt8QmNz2&mode=due`

**参数:**

- `id`: `a1b2c3d4e5f6`（您的卡组 ID）

**响应结构：** 以 `data.card` 返回**最紧急**的卡片；存在第二张符合条件（未隐藏）的卡片时，以 `data.next_card` 返回**第二紧急**的卡片。`data.urgency` 为主卡片的紧急度；`next_card` 自带 `urgency` 字段。`front` 与 `back` 为按 **template 顺序**排列的 **entry 对象数组**（正面/背面每一侧每个 fact entry 索引对应一个对象）。每个对象与 fact **entry** 一致：可选 **`field`**（列名标签）及可选 **`text`**、**`audio`**、**`image`**、**`video`**、**`json`** 字符串键（无内容则省略）。存在 **`field`** 时来自卡组 **`fields`**（entry 索引 `i` 对应 `fields[i]`）；卡组列名少于 entry 数时，部分对象可能无 `field`。正文与读音可在同一对象并列（如 `"text": "Hello"` 与 `"audio": "https://.../api/media/…"`）。媒体键在服务端能确定 base URL 时为**完整 URL**；用相同 `Authorization: Bearer <token>` 下载。

**`meta`（所有成功响应均包含，未返回卡片时亦然）：** 按整个卡组计算，即使设置了 `tag_id`。

| 字段 | 含义 |
| ---- | ---- |
| `latest_review` | 卡组最近一次复习的 Unix 秒。从未复习过时省略。 |
| `postpone_suggested` | 应提示用户 [推迟复习](#推迟复习) 时为 `true`：到期卡片至少 `3 * rate` 张且距上次复习至少 3 天，同时跳过时间能减少到期数量。否则省略。 |
| `days_away` | 距上次复习的完整天数，至少为 3。仅与 `postpone_suggested` 一同返回。 |

**`review_count`**（位于 `card`、`next_card` 及卡片列表中的每张卡片）为该卡片的复习次数，包括提前复习。重复提交该卡片的最近一次复习（`last_review` 相同），包括用新的 `interval` 更正回答，不会再次计数，卡组的复习总数也不会增加；但若该时间在未来，则会按每次请求的时间保存，因而可能重复计数。隐藏和推迟不计入。该字段加入之前的复习不包含在内。

#### 学习模式

`due_date - last_review == 1` 的卡片为**未学**卡片，其余为**已学**卡片。`due_date <= now` 时卡片**到期**。

| `mode` | 卡片 | 顺序 |
| ------ | ---- | ---- |
| `due` | 到期卡片 | 按紧急度从高到低 |
| `ahead` | 到期卡片，以及尚未到期且上次复习至少在 12 小时前的已学卡片 | 到期卡片在前，再按紧急度从高到低 |
| `again` | 到期卡片及其余所有已学卡片 | 到期卡片在前，再按紧急度从高到低 |
| `unseen` | 尚未到期的未学卡片 | 按 `due_date` 从早到晚 |

- 顺序相同时，id 较小的卡片在前。`next_card` 为同一模式下的第二张卡片。
- 不返回隐藏卡片。损坏的卡片（`due_date <= last_review`）会被跳过；不带 `mode` 时则返回 **400**。
- 请求不会更改卡片。不带 `mode` 时，若返回的卡片 `last_review` 在未来，会将其改为当前时间并保存。
- 该模式下没有卡片时，`card` 为空数组。

`mode=due` 且没有到期卡片时，`meta.more` 给出接下来可以学习的内容：

```json
{
  "data": { "card": [] },
  "meta": {
    "msg": "No cards due",
    "latest_review": 1765360800,
    "more": { "unseen": 34, "ahead": 12, "seen": 30, "deck_due": 45, "deck_unseen": 84, "next_due_in": 480 }
  }
}
```

| 字段 | 含义 |
| ---- | ---- |
| `unseen` | 尚未到期的未学卡片数；设置了 `tag_id` 时仅限该标签 |
| `ahead` | `mode=ahead` 会返回的已学卡片数；设置了 `tag_id` 时仅限该标签 |
| `seen` | 所有已学卡片数（含 `ahead`）；设置了 `tag_id` 时仅限该标签 |
| `deck_due` | 整个卡组的到期卡片数，忽略 `tag_id` |
| `deck_unseen` | 整个卡组中尚未到期的未学卡片数，忽略 `tag_id` |
| `next_due_in` | 距下一张卡片到期的秒数，至少为 1；设置了 `tag_id` 时仅限该标签 |

卡组或标签下没有卡片，或只有隐藏或损坏的卡片时，省略 `meta.more`。请以此（而非 `msg`）区分“没有可学内容”与“没有到期卡片”。

下列 JSON 示例均有对应集成测试：[`api/tests/integration/card_test.go`](https://github.com/otus-io/retentio-backend/blob/main/api/tests/integration/card_test.go) 中的 `TestGetNextCard`（含卡组字段名）与 `TestNextCardUrgencySelection`（卡组列名缺失/过短、text+audio+image、多正面、仅正面、分屏 template `[[0,1],[2,3]]`、完整 URL host 以及 `next_card` 排序）。

**响应（无字段名）：**

```json
{
  "data": {
    "card": {
      "id": "k7m2n9p1",
      "fact_id": "a3b4c5d6",
      "template": [[0], [1]],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [{ "text": "Apple" }],
      "back": [{ "text": "苹果" }]
    },
    "urgency": 1.0,
    "next_card": {
      "id": "cardB",
      "fact_id": "factB",
      "template": [[0], [1]],
      "last_review": 1763269600,
      "due_date": 1763269900,
      "hidden": false,
      "created_at": 1763269500,
      "review_count": 3,
      "front": [{ "text": "Book" }],
      "back": [{ "text": "书" }],
      "urgency": 0.5
    }
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**响应（含字段名）：**

```json
{
  "data": {
    "card": {
      "id": "xyz12345",
      "fact_id": "x9k2m4np",
      "template": [[0], [1]],
      "last_review": 1763269701,
      "due_date": 1763269702,
      "hidden": false,
      "created_at": 1763269700,
      "review_count": 3,
      "front": [{ "field": "Word", "text": "Apple" }],
      "back": [{ "field": "Translation", "text": "苹果" }]
    },
    "urgency": 2.598
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**响应（一项含 text + audio + image）：**

```json
{
  "data": {
    "card": {
      "id": "m8n9p0q1",
      "fact_id": "e7f8g9h0",
      "template": [[0], [1]],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [
        {
          "field": "Word",
          "text": "Hello",
          "audio": "https://api.example.com/api/media/aud001",
          "image": "https://api.example.com/api/media/img002"
        }
      ],
      "back": [{ "field": "Translation", "text": "你好" }]
    },
    "urgency": 1.0
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**响应（正面多词条 — 如两句例句各有 text + audio）：**

```json
{
  "data": {
    "card": {
      "id": "k7m2n9p1",
      "fact_id": "a3b4c5d6",
      "template": [[0, 1], [2]],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [
        {
          "field": "Example",
          "text": "First sentence.",
          "audio": "https://api.example.com/api/media/aud001"
        },
        {
          "field": "Example",
          "text": "Second sentence.",
          "audio": "https://api.example.com/api/media/aud002"
        }
      ],
      "back": [{ "field": "Translation", "text": "翻译" }]
    },
    "urgency": 1.0
  },
  "meta": {
    "msg": "Next urgent card retrieved successfully"
  }
}
```

**仅正面卡片（背面为空，如 template `[[0], []]`）：**

```json
{
  "data": {
    "card": {
      "id": "p4q5r6s7",
      "fact_id": "w1x2y3z4",
      "template": [[0], []],
      "last_review": 0,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [{ "field": "Question", "text": "Only front text" }],
      "back": []
    },
    "urgency": 1.0
  },
  "meta": { "msg": "Next urgent card retrieved successfully" }
}
```

**多词条且含媒体的卡片（template [[0, 1], [2, 3]]；媒体键的值为完整 URL）：**

```json
{
  "data": {
    "card": {
      "id": "m8n9o0p1",
      "fact_id": "f2a3b4c5",
      "template": [
        [0, 1],
        [2, 3]
      ],
      "last_review": 1763269700,
      "due_date": 1763269800,
      "hidden": false,
      "created_at": 1763269600,
      "review_count": 3,
      "front": [
        { "field": "Front", "text": "Word" },
        {
          "field": "Pronunciation",
          "audio": "https://api.retentio.app:8443/api/media/abc123"
        }
      ],
      "back": [
        {
          "field": "Picture",
          "image": "https://api.retentio.app:8443/api/media/def456"
        },
        {
          "field": "Clip",
          "video": "https://api.retentio.app:8443/api/media/vid789",
          "text": "Translation"
        }
      ]
    },
    "urgency": 1.2
  },
  "meta": { "msg": "Next urgent card retrieved successfully" }
}
```

> 请保存 `card.id` — 更新卡片时（步骤 6）需要用到。

---

### 复习卡片

查看卡片后，您需要根据记忆程度更新复习间隔。

**接口:** `PATCH /api/decks/{id}/card`

**参数:**

- `id`: `a1b2c3d4e5f6`（您的卡组 ID）

**请求体:**

```json
{
  "card_id": "xyz12345",
  "interval": 600,
  "last_review": 1763272400
}
```

> 使用 GET 响应中的 `card.id` 作为 `card_id`。
> `last_review` 为 UTC Unix 时间戳（秒）—
> 客户端通常使用 `Math.floor(Date.now() / 1000)`。

<!-- -->

> 💡 **计算最小和最大间隔（前端计算）：**
>
> 服务器只在每张卡片上存储 `last_review` 和 `due_date`。
> 前端必须推算当前间隔并计算允许范围后再提交。
> 同一请求中不能同时发送 `interval` 和 `hidden`。
>
> **第 1 步 — 推算当前间隔：**
>
> ```text
> current_interval = due_date - last_review
> if current_interval < 600:
>     current_interval = 600
> ```
>
> 短间隔（包括未见过卡片的 1 秒标记）在计算紧迫度和标尺范围前下限为 600 秒。
>
> **第 2 步 — 计算紧迫度：**
>
> ```text
> urgency = (now - last_review) / current_interval
> ```
>
> 首次复习不存在提前：对于未学卡片（`due_date - last_review == 1`），
> 无论 `last_review` 在过去还是未来，始终使用 `urgency = 1`。
>
> **第 3 步 — 计算最小、最大和默认间隔：**
>
> 当卡片已逾期（`urgency >= 1`）：
>
> ```text
> min_interval = current_interval × 0.5
> max_interval = current_interval × 4.0
> def_interval = current_interval × 2.0
> ```
>
> 当卡片尚未到期（`urgency < 1`）：
>
> ```text
> min_interval = current_interval × ((0.5 - 1) × urgency + 1)
> max_interval = current_interval × ((4.0 - 1) × urgency + 1)
> def_interval = current_interval × ((2.0 - 1) × urgency + 1)
> ```
>
> 滑块默认值是 `def_interval`（不是最小值与最大值的中点）。
>
> **第 4 步 — 提交前验证：**
>
> 前端必须验证所选的 `interval` 满足
> `min_interval <= interval <= max_interval`，
> 然后再发送 PATCH 请求。

**响应:**

```json
{
  "data": {
    "last_review": 1763272400,
    "due_date": 1763273000,
    "new_interval": 600
  },
  "meta": {
    "msg": "Card interval updated successfully"
  }
}
```

---

### 隐藏卡片

如果您想暂时从复习中隐藏某张卡片：

**接口:** `PATCH /api/decks/{id}/card`

**参数:**

- `id`: `a1b2c3d4e5f6`

**请求体:**

```json
{
  "card_id": "xyz12345",
  "hidden": true
}
```

**响应:**

```json
{
  "data": {
    "hidden_status": true
  },
  "meta": {
    "msg": "Card visibility updated successfully"
  }
}
```

---

### 删除卡片

从卡组中永久删除单张卡片。该词条及该词条的其他卡片（如反向卡）不受影响。

**接口：** `DELETE /api/decks/{id}/cards/{cardId}`

**参数：**

- `id`：卡组 ID（如 `a1b2c3d4e5f6`）
- `cardId`：卡片 ID（来自获取下一张卡片或卡片统计的响应）

**请求体：** 无。

**响应：**

```json
{
  "data": {
    "card_id": "xyz12345"
  },
  "meta": {
    "msg": "Card deleted successfully"
  }
}
```

### 获取卡片统计

**接口：** `GET /api/decks/{id}/cards`

**查询参数（可选）：**

| 参数         | 说明 |
|--------------|------|
| `tag_id`     | 标签 ID。提供后，仅统计当前卡组中、其 `fact_id` 对应到该标签词条的卡片。 |
| `stats_only` | 为 `true`（或 `1`）时省略 `cards`，只返回 `stats`。默认仍为完整 `{ stats, cards }`。 |
| `utc_offset` | `stats.total_reviews_today` 使用的时区，见 [按日复习统计](#按日复习统计)。 |

示例：`GET /api/decks/{id}/cards?tag_id=Kt8QmNz2&stats_only=true`

**响应示例**（默认 — 含 `stats` 与 `cards`）：

```json
{
  "data": {
    "stats": {
      "cards_count": 20,
      "facts_count": 10,
      "unseen_cards": 5,
      "reviewed_cards": 15,
      "remembered_cards": 5,
      "due_cards": 7,
      "hidden_cards": 3,
      "new_cards_today": 4,
      "last_reviewed_at": 1710000000
    },
    "cards": [
      {
        "id": "cd1ef2gh",
        "fact_id": "h1d2e3n4",
        "template": [[0], [1]],
        "last_review": 1710000000,
        "due_date": 1710500000,
        "hidden": true,
        "created_at": 1709000000,
        "review_count": 12
      }
    ]
  },
  "meta": { "msg": "Card stats retrieved successfully" }
}
```

**响应示例** (`stats_only=true` — 省略 `cards`)：

```json
{
  "data": {
    "stats": {
      "cards_count": 20,
      "facts_count": 10,
      "unseen_cards": 5,
      "reviewed_cards": 15,
      "remembered_cards": 5,
      "due_cards": 7,
      "hidden_cards": 3,
      "new_cards_today": 4,
      "last_reviewed_at": 1710000000
    }
  },
  "meta": { "msg": "Card stats retrieved successfully" }
}
```

### 按日复习统计

**接口：** `GET /api/decks/{id}/reviews/by-day`

**调用方：** 卡组所有者（源卡组或导入卡组）。计数按**卡组 ID** 分开 — 导入者的直方图在其导入卡组上，作者的在源卡组上，互不合并。

**用途：** 活动直方图。返回以今天（含）结尾的 **稠密** 日历日序列（默认 UTC，可用 `utc_offset` 指定时区）；无复习的日期仍返回且 `count` 为 `0`。在卡片间隔更新时写入（`PATCH /api/decks/{id}/card` 带 `interval`）；可见性更新不计次。复习按 `last_review` 所在日期计入，即使稍后才上传。与 `stats.total_reviews` / `stats.total_reviews_today` 同源。

**查询参数：**

| 参数   | 说明 |
|--------|------|
| `days` | 截止今天的日历日数。默认 **7**。范围 **1–366**。省略则用默认值。 |
| `utc_offset` | 客户端时区，以相对 UTC 向东的分钟数表示，如 UTC+8 为 `480`，UTC-5 为 `-300`。默认 **0**。范围 **-720 至 840**。 |

**使用 `utc_offset` 时的日期划分：**

- 整个范围使用同一个偏移量，因此夏令时切换另一侧的日期会相差一小时。
- 复习次数按 UTC 小时存储。偏移量不是整小时时（如 `330`），包含本地午夜的那个小时内的复习计入前一天。
- 按小时存储上线之前的复习仍归在其 UTC 日期。

示例：`GET /api/decks/{id}/reviews/by-day?days=7`

**GET — 成功（200）：**

```json
{
  "data": {
    "days": [
      { "day": "20260906", "count": 0 },
      { "day": "20260907", "count": 4 },
      { "day": "20260908", "count": 11 },
      { "day": "20260909", "count": 0 },
      { "day": "20260910", "count": 7 },
      { "day": "20260911", "count": 15 },
      { "day": "20260912", "count": 3 }
    ],
    "timezone": "UTC"
  },
  "meta": { "msg": "ok" }
}
```

| 字段 | 含义 |
|------|------|
| `days` | 从旧到新。长度等于查询参数 `days`（或默认 7）。 |
| `days[].day` | `timezone` 时区下的日期 `YYYYMMDD` |
| `days[].count` | 当日复习次数（无存储则为 `0`） |
| `timezone` | `"UTC"`，或请求的偏移量，如 `"UTC+08:00"` |

| 状态 | 典型 `msg` |
|------|------------|
| **400** | `days must be between 1 and 366`、`utc_offset must be between -720 and 840 minutes` |
| **403** | `Not authorized to access this deck` |
| **404** | `Deck not found` |
| **500** | `Error retrieving deck`、`Error parsing deck data`、`Error retrieving review stats` |

---

## 6. 媒体（音频 / 图片）

可为词条附加音频、图片和视频。每条 entry 为对象，含可选 `text`、`audio`、`image`、`video`；可单独用一项媒体（如 `{ "audio": "abc123" }`），或与文本合在同一 entry（如 `{ "text": "例文。", "audio": "ex1id" }`）以明确该音频对应该句。

**大小限制：** 图片最大 **5 MB**；音频与视频各最大 **20 MB**。可通过环境变量覆盖：`MEDIA_MAX_SIZE_IMAGE`、`MEDIA_MAX_SIZE_VIDEO`、`MEDIA_MAX_SIZE_AUDIO`。

**格式：** 支持的输入：图片（JPEG、PNG、GIF、HEIC、HEIF、WebP），音频（MPEG/MP3、WAV、OGG、MP4/AAC），视频（MP4、QuickTime、WebM），以及 JSON（`application/json`）。文件按上传原样存储，不做转码。下载时返回存储后的文件（二进制）。

### 上传媒体

**接口：** `POST /api/media` — multipart/form-data。

| 字段        | 必填 | 说明                                                                           |
| ----------- | ---- | ------------------------------------------------------------------------------ |
| `file`      | 是   | 媒体文件（图片、音频或视频）。                                                 |
| `client_id` | 否   | 客户端生成的 ID，用于幂等上传：须为 10–64 个 `[A-Za-z0-9_-]` 字符，否则返回 **400**。请用安全随机源生成：它将成为媒体 ID，任何已登录用户均可读取。若该用户下该媒体已存在，则返回 201 及已有记录。 |

**类型识别：** 服务端按文件字节嗅探类型，不单独信任分段的 `Content-Type`。Ogg 存为 `audio/ogg`，WAV 存为 `audio/wav`。
MP4 与 WebM 文件在 ftyp 品牌为 `M4A`/`M4B` 或分段 `Content-Type` 为 `audio/*` 时（录音请携带）存为 `audio/mp4` / `audio/webm`，
否则存为 `video/mp4` / `video/webm`。

**响应：**

```json
{
  "data": {
    "id": "abc1234def0",
    "owner": "swagger",
    "filename": "pronunciation.mp3",
    "mime": "audio/mpeg",
    "size": 51200,
    "checksum": "sha256:e3b0c44298fc1c149afbf4c8996fb924",
    "created_at": 1704067200
  },
  "meta": { "msg": "media uploaded" }
}
```

### 列出媒体

**接口：** `GET /api/media` — 返回当前用户的媒体（分页）。

| 查询参数 | 说明                                            |
| -------- | ----------------------------------------------- |
| `since`  | 可选。Unix 时间戳；仅返回该时间之后创建的媒体。 |
| `limit`  | 可选。每页条数（默认 50，最大 200）。           |
| `offset` | 可选。跳过条数（默认 0）。                      |

**响应：**

```json
{
  "data": [
    {
      "id": "abc1234def0",
      "owner": "swagger",
      "filename": "pronunciation.mp3",
      "mime": "audio/mpeg",
      "size": 51200,
      "checksum": "sha256:e3b0c44298fc1c149afbf4c8996fb924",
      "created_at": 1704067200
    }
  ],
  "meta": { "count": 1, "has_more": false }
}
```

### 获取媒体元数据

**接口：** `GET /api/media/{id}/meta`

仅返回元数据（id、owner、filename、mime、size、checksum、created_at），不含文件体。任何已认证用户均可读取（见下方 **访问规则**）：不提供 `v` 时为工作副本元数据，提供正整数 **`?v=`** 时为对应已发布版本的元数据。

### 下载媒体

**接口：** `GET /api/media/{id}`

按 ID 返回媒体文件（二进制）。需在请求头中携带 `Authorization: Bearer <token>`。响应头包含 `Content-Type`、`Content-Length` 和 `ETag`（与 `checksum` 一致）。请求头中携带 `If-None-Match: <ETag>` 可在文件未变更时获得 `304 Not Modified`。**获取下一张卡片** 接口会在每个正面/背面词条对象的 `audio`、`image`、`video` 字段中给出完整 URL（如 `https://api.retentio.app:8443/api/media/{id}`）；使用该 URL 并携带相同认证头即可加载文件。

**访问规则：** 任何已认证用户均可按 ID 读取任意媒体（文件及 `/meta`），不可猜测的 ID 即为访问凭证。上传、更新和删除仍仅限所有者。不提供 `v` 时返回工作副本；传入正整数 **`?v=<version>`** 获取不可变的已发布字节。导入卡组的卡片响应会自动在媒体 URL 中包含钉住的 `?v=`。

### 批量下载媒体

**接口：** `POST /api/media/batch`

一次响应下载最多 500 个文件，供离线下载卡组使用。每一项的访问规则与 **下载媒体** 相同：不带 `v` 时返回工作副本；带正整数
`v` 时返回对应已发布版本。

**请求：**

```json
{
  "items": [
    { "id": "eloc-44obppwy-2-24285-564681508124", "v": 4 },
    { "id": "my-own-media-id" }
  ]
}
```

**响应：** `200`，`Content-Type: multipart/mixed; boundary=...`，按请求顺序每项一个 part。每个 part 都带
`X-Media-Id`、`X-Media-Version`（仅在请求带 `v` 时）和 `X-Media-Status`：

- `200`：part 内容为文件本身，并带 `Content-Type` 和 `Content-Length`。
- `404`：空 part（媒体及其文件不存在）。

响应体若没有结束分隔符即结束，表示中途被截断（某文件复制失败）；保留已完整的 part，其余重新请求。请求体不是 JSON、`items`
为空或超过 500 项、`id` 为空或 `v` 不是正整数时返回 `400`。

### 删除媒体

**接口：** `DELETE /api/media/{id}`

**响应：**

```json
{
  "data": { "msg": "media deleted" }
}
```

### 在词条中使用媒体

每条 entry 为对象，含可选 `text`、`audio`、`image`、`video`。可为媒体单独建 entry（如 `{ "audio": "abc123" }`），或与正文合并在同一 entry（如 `{ "text": "Example sentence.", "audio": "ex1id" }`）以标明音频属于该句。可选用 `template` 指定每词条正/背面布局；省略则默认（正面第一条 entry、背面其余）。

完整设计（上传、删除、展示、同步）见 **[媒体上传设计文档](media-upload.md)**。

---

## 7. 质量

两套独立存储，请勿混用：

| 层 | 衡量什么 | 谁写入 | 按列？ |
|-------|------------------|------------|-------------|
| **质量（Quality）** | 编辑分 + 生成方 `model`（`claude`、`elevenlabs`、`human` 等） | 源**所有者**或导入**所有者** `PUT` | 是（`entries["0"].text` / `.audio`） |
| **贡献（Contributions）** | 导入者提案与问题报告进作者收件箱 | 导入者 `POST …/contributions/…`；作者 accept/resolve | `fact_edit` 冻结 overlay；`report` 仅留言 |

质量不是学习内容，也不会发布。贡献请求体从不带 `type`（由路由设定）。设计说明：[`fact-quality.md`](fact-quality.md)、[`import-local-overlays-contributions.md`](import-local-overlays-contributions.md)。

### 质量目录

**接口：** `GET /api/decks/{id}/quality`

**调用方：** **源**或**导入**卡组的所有者（`Authorization: Bearer <token>`）。

**用途：** 将已存编辑质量当作**再生队列**浏览 — 条目方面匹配筛选条件的词条，分数最差优先。按词条读写/清除见 [词条质量](#词条质量)。导入者提案见 [贡献（与质量相关）](#贡献与质量相关)。设计说明：[`fact-quality.md`](fact-quality.md)。

**无**质量记录、或无匹配方面的词条会被省略。空的 `items` 数组仍为 **200**。每条返回项为扁平结构（`fact_id`、`entries`、`updated_at`）— 无嵌套 `quality` 包装。匹配项**仅保留**匹配的索引/方面。

**查询参数：**

| 参数 | 默认 | 说明 |
|-----------|---------|-------------|
| `max_score` | *（省略 = 全部已存方面）* | 仅保留分数 **≤** 该整数的方面（**1–10**）。 |
| `entry` | *（全部索引）* | 仅该 entry 索引（非负整数；会规范化，故 `02` 匹配 `"2"`）。 |
| `aspect` | *（text 与 audio）* | 仅 `text` 或 `audio`。 |
| `model` | *（全部 model）* | 仅 `model` 等于该字符串的方面（去首尾空白；区分大小写）。 |
| `limit` | `50` | 分页大小，单位为**至少有 1 个匹配 entry 的词条**（最大 **200**；非正数回退为 50）。 |
| `offset` | `0` | 排序后跳过的词条数（负数/无效 → `0`）。 |

示例：`GET /api/decks/a1b2c3d4e5f6/quality?max_score=2&aspect=audio&model=elevenlabs&limit=50&offset=0`

**匹配规则：** 当方面的 `score` ≤ `max_score`（若设置）且通过 `entry` / `aspect` / `model` 时匹配。某 entry 索引至少有一个匹配方面才会被包含。排序：最低匹配方面分，再按 `fact_id`。该最小值仅用于排序，不返回。

`max_score=2` 在单条词条上的示例：

| 已存 | 返回的 `entries` |
|--------|-------------------|
| `0.audio=1`，`2.text=1`，`2.audio=3` | `"0": { audio: 1 }`，`"2": { text: 1 }` — 不含 `2.audio`（3） |
| `2.text=4`，`2.audio=5` | 整条词条省略 |
| 无质量键 | 省略 |

**成功（200）：**

```json
{
  "data": {
    "items": [
      {
        "fact_id": "x9k2m4np",
        "entries": {
          "0": { "audio": { "score": 1, "model": "elevenlabs" } },
          "2": { "text": { "score": 1, "model": "claude" } }
        },
        "updated_at": "2026-07-30T01:04:00Z"
      }
    ]
  },
  "meta": {
    "msg": "ok",
    "effective_score": 2,
    "total_entries": 2,
    "has_more": false,
    "limit": 50,
    "offset": 0
  }
}
```

| 字段 | 含义 |
|-------|---------|
| `fact_id` | 词条 id |
| `entries` | 仅匹配的 entry 索引/方面 |
| `updated_at` | 来自已存质量记录（词条缩短丢弃索引时不会抬升） |

| Meta 字段 | 含义 |
|------------|---------|
| `effective_score` | 回显请求的 `max_score`。请求未带 `max_score` 时**省略**。 |
| `total_entries` | 全卡组**匹配 entry 索引**总数（非词条数）。此处一条词条两个索引 → `2`。 |
| `has_more` / `limit` / `offset` | 对 `items` 中**词条**的分页 |

本列表**不含** `count` / `total` — 匹配索引总数请用 `total_entries`。开销随卡组规模（对卡组内每个 `fact:{id}:quality` 做 `MGET`，再过滤/排序），与 `limit` 无关；适合作者卡组约数千词条量级。

**错误：**

| 状态码 | 典型 `msg` |
|--------|----------------|
| **403** | `Not authorized to access this deck` |
| **400** | `max_score must be between 1 and 10` |
| **400** | `entry must be a non-negative integer` |
| **400** | `aspect must be text or audio` |
| **404** | `Deck not found` |
| **500** | `Error retrieving quality`、`Error retrieving deck`、`Error parsing deck data` |

### 质量统计

**接口：** `GET /api/decks/{id}/quality/stats`

**调用方：** **源**或**导入**卡组的所有者。

**用途：** QA 进度抬头（人工核验的方面/词条计数）与服务端存储的续读游标（`last_fact_id`）。计数由词条 entries 加已存质量算出；导入卡组上，entry 形态取自**钉住快照**。设计说明：[`fact-quality.md`](fact-quality.md)。

**GET — 成功（200）：**

```json
{
  "data": {
    "verified_aspects": 12,
    "total_aspects": 40,
    "verified_facts": 3,
    "total_facts": 10,
    "last_fact_id": "abc12345",
    "last_fact_updated_at": "2026-08-28T20:53:00Z",
    "cursors": { "0": "abc12345", "2": "def67890" }
  },
  "meta": { "msg": "ok" }
}
```

| 字段 | 含义 |
|-------|---------|
| `verified_aspects` / `total_aspects` | 人工/10 的可打分 text/audio 方面 vs 全部非空 text/audio 字段。仅卡组所有者（导入卡组还包括源作者）的签署计入；导入卡组的本地词条不计入 |
| `verified_facts` / `total_facts` | 全部可打分方面均已人工核验的词条 vs 至少有 1 个可打分方面的词条 |
| `last_fact_id` | 旧版卡组级 QA 续读游标；未设置时省略 |
| `cursors` | 按列续读映射（`"0"` → fact id）；为空时省略 |
| `last_fact_updated_at` | 游标上次写入时间（UTC RFC3339） |

QA 走查使用 `GET /api/decks/{id}/facts/ids?unverified_columns=0,2`：按升序只列出这些列中仍需可信人员人工校验的词条。其他审核者已校验并已提交给作者的字段（来自调用者以外的人的**未处理** `qa_review`，每次校验后即提交）也视为已覆盖，因此某位审核者校验后，该词条会从其他人的走查中移除；两位审核者同时停留在同一词条上时仍可能都看到它。作者忽略该请求后，这些词条会回到所有人的走查中。列索引超出卡组 `fields` → **400** `unverified_columns must be deck field indexes`。

**`PUT …/facts/{factId}/quality`** 成功时将该词条写入 `last_fact_id`（无需单独写 stats）。可选请求体 `columns` 会前进对应列的续读游标（仅向前）。游标为旧版客户端保留；新的 QA 走查改用上述 `unverified_columns` 列表。

**签署（`by`）：** 每个 `model: human` 方面都在 `by` 中保存签署人。PUT 时，原样回传未变更签署的已存 `by` 会保留它；其他人工方面会记为调用者。导入卡组上，源作者的签署在导入者 PUT 后仍保留。请求体省略或原样回传的他人签署始终保留；省略只会撤回调用者自己的签署。请求体重新签署或重新打分时，源卡组上的作者优先；导入者仅在该签署已失效时优先（不在该导入者未关闭的 `qa_review` 中，或已与作者内容不符）。每次新的人工签署还会保存服务端生成的、签署人所见内容的 `fingerprint`（忽略客户端传值）；回传的签署保留已存值。接受 `fact_add` / `fact_edit` 贡献或 `qa_review` 会以**贡献者**的用户名（`by`）签署其更改的内容，并在服务端生成的 `accepted_by` 中记录接受的作者（两者相同时省略；忽略客户端传值）；`by` 或 `accepted_by` 为卡组所有者时，该签署对其计入；编辑源词条会清除其更改的 text/audio 的签署。

| 状态码 | 典型 `msg` |
|--------|----------------|
| **403** | `Not authorized to access this deck` |
| **404** | `Deck not found` |
| **500** | `Error retrieving quality stats`、`Error saving quality stats` |

相关路由（细节见下方各小节）：

| 接口 | 方法 | 调用方 | 摘要 |
|----------|--------|-----|---------|
| `/api/decks/{id}/facts/{factId}/quality` | PUT | 卡组所有者（源或导入） | 整条替换质量记录。导入：仅钉住快照词条；索引按快照校验。任一方面 `model: human` 时设置 `verified_by`，并为每个人工方面设置 `by`。成功后推进卡组 QA `last_fact_id`（见 [质量统计](#质量统计)）。 |
| `/api/decks/{id}/facts/{factId}/quality` | GET | 卡组所有者 | 单条词条；无记录 **404**。源或导入。 |
| `/api/decks/{id}/facts/{factId}/quality` | DELETE | 源所有者 | 清除质量（缺失亦可）。 |
| `/api/decks/{id}/quality` | GET | 卡组所有者 | 本目录（再生队列）。源或导入。 |
| `/api/decks/{id}/contributions/facts/{factId}/edit` | POST | 导入所有者 | `fact_edit` — 冻结 overlay。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/add` | POST | 导入所有者 | `fact_add`。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/tags` | POST | 导入所有者 | `fact_tag_update`。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/templates` | POST | 导入所有者 | `template_add`。**201**。 |
| `/api/decks/{id}/contributions/facts/{factId}/report` | POST | 导入所有者 | `report`（不可 accept）。**201**。 |
| `/api/decks/{id}/contributions/deck-tags` | POST | 导入所有者 | `deck_tag_update`。**201**。 |
| `/api/decks/{id}/contributions/fields/rename` | POST | 导入所有者 | `field_rename`。**201**。 |
| `/api/decks/{id}/contributions/description` | POST | 导入所有者 | `description_edit`。**201**。 |
| `/api/decks/{id}/contributions/qa-review` | POST | 导入所有者 | `qa_review`：请作者采纳 QA 校验。**201**。 |
| `/api/decks/{id}/contributions` | GET | 源所有者 | 作者收件箱。查询：`status`、`type`、`reporter`、`fact_id`、`media_type`、`limit`、`offset`。 |
| `/api/decks/{id}/contributions/{contributionId}` | PATCH | 源所有者 | 状态 `open` / `resolved` / `dismissed`。 |
| `/api/decks/{id}/contributions/{contributionId}/accept` | POST | 源所有者 | 接受进工作副本（之后仍需 [发布](#发布卡组)）。 |
| `/api/decks/{id}/contributions/{contributionId}/qa-review` | GET | 源所有者 | `qa_review` 各项校验的实时状态。 |
| `/api/decks/{id}/contributions/{contributionId}/media/{attachmentId}` | GET | 源所有者 | 下载贡献附件字节。 |

贡献请求/响应示例：[导入 overlay 与贡献](#导入-overlay-与贡献)。错误：[质量错误](#质量错误) 与 [卡组共享](#卡组共享)（见 [错误响应参考](#错误响应参考)）。

### 词条质量

用于发现值得再生的内容（弱例句、差音频）的编辑分。不是学习内容，也不在发布快照中。**PUT** 为源或导入卡组所有者（导入：词条须在钉住快照中；entry 索引按快照校验）。**GET** / 列表：源或导入卡组所有者。**DELETE** 仍仅源所有者（导入 → **400** `fact quality is only available on source decks`）。列表/筛选：[质量目录](#质量目录)。设计说明：[`fact-quality.md`](fact-quality.md)。

各 entry 索引（`"0"`、`"2"`，…，对应词条 `entries` 位置）可为 `text` 和/或 `audio` 打分，`score` **1–10**（1 最差），`model`（`claude`、`elevenlabs`、`human` 等）。删除词条或卡组会删除其质量（从已发布卡组删除词条除外：导入者在同步前仍持有该词条，因此保留记录）；缩短 `entries` 会丢弃已不存在索引的分数。**PUT 整条替换**；服务器设置 `fact_id`、`updated_at` 与 `verified_by`（任一方面 `model: human` 时为 JWT 用户名；勿放在请求体）。成功时还将卡组 QA 续读游标（`last_fact_id`）设为该词条。可选 `columns`（entry 索引）将对应列的续读游标前进到该词条，仅向前 — 见 [质量统计](#质量统计)。空 `entries`、某索引缺少 `text`/`audio`、非规范键（`"02"`）、越界索引、空 `model`、或分数不在 1–10 → **400**。导入卡组上，钉住快照外的词条 → **400** `fact not in pinned snapshot`。

**接口：** `PUT /api/decks/{id}/facts/{factId}/quality`

```json
{
  "entries": {
    "0": { "audio": { "score": 1, "model": "elevenlabs" } },
    "2": {
      "text": { "score": 1, "model": "claude" },
      "audio": { "score": 3, "model": "elevenlabs" }
    }
  },
  "columns": [0, 2]
}
```

**响应 `200`：**

```json
{
  "data": {
    "quality": {
      "fact_id": "x9k2m4np",
      "entries": {
        "0": { "audio": { "score": 1, "model": "elevenlabs" } },
        "2": {
          "text": { "score": 1, "model": "claude" },
          "audio": { "score": 3, "model": "elevenlabs" }
        }
      },
      "updated_at": "2026-07-30T01:04:00Z"
    }
  },
  "meta": { "msg": "Quality updated successfully" }
}
```

**接口：** `GET /api/decks/{id}/facts/{factId}/quality` — 相同 `data.quality` 形状；`meta.msg` 为 `Quality retrieved successfully`。无记录时 **404** `Quality not found`。

**接口：** `DELETE /api/decks/{id}/facts/{factId}/quality` — `{ "data": { "fact_id": "x9k2m4np" }, "meta": { "msg": "Quality deleted successfully" } }`，即使无已存记录。

全卡组列表/筛选：[质量目录](#质量目录)。典型错误：[错误响应参考](#错误响应参考) 下的 [质量错误](#质量错误)。

### 贡献（与质量相关）

导入者**提交**路由使用**导入**卡组 id。作者**收件箱**路由使用**源**卡组 id。对词条的 overlay `PATCH`/`POST` **不会**创建贡献。

| 内部 `type` | 提交路由（导入 id） | 对质量的影响 |
|-----------------|--------------------------|-----------------------------|
| `fact_edit` | `POST …/contributions/facts/{factId}/edit` | 提案 overlay；作者可 **accept**。可选 `message`、`entry_index`。去重键 `fact_edit:{factId}`。 |
| `report` | `POST …/contributions/facts/{factId}/report` | 仅留言；**不可 accept**。服务端不去重。 |
| `qa_review` | `POST …/contributions/qa-review` | 接受时作者签署导入者内容一致的校验。每个导入者按 `qa_review` 去重。 |
| `fact_add` | `POST …/contributions/facts/{factId}/add` | 新本地词条。 |
| `fact_tag_update` / `deck_tag_update` / `template_add` / `field_rename` / `description_edit` | 见上方目录 | 结构/标签，非分数。 |

**`fact_edit`（QA 编辑）：** overlay 须存在且与快照不同。请求体不含 `entries` — 服务器将 overlay 冻结为 `proposed_entries`。完整示例：[词条编辑（当前 overlay）](#词条编辑当前-overlay)。

**`report`（QA 勿用此表示「已核验」）：** 请求体 `{ "message": "…" }`（必填）。递增 `reports` 并降低 `p_good`。完整示例：[仅留言举报](#仅留言举报)。

**收件箱：** `GET /api/decks/{sourceId}/contributions?type=fact_edit|report&reporter=…`。接受：`POST …/contributions/{id}/accept`（`report` 不可）。解决/驳回：`PATCH …/contributions/{id}`。完整示例：[作者贡献收件箱](#作者贡献收件箱)。

---

## 错误响应参考

所有 JSON API 错误使用同一结构——HTTP 状态码和字符串 `msg`。少数错误另带稳定的字符串 `code` 供客户端分支处理
（见 [需要邮箱验证](#需要邮箱验证)）：

```json
{ "msg": "Deck not found" }
```

成功响应则为 `{ "data": …, "meta": … }`（见 [响应示例速查](#响应示例速查)）。

> **权威来源：** `retentio-backend/api/`（`auth/`、`deck/`）中的 handler。本节反映当前后端；服务端变更时请对照 `helpers.Msg("…")` 与 `RespondWithException` 调用更新文档。
> **`msg` 为英文：** 后端返回的 `msg` 字符串均为英文（如下表所示）。客户端可直接展示或自行映射为中文 UI 文案。

### 共享建议

非导入卡组在平台签核人已验证的录音或更正后的句子与某张卡片匹配时，会得到一个合并的收件箱条目 `type: "shared_suggestion"`（id 为 `shared-{deckId}`，没有 `reporter`）。平台签核人在自己卡组上接受的签署视同其本人签署。音频已由平台签核人签署，或其签署已被卡组所有者接受的卡片，不会再收到其他录音的建议。所有路由仅限卡组所有者，使用**源**卡组 id，导入卡组会被拒绝。`{cid}` 必须是 `shared-{deckId}`。通用的 `POST …/{cid}/accept` 与 `PATCH …/{cid}` 对该类型返回 `400`。

| 方法 | 路径 | 用途 |
|------|------|------|
| `GET` / `PUT` | `/api/decks/{id}/shared-fields` | 读取或设置 `{"suggestions": bool}`（默认 `true`）。`false` 时不再产生新条目并隐藏该条目。 |
| `GET` | `/api/decks/{id}/contributions/{cid}/shared-suggestions?cursor=&limit=` | 分页返回未处理条目（默认 20，最大 50），含 `summary`（`open`、`accepted`、`dismissed`、`withdrawn`）与 `next_cursor`。签核人不再受信任的条目不显示。 |
| `GET` | `…/shared-suggestions/audio?fact_id=&label=&aspect=audio&side=before\|after` | 以流方式返回卡片当前录音或源卡组已发布的录音。 |
| `POST` | `…/shared-suggestions/accept` | 请求体按 scope：`{"scope":"entry","fact_id":"f1","label":"Word","aspect":"audio"}`（三项必填）、`{"scope":"fact","fact_id":"f1"}` 或 `{"scope":"all"}`。响应列出 `accepted`、`refreshed`（展示后已变化，未应用）、`withdrawn`、`failed`。 |
| `POST` | `…/shared-suggestions/dismiss` | 请求体相同。返回 `{"dismissed": n}`；该部分不会再提供同一内容。 |

预览项：`fact_id`、`label`、`aspect`（`audio` 或 `text`）、`kind`（`add`、`replace` 或 `correct`）、`signer`、`source_deck`、`source_deck_name`、`before`/`after`（`audio`、`text`），`correct` 另含 `translation`（其他列，接受后其签核会被移除）。接受时会把录音复制为本卡组的新媒体，写入带 `copied_from` 的签核人签核（当卡片文本与来源完全一致且尚无人签核时，一并复制来源的文本签核），并将卡组标记为已更新（未发布）。复制的签核不会使该卡片成为来源。

### HTTP 状态码

| 代码 | 含义 | 客户端建议处理 |
| ---- | ---- | -------------- |
| **400** | 错误请求 — 校验失败、JSON 格式错误、业务规则不满足 | 向用户展示 `msg`；修正请求 |
| **401** | 未授权 — JWT 缺失/无效/已撤销 | 跳转登录；清除本地 token |
| **403** | 禁止访问 — 已登录但无权限 | 展示 `msg`；勿在无权限变更时重试 |
| **404** | 未找到 — 卡组、词条、卡片、标签、媒体、用户、目录项 | 视为已删除或 ID 无效 |
| **409** | 冲突 — 资源重复或状态不允许 | 如用户名已占用、已发布卡组不可删、模板重复 |
| **413** | 请求体过大 — 媒体上传超限 | 压缩或拆分文件 |
| **415** | 不支持的媒体类型 | 使用支持的图片/音频/视频/JSON 格式 |
| **429** | 请求过多 — 例如频繁的密码或账号操作 | 稍后重试 |
| **500** | 服务器内部错误 | 稍后重试；记录 `msg` 便于排查 |
| **304** | 未修改 — 媒体下载（`If-None-Match`） | 使用本地缓存（无 JSON body） |
| **206** | 部分内容 — 媒体 Range 下载 | 使用返回的字节范围（无 JSON body） |

未注册的路由由路由器返回 **404**，通常**没有** JSON `{ "msg" }` body。

### 通用错误

以下错误常见于多个需认证的接口。

| 状态 | `msg` | 触发条件 |
| ---- | ----- | -------- |
| **401** | `Authorization token required` | 受保护接口缺少 `Authorization` 头 |
| **401** | `Invalid or expired token` | JWT 解析/校验失败 |
| **401** | `Token has been revoked` | token 已登出（黑名单） |
| **401** | `User not found` | JWT 中的用户名在 Redis 中不存在 |
| **400** | `Invalid request payload` | 请求体非合法 JSON 或结构错误 |
| **404** | `Deck not found` | 未知卡组 ID 或非当前用户所有 |
| **403** | `Not authorized to access this deck` | GET 他人卡组 |
| **403** | `Not authorized to modify this deck` | POST/PATCH/DELETE 他人卡组 |
| **403** | `Not authorized to delete this deck` | DELETE 他人卡组 |
| **403** | `Not authorized` | 共享相关接口，调用者非所有者 |
| **500** | `Error retrieving deck` | 读取卡组时 Redis/IO 失败 |
| **500** | `Error parsing deck data` | 存储中卡组 JSON 损坏 |

---

### 需要邮箱验证

以下接口需要已验证的邮箱。未验证的调用方收到 **403**
`{ "msg": "Email verification required", "code": "email_not_verified" }`；客户端应提供
[重发验证邮件](#重发验证邮件)。邮箱验证功能上线前创建的账户视为已验证。

- `POST /api/decks/{id}/publish`
- `POST /api/decks/{id}/contributions/facts/{factId}/edit`、`/add`、`/tags`、`/templates`、`/report`
- `POST /api/decks/{id}/contributions/deck-tags`、`/fields/rename`、`/description`、`/qa-review`

### 身份验证（`/auth/*`）

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `POST /auth/register` | **400** | `Invalid request payload` |
| `POST /auth/register` | **429** | `Please wait a minute before requesting another code`（仅 `send_code`） |
| | **400** | `Username, password, and email are required`、`Username must be between 2 and 32 characters`、`Username must not contain whitespace`、`Username must not contain @`、`Username may only contain letters, numbers, _ and -`、`Invalid email address`、`Password must be at least 8 characters`、`Password must not contain whitespace`、`Password must be at most 64 characters`、`Password is too long when encoded (contains too many multi-byte characters)` |
| | **409** | `Username already exists` |
| | **500** | `Error checking username`、`Error checking email`、`Could not hash password`、`Error serializing user data`、`Error creating user` |
| `POST /auth/login` | **400** | `Invalid request payload` |
| | **400** | `Username and password are required`、`Username must not contain whitespace` |
| | **401** | `Invalid credentials` |
| | **500** | `Error retrieving user data`、`Error parsing user data`、`Could not generate token` |
| `POST /auth/logout` | **401** | `Authorization token required`、`Invalid or expired token` |
| | **500** | `Error logging out` |
| `POST /auth/forgot-password` | **400** | `Invalid request payload`、`Email is required` |
| | **500** | `Error generating reset token`、`Error storing reset token` |
| `POST /auth/reset-password` | **400** | `Invalid request payload`、`Token and new password are required`、`Password must be at least 8 characters`、`Password must not contain whitespace`、`Password must be at most 64 characters`、`Password is too long when encoded (contains too many multi-byte characters)`、`Invalid or expired reset token`、`User not found for reset token` |
| | **500** | `Error validating reset token`、`Error retrieving user data`、`Error parsing user data`、`Could not hash password`、`Error serializing user data`、`Error resetting password` |

> **`POST /auth/forgot-password`** 在邮箱不存在时仍返回 **200**（防枚举）。该情况下无错误 body。同一邮箱每 60 秒最多发送一封重置邮件，重复请求同样返回 **200** 但不发送。**`POST /auth/resend-verification`** 同理。

| `POST /auth/verify-email` | **400** | `Invalid request payload`、`Token is required`、`Invalid or expired verification token`、`Invalid or expired code`、`User not found for verification token` |
| `POST /auth/verify-email` | **409** | `Username already exists; sign up again with another username`、`An account with this email already exists`（注册令牌） |
| `POST /auth/verify-email` | **429** | `Too many attempts. Try again later.`（注册验证码） |
| `POST /auth/resend-verification` | **400** | `Invalid request payload`、`Email is required` |

---

### 用户资料

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `GET /api/profile` | **404** | `User not found` |
| | **500** | `Error retrieving user profile`、`Error parsing user data` |
| `DELETE /api/profile` | **400** | `Invalid request payload`、`Password is required` |
| | **401** | `Invalid credentials` |
| | **404** | `User not found` |
| | **429** | `Too many delete attempts. Try again later.` |
| | **500** | `Error deleting account` |
| `PATCH /api/profile/email` | **400** | `Invalid request payload`、`Email and password are required`、`Invalid email address`、`New email matches current email` |
| | **401** | `Invalid credentials` |
| | **404** | `User not found` |
| | **429** | `Too many attempts. Try again later.` |
| | **500** | `Error changing email` |
| `PATCH /api/profile/display-name` | **400** | `Invalid request payload`、`Display name must be between 2 and 32 characters`、`Display name contains characters that are not allowed` |
| | **409** | `Display name is already taken` |
| | **429** | `Display name can be changed once every 7 days`（带 `Retry-After`） |
| | **500** | `Error updating display name` |

另受 [JWT 中间件错误](#通用错误) 约束。

---

### 卡组

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `POST /api/decks` | **400** | `Deck name is required` |
| | **400** | `fields must contain at least one column name` |
| | **400** | `each column name must be non-empty` |
| | **400** | `Rate is required and must be between 1 and 1000` |
| | **400** | `provide either tags or tag_ids, not both` |
| | **400** | `deck description contains invalid characters` |
| | **400** | `deck description must be at most 500 characters` |
| | **400** | `tag id is required` |
| | **400** | `maximum tags per deck reached` |
| | **400** | 标签名校验（`tag name is required`、`tag name contains invalid characters`、`tag name is too long`） |
| | **404** | `tag not found` |
| | **500** | `Error resolving deck tags`、`Error generating deck ID`、`Failed to marshal deck`、`Error creating deck`、`Error preparing deck media storage` |
| `PATCH /api/decks/{id}` | **400** | `Deck name is required` |
| | **400** | `Rate value must be between 1 and 1000` |
| | **400** | `invalid visibility` |
| | **400** | `cannot change visibility after publishing` |
| | **400** | `cannot change visibility on an imported deck` |
| | **400** | `cannot change fields on an imported deck` |
| | **400** | `cannot change name on an imported deck` |
| | **400** | `cannot change description on an imported deck` |
| | **400** | `Rate is required for imported deck updates` |
| | **400** | `deck description contains invalid characters` / `deck description must be at most 500 characters` |
| | **500** | `Error serializing deck data`、`Error loading cards for deck`、`Error rescheduling unseen cards`、`Error updating deck and cards`、`Error updating deck` |
| `DELETE /api/decks/{id}` | **409** | `published decks cannot be deleted` |
| | **500** | `Error loading facts for deck deletion`、`Error cleaning up tags`、`Error deleting deck`、`Error revoking import media grants` |
| `GET /api/decks`、`GET /api/decks/{id}` | **500** | `Error retrieving decks`、`Error retrieving deck data` |

---

### 卡组共享

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `GET /api/decks/catalog` | **500** | `Error listing catalog decks` |
| `GET /api/decks/catalog/{id}` | **404** | `Deck not found in catalog` |
| | **500** | `Error loading catalog deck` |
| `POST /api/decks/{id}/publish` | **400** | `first publish requires visibility public` |
| | **400** | `invalid visibility` |
| | **400** | `cannot change visibility after publishing` |
| | **400** | `cannot publish an imported deck` |
| | **403** | `Not authorized` |
| | **404** | `Deck not found` |
| | **409** | `no changes to publish` |
| | **500** | 其他发布失败（`msg` 为原始 `err.Error()`） |
| `GET /api/decks/{id}/publish-preview` | **400** | `publish preview is only available for source decks` |
| | **403** | `Not authorized` |
| | **404** | `Deck not found` |
| `POST /api/decks/import` | **400** | `source_deck_id is required` |
| | **400** | `maximum number of tags reached`、`maximum tags per deck reached`、`maximum fact tags per deck reached` |
| | **403** | `source deck is not importable`、`source deck has not been published`、`cannot import an imported deck`、`cannot import your own deck` |
| | **404** | `source deck not found` |
| | **409** | `deck already imported` |
| | **500** | 其他导入失败 |
| `GET /api/decks/{id}/updates` | **400** | `updates are only available for imported decks` |
| | **400** | `not an imported deck`、`source deck missing`、…（原始 `err.Error()`） |
| `POST /api/decks/{id}/sync` | **400** | `not an imported deck`、`invalid target version`、…（原始 `err.Error()`） |
| `POST /api/decks/{id}/contributions/…`（提交） | **400** | `overlay required: fact has no private overlay`、`overlay must differ from snapshot`、`fact_id must be in local_facts`、`add_tags or remove_tags is required`、`proposed_fields length must match pinned fields`、`message is required` 等 |
| | **403** | `Not authorized`、`contributions are only available on imported decks` |
| | **404** | `deck not found`、`fact not found`、`source deck not found` |
| `GET /api/decks/{id}/contributions` | **400** | `invalid type filter`、`invalid status filter` |
| | **403** | `Not authorized`、`contribution inbox is only available on source decks` |
| | **404** | `Deck not found` |
| `POST …/contributions/{id}/accept` | **400** | `report cannot be accepted`、`proposed_entries required to accept` 等 |
| | **404** | `contribution not found` |
| | **409** | `fact already exists` 等 |
| `PATCH …/contributions/{id}` | **400** | `invalid status` |
| | **404** | `contribution not found` |
| | **409** | `cannot reopen media-bearing contribution after cleanup` |

---

### 词条

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| | **400** | `Facts array is required` |
| | **400** | `Invalid operation. Supported: append, prepend, shuffle, spread.` |
| | **400** | `Deck rate must be at least 1 to add facts` |
| | **400** | `provide either tags or tag_ids, not both` |
| | **400** | `tag id is required` |
| | **400** | `maximum fact tags per deck reached` |
| | **400** | `maximum number of tags reached`、`maximum tags per deck reached` |
| | **400** | `at least one fact is required` |
| | **400** | `fact {i}: at least one entry is required` |
| | **400** | `fact {i}: at least one entry must have text, audio, image, video, or json` |
| | **400** | `template invalid` |
| | **400** | 标签名校验错误（规则同 `POST /api/tags`） |
| | **404** | `tag not found` |
| | **500** | `Error adding facts and cards`、`Error merging facts into deck` |
| | **400** | `at least one entry must have text, audio, image, video, or json` |
| | **404** | `Fact not found` |
| | **500** | `Error serializing fact data`、`Error rebuilding card template`、`Error retrieving cards`、`Error serializing card data`、`Error serializing deck data`、`Error updating fact` |
| | **404** | `Fact not found` |
| | **500** | `Error removing fact tags`、`Error removing fact from deck`、`Error retrieving cards`、`Error serializing deck data`、`Error deleting fact` |
| `GET /api/decks/{id}/facts`、`GET …/facts/{factId}` | **500** | `Error retrieving facts`、`Error retrieving fact tags`、`Error checking fact existence` |

---

标签 **名称** 校验（`POST /api/tags`、`PATCH /api/tags/{tagId}`，以及创建卡组/词条时的标签名）：

| 状态 | `msg` |
| ---- | ----- |
| **400** | `tag name is required` |
| **400** | `tag name contains invalid characters` |
| **400** | `tag name is too long`（最长 **50** 字符） |

### 标签接口

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `POST /api/tags` | **400** | `maximum number of tags reached`（每用户 1000 个） |
| | **409** | `tag name already exists` |
| | **500** | `Error checking tags`、`Error checking tag name`、`Error generating tag id`、`Error creating tag`、`Error serializing tag`、`Error saving tag` |
| `GET /api/tags` | **400** | `invalid used_on filter` |
| | **400** | `invalid unused filter` |
| | **400** | `unused is only valid with used_on=fact and deck_id` |
| | **400** | `used_on is required when deck_id is set` |
| | **400** | `deck_id is required when used_on is fact` |
| | **500** | `Error retrieving tags` |
| `GET/PATCH/DELETE /api/tags/{tagId}` | **404** | `tag not found` |
| | **409** | `tag name already exists`（PATCH 重命名） |
| | **500** | 各类 `Error retrieving/updating/deleting tag` |
| 卡组/词条标签 `PUT`/`DELETE` | **400** | `maximum tags per deck reached`（卡组 PUT） |
| | **400** | `maximum fact tags per deck reached`（词条 PUT） |
| | **404** | `Deck not found`、`Fact not found`、`tag not found` |
| | **500** | `Error associating tag`、`Error removing tag`、`Error loading tags`、… |

---

### 卡片

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `POST /api/decks/{id}/card` | **400** | `fact_id is required` |
| | **400** | `template is required (e.g. [[0],[1]] or [[1],[0]])` |
| | **400** | `invalid template: must be [[front indices], [back indices]] with disjoint indices in 0..{n-1} for this fact ({n} entries)` |
| | **400** | `template already exists for this fact` |
| | **400** | `Invalid operation. Supported: append, prepend, shuffle, spread.` |
| | **400** | `Deck rate must be at least 1 to add facts` |
| | **404** | `Fact not found` |
| | **500** | `Error parsing fact data`、`Error retrieving cards`、`Error generating card ID`、`Error merging card into deck`、`Error serializing card data`、`Error serializing deck data`、`Error adding card` |
| `GET /api/decks/{id}/card` | **400** | `mode must be due, ahead, again or unseen` |
| | **400** | `something went wrong, interval is 0 or negative, try delete fact id: {factId}`（仅在不带 `mode` 时） |
| | **404** | `Fact not found` |
| | **404** | `tag not found`（设置了 `tag_id` 查询参数时） |
| | **500** | `Card template invalid for fact`、`Error updating card in Redis`、`Error retrieving cards`、`Error retrieving facts`、`Error retrieving tag` |
| `PATCH /api/decks/{id}/card` | **400** | `card_id is required` |
| | **400** | `card_id must be a non-empty string` |
| | **400** | `Must include either "interval" or "hidden" field` |
| | **400** | `Cannot send both interval and hidden in the same request` |
| | **400** | `last_review is required with interval updates` |
| | **400** | `last_review is only valid with interval updates` |
| | **400** | `last_review must be a numeric unix timestamp` |
| | **400** | `last_review must be a whole number (unix timestamp)` |
| | **400** | `last_review must be a positive unix timestamp` |
| | **400** | `interval must be a number` |
| | **400** | `interval must be a positive number` |
| | **400** | `hidden must be a boolean` |
| | **400** | `Unsupported operation, supported operations: interval, visibility` |
| | **404** | `Card not found` |
| | **500** | `Error checking card membership`、`Error parsing card data`、`Error updating card` |
| `DELETE /api/decks/{id}/cards/{cardId}` | **404** | `Card not found` |
| | **500** | `Error checking card`、`Error deleting card` |
| `GET /api/decks/{id}/cards` | **404** | `tag not found`（设置了 `tag_id` 查询参数时） |
| | **500** | `Error retrieving cards`、`Error retrieving facts`、`Error retrieving tag` |
| `GET /api/decks/{id}/postpone`, `POST /api/decks/{id}/postpone` | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving deck`, `Error parsing deck data` |
| `GET /api/decks/{id}/postpone` | **500** | `Error retrieving cards` |
| `POST /api/decks/{id}/postpone` | **400** | `Invalid request payload` |
| | **400** | `steps must be at least 1` / `steps must be at most {max_steps}` |
| | **400** | `latest_review or queue_start is required` / `queue_start is required to skip this many steps` |
| | **400** | `postponed_at must be after latest_review` |
| | **409** | `Deck was reviewed or postponed since the preview` |
| | **500** | `Error postponing reviews` |
| `GET /api/decks/{id}/reviews/by-day` | **400** | `days must be between 1 and 366` |
| `GET /api/decks`、`GET /api/decks/{id}`、`GET /api/decks/{id}/cards`、`GET /api/decks/{id}/reviews/by-day` | **400** | `utc_offset must be between -720 and 840 minutes` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving deck`、`Error parsing deck data`、`Error retrieving review stats` |

> **成功（200）但无待复习卡：** `GET …/card` 可能返回 `"card": []`，`meta.msg` 为 `No cards in this deck` 或 `No cards found, please add some facts to your deck`，带 `mode` 时还可能为 `No cards due` 或 `No cards left in this mode` — **不是**错误。

---

### 媒体

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `POST /api/media` | **400** | `Invalid multipart form`、`Missing or invalid file field`、`deck_id is required`、`invalid client_id` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **409** | `client_id already in use` |
| | **413** | `File too large` |
| | **415** | `Unsupported media type`、`Invalid JSON document` 或 `unsupported media type: {mime}` |
| | **500** | `Media storage not configured`、`Failed to check client_id`、`Failed to verify deck`、`Failed to read file`、`Failed to generate ID`、`Failed to prepare media storage`、`Failed to store file`、`Failed to save metadata` |
| `GET /api/media`、`GET …/meta`、`GET …/{id}`、`DELETE …/{id}` | **400** | `version query parameter v is required when multiple import grants exist for this media` |
| | **403** | `Access denied` |
| | **404** | `Media not found`、`Media file not found` |
| | **500** | `Media storage not configured`、`Failed to list media`、`Failed to load media` |

---

### 质量错误

亦受 [通用错误](#通用错误)（JWT 中间件）约束。质量 GET/列表允许源与导入卡组所有者；质量 DELETE 对导入卡组返回 **400**；PUT 质量要求卡组所有者（源或导入）。

| 接口 | 状态 | `msg` |
| ---- | ---- | ----- |
| `PUT /api/decks/{id}/facts/{factId}/quality` | **400** | `Invalid request payload` |
| | **400** | `at least one entry is required` |
| | **400** | `entry "{i}": index must be a non-negative integer`（含非规范键如 `"02"`） |
| | **400** | `entry "{i}": index out of range for a fact with {n} entries` |
| | **400** | `entry "{i}": text or audio is required` |
| | **400** | `entry "{i}" text\|audio: score must be between 1 and 10` |
| | **400** | `entry "{i}" text\|audio: model is required` |
| | **400** | `fact not in pinned snapshot`（导入卡组；词条不在钉住清单） |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found`、`Fact not found` |
| | **500** | `Error retrieving fact`、`Error parsing fact data`、`Error serializing quality data`、`Error saving quality`、`Error checking fact existence` |
| `GET /api/decks/{id}/facts/{factId}/quality` | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found`、`Fact not found`、`Quality not found` |
| | **500** | `Error retrieving quality`、`Error parsing quality data`、`Error checking fact existence` |
| `DELETE /api/decks/{id}/facts/{factId}/quality` | **400** | `fact quality is only available on source decks` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found`、`Fact not found` |
| | **500** | `Error deleting quality`、`Error checking fact existence` |
| `GET /api/decks/{id}/quality` | **400** | `max_score must be between 1 and 10` |
| | **400** | `entry must be a non-negative integer` |
| | **400** | `aspect must be text or audio` |
| | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving quality` |
| `GET /api/decks/{id}/quality/stats` | **403** | `Not authorized to access this deck` |
| | **404** | `Deck not found` |
| | **500** | `Error retrieving quality stats`、`Error saving quality stats` |

贡献提交/收件箱错误见 [卡组共享](#卡组共享)。

---

### 客户端处理说明

1. **解析错误：** 将 `response.body` 解析为 JSON，用 `msg` 作为用户可见文案；若 body 非 JSON，回退到 HTTP 状态文本。
2. **401：** 清除本地 JWT 并返回登录。前端 `response_normalize_interceptor` 对 **401** 有特殊处理。
3. **重试：** 仅 **500** 与 transient 网络错误适合重试；**400**/**403**/**404**/**409** 需用户或数据侧修正。
4. **字符串匹配：** 优先匹配稳定子串（如 `contributions are only available on imported decks`），勿依赖每条 **500** 的完整文案（可能含内部细节）。
5. **动态 `msg`：** 部分错误嵌入 ID 或索引（如 `fact 2: …`、`try delete fact id: abc123`）。按前缀模式识别错误类型即可。

---

## 响应示例速查

| 接口                                          | 方法        | 响应结构                                                                                                                                             |
| --------------------------------------------- | ----------- | ---------------------------------------------------------------------------------------------------------------------------------------------------- |
| `/auth/register`                              | POST        | `{ "data": { … }, "meta": { "msg": "..." } }` — 见 [创建用户](#创建用户)                                                                             |
| `/auth/login`                                 | POST        | `{ "data": { "token", "expires" }, "meta": { "expires" } }`                                                                                          |
| `/auth/logout`                                | POST        | `{ "data": { "msg": "Logged out successfully" }, "meta": null }`                                                                                     |
| `/auth/forgot-password`                       | POST        | 已配置 Resend：`{ "data": { "msg" } }`；开发无 key：`{ "data": { "reset_token" }, "meta": { "expires_in" } }`                                          |
| `/auth/reset-password`                        | POST        | `{ "data": { "msg": "Password reset successfully" }, "meta": null }`                                                                                 |
| `/auth/verify-email`                          | POST        | `{ "data": { "msg": "Email verified successfully" }, "meta": null }`                                                                                 |
| `/auth/resend-verification`                   | POST        | `{ "data": { "msg" }, "meta": null }`（邮箱格式合法时恒为 200）                                                                                        |
| `/api/profile`                                | GET         | `{ "data": { 用户资料 }, "meta": { "msg" } }`                                                                                                        |
| `/api/profile`                                | DELETE      | `{ "data": { "msg": "Account deleted successfully", "username", "deleted_decks", "anonymized_published_decks" }, "meta": null }` |
| `/api/profile/email`                          | PATCH       | `{ "data": { "username", "email", "email_verified", "pending_email" }, "meta": null }` |
| `/api/profile/display-name`                   | PATCH       | `{ "data": { "username", "display_name" }, "meta": { "msg" } }` |
| `/api/decks`                                  | POST        | `{ "data": { "deck_id" }, "meta": { "msg" } }`                                                                                                       |
| `/api/decks`                                  | GET         | `{ "data": { "decks": [ … ] }, "meta": { "total", "msg" } }`                                                                                         |
| `/api/decks/{id}`                             | GET         | `{ "data": { 卡组 + 统计 }, "meta": { "msg" } }`                                                                                                     |
| `/api/decks/{id}`                             | PATCH       | `{ "data": { "deck_id" }, "meta": { "msg", "updated_at" } }`                                                                                         |
| `/api/decks/{id}`                             | DELETE      | `{ "data": { "deck_id" }, "meta": { "msg" } }`                                                                                                       |
| `/api/decks/{id}/facts/{op}`                  | POST        | 添加词条：body `facts[]` 每项可选 `tags`（名称）或 `tag_ids`（同条互斥）；`{ "data": { "fact_length", "fact_ids" }, "meta": { "msg" } }`（响应不含标签） |
| `/api/decks/{id}/card`                        | POST        | 为已有词条加卡：`{ "data": { "card_id" }, "meta": { "msg" } }`                                                                                       |
| `/api/decks/{id}/facts`                       | GET         | `{ "data": { "facts": [ … ] }, "meta": { "msg", "count", "has_more", "limit", "offset", "sort", "total" } }` — 默认 `limit` 50、`offset` 0、`sort` `id`                 |
| `/api/decks/{id}/facts/{factId}`              | GET         | `{ "data": { "fact": { …, "tags": [ … ] } }, "meta": { "msg" } }`                                                                                    |
| `/api/decks/{id}/facts/{factId}`              | PATCH       | `{ "data": { "fact_id" }, "meta": { "msg" } }`                                                                                                       |
| `/api/decks/{id}/facts/{factId}`              | DELETE      | `{ "data": { "fact_id" }, "meta": { "msg" } }`                                                                                                       |
| `/api/decks/{id}/facts/{factId}/quality`      | PUT         | `{ "data": { "quality": { "fact_id", "entries", "updated_at" } }, "meta": { "msg": "Quality updated successfully" } }` |
| `/api/decks/{id}/facts/{factId}/quality`      | GET         | 相同 `data.quality`；`meta.msg` `Quality retrieved successfully`；无记录时 **404** `Quality not found` |
| `/api/decks/{id}/facts/{factId}/quality`      | DELETE      | `{ "data": { "fact_id" }, "meta": { "msg": "Quality deleted successfully" } }` — 无记录时仍 200 |
| `/api/decks/{id}/quality`                     | GET         | `{ "data": { "items": [ { "fact_id", "entries", "updated_at" } ] }, "meta": { "msg": "ok", "effective_score"?, "total_entries", "has_more", "limit", "offset" } }` — 无 `count`/`total`；默认 `limit` 50、`offset` 0 |
| `/api/decks/{id}/quality/stats`               | GET         | `{ "data": { "verified_aspects", "total_aspects", "verified_facts", "total_facts", "last_fact_id"?, "last_fact_updated_at"?, "cursors"? }, "meta": { "msg": "ok" } }` — 见 [质量统计](#质量统计) |
| `/api/decks/{id}/card`                        | GET         | 可选查询 `tag_id`、`mode`。`{ "data": { "card": { id, fact_id, template, …, front[], back[] }, "urgency", "next_card"? }, "meta": { "msg", "more"?, … } }`——`next_card` 如有返回，为该 `mode` 顺序中的第二张卡片，不带 `mode` 时为紧急度第二高的卡片（含其自身的 `urgency`）；`more` 见 [学习模式](#学习模式) |
| `/api/decks/{id}/card`                        | PATCH       | 间隔：`{ "data": { "last_review", "due_date", "new_interval" }, "meta": { "msg" } }`；可见性：`{ "data": { "hidden_status" }, "meta": { "msg" } }` |
| `/api/decks/{id}/cards`                       | GET         | 可选查询 `tag_id`、`stats_only`。`{ "data": { "stats", "cards"? }, "meta": { "msg" } }` — `stats` 与 GET /api/decks/{id} 相同；`stats_only=true` 时省略 `cards` |
| `/api/decks/{id}/reviews/by-day`              | GET         | 可选查询 `days`（默认 7，最大 366）。`{ "data": { "days": [ { "day", "count" } ], "timezone": "UTC" }, "meta": { "msg": "ok" } }` — 见 [按日复习统计](#按日复习统计) |
| `/api/decks/{id}/cards/{cardId}`              | DELETE      | `{ "data": { "card_id" }, "meta": { "msg" } }`                                                                                                       |
| `/api/decks/{id}/postpone`                    | GET, POST   | `GET`：`{ "data": { "latest_review", "queue_start", "step_hours", "break_steps", "max_steps", "options" }, "meta": { "msg": "ok" } }`；`POST`：`{ "data": { "steps", "now" }, "meta": { "msg" } }` — 见 [推迟复习](#推迟复习) |
| `/api/decks/catalog`                          | GET         | `{ "data": { "decks": [ … ] }, "meta": { "msg", "count", "total", "limit", "offset", "has_more" } }` — 默认 `limit` 50、`offset` 0；可选 `query` |
| `/api/decks/catalog/{id}`                     | GET         | `{ "data": { "id", "name", "description", "owner", "fields", "published_version", "fact_count", "card_count", "deck_tag_names", "published_at", "import_count", "importer_count" }, "meta": { "msg" } }` — 单条目录记录；不可导入时 **404** |
| `/api/decks/import`                           | POST        | **201** — `{ "data": { "id", "source_deck_id", "source_version", "imported_at" }, "meta": { "msg" } }`                                               |
| `/api/decks/{id}/publish`                     | POST        | `{ "data": { "published_version", "visibility" }, "meta": { "msg": "published" } }`                                                                 |
| `/api/decks/{id}/publish-preview`             | GET         | `{ "data": { "published_version", "has_unpublished_changes", "facts", "media", "tags", … }, "meta": { "msg": "ok" } }` — optional `?detail=1` |
| `/api/decks/{id}/updates`                     | GET         | `{ "data": { "source_version", "latest_version", "added_facts", "removed_facts", "edited_facts", "media_changes", "card_template_changes", … }, "meta": { "msg" } }` — 见 [获取导入更新（差异）](#获取导入更新差异) |
| `/api/decks/{id}/sync`                        | POST        | 请求体可选 `target_version`、`decisions[]`；`{ "data": { "source_version" }, "meta": { "msg": "synced" } }` |
| `/api/decks/{id}/contributions/facts/…` 等    | POST        | **201** — `{ "data": { "contribution_id", "source_deck_id", "type", "status", … }, "meta": { "msg": "contribution submitted" } }` — 见 [导入 overlay 与贡献](#导入-overlay-与贡献) |
| `/api/decks/{id}/contributions`               | GET         | 作者收件箱：`{ "data": { "contributions": [ … ] }, "meta": { "msg", "count", "total", "limit", "offset", "has_more" } }` |
| `/api/decks/{id}/contributions/{cid}/accept`  | POST        | `{ "data": { contribution + "working_copy_updated", … }, "meta": { "msg": "contribution accepted" } }` |
| `/api/decks/{id}/contributions/{cid}`         | PATCH       | `{ "data": { contribution }, "meta": { "msg": "contribution updated" } }` |
| `/api/decks/{id}/contributions/{cid}/media/{aid}` | GET     | 二进制媒体字节（非 JSON） |
| `/api/tags`                                   | POST        | `{ "data": { "tag": { id, name, description } }, "meta": { "msg" } }` — **201**                                                                    |
| `/api/tags`                                   | GET         | `{ "data": { "tags": [ { id, name, description, deck_count, fact_count, used_on } ] }, "meta": { "msg" } }` — 可选 `used_on=deck`（含未使用）、`used_on=deck&deck_id`（仅该卡组）、`used_on=fact&deck_id`（可选 `unused=exclude`/`only`）；单独 `used_on=fact` → **400** |
| `/api/tags/{tagId}`                           | GET         | `{ "data": { "tag": { … } }, "meta": { "msg" } }`                                                                                                    |
| `/api/tags/{tagId}`                           | PATCH       | `{ "data": { "tag": { … } }, "meta": { "msg" } }`                                                                                                    |
| `/api/tags/{tagId}`                           | DELETE      | `{ "data": { "decks_untagged" }, "meta": { "msg" } }`                                                                                                |
| `/api/tags/{tagId}/facts`                     | GET         | `{ "data": { "facts": [ { "deck_id", "fact_id" }, … ] }, "meta": { "msg" } }`                                                                        |
| `/api/decks/{id}/tags/{tagId}`                | PUT, DELETE | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                   |
| `/api/decks/{id}/tags`                        | GET         | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                   |
| `/api/decks/{id}/facts/{factId}/tags/{tagId}` | PUT, DELETE | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                   |
| `/api/decks/{id}/facts/{factId}/tags`         | GET         | `{ "data": { "tags": [ … ] }, "meta": { "msg" } }`                                                                                                   |
| `/api/media`                                  | POST        | `{ "data": { id, owner, filename, mime, size, checksum, created_at }, "meta": { "msg" } }`                                                           |
| `/api/media`                                  | GET         | `{ "data": [ media, … ], "meta": { "count", "has_more" } }`                                                                                   |
| `/api/media/{id}/meta`                        | GET         | `{ "data": { id, owner, filename, mime, size, checksum, created_at }, "meta": { "msg" } }`                                                           |
| `/api/media/{id}`                             | GET         | 下载媒体（二进制）                                                                                                                                   |
| `/api/media/{id}`                             | DELETE      | `{ "data": { "msg": "media deleted" } }`                                                                                                             |

上文各节含完整 JSON 示例。

---

## 后续步骤

- 通过 **[卡组共享](#卡组共享概述)** 分享卡组（发布 → 导入 → overlay / 贡献 → 查看更新 → 同步）
- 使用 **[7. 质量](#7-质量)** 做编辑打分与 QA 续读游标
- 使用 **[标签](#4-标签)** 在卡组与词条维度整理内容
- 在 [卡片](#5-卡片) 中重复 **获取下一张最紧急卡片** 与 **复习卡片** 步骤以持续复习
- **离线同步** — 恢复联网后同步数据（规划中）
- **本地存储** — 缓存卡组与卡片供离线使用（规划中）
