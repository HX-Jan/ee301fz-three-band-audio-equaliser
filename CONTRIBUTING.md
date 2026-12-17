# GitHub 协作指南

项目的正式分支是 `main`。任何人都能查看或克隆公开仓库。组员接受邀请后，可以推送个人分支并发起 Pull Request（PR）。仓库所有者 [@HX-Jan](https://github.com/HX-Jan) 通过 PR 合并正式分支的改动。`main` 的 GitHub 规则适用于直接推送和合并操作。

## 1. 邀请组员并确认账号

1. 仓库所有者在 [协作者设置](https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser/settings/access) 打开 **Add people**，搜索组员的 GitHub 用户名并发送邀请。
2. 组员用被邀请的账号打开通知或邀请链接并接受。公开仓库可以直接浏览，能浏览只说明具有读取权限。
3. 在 PowerShell 运行 `git --version`。使用 GitHub CLI 的组员也可运行 `gh auth status`，确认终端登录的是被邀请的账号。使用 Git Credential Manager 时，在首次推送弹出的 GitHub 页面用同一账号登录。

## 2. 从最新主分支开始

只有 `origin/main` 用于启动新任务。发布 ZIP、组员旧分支、早期 PR 和实验中的提交号仅供复现。初次使用先运行 `git clone https://github.com/HX-Jan/ee301fz-three-band-audio-equaliser.git`，再进入仓库。已有克隆的同学先用 `git status` 检查并保存自己的改动。以下以成员 1 的新任务为例，每项任务使用未占用的分支名。

```powershell
if (git status --porcelain) { throw '请先保存本地修改' }
git fetch origin main
if ($LASTEXITCODE) { throw '无法获取 main' }
git switch --no-track -c member-1/audio-review-r4 origin/main
if ($LASTEXITCODE) { throw '请检查分支名称和工作区' }
git rev-parse HEAD
```

若旧分支已有成果，先保留该分支。在新分支中只移植所需改动，例如单个独立提交可用 `git cherry-pick -x <提交号>`。不要把旧仓库整目录覆盖到新分支。若是仍在开发的当前 PR，在该分支保存修改后运行 `git fetch origin main`、`git merge origin/main`。手动处理冲突，复核主分支的新接口和数据，重跑测试。

## 3. 提交前检查

- 查看[七人交接表](docs/astra-team-handoff.md)。运行设计使用 [Astra 复验说明](docs/astra-design.md)。改动 DSP、GUI 或测试脚本时，附上同一版本的 MATLAB 与 SciPy 结果，分开说明自动、异机、真人证据。
- 保留公共 WAV 和历史实验文件。测量输出使用新目录，更新结果时单独标注提交号、版本及实验口径。含身份信息的报告、听评原表、录屏与回执留在组内。
- `git add` 只暂存目标文件，检查 `git diff --cached --stat` 和 `git diff --cached --check` 后再提交。下列命令检查**已提交**的分支，使用 Python 3.10 或更新版本，无第三方依赖。

```powershell
git fetch origin main
if ($LASTEXITCODE) { throw '无法获取 main' }
python -I scripts/check_version.py origin/main HEAD
if ($LASTEXITCODE) { throw '请先解决版本检查错误' }
git push -u origin HEAD
```

## 4. PR 与合并

1. 以 `main` 为目标创建 PR，按模板写明负责模块、验证命令和结果，标注历史材料来源。
2. 等待 **Astra version guard**。检查使用 PR 实际提交与目标提交，要求包含当前主分支，核对核心文件是否缺失、是否恢复主分支历史文件、是否存在同名 MATLAB 入口、关键调用是否齐全、原始 WAV 和存档实验是否被改写。只对 Git 内容做静态核对，不能代替 MATLAB 或听测。
3. 如果主分支推进，在 PR 分支合入最新 `origin/main` 后再次推送。若旧代码已被手动复制回来，单纯更新分支仍可能失败。逐个查看 `git diff origin/main HEAD -- <文件路径>`，保留当前实现，仅重新应用需要的修改。若有冲突，先解决冲突再重跑检查。
4. 仓库所有者核对目标提交、PR 最新提交、变更列表和对应实测结果。仅在同步且检查通过后选择 **Squash and merge**。如有新增提交，重新核对。合并后下一项任务从第 2 步新建分支。

GitHub 的版本检查和所有者合并权限分别生效。不要为解决旧分支问题改动规则或强制推送。遇到权限错误时核对登录账号、个人分支和 `git remote -v`。
