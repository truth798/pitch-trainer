# Pitch Trainer

> A MoonBit toolkit for pitch analysis and vocal training.

Pitch Trainer 是面向声乐学习者的开源工具库。它不仅检测单声道音频的基频，还将检测结果转化成可解释的音准和稳定性反馈，帮助练习者发现问题。

## 核心功能

- **音高检测**：对归一化单声道 PCM 帧进行去直流处理、归一化自相关和峰值插值，估计约 60–1000 Hz 的基频。静音、过短、无效或周期性较弱的帧返回 `None`。
- **WAV 录音输入**：直接解析单声道 16 位 PCM WAV 文件字节，自动归一化，再进行分帧音准评估。
- **MIDI 目标音符**：使用标准 MIDI 音符编号并选择 A4 调音频率，例如 69 对应 A4。
- **音准评估**：计算相对目标音高的音分偏差，默认 ±10 cent 内为 in tune，也可自定义容差，正负偏差分别为 sharp 与 flat。
- **长音稳定性**：统计有效音高帧数、平均偏差、平均绝对偏差、音高波动范围及音准合格帧数。
- **练习对比**：对相同目标音高的两次练习，比较平均绝对偏差的改善量。

## 适用场景

1. 单音练习：判断音准偏高还是偏低。
2. 长音练习：同时观察波动范围和有效发声帧数。
3. 重复练习：比较同一目标音高的不同练习记录。

## 安装与运行

需要 [MoonBit 工具链](https://www.moonbitlang.com/download)，赛事版本要求为 `moonc >= 1.0.0-rc3`。

```bash
git clone https://github.com/truth798/pitch-trainer.git
cd pitch-trainer
moonc -v
moon check
moon build
moon test
moon run cmd/main
```

可运行示例位于 `cmd/main/main.mbt`，不需要任何外部音频文件。它生成一个 440 Hz 纯音 PCM 帧，并演示对频率序列的评价。

## 示例结果

在 GitHub Actions 上使用 `moonc v1.0.0-rc3` 的实际运行结果（摘录）：

```text
Pitch Trainer - A4 practice (440 Hz)
Detected test tone: 440.0227372130382 Hz
440 Hz: 0 cents (in tune)
445 Hz: 19.562174794920395 cents (sharp)
435 Hz: -19.785747346283244 cents (flat)
Unvoiced frame
Voiced frames: 3/4
Mean absolute error: 13.11597404706788 cents
Pitch spread: 39.34792214120364 cents
In-tune frames: 1
```

音分计算公式是：

$$c = 1200\log_2\left(\frac{f_{actual}}{f_{target}}\right)$$

绝对误差越小，代表整体更接近目标音高；波动范围越小，说明长音越稳定。静音帧不计入误差均值，但保留在总帧数中，不应只看平均误差。

## 库接口

在依赖中导入模块的根包 `truth798/pitch-trainer`，可在 `moon.pkg` 中给它设置别名：

```moonbit
import {
  "truth798/pitch-trainer" @pitch,
}
```

核心 API：

| 函数 | 用途 |
| --- | --- |
| `detect_pitch(samples, sample_rate)` | 从一帧归一化 PCM 样本检测基频（Hz） |
| `decode_pcm16_mono_wav(data)` | 读取 WAV 录音的字节，返回采样率与归一化样本 |
| `evaluate_wav(data, frame_size, target, tolerance)` | 直接对 WAV 字节进行评估 |
| `midi_to_hz(note, a4_hz)` | 将 MIDI 音符转换为频率 |
| `evaluate_note(frequencies, note, a4_hz)` | 对 MIDI 音符目标评估 |
| `feedback_with_tolerance(error, tolerance)` | 根据自定义容差给出反馈 |
| `evaluate_with_tolerance(frequencies, target, tolerance)` | 自定义容差的频率评估 |
| `evaluate_pcm_with_tolerance(samples, sample_rate, frame_size, target, tolerance)` | 自定义容差的 PCM 评估 |
| `cents_error(actual, target)` | 计算音分偏差，无效输入返回 None |
| `feedback(error)` | 返回 sharp、flat、in tune 或 invalid |
| `evaluate(frequencies, target)` | 分析连续频率，0 表示无声 |
| `evaluate_pcm(samples, sample_rate, frame_size, target)` | 将完整 PCM 序列切帧并评价 |
| `improvement(previous, current)` | 同一目标下平均绝对误差的改善量 |

```moonbit
fn main {
  match @pitch.cents_error(445.0, 440.0) {
    Some(error) => println(@pitch.feedback(error))
    None => println("Invalid pitch")
  }
}
```

`evaluate`、`evaluate_pcm` 及 `evaluate_wav` 返回 `PracticeReport?`。报告包含总帧数、有效帧数、平均偏差、平均绝对偏差、波动范围和音准合格帧数。

## 项目结构

- `pitch-trainer.mbt`：核心库
- `notes.mbt`：MIDI 目标音符转换
- `wav.mbt`：WAV PCM16 解码和评估
- `*_wbtest.mbt`：核心功能与输入格式测试
- `cmd/main/`：可运行示例
- `moon.mod`、`moon.pkg`：模块和包配置
- `.github/workflows/stable_check.yml`：持续集成
- `LICENSE`：MIT 许可证

## 测试及持续集成

GitHub Actions 自动执行 `moon check --deny-warn`、`moon build`、`moon test` 和示例运行。

0.2.0 的 18 组测试全部通过。除标准音、偏高偏低、无效频率、静音、长音稳定性、练习比较及分帧评估外，新增超出音域的误判回归、MIDI 目标、可调容差、正确及异常 WAV 格式、合成 WAV 录音端到端验证。

- [自动检查运行记录](https://github.com/truth798/pitch-trainer/actions/runs/52939449415)

## 范围与限制

这是一个可复用的 **单声道音准评估库**，不包含麦克风录制、复音或伴奏分离、实时 UI。调用者可提供单声道 16 位 RIFF/WAVE 字节（不支持压缩、立体声、浮点或其他位深），归一化至 [-1, 1] 的 PCM，或已检测的频率序列；支持 2–192 kHz 采样率和 8–32768 样本的帧（帧长必须能覆盖至少两个周期）。稳定性以音分范围衡量，不区分自然颤音与控制不稳。当前用可复现的合成纯音测试，真实人声与噪声下的效果仍待进一步验证。

## 开源协议与相关工作

MIT License。核心实现使用 MoonBit 标准库，无第三方运行时依赖。测试仅使用程序生成的单频测试信号，不包含任何私人录音或受版权保护的歌曲。

相关生态：[MoonBit](https://www.moonbitlang.com/)、[Mooncakes](https://mooncakes.io/)、[moondsp](https://mooncakes.io/docs/moonbitstack/moondsp)（相关信号处理库，本项目未复制其实现）。

## 发布状态

版本 **0.1.0 已发布至 Mooncakes**（2026-12-31）。仓库更新至 0.2.0，包含 WAV 解码、MIDI 音符目标、自定义容差和音域检测改进；0.2.0 发布待核验。

- [Mooncakes 包页面](https://mooncakes.io/docs/truth798/pitch-trainer)
- [GitHub 源码](https://github.com/truth798/pitch-trainer)

在另一个 MoonBit 项目中安装已发布的 0.1.0 基础版本（不包含上文 0.2.0 新增 API）：

```bash
moon add truth798/pitch-trainer@0.1.0
```

查询版本：

```bash
moon view truth798/pitch-trainer@0.1.0
```
