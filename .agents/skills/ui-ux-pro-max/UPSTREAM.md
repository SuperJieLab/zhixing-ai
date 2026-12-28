# 上游来源

- 仓库：https://github.com/nextlevelbuilder/ui-ux-pro-max-skill
- 原路径：`.claude/skills/ui-ux-pro-max/`
- 取用 commit：`336a501bafa5d34c3d91f39b45d35636d410252b`（2026-12-28）
- 许可证：MIT，见同目录 `LICENSE`

本目录是上游 skill 的 vendored 副本（含 `data/`、`references/`、`scripts/` 原样文件）。
为接入「轻量代码工作流」只改了三处：

1. `SKILL.md` 存为 `SKILL.md.template`，安装时由 `install.py` 改名为 `SKILL.md`（与其它节点一致，避免被扫描成独立 skill）；
2. `description` 改为中英双语并收紧触发条件：只在新增/明显改动用户可见界面、且没有既有设计系统与用户指定风格时使用；
3. 正文开头加了「本工作流的启用条件」一段；其余上游正文未改。

更新上游时：替换本目录除了 `UPSTREAM.md` 以外的文件，重新落 `SKILL.md.template`，把上面的 description 与启用条件补回，再 bump VERSION、分发、同步已装项目。
