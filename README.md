# Zellij 自动 Tab 命名

当前目录不是 Git 仓库时，Tab 名称为目录名：

```text
documents
```

在 Git 仓库中，名称会附加当前分支；若处于 detached HEAD，则显示精确匹配的 tag，最后回退到短 commit ID：

```text
my-project [main]
my-project [v1.2.0]
my-project [a1b2c3d]
```

## 安装（zsh）

先赋予脚本执行权限：

```sh
chmod +x /path/to/zellij-script/zellij-tab-name.zsh
```

然后在 `~/.zshrc` 中加入：

```zsh
source /path/to/zellij-script/zellij-tab-name.zsh
```

重新打开 shell，或执行 `source ~/.zshrc`。此后每次显示提示符前都会更新 Tab 名，因此进入目录以及执行 `git switch`、`git checkout` 后都会自动反映最新状态。

也可以只运行一次，不安装 shell 钩子：

```sh
/root/code/zellij-script/zellij-tab-name.zsh
```

脚本在 Zellij 之外运行时会安静退出，不影响普通终端。

## 调试日志

如需排查偶发问题，可在 `~/.zshrc` 中、source 本脚本之前开启日志：

```zsh
export ZELLIJ_TAB_NAME_DEBUG=1
source /path/to/zellij-script/zellij-tab-name.zsh
```

默认日志路径为 `~/.local/state/zellij-tab-name/debug.log`。也可以通过
`ZELLIJ_TAB_NAME_LOG_FILE` 指定其他位置。日志包含更新时间、session、pane、
Tab 定位和重命名结果，不记录键盘输入或执行的命令。
