# ADR-0001：使用 Godot 4.7 + GDScript

- 状态：Accepted（2026-12-12，负责人确认）
- 日期：2026-12-12

## 背景
目标平台是 Apple Silicon Mac 的 2D 策略游戏，开发由使用 DeepSeek-V4.1-Flash 的自主 Agent 团队完成。需要：原生 arm64、免费、能无头运行测试、文本格式的项目文件（便于 Agent 读写和审查）。

## 决定
使用 Godot 4.7.2（Homebrew：`brew install --cask godot`，命令行 `godot`）与 GDScript。

## 备选方案
- **Unity**：生态大，但编辑器重、场景/预制体是难以手改的序列化格式，授权条款变动多。
- **Rust + Bevy**：性能好，但 API 迭代快，Flash 级模型的训练数据容易过时，编译慢。
- **Web + Tauri**：上手快，但游戏渲染、输入需要大量自建。

## 后果
- 正面：`godot --headless` 可以跑测试和冒烟；GDScript 文本可读；内置 FastNoiseLite 做地形。
- 负面：GDScript 的若干陷阱必须写进 AGENTS.md（运行时错误不会让测试失败、`:=` 不能推断 Variant 类型等）。
- 锁定版本：所有命令与结论基于 4.7.2。升级引擎版本须新开 ADR。
