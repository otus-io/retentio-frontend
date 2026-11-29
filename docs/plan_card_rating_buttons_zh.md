# 计划：卡片评分按钮（1–5）

将卡片背面的复习间隔滑块和 **下一张** 按钮替换为五个评分按钮，标签为 `1 2 3 4 5`。**1 = 最简单，5 = 最难。**
点击评分后立即提交复习并显示下一张卡片。调度公式、后端以及 `PATCH /api/decks/{id}/card` 均保持不变。

## 原因

- 每张卡片只需点一次，而不是拖动 + **下一张**。
- 滑块的 100 个刻度暗示了用户无法分辨的精度（1.8× 与 1.9×）；五个等级已足够。
- 评分 **3** 让用户可以明确表示"中等难度"，并保持当前的默认间隔。

## 当前行为

`ReviewIntervalRange.fromTimestamps`（[review_interval_range.dart][range]）根据卡片的 `last_review` / `due_date`
计算区间（与 [api_zh.md](api_zh.md) 中"计算最小和最大间隔"的公式一致）：

- `I = max(300s, due_date - last_review)`，`urgency = (now - last_review) / I`
- 已到期或逾期（`urgency >= 1`）：`min = 0.5×I`，`mid = 2×I`，`max = 4×I`
- 提前复习（`urgency < 1`）：倍数线性收缩至 `1×`（例如 urgency 0.5 → 0.75× / 1.5× / 2.5×）
- 若 `max <= min`（urgency ≈ 0 或时钟偏差）：`max = 4×min`

滑块（[deck_view_interval_slider_controls.dart][controls]）范围为 `min`–`max`（难 → 易），初始值为 `mid`，
**下一张** 通过 `DeckStudyNextCardRequested` 提交 `selectedInterval`。

## 评分 → 间隔映射

基于现有的 `min` / `mid` / `max`；中间点取几何平均，因为间隔的感知是按倍数的。

| 评分 | 间隔 | 已到期卡片，`I` = 1 天 |
|------|------|------------------------|
| 1（最简单） | `max`（4×） | 4 天 |
| 2 | `√(mid·max)`（≈2.8×） | ≈2.8 天 |
| 3（中等） | `mid`（2×，当前默认值） | 2 天 |
| 4 | `√(min·mid)`（1×） | 1 天 |
| 5（最难） | `min`（0.5×） | 12 小时 |

边界情况：

- **urgency ≈ 0：** `min = mid = I`，`max = 4I` → 评分 3、4、5 都得到 `I`。暂时接受（见待定问题）。
- **空 / 无效窗口**（`min = max = 0`）：所有评分均为 `0`，与当前滑块提交的值一致。

## 实施步骤

1. **领域层** — 在 `ReviewIntervalRange` 中新增 `ratingIntervals`（5 个值，对应评分 1→5）。
   - 验证：在 `test/providers/review_interval_range_test.dart` 中为逾期、提前、urgency ≈ 0 和零窗口编写单元测试。
2. **状态 / bloc** — 在 `DeckStudyState` 中保存五个间隔，于 `_stateWithCard` 中设置。点击评分时依次发送
   `DeckStudyIntervalSelected(value)` 和 `DeckStudyNextCardRequested`；bloc 按顺序处理事件（`asyncMap`），
   无需新增事件。
   - 验证：bloc 测试断言提交的 `intervalSeconds` 等于所点评分对应的间隔。
3. **UI** — 在控制组件中，用一行五个 `AppButton` 替换滑块 + **下一张**。正面保留 **显示答案**。行两端保留现有的
   `loc.easy` / `loc.hard` 说明文字以表明方向（无需新增 ARB 字符串）。提交进行中时禁用按钮，避免重复提交。
   保留回退路径（无翻转控制器 → 直接显示背面控件）。
   - 验证：组件测试覆盖正面（仅显示答案）、背面（五个按钮）、点击 → 正确间隔并翻回正面、加载中禁用、回退路径。
4. **清理** — 删除孤立代码：`_IntervalLabelThumbShape`、`intervalLabelThumbPreferredSize` 及
   `test/screen/deck/deck_widgets/interval_label_thumb_shape_test.dart`；en/zh/ja 中的 `next` ARB 键（仅此组件使用）。
   - 验证：`flutter analyze` 无问题；grep 无残留引用。
5. **现有测试** — `test/screen/deck/deck_study_screen_test.dart` 中多处点击 `find.text('Next')`（约第 285、582、639、
   647、739–755 行）。改为点击评分按钮；这是有意的 UI 约定变更。
6. **检查** — `dart format`、`flutter analyze`、`flutter test`；改动代码 100% 覆盖。

预计规模：约 150–250 行生产代码加测试（低于 1000 行上限）。

## 不在范围内

- 修改调度公式或 `api.md`（后端和 webapp 不变）。
- 遗忘重置（"重来" → 300 秒）：评分 5 仍保留 `0.5×`，因此遗忘的长间隔卡片要过半个间隔才会再次出现。
- 逾期回忆奖励；按卡片记录难度 / 易度因子。
- 桌面端 `1`–`5` 键盘快捷键。

## 待定问题

- 是否将组件 / 文件重命名为 `DeckViewRatingControls`（需修改 `deck_view_body.dart`）？
- 保留两端的"简单 … 困难"说明文字，还是只显示数字？
- urgency ≈ 0：接受重复间隔，还是回退为固定倍数（0.5 / 1 / 2 / 2.8 / 4 × `I`）？
- webapp 是否需要同步修改以保持一致？

[range]: ../lib/features/deck_study/domain/value_objects/review_interval_range.dart
[controls]: ../lib/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart
