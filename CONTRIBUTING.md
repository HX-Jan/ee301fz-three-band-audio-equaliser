# GitHub 协作指南

项目的正式分支是 `main`。任何人都能查看或克隆公开仓库。组员接受邀请后，可以推送个人分支并发起 Pull Request（PR）。仓库所有者 [@HX-Jan](https://github.com/HX-Jan) 通过 PR 合并正式分支的改动。`main` 的 GitHub 规则适用于直接推送和合并操作。

## 1. 邀请组员并确认账号

1. 仓库所有者在 [协作者设置](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/settings/access) 打开 **Add people**，搜索组员的 GitHub 用户名并发送邀请。
2. 组员用被邀请的账号打开通知或邀请链接并接受。公开仓库可以直接浏览，能浏览只说明具有读取权限。
3. 在 PowerShell 运行 `git --version`。使用 GitHub CLI 的组员也可运行 `gh auth status`，确认终端登录的是被邀请的账号。使用 Git Credential Manager 时，在首次推送弹出的 GitHub 页面用同一账号登录。

## 2. 克隆仓库并创建个人分支

已克隆的组员进入原目录，从 `git switch main` 开始。以下以成员 1 为例。

```powershell
git clone https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser.git
Set-Location ee301fz-three-band-audio-equaliser
git switch main
git pull --ff-only origin main
git switch -c member-1/audio-analysis
git status --short --branch
```

最后一条命令应显示 `## member-1/audio-analysis`。其他组员用各自的编号和模块命名分支。源码目录和计划入口见 [两周执行计划](docs/project-plan-2026-12-07-to-21.md)。

## 3. 在 MATLAB 验证后提交代码

1. 在自己的模块目录写代码。打开 MATLAB，把当前文件夹设为仓库根目录。
2. 用 `ver` 确认 Signal Processing Toolbox 已安装，再运行 `cfg = setup_project(); check_project_setup();`。按执行计划运行模块入口，记录输入、参数、关键输出和误差。共享参数、符号和测量口径见[工程约定](docs/project-conventions.md)。
3. 查看工作区改动，只暂存本次模块需要的文件。音频素材随提交提供出处和可公开使用的依据。课程手册、含个人信息的报告和账号凭据保存在各自的本地资料目录。

```powershell
git status --short
git diff -- src/audio-analysis
git add -- src/audio-analysis
git diff --cached --stat
git diff --cached --check
git commit -m "Add audio spectrum analysis"
git push -u origin HEAD
```

用自己的模块路径替换示例路径。若本次还需要提交明确属于本模块的测试输入或说明，使用 `git add -- <文件路径>` 单独暂存。成功推送后，GitHub 的分支列表里会出现个人分支。

## 4. 创建 PR 并根据反馈更新

1. 打开 [Pull requests](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/pulls)，选择 **New pull request**。
2. 将 **base** 设为 `main`，将 **compare** 设为自己的分支。检查 **Files changed**，确认改动范围和文件正确。
3. 点击 **Create pull request**。标题写清模块和改动。正文给出执行入口、使用参数、运行方式、主要结果和已知问题。实验图表可附在正文。
4. 有修改时，在原分支继续提交并运行 `git push`。GitHub 会把新提交自动更新到同一个 PR。
5. 若需要同步 `main`，先保存并提交当前工作，再在个人分支执行 `git fetch origin` 和 `git merge origin/main`。解决冲突、重跑受影响的实验，再推送个人分支。

PR 正文可以按以下顺序写。

- **实现内容**写清本次完成了哪个功能，对应执行计划中的哪一项。
- **复现步骤**给出 MATLAB 入口、依赖、输入和参数，以及运行后的预期现象。
- **验证结果**附上输出、图表、误差或实测耗时。写清仍需验证的内容。

## 5. 所有者审核和合并

1. 打开待合并的 PR，确认目标分支是 `main`。检查 **Files changed**，按正文说明复现关键信号处理或评测结果。
2. 核对通过后，由 `HX-Jan` 使用该 PR 的合并例外，选择 **Squash and merge**，让一次交付在 `main` 上对应一个提交。使用 GitHub CLI 时，可以在仓库目录运行 `gh pr merge 42 --squash --admin`。把 `42` 换成已审核的 PR 编号。这个权限只在 PR 合并时生效。
3. PR 页面显示 **Merged** 后，组员再次执行 `git switch main` 和 `git pull --ff-only origin main`，再为下一项任务开新分支。

| 遇到的问题 | 处理方式 |
| --- | --- |
| 推送个人分支时出现 `403` 或 `Permission denied` | 检查邀请状态、实际登录账号和 `git remote -v`，确认在向本项目仓库推送。 |
| 推送提示 `GH013` 或分支受保护 | 用 `git branch --show-current` 检查所在分支。若刚在本地 `main` 提交了改动，用 `git switch -c` 创建个人分支保留这些提交，再推送个人分支并发起 PR。 |
| PR 显示 `There isn’t anything to compare` | 确认 compare 是个人分支，该分支已推送且有相对 `main` 的新提交。 |
| PR 提示有冲突 | 在个人分支同步 `origin/main`，解决冲突并验证后重新推送。 |
