<img src="assets/icon.svg" width="64" height="64" alt="">

# CivGenesis

从原始部落到现代文明的六边形文明模拟游戏（macOS Apple Silicon，Godot 4.7）。

- 游戏设计：[docs/design/GDD.md](docs/design/GDD.md)
- 开发规则（Agent 必读）：[AGENTS.md](AGENTS.md)
- 当前计划（M1 MVP）：[docs/plans/mvp/README.md](docs/plans/mvp/README.md)
- 架构决策：[docs/adr/](docs/adr/)
- 已知问题与待办：[docs/backlog.md](docs/backlog.md)
- 全自主开发流程：[docs/process/AUTONOMOUS.md](docs/process/AUTONOMOUS.md)（启动提示词见 [PROMPTS.md](docs/process/PROMPTS.md) §0）
- 当前进度：[docs/STATUS.md](docs/STATUS.md)

## 快速开始

```bash
brew install --cask godot      # Godot 4.7.2
bash scripts/test.sh           # 单元测试（M1 完成后可用）
godot --path .                 # 开始游戏
```

Created in [T3 Code](https://t3.codes).
