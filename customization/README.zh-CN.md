# 自定义版本维护说明

本仓库采用“上游镜像分支 + 长期自定义分支 + 短期功能分支”的维护方式。目标是持续吸收原作者更新，同时保留自己的改造历史，并把冲突限制在少量集成点。

## 分支与远程仓库

```text
upstream/main（原作者）
        │ 快进
        ▼
      main（只做上游镜像，不写自定义代码）
        │ merge
        ▼
custom/main（所有已完成的自定义能力）
        ▲
        │ merge
feature/*（一次一个功能的开发分支）
```

- `upstream`：原作者仓库 `https://github.com/2786886095/novelai-image-desktop.git`；已禁用推送地址，防止误推到作者仓库。
- `main`：仅跟踪 `upstream/main`，禁止直接开发。
- `custom/main`：长期维护的自定义版本，发布和后续开发均以它为基线。
- `feature/*`：每项改造从 `custom/main` 新建，完成验证后合并回来。
- `origin`：预留给你自己的 GitHub/Gitee 私有仓库或 Fork；当前未配置，避免误推到作者仓库。

建议尽快创建自己的远程仓库，然后执行：

```powershell
git remote add origin <你的仓库地址>
git push -u origin custom/main
```

## 日常开发

不要直接在 `main` 上修改。新功能使用独立分支：

```powershell
git switch custom/main
git switch -c feature/功能名称

# 开发、测试、分批提交

git switch custom/main
git merge --no-ff feature/功能名称
git push origin custom/main
```

一次提交只解决一个问题，尽量避免与功能无关的全文件格式化或大规模重命名。这会显著降低以后同步上游时的冲突面积。

## 同步原作者更新

先提交当前工作，确认位于 `custom/main`，再运行：

```powershell
.\customization\Sync-Upstream.ps1
```

脚本会依次：

1. 拒绝在错误分支或脏工作区中运行；
2. 获取 `upstream` 的分支和标签；
3. 以 `--ff-only` 更新本地 `main`；
4. 把 `main` 合并进 `custom/main`；
5. 使用锁文件重装依赖；
6. 运行类型检查、测试和生产构建。

只在明确知道依赖没有变化时使用 `-SkipInstall`。临时排查时可用 `-SkipValidation`，但准备提交或发布前应执行完整流程。

发生冲突时，脚本会停在 `custom/main` 的合并现场，不会丢弃任何改动：

```powershell
git status
# 编辑冲突文件并确认结果
git add <已解决的文件>
git commit
.\customization\Sync-Upstream.ps1 -SkipInstall
```

本仓库已启用 Git `rerere`，会记录你对相同冲突的解决方式；后续遇到相似冲突时，Git 可自动复用之前的处理结果。

## 自定义代码的隔离原则

后续改造时优先采用这些约定：

- 新增前端能力尽量放入 `src/custom/`，由上游组件中的少量入口接入。
- 新增 Electron 主进程能力尽量放入 `electron/custom/`，IPC 注册点保持轻薄。
- 将品牌、默认值、功能开关和外部服务地址集中到自定义配置模块，不散落硬编码。
- 能用适配器或包装器完成的改造，不直接复制整份上游组件。
- 对必须修改的上游文件保持小补丁，并在提交信息中说明原因。
- Token、用户数据、构建产物和本机配置不得提交到 Git。

这套方式不能消除所有冲突，但能保证自定义功能以独立提交长期存在；上游更新通过合并进入，而不是用新版本文件直接覆盖自定义代码。

## 发布自定义版本前

当前 `package.json` 的应用名称、`appId`、仓库地址和自动更新发布目标仍指向原作者。正式分发自己的版本前，应在单独提交中修改这些标识，并使用自己的更新源，避免与原版安装目录、用户数据或更新通道混淆。
