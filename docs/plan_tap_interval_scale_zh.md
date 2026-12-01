# 计划：点击间隔刻度尺完成复习

保留卡片背面的复习间隔刻度尺，但移除 **下一张** 按钮：在刻度尺上任意位置点击一次，即选中该间隔并提交复习。
调度公式、后端以及 `PATCH /api/decks/{id}/card` 均保持不变。

## 目录

- [原因](#原因)
- [当前行为](#当前行为)
- [交互方案](#交互方案)
- [颜色光谱](#颜色光谱)
- [边界情况](#边界情况)
- [对算法的影响](#对算法的影响)
- [实施步骤](#实施步骤)
- [不在范围内](#不在范围内)
- [待定问题](#待定问题)

## 原因

- 每张卡片只需点一次，而不是拖动 + **下一张**。
- 保留连续刻度：用户仍可在 `min` 与 `max` 之间选择任意间隔。
- 避免虚假精度：默认隐藏数字，用户凭感觉点击（颜色 + **难** / **易**）；按住即可查看精确数值。
- 比评分按钮改动更小：滑块、滑块标签和间隔公式都保持不变。

## 当前行为

`ReviewIntervalRange.fromTimestamps`（[review_interval_range.dart][range]）根据卡片的 `last_review` /
`due_date` 计算 `min` / `mid` / `max`（公式见 [api_zh.md](api_zh.md)"计算最小和最大间隔"）。

滑块（[deck_view_interval_slider_controls.dart][controls]）范围为 `min`–`max`（难 → 易，按秒线性，100 个刻度），
初始值为 `mid`。`onChanged` 通过 `requestDeckStudyIntervalSelected` 保存数值；**下一张** 通过
`requestDeckStudyNextCard` 提交并把卡片翻回正面。

## 交互方案

Flutter 的 `Slider` 本身就会把滑块移到点击位置，并在手指抬起时调用 `onChangeEnd`（点击和拖动都会触发）。因此：

- **点击轨道任意位置** → 滑块跳到该处 → 抬起时提交该间隔并显示下一张卡片。
- **点击滑块本身**（仍在 `mid`）→ 提交 `mid`，因此接受默认值也只需一次点击。
- **拖动** 仍然可用，抬起时提交。
- `onChanged` 在手势过程中持续更新 `selectedInterval`；`onChangeEnd` 负责提交。
- 正面保留 **显示答案**；背面移除 **下一张** 按钮。

**默认隐藏数字，按住时显示。** 静止时刻度不显示任何间隔：移除 **难** / **易** 下方的 `min` / `max` 标签（保留说明
文字），滑块为普通圆点。在 `onChangeStart`（手指按下）与 `onChangeEnd`（手指抬起）之间，滑块显示间隔标签，因此：

- 快速点击直接提交，不显示数字；
- 按住即可看到该位置的数值；拖动时实时更新；抬起即提交。

抬起总会提交，因此用户无法只查看数值而不提交；见待定问题中的撤销。

对于 `I` = 1 天的已到期卡片，刻度为 12 小时 → 4 天；`mid`（2 天）位于轨道约 43% 处。

## 颜色光谱

将轨道绘制为连续的色相渐变，让手指下的颜色直接表明所选含义：暖色 = 难（尽快复习），冷色 = 易（稍后复习）。

```text
min（难）                   mid（默认）                    max（易）
红 → 橙 → 黄            →   绿      →   青 → 蓝
0°                          120°                           220°   （色相）
```

- **按色相插值，而非 RGB。** `HSVColor.lerp` 会经过橙、黄、绿；从红到蓝的 RGB 插值中间会变成浑浊的紫褐色。
- **以 `mid` 为锚点分两段。** `min…mid` 为红 → 绿，`mid…max` 为绿 → 蓝。绿色停靠点位于
  `(mid − min) / (max − min)`，因此无论提前复习时 `mid` 落在哪里，"正常"始终与默认滑块位置对齐。
- **降低黄色亮度。** 降低其明度（或改用琥珀色），使轨道在浅色背景上仍清晰可读；深色模式下使用稍浅的颜色。
- **滑块跟随颜色。** 用当前值处的轨道颜色为滑块着色。
- **颜色不是唯一提示。** **难** / **易** 说明文字表明方向，按住可查看精确数值；红绿色盲用户可能把左半段看成
  一片，但蓝色一端仍然可以区分。
- **范围收缩：** 当 `min = max` 时，轨道整体显示为绿色。

## 边界情况

- **重复提交：** 提交进行中（`state.isLoading`）时禁用滑块（`onChanged: null`）。
- **范围收缩（urgency 0）：** [#102][fix] 之后范围为单点（`min = mid = max = I`）。组件为满足 Flutter 断言会把它
  放宽为 `min + 1`，因此提交前需把数值钳制到 state 中真实的 `min`/`max`；任意点击都提交 `I`。
- **空 / 无效窗口**（`min = max = 0`）：提交 `0`，与当前 **下一张** 提交的值一致。
- **无翻转控制器：** 保留现有回退路径（直接显示背面控件）。

## 对算法的影响

公式不变：刻度及其衰减保持不变，客户端仍只发送所选间隔。

- 在评审评分按钮方案时发现的两个范围 bug（提前展示的溢出卡片 urgency 为负，以及 urgency 0 时的
  `max = 4×min` 回退）已在 [#102][fix] 中单独修复，应先合并。
- 没有遗忘重置：左端仍为 0.5×，遗忘的 100 天卡片要 50 天后才再次出现（不在范围内）。

## 实施步骤

1. **控制组件** — 在 [deck_view_interval_slider_controls.dart][controls] 中新增 `onChangeEnd`：把数值钳制到
   `state.minInterval`/`state.maxInterval`，调用 `requestDeckStudyIntervalSelected`，再调用
   `requestDeckStudyNextCard` 和 `flipController?.showFront()`。加载中时将 `onChanged`/`onChangeEnd` 设为 `null`。
   背面不再渲染 **下一张** `AppButton`；正面保留 **显示答案**。
   - 静止时隐藏数字：移除 `min` / `max` 间隔 `Text`（保留 **难** / **易** 说明文字）。用本地 `pressed` 标志记录按压
     状态（`onChangeStart` 置位，`onChangeEnd` 清除）；仅在按压时使用 `_IntervalLabelThumbShape`，否则使用普通圆形滑块。
   - 验证：组件测试覆盖点击轨道某位置 → 提交的 `intervalSeconds` 正确；拖动 → 仅在抬起时提交一次；加载中禁用；
     范围收缩时提交 `I`；正面仅显示 **显示答案**；回退路径；静止时无间隔文字；按下后显示标签、抬起后消失。
2. **颜色光谱** — 新增纯函数 `intervalScaleColor(value, min, mid, max, brightness)`，以及基于它绘制渐变的自定义
   `SliderTrackShape`；`thumbColor` 也取自该函数。
   - 验证：为该函数编写单元测试（`min` 为红、`mid` 为绿、`max` 为蓝、两段中点、范围收缩、深色模式）；组件测试断言
     滑块颜色随数值变化。
3. **清理** — 若无其他引用，删除 en/zh/ja 中的 `next` ARB 键。
   - 验证：`flutter analyze` 无问题；grep 无残留引用。
4. **现有测试** — `test/screen/deck/deck_study_screen_test.dart` 中多处点击 `find.text('Next')`（约第 285、582、
   639、647、739–755 行）。改为点击滑块；这是有意的 UI 约定变更。
5. **检查** — `dart format`、`flutter analyze`、`flutter test`；改动代码 100% 覆盖。

预计规模：约 100–150 行生产代码加测试（交互约 40–80 行，颜色光谱约 60 行）。

## 不在范围内

- 修改调度公式或 `api.md`（后端不变）。
- 遗忘重置（"重来" → 300 秒）。
- 对数刻度（见待定问题）。
- 桌面端键盘快捷键。

## 待定问题

- 误触会立即提交：是否可以接受，还是需要短暂的撤销？
- 是否改为对数刻度，让 `mid` 位于视觉中心，并给短间隔更多空间？
- webapp 是否需要同步修改以保持一致（HeroUI `Slider` 支持 `onChangeEnd`）？

[range]: ../lib/features/deck_study/domain/value_objects/review_interval_range.dart
[controls]: ../lib/screen/deck/deck_widgets/deck_view_interval_slider_controls.dart
[fix]: https://github.com/otus-io/retentio-frontend/pull/102
