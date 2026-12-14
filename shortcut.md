# Emacs 快捷键速查

> 依据 `~/.emacs.d` 当前配置整理。
>
> - `C-` = Ctrl，`M-` = Alt，`S-` = Shift。
> - `C-c t g` 表示依次按 `C-c`、`t`、`g`。
> - 本文列出**本配置显式定义/覆盖的按键**，以及配置启用的主要包的常用入口；第三方包内部的完整键表可用 `C-h m`、`C-h b` 或 which-key 查看。
> - 「模式内」按键优先级高于「全局」按键。

---

## 1. 原生按键的改动（先看这一节）

`preload/basic.org` 全局解绑了以下默认键：

| 按键 | 当前状态 | 说明 |
|---|---|---|
| `C-b` | 未绑定 | 原来的 `backward-char` 被移除 |
| `C-o` | 未绑定 | 原来的 `open-line` 被移除 |
| `C-q` | 未绑定 | 原来的 `quoted-insert` 被移除（move mode 开启时可用，见第 14 节） |
| `C-t` | 未绑定 | 原来的 `transpose-chars` 被移除 |
| `C-v` | 未绑定 | 原来的 `scroll-up-command` 被移除 |
| `C-z` | 未绑定 | 原来的 `suspend-frame` 被移除（仍可用 `C-x C-z`） |
| `C-r` | 未绑定 | 原来的反向搜索被移除（用 `C-s` swiper） |
| `C-f` | **前缀键** | `C-f b` / `C-f s` / `C-f a` / `C-f p` |
| `C-p` | **git-gutter 上一处修改** | 不再是 `previous-line` |
| `C-n` | **git-gutter 下一处修改** | 不再是 `next-line` |

其它相关改动：

- 开启了 `global-visual-line-mode`：
  - `C-a` = 屏幕行首（`beginning-of-visual-line`）
  - `C-e` = 屏幕行尾（`end-of-visual-line`）
  - `C-k` = 删除到屏幕行尾（`kill-visual-line`）
- 上下行移动请用方向键 `↑` / `↓`（或 `M-x next-line` / `M-x previous-line`）。
- 字符前后移动请用方向键 `←` / `→`（`C-b` / `C-f` 已不可用；`C-f` 是前缀键）。

### 1.1 模态编辑：自建 `my-move-mode`

`evil-mode` 已于 2026-12-04 卸除，取代它的是自制的纯移动模式 `my-move-mode`（代码 `plugins/move.org`，
设计 `docs/superpowers/specs/2026-12-03-move-mode-design.md`）。
入口 `ESC` + `h j k l w e $ %`，只提供移动，不提供 operator / visual / search；
另有两个写键 `o` / `O`：在光标处开一行并回到打字态（设计 `docs/superpowers/specs/2026-12-11-move-mode-open-line-design.md`）。
完整按键表与影响面见第 14 节。

---

## 2. 搜索、选择与跳转

| 按键 | 命令 | 作用 |
|---|---|---|
| `M-x` | `helm-M-x` | 执行命令（helm 版） |
| `C-s` | `swiper` | 搜索当前文件 |
| `C-c a` | `counsel-ag` | 全项目 `ag` 搜索 |
| `C-c C-r` | `ivy-resume` | 恢复上一次 ivy 会话（见下方优先级说明） |
| `C-c o` | `ace-window` | 选择窗口 |
| `C-f b` | `helm-buffers-list` | 切换 buffer |
| `C-f s` | `helm-show-kill-ring` | 查看/选择 kill ring |
| `C-f a` | `helm-all-mark-rings` | 查看所有 mark ring |
| `C-f p` | `find-file-in-project` | 在项目内查找文件 |
| `M-,` | `xref-go-back` | 返回上一个跳转位置 |
| `M-.` | `xref-find-definitions` | 跳转到定义（C 模式下被 helm-gtags 覆盖） |

> `C-f` 是前缀键，单独按 `C-f` 不会执行 `forward-char`。

---

## 3. 项目与文件（Projectile / 文件）

### 3.1 Projectile：`C-c p` 前缀

| 按键 | 作用 |
|---|---|
| `C-c p f` | 项目内找文件 |
| `C-c p g` | 项目内找文件（dwim） |
| `C-c p d` | 项目内找目录 |
| `C-c p b` | 切换到项目 buffer |
| `C-c p p` | 切换项目 |
| `C-c p q` | 切换已打开的项目 |
| `C-c p k` | 杀掉当前项目所有 buffer |
| `C-c p a` | 添加已知项目（**覆盖了默认的 find-other-file**） |
| `C-c p t` | 实现文件 / 测试文件互跳 |
| `C-c p T` | 查找测试文件 |
| `C-c p e` | recentf 最近文件 |
| `C-c p F` | 在已知项目内找文件 |
| `C-c p D` | 在项目根打开 dired |
| `C-c p I` | 项目 ibuffer |
| `C-c p !` | 在项目根执行 shell 命令 |
| `C-c p &` | 在项目根异步执行 shell 命令 |
| `C-c p v` | 项目 VC 操作 |
| `C-c p r` | 项目内替换 |
| `C-c p o` | 项目内 multi-occur |
| `C-c p c` | 编译/运行/测试子菜单 |

`C-c p c` 子菜单里常用的有：

| 按键 | 作用 |
|---|---|
| `C-c p c c` | 编译项目 |
| `C-c p c r` | 运行项目 |
| `C-c p c t` | 测试项目 |
| `C-c p c .` | 运行当前点对应的测试 |
| `C-c p c i` | 安装项目 |
| `C-c p c p` | 打包项目 |
| `C-c p c o` | 配置项目 |

> 其余 `C-c p` 子键会在按下前缀时由 which-key 显示。

#### `C-c p` 其余顶层键（Projectile 默认）

| 按键 | 作用 |
|---|---|
| `C-c p ESC` | 在其它 buffer 中打开项目 buffer |
| `C-c p ←` / `→` | 上一个 / 下一个项目 buffer |
| `C-c p z` | 缓存当前文件 |
| `C-c p P` | Projectile dashboard |
| `C-c p H` | Projectile doctor |
| `C-c p W` | 切换 worktree |
| `C-c p v` | 项目 VC |
| `C-c p S` | 保存项目所有 buffer |
| `C-c p u` | 撤销上一次替换 |
| `C-c p R` | 替换预览 |
| `C-c p r` | 项目内替换 |
| `C-c p o` | 项目内 multi-occur |
| `C-c p m` | Projectile dispatch |
| `C-c p l` | 在指定目录中找文件 |
| `C-c p J` | 切换关联文件 |
| `C-c p j` | 按 kind 找文件 |
| `C-c p i` | 使项目缓存失效 |
| `C-c p E` | 编辑项目 dir-locals |
| `C-c p C` | 查找改动过的文件 |
| `C-c p ?` | 查找引用 |
| `C-c p A` | 添加已知项目 |

#### Projectile 子菜单

| 子菜单 | 常用按键 |
|---|---|
| `C-c p x`（运行） | `xe` eshell、`xs` shell、`xt` term、`xv` vterm、`xi` ielm、`xg` gdb、`xr` 运行项目、`x4` 在其它窗口 |
| `C-c p s`（搜索） | `sa` ag、`sr` ripgrep、`sg` grep、`ss` search、`sx` 引用、`st` TODO、`sR` 搜索预览、`sX` 正则预览 |
| `C-c p n`（兄弟项目） | `np` 切换、`nf` 找文件、`nb` 切 buffer、`ns` 搜索、`no` multi-occur、`nt` TODO |
| `C-c p w`（会话） | `ws` 保存、`wr` 恢复、`wS` 保存全部、`wR` 恢复全部、`wf` 忘记、`wb` 切 buffer |
| `C-c p B`（书签） | `Bs` 设置、`Bj` 跳转、`Bd` 删除 |
| `C-c p 4` / `C-c p 5` | 在其它窗口 / frame 打开：`f` 文件、`d` 目录、`p` 项目、`D` dired、`b` buffer、`g` dwim 文件、`j` 按 kind、`t` 实现/测试互跳、`a` 关联文件 |

### 3.2 其它文件入口

| 按键 | 作用 |
|---|---|
| `C-x g` | `magit-status`（Git 状态） |
| `F8` | 打开/关闭 Treemacs（Python 缓冲区被覆盖，见 Python 一节） |
| `C-f p` | `find-file-in-project` |

---

## 4. 编辑与窗口

| 按键 | 作用 |
|---|---|
| `C-c l` | 复制当前行（`copy-current-line`） |
| `C-c b` | 向前跳到指定字符（会提示输入字符） |
| `C-c f` | 向后跳到指定字符（会提示输入字符） |
| `C-c +` | 进入窗口高度调整：按 `+` 增高、`-` 降低，按其它键退出 |
| `C-c o` | `ace-window` 选择窗口 |

---

## 5. 版本控制

| 按键 | 作用 |
|---|---|
| `C-x g` | `magit-status` |
| `C-p` | git-gutter 上一处修改 |
| `C-n` | git-gutter 下一处修改 |

Magit 界面内常用默认键（未在配置中修改）：

| 按键 | 作用 |
|---|---|
| `s` | stage |
| `u` | unstage |
| `c` | commit |
| `P` | push |
| `F` | pull |
| `l` | log |
| `TAB` | 展开/折叠 |
| `q` | 退出 |

---

## 6. C / C++ 模式（`c-mode` / `c++-mode`）

这些是缓冲区局部键（`program-language/cpp.org`）：

| 按键 | 作用 |
|---|---|
| `C-c C-c` | `compile` 编译 |
| `C-c C-b` | `my-cmake-build` CMake 构建 |
| `C-c C-r` | `recompile` 重新编译 |
| `C-c C-x` | `my-cmake-run` 运行 |
| `C-c C-d` | `my-debug` 启动 GDB 调试 |
| `C-c C-k` | `my-cmake-clean` 清理 |
| `C-c C-g` | `my-cmake-generate-compile-commands` 生成 compile_commands.json |
| `C-c C-f` | `my-clang-format` 格式化 |

`c-mode` 下额外启用了 helm-gtags（注意：只挂到 `c-mode-hook`，`c++-mode` 不启用）：

| 按键 | 作用 |
|---|---|
| `M-.` | `helm-gtags-dwim` 跳转定义 |
| `M-,` | `helm-gtags-pop-stack` 返回 |
| `M-r` | `helm-gtags-find-symbol` 查找符号 |

> `c++-mode` 中 `M-.` / `M-,` 仍是 xref 的默认行为。

---

## 7. Python 模式

### 7.1 配置的按键

| 按键 | 作用 |
|---|---|
| `C-c t` | 打开 pytest transient 菜单 |
| `C-c t g` | 用 dape + debugpy 断点调试当前测试函数 |
| `C-c t P` | 用 cProfile 剖析当前测试函数 |
| `F8` | `python-yapf-region` 格式化（**覆盖了全局 F8 的 Treemacs**） |

### 7.2 Python 内置模式键（未修改，仍然可用）

| 按键 | 作用 |
|---|---|
| `C-c C-p` | 启动 Python REPL（`run-python`） |
| `C-c C-r` | 发送 region 到 REPL |
| `C-c C-e` | 发送当前语句到 REPL |
| `C-c C-j` | `imenu` |
| `C-c C-d` | `python-describe-at-point` |
| `C-c C-t` | 模板前缀：`c` class、`d` def、`f` for、`i` if、`m` import、`t` try、`w` while |

> 在 Python 缓冲区里，`C-c C-r` 是发送 region，不是全局的 `ivy-resume`。

### 7.3 pytest 菜单（`C-c t` 之后）

运行测试：

| 按键 | 作用 |
|---|---|
| `t` | 运行全部测试 |
| `r` | 重复上一次运行 |
| `x` | 只运行上次失败的测试 |
| `f` | 当前文件（自动找对应测试文件） |
| `F` | 当前文件（就是当前文件） |
| `m` | 选择多个文件 |
| `M` | 选择多个目录 |
| `d` | 当前函数（dwim） |
| `D` | 当前函数（非 dwim） |
| `g` | 断点调试当前函数 |
| `P` | 用 cProfile 剖析当前函数，输出 cumulative / tottime 排行 |

参数开关（在菜单中切换，再按运行键执行）：

| 按键 | 作用 |
|---|---|
| `-c` | color |
| `-q` | quiet |
| `-s` | 不捕获输出 |
| `-v` | verbosity |
| `--l` | 设置 log cli level |
| `--du` | 显示耗时 |
| `-k` | 按名称表达式过滤 |
| `-m` | 按 marker 表达式过滤 |
| `--dm` | 运行 doctest |
| `--nf` | 新测试优先 |
| `--sw` | stepwise |
| `--co` | 只收集，不运行 |
| `-l` | 显示局部变量（`--showlocals`） |
| `-p` | 失败时进入 pdb（`--pdb`） |
| `-x` | 首次失败即停止 |
| `-W` | 警告过滤 |
| `--ff` | 失败优先 |
| `--ft` | 完整 traceback |
| `--mf` | N 次失败后停止 |
| `--rx` | 运行 xfail 测试 |
| `--tb` | traceback 风格 |
| `--tr` | 每个测试开始前进入调试 |
| `-n` | 并行进程数（pytest-xdist） |
| `-f` | 失败后循环运行（looponfail） |

> `d` 的 treesit 版本当前被配置禁用（本 Emacs 构建没有 tree-sitter 支持），所以 `d` 使用经典解析路径。

### 7.4 性能剖析（`C-c t P`）

1. 光标停在测试函数内，按 `C-c t P`。
2. 命令用项目 `.venv/bin/python` 执行：

   ```
   python -m cProfile -o <临时文件>.prof -m pytest --no-cov --color=no '<file>::<test>'
   ```

3. 运行结束后在 `*pytest*` 缓冲区输出两份排行：
   - `== cumulative (top 30) ==`：累计耗时（包含子调用），用来找整体最慢的调用链
   - `== tottime (top 20) ==`：函数自身耗时，用来找自身最耗时的函数
4. 命令回显中会显示临时 `.prof` 文件路径，可继续用 pstats 分析：

   ```
   python -m pstats /tmp/pytest-profile-xxxx.prof
   ```

   进入后可用 `sort cumulative`、`stats 30` 等命令。
5. `--no-cov` 会关闭 pytest-cov，避免覆盖率统计干扰耗时数据，所以剖析输出里没有覆盖率报告。

> 简单测试的耗时主要来自 pytest/importlib 启动开销；剖析较重的测试更有参考价值。

---

## 8. Markdown 模式

| 按键 | 作用 |
|---|---|
| `C-c C-e` | `markdown-do`（`markdown-mode-map` 局部键） |

---

## 9. Org 模式

配置的全局键：

| 按键 | 作用 |
|---|---|
| `F9` | `org-agenda` |
| `F6` | 发布当前 Org 文件（`org-publish-current-file`） |

Org 常用默认键（未修改）：

| 按键 | 作用 |
|---|---|
| `C-c C-t` | 设置 TODO 状态 |
| `C-c C-s` | 安排日程 |
| `C-c C-d` | 设置 deadline |
| `C-c C-e` | 导出菜单 |
| `C-c C-c` | `org-ctrl-c-ctrl-c` |
| `C-c C-o` | 打开链接 |
| `C-c C-r` | `org-fold-reveal` |
| `TAB` / `S-TAB` | 折叠/展开 |
| `M-<down>` / `M-<up>` | 移动标题 |

> 在本配置的 Org 缓冲区中，`C-c a` 仍是 `counsel-ag`，`C-c l` 仍是复制当前行（Org 没有占用这两个键）。

---

## 10. 调试

### 10.1 入口

| 按键 / 命令 | 作用 |
|---|---|
| `C-c t g` | Python：断点调试当前测试函数（dape + debugpy） |
| `C-c C-d` | C/C++：启动 GDB（`my-debug`） |
| 鼠标左键点左侧 fringe/边距 | 切换断点（`dape-breakpoint-global-mode`） |

### 10.2 dape 调试会话（前缀 `C-x C-a`）

| 按键 | 作用 |
|---|---|
| `C-x C-a b` | 切换断点 |
| `C-x C-a B` | 删除所有断点 |
| `C-x C-a c` | 继续 |
| `C-x C-a n` | 下一行（step over） |
| `C-x C-a s` | 步入（step in） |
| `C-x C-a o` | 步出（step out） |
| `C-x C-a u` | 运行到指定位置（until） |
| `C-x C-a p` | 暂停 |
| `C-x C-a r` | 重启 |
| `C-x C-a f` | 重启当前栈帧 |
| `C-x C-a i` | 查看变量/栈帧信息 |
| `C-x C-a R` | 打开 REPL |
| `C-x C-a x` | 求值表达式 |
| `C-x C-a w` | 添加 watch |
| `C-x C-a l` | 日志断点 |
| `C-x C-a e` | 条件表达式断点 |
| `C-x C-a h` | 命中次数断点 |
| `C-x C-a F` | 函数断点 |
| `C-x C-a t` | 选择线程 |
| `C-x C-a T` | 选择会话 |
| `C-x C-a S` | 选择栈 |
| `C-x C-a >` / `C-x C-a <` | 栈帧下移/上移 |
| `C-x C-a m` | 内存查看 |
| `C-x C-a M` | 反汇编 |
| `C-x C-a D` | 断开并退出 |
| `C-x C-a K` | 杀掉调试会话 |
| `C-x C-a q` | 退出调试 |
| `C-x C-a d` | 手动选择配置并启动 dape |

---

## 11. 补全

### 11.1 Corfu 补全弹窗

| 按键 | 作用 |
|---|---|
| `RET` / `C-m` | 插入当前候选（`corfu-insert`） |
| `TAB` / `<tab>` | 下一个候选（`corfu-next`） |
| `<backtab>` | 上一个候选（`corfu-previous`） |
| `C-g` | 关闭补全 |
| `↓` / `↑` | 下一个 / 上一个候选 |
| `ESC n` / `ESC p` | 下一个 / 上一个候选（默认子菜单） |
| `ESC h` | 查看候选文档 |
| `ESC g` | 跳转到候选定义位置 |

### 11.2 Yasnippet

| 按键 | 作用 |
|---|---|
| `C-c y y` | 展开当前 snippet |
| `C-c y n` | 新建 snippet |

> `TAB` 在 `yas-minor-mode-map` 中被解绑，避免和补全/缩进冲突。

---

## 12. 按键优先级与已知冲突

- **模式内键覆盖全局键**：
  - Python 缓冲区：`F8` = `python-yapf-region`（不是 Treemacs）
  - Python 缓冲区：`C-c C-r` = 发送 region（不是 `ivy-resume`）
  - C/C++ 缓冲区：`C-c C-r` = 重新编译（不是 `ivy-resume`）
  - Org 缓冲区：`C-c C-r` = `org-fold-reveal`（不是 `ivy-resume`）
  - `c-mode`：`M-.` / `M-,` / `M-r` 被 helm-gtags 覆盖；`c++-mode` 不覆盖
- **`C-f` 是前缀键**，单独按无效；`C-b` / `C-f` 的字符移动功能已被移除。
- **`C-p` / `C-n` 被 git-gutter 全局占用**，上下行请用方向键。
- `C-c p` 是 Projectile 前缀，`C-x C-a` 是 dape 前缀；在 Python 缓冲区中，`C-c t` 打开 pytest transient 菜单。
- 延迟加载的包（helm、swiper、counsel、ace-window、git-gutter 等）在启动后约 1–2 秒才生效；刚启动时按 `M-x` 可能还是原生 `execute-extended-command`，按 `C-s` 可能还是 `isearch-forward`。
- **有 modal 层，但只接管字母写入**：`my-move-mode`（第 14 节）开启时接管 `a–z A–Z $ %` 的自插与 8 个 Meta 格；
  Treemacs / Magit / dired / Helm / Ivy / ibuffer / help / minibuffer / isearch / Corfu 补全里的字母键照旧。

---

## 13. 如何查看或修改按键

| 操作 | 方式 |
|---|---|
| 查看某个键当前绑定 | `C-h k` 然后按键 |
| 查看当前 buffer 的所有键 | `C-h b` |
| 查看某个命令的按键 | `C-h w` 然后输入命令名 |
| 查看某个模式的键 | `C-h m` |
| 查看某个 keymap | `M-x describe-keymap` |
| 前缀键提示 | which-key 已启用，按下前缀稍等即可看到可用键 |

配置中按键定义的位置：

| 文件 | 内容 |
|---|---|
| `preload/basic.org` | 原生键解绑、visual-line-mode |
| `preload/functions.org` | `C-c l` / `C-c b` / `C-c f` / `C-c +` |
| `postload/basic.org` | `M-,` |
| `plugins/helm.org` | `M-x`、`C-f b/s/a`、c-mode 的 helm-gtags 键 |
| `plugins/swiper.org` | `C-s`、`C-c C-r` |
| `plugins/counsel.org` | `C-c a` |
| `plugins/ace-window.org` | `C-c o` |
| `plugins/find-file-project.org` | `C-f p` |
| `plugins/git-gutter.org` | `C-p` / `C-n` |
| `plugins/projectile.org` | `C-c p` 前缀、`C-c p a` |
| `plugins/magit.org` | `C-x g` |
| `plugins/treemacs.org` | `F8` |
| `plugins/org.org` | `F6` / `F9` |
| `plugins/yasnippet.org` | `C-c y y` / `C-c y n` |
| `plugins/markdown.org` | Markdown `C-c C-e` |
| `postload/corfu.org` | Corfu 弹窗键 |
| `plugins/move.org` | move mode 入口、motion 与派发规则（第 14 节） |
| `program-language/cpp.org` | C/C++ 局部键 |
| `program-language/python.org` | Python `F8`、`C-c t`、pytest 调试、cProfile 性能剖析 |

---

## 14. move mode（自建纯移动模式 `my-move-mode`）

代码：`plugins/move.org`。只提供 vim 风格的**移动**：没有 operator（`d` / `y` / `c`）、
没有 visual state、没有 search（`/` `?`）。唯一的写操作是 `o` / `O` 开新行（见 14.3）。

### 14.1 入口与出口

| 按键 | 作用 |
|---|---|
| `ESC h`（即 `M-h`） | 进入 move mode 并向左 |
| `ESC l`（`M-l`） | 进入并向右 |
| `ESC j`（`M-j`） | 进入并向下 |
| `ESC k`（`M-k`） | 进入并向上 |
| `ESC w`（`M-w`） | 进入并前进一个词 |
| `ESC e`（`M-e`） | 进入并前进到词尾 |
| `ESC $`（`M-$`） | 进入并到行尾 |
| `ESC %`（`M-%`） | 进入并跳到匹配的括号 |
| `i` | 关闭 move mode（`i` 自身不会被插入） |
| `o` / `O` | 开新行并关闭 move mode（按完就能直接打字，见 14.3） |
| `C-q` | mode ON 时插入字面字符（逃生口） |

终端里 `ESC h` 与 `M-h` 落在同一个按键槽（实测），所以这 8 个 Meta 格被永久占用（见 14.4）。
计数照常，但**计数是 `M-N` 或 `C-u`，不是普通数字**：`M-5 j` = 下移 5 行、`M-3 M-h` = 向左 3 格、
`C-u j` = 4 行、`C-- j` = 反向一次。真终端实测：mode ON 的文本 buffer 里普通 `5` 仍是**自插一个 `5`**
（数字键归该 mode 的 local map 管，跟平时打字一样），写 `5j` 得到的是「插入 5、再下移一行」。

### 14.2 mode ON 时的按键行为

| 键 | 行为 |
|---|---|
| `h j k l w e $ %` | 8 个 motion（语义见 14.3） |
| `o` / `O` | 在当前逻辑行下方 / 上方开一行，并关闭模式（语义见 14.3） |
| `g` `g` / `G` | 文件级跳转：到首行 / 末文本行，**不**关闭模式（语义见 14.3） |
| 单按 `g` | 不写入、也不自插：记下「等第二个键」。第二个键照 move mode 的规矩 —— `g` `w` 仍是前进一个词、`g` `x` 被封锁。要真插一个 `g`：`C-q` `g` 或先按 `i` 退出 |
| 除 `o` / `O` / `g` / `G` 外的其它 `a–z` / `A–Z` | **不写入**，并提示一次「不写入（按 `i` 打字，`C-q` 插入字面字符）」 |
| `i` | 关闭模式 |
| `C-q` | `quoted-insert` |
| 数字、`C-u`、`C--` | 仍是 prefix argument |
| `C-s` `C-n` `C-p` `C-w` `C-r` `C-a` `C-e` `C-k` `C-f` `C-c p` `M-x` `M-b` … | 一切照旧（模式的 keymap 只碰 `a–z A–Z $ %` 与 `C-q`） |

modeline 出现 `<M>` 表示 mode ON。本机终端没有 DECSCUSR（改不了光标形状），只能靠这个标签分辨。

### 14.3 motion 语义（实测）

| 键 | 语义 |
|---|---|
| `h` / `l` | 左右一格，**不跨行**：停在逻辑行首 / 行尾（软折行的显示行边界不拦，vim 的 `l` 也是如此） |
| `j` / `k` | 上下一个**显示行**（长行折行时逐行走），并保留列 |
| `w` | 下一个词（或下一段标点）的起点，空白跳过，可跨行 |
| `e` | 落到当前词最后一个字符；已在词尾则落到下一个词尾 |
| `$` | 当前**文本行**的最后一个字符。屏幕行尾是 vim 的 `g$`，本模式不做 |
| `%` | 跳到匹配的括号；光标不在括号上时先向前找最近的括号；括号不配对则不动 |
| `o` | 当前**逻辑行**下方开一行，**抄该行前导空白**（tab 是 tab、空格是空格，不交给 major mode 重排），光标停在空白之后，然后关闭模式（modeline 的 `<M>` 消失） |
| `O` | 当前**逻辑行**上方开一行，其余同 `o`；原行整体下移、内容不动 |
| `g` `g` | 到文件**第一行**，保留列（vim 的 `gg`）。不关闭模式 |
| `G` | 到最后一个**文本行**，保留列。不是 `point-max`：实测 10 行文件里 `point-max` 是 trailing newline 之后的第 11 行（假空行），`G` 停在第 10 行 |

`o` / `O` 的计数当**行号**用（与 vim normal `o` 一致）：`M-5 o` = 先把光标放到第 5 行、再在其下方开一行；
`C-u o` = 第 4 行；无计数、`M-0 o`、`C-- o` = 当前行；行号超出文件长度就停在最后一行（不报错）。

`g` `g` / `G` 的计数同样当**行号**用：`M-3 g` `g` 与 `M-3 G` 都到第 3 行（实测真终端落点 (3 4)）；
无计数时 `gg` = 第 1 行、`G` = 末文本行；`C--` 与 `M-0` 按无计数处理。
行号超出文件长度时钳到 **buffer 末尾**（实测与 Emacs 自己的 `M-g g` / `goto-line` 一致；
若文件以换行结束，落在 trailing newline 之后的那一行，不是最后一个文本行 —— 只有**无计数**的 `G` 走「末文本行」）。
注意计数必须写 `M-N` / `C-u`：普通数字会被插进 buffer（见 14.1）。第二个 `g` 上没有计数，
计数在第一个 `g` 处捕获后转交给它（实测 `M-2 g` `g` 落 (2 4)）。
实测定过：空行、全空白行、无末尾换行的最后一行、空 buffer 都照 vim 语义；只读 buffer 里报
`buffer-read-only`、内容不动、模式也不退。

词边界随语法表浮动：`c-mode` 里 `-1` 算两个词，`fundamental-mode` 里算一个。

### 14.4 永久让位的 8 个 Meta 组合

| 键 | 原来的命令 | 替代 |
|---|---|---|
| `M-h` | `mark-paragraph` | `M-x mark-paragraph` |
| `M-j` | `default-indent-new-line` | `C-j`（electric-indent-mode 开启时是 `electric-newline-and-maybe-indent`，效果相同）或 `M-x split-line` |
| `M-k` | `kill-sentence` | `M-x kill-sentence` |
| `M-l` | `downcase-word` | `M-x downcase-word` |
| `M-w` | `kill-ring-save` | `M-x kill-ring-save`（`C-w` 仍是 `kill-region`） |
| `M-e` | `forward-sentence` | `M-x forward-sentence` |
| `M-$` | `ispell-word` | `M-x ispell-word` |
| `M-%` | `query-replace` | 正则版 `C-M-%`（`query-replace-regexp`）仍在 |

没被搬走的 Meta 格（实测）：`M-b` `M-f` `M-d` `M-q` `M-v` `M-y` `M-z` `M-x`、`M-g` / `M-s` 前缀。
且模式内键优先级更高，这些缓冲区里的同名 Meta 键照旧：`treemacs-mode-map` 的 `M-h` / `M-l`、
`dired-mode-map` 的 `M-$`、`magit-status-mode-map` 的 `M-w`、`ibuffer-mode-map` 的 `M-j`、
`ivy-minibuffer-map` 的 `M-j`。

### 14.5 让路（豁免）清单

以下上下文里字母键照原样，move mode 不拦截（实测）：minibuffer（swiper / helm / `M-x`）、
`isearch-mode`、Corfu 补全（`completion-in-region-mode`）、`dired-mode`、`treemacs-mode`、
`magit`、`ibuffer`、`help` 及其它 special 缓冲区。

豁免只让路单个按键，不会关掉模式：在 dired 里 `i` 归 dired 自己，
要关 move mode 请到普通缓冲区按 `i`，或 `M-x my-move-mode`。
同理 dired 的 `o`（`dired-find-file-other-window`）与 `O`（`dired-do-chown`）照旧归 dired；
`isearch` / Corfu 补全 / minibuffer 里按 `o` 就是往搜索串或补全串里输一个字母 `o`（实测）。

**`g` / `G` 也在让路名单里**（实测）：dired 的 `g` = `revert-buffer`、`G` = `dired-do-chgrp`；
magit 的 `g` = `magit-refresh`、`G` = `magit-refresh-all`；treemacs 的 `g` = `treemacs-refresh`。
证据不是 `last-command`（`call-interactively` 之后 `this-command` 仍是外层派发 lambda）而是模式自己的钩子：
dired 的 `dired-before-readin-hook` 与 magit 的 `magit-pre-refresh-hook` 真的跑了，且在这些 buffer 里
`my-move--decision` 对 `g` / `G` 返 `'through`。另外 `M-g` 前缀完整保留（`M-g g` 仍是 `goto-line`）。

让路靠两条规则（顺序在先）：豁免上下文 → `'through`；该键在当前 buffer 已是真实命令（不是自插）
→ `'through`。所以普通文本 buffer 里没人绑的 `g` / `G` 才会归 move mode。

---

> 本文只覆盖配置层显式设置的键和主要第三方包入口；Helm、Ivy、Magit、Treemacs、Org 等包的完整内部键表非常庞大，按上表方法在对应缓冲区中查询即可。
