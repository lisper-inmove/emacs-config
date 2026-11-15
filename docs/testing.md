# 调试 / 测试 快捷键

调试后端是 **dape + codelldb**（和 nvim 侧用的是同一个 codelldb），
测试仍走 GoogleTest / ctest。所有条目都在本机实测确认过
（Emacs 29.4 + eglot/clangd + dape 0.27.1 + codelldb 1.12.3）。

> **Python 项目**看「十一、Python（pytest）」那一节；
> 「四、断点」「五、执行控制」「六、看运行时状态」「七、面板里的键」是 dape 通用的，
> C++ 和 Python 调试时**同一套键**。

## 这些键定义在哪

| 类别 | 来源 | 改法 |
|---|---|---|
| C/C++ 的 `C-c C-t` / `C-c C-v` / `C-c C-y` / `C-c C-d` / `C-c C-m` / `C-c C-b` / `C-c C-r` | 自己的配置 | 改 `program-language/cpp.org` |
| Python 的 `C-c C-t` / `C-c C-v` / `C-c C-r` / `C-c C-y` / `C-c C-m` | 自己的配置 | 改 `program-language/python.org` |
| `C-x C-a <字母>` 整组（断点、单步、面板…） | dape 内置（`dape-key-prefix`，默认就是 `C-x C-a`） | 不是我们的代码；要改就在对应 .org 里覆盖 |
| dape 各面板里的键 | dape 内置 | 同上 |

> `*.el` 是启动时从 `*.org` 生成的产物，**只改 `.org`**。

## 生效范围

| 生效范围 | 键 |
|---|---|
| **任意 buffer**，任何时候（dape 加载时就装好了） | `C-x C-a <字母>` 全部 |
| **C++ buffer（.c/.cpp）**，任何时候 | `C-c C-y` `C-c C-d` `C-c C-m` `C-c C-t` `C-c C-v` `C-c C-r` `C-c C-b` |
| **Python buffer（.py）**，任何时候 | `C-c C-t` `C-c C-v` `C-c C-r` `C-c C-y` `C-c C-m` |
| **dape 面板**（`*dape-info …*` / `*dape-repl*`） | 见「七、面板里的键」 |
| **鼠标**（在 C++ buffer 的左边距/fringe 上） | 左键断点 / 中键条件断点 / 右键日志断点 |

`C-x C-a` 那组随时可用；不过**断点可以随时下**（下断点不需要会话），
而"继续/单步"这类要等会话起来——没会话时按会提示没有调试连接。

## 一、测试

| 键 | 命令 | 作用 |
|---|---|---|
| `C-c C-t` | `my-gtest-run` | 编译并跑**光标处**的测试 |
| `C-u C-c C-t` | 同上 | 总是弹选择器（见下）|
| `C-c C-v` | `my-gtest-run-all` | ctest 跑**全部**（当前 110 个）|
| `C-u C-c C-v` | 同上 | 跳过 24 个 OpenCV GUI 测试（跑 86 个）|
| `C-c C-r` | `recompile` | 不重新编译，直接重跑上一条命令 |
| `C-c C-b` | `my-cmake-build` | 单独构建 |

**测试选择器**（对应 nvim 侧的 `<leader>tg`）：光标不在任何 `TEST` 宏里时，
（或带前缀参数时）弹出补全列表，除所有用例名外还有两项：

- `▶ 全部测试`
- `⌨ 手输 gtest_filter`（支持 `*` 通配，默认 `*`）

`C-c C-t` 失败的输出走 compilation 缓冲区，`file:line: Failure` 那行用 `M-g n` /
`M-g p` 跳到源码。

## 二、启动调试

| 键 | 命令 | 作用 |
|---|---|---|
| `C-c C-y` | `my-gtest-debug` | **调试光标处的测试**；`C-u C-c C-y` 弹选择器 |
| `C-c C-d` | `my-debug` | 调试构建目录里的可执行程序（`build-Debug/LearnCPP`）|

两者都会**先编译**（测试走 `--target LearnCPP_Test`），编译成功才起会话；
会话由 dape 启动 codelldb（`--port` 模式）来驱动被测程序。

## 三、退出调试

| 键 | 命令 | 作用 |
|---|---|---|
| `C-c C-m` | `my-debug-quit` | **结束调试会话**（dape 起的、gdb-mi 起的都能收）|

没有会话时按它会提示「当前没有调试会话」。

## 四、断点

在**源码 buffer** 里按。

| 键 | 命令 | 作用 |
|---|---|---|
| `C-x C-a b` | `dape-breakpoint-toggle` | **加/删断点**（主力键）|
| `C-x C-a B` | `dape-breakpoint-remove-all` | 删掉所有断点 |
| `C-x C-a e` | `dape-breakpoint-expression` | **条件断点**（写表达式，如 `i == 3`）|
| `C-x C-a l` | `dape-breakpoint-log` | **日志断点**（`{}` 里可插值，不中断程序）|
| `C-x C-a h` | `dape-breakpoint-hits` | 命中次数条件（第 N 次才停）|
| `C-x C-a F` | `dape-breakpoint-function` | 函数断点（按函数名，不用先打开文件）|

**鼠标**（`dape-breakpoint-global-mode` 已开）：在**左边距 / fringe** 上
**左键**切普通断点、**中键**条件断点、**右键**日志断点。

实测记录：在 `test_001.cc:27` 下断点后起 codelldb 会话，
栈顶是 `cvtest::tester::Tester_MS_Move_Tester_Test::TestBody() of test_001.cc:27`，
`*dape-info Scope*` 里能看到 `this` / `s` / `s0` / `s1`。
（`TEST_F` 那种宏行也可以直接下断点，落点会在宏展开后的函数里。）

## 五、执行控制

| 键 | 命令 | 作用 |
|---|---|---|
| `C-x C-a c` | `dape-continue` | 继续 |
| `C-x C-a n` | `dape-next` | 单步**跳过**（step over）|
| `C-x C-a s` | `dape-step-in` | 单步**进入**（step into）|
| `C-x C-a o` | `dape-step-out` | 单步**跳出** |
| `C-x C-a u` | `dape-until` | 运行到光标所在行 |
| `C-x C-a p` | `dape-pause` | 暂停 |
| `C-x C-a r` | `dape-restart` | 重启会话 |
| `C-x C-a f` | `dape-restart-frame` | 重跑当前栈帧 |
| `C-x C-a <` / `C-x C-a >` | `dape-stack-select-up/down` | 栈帧上/下 |

## 六、看运行时状态

| 键 | 命令 | 作用 |
|---|---|---|
| `C-x C-a i` | `dape-info` | 打开/关闭信息面板（作用域、栈、断点、线程…）|
| `C-x C-a R` | `dape-repl` | 打开 REPL（可直接敲 lldb 表达式）|
| `C-x C-a x` | `dape-evaluate-expression` | 求值光标处的表达式 |
| `C-x C-a w` | `dape-watch-dwim` | 把光标处的变量加进监视窗口 |
| `C-x C-a m` | `dape-memory` | 内存视图（hexl）|
| `C-x C-a M` | `dape-disassemble` | 反汇编 |
| `C-x C-a t` / `T` / `S` | 选线程 / 会话 / 栈 |

## 七、面板里的键

**变量/作用域面板**（`*dape-info Scope*`）：
`e` 展开/收起 ／ `=` 修改变量值 ／ `m` 看它的内存 ／ `b` 下数据断点 ／ `W` 加进监视

**监视面板**（`*dape-info Watch*`）：同上，另有 `C-x` 进入编辑模式

**断点面板**（`*dape-info Breakpoints*`）：
`RET` 跳到该断点（或切换）／ `e` 编辑日志断点 ／ `d` 删除 ／ `D` 禁用

**栈 / 线程 / 模块面板**：`RET` 选中（栈帧会跳到源码、线程会切换当前线程）

**REPL**（`*dape-repl*`）：直接敲 lldb 命令；也可以敲内置命令 `debug` `next`
`continue` `pause` `step` `out` `up` `down` `threads` `stack` `breakpoints`
`scope` `watch` `eval` `restart` `kill` `disconnect` `quit`。

## 八、最小抄写版

```
C-c C-t          跑光标处测试          C-x C-a b        加/删断点
C-u C-c C-t      弹测试选择器          C-x C-a c        继续
C-c C-v          跑全部(跳过 GUI)      C-x C-a n/s/o    跳过/进入/跳出
C-c C-y          调试光标处测试        C-x C-a e        条件断点
C-c C-d          调试可执行程序        C-x C-a i        信息面板
C-c C-m          退出调试              C-x C-a R        打开 REPL
C-c C-r          重跑上一条命令
```

## 九、旧键对照（以前用 gdb-mi / GUD 时）

| 旧（GUD） | 新（dape） | 作用 |
|---|---|---|
| `C-x C-a C-b` | `C-x C-a b` | 断点（少按一个 Ctrl）|
| `C-x C-a C-d` | `C-x C-a b`（再按一次）| 删断点 |
| `C-x C-a C-s` | `C-x C-a s` | 单步进入 |
| `C-x C-a C-n` | `C-x C-a n` | 单步跳过 |
| `C-x C-a C-f` | `C-x C-a o` | 跳出（旧的 finish）|
| `C-x C-a C-r` | `C-x C-a c` | 继续 |
| GUD 窗口的 `C-c C-x` | 没有了 | 短键那套是 GUD 专有的，dape 不用 |

新增而以前没有的：条件断点 `e`、日志断点 `l`、命中次数 `h`、REPL `R`、
求值 `x`、监视 `w`、重启 `r`、内存 `m`、反汇编 `M`、鼠标三种断点。

## 十、后备：gdb-mi

gdb-mi 的配置还留着（`gdb-many-windows`、退出恢复布局等），
手动 `M-x gdb` 起 GUD 会话仍然可用，`C-c C-m` 也能把它收掉。
只是 `C-c C-y` / `C-c C-d` 现在走 dape 了。要用老的就在 GUD 窗口里按 `C-c C-x` 那套。

## 十一、Python（pytest）

测试跑的是 **`python-pytest`**（MELPA；Emacs 29 没有内置 pytest 支持，那是 Emacs 30 才有的），
调试是 **dape + debugpy**（debugpy 用 nvim mason 里那份 `debugpy-adapter`，
不用往项目里装）。

| 键 | 命令 | 作用 |
|---|---|---|
| `C-c C-t` | `my-python-test-run` | 跑**光标处**的测试（光标在 src 里时，它会自己找对应的测试文件）|
| `C-u C-c C-t` | 同上 | 弹 **pytest 选项菜单**（transient）：`-k` 过滤、`-x` 首个失败即停、`--pdb` 失败进调试器、`-n` 并行、`--lf` 只跑上次失败的… |
| `C-c C-v` | `python-pytest` | 跑**全部**（`C-u C-c C-v` 可以编辑命令行）|
| `C-c C-r` | `python-pytest-repeat` | 重跑上一条 |
| `C-c C-y` | `my-python-test-debug` | **调试光标处的测试** |
| `C-c C-m` | `my-debug-quit` | 退出调试会话 |

**跑测试的几个细节**：

- 可执行文件按项目自动挑：`.venv/bin/pytest` → 有 `uv.lock` 就用 `uv run pytest` → 否则 PATH 上的 `pytest`。
- 输出进 `*pytest*<项目名>` buffer（不是纯 `*pytest*`），里面有 pytest 输出和 coverage 报告
  （项目 `pyproject.toml` 里配的 `--cov` 会自动带上）。
- 菜单里选 `--pdb` 是 pytest 自带的 pdb（终端交互），要图形化调试用 `C-c C-y`。

**调试的几个细节**：

- 测试 id 由 `python-info-current-defun` 从光标位置算：`tests/test_main.py::test_foo`
  （类里的方法会变成 `...::TestClass::test_method`）。光标不在测试里会明确报错，
  不会瞎猜。
- 会话是 `debugpy` 的 `:module pytest` + 项目 `.venv/bin/python`，
  `justMyCode` 关着（能跟进标准库/第三方）。
- **adapter 只监听 `127.0.0.1`**。dape 内置的 debugpy 配置用的是 `0.0.0.0`，
  那等于把调试器（远程代码执行入口）暴露到整个局域网，所以这里改掉了。
- 断点/单步/面板的键和 C++ 完全一样（都是 dape）：`C-x C-a b` 下断点、`C-x C-a c/s/n/o` 走、
  `C-x C-a i` 看变量。

**实测**：`C-c C-t` → `1 passed`；`C-c C-v` → `6 passed`；
`C-c C-y` 在第 8 行下断点 → 停在 `test_main_prints_greeting of test_main.py:8`，变量窗口有内容，
`C-c C-m` 退出后无残留。

**改配置别踩的两个坑**（都写在 `python.org` 的注释里）：

1. `python-pytest` 本身**不认 venv / uv**（项目管理器只认 projectile），必须自己给它
   `python-pytest-executable`，否则会用 PATH 上的 `pytest` 而你的 pytest 只在 `.venv` 里。
2. projectile 把 Python 项目判成 **generic** 类型（它不认 `pyproject.toml`），
   python-pytest 走 projectile 分支时会报
   `Cannot determine a test file name ... for project type 'generic'`。
   所以配置里把 `python-pytest-preferred-project-manager` 置成 nil，
   让它用自己的 `test_*.py` / `*_test.py` 约定（项目根仍由内置 project.el 从 git 推断）。
3. 另外 `my-find-project-root` 以前只认 C++ 项目的标志物，已补上
   `pyproject.toml` / `setup.py` / `uv.lock` 等 Python 标志，否则 Python buffer 里
   项目根会退化成本文件所在目录，`.venv` 也就找不到了。

## 附一：两个实现上的坑（改配置时别踩）

`my-dape-launch` 里有两条注释记着，这里再抄一遍：

1. **`:type "lldb"` 必须有**。少了它，dape 发出的 `initialize` 里 `adapterID` 是
   `null`，codelldb 会直接回 `Malformed message` 拒绝握手（REPL 里能看到
   `Initialize failed with "Malformed message"`）。
2. **`:args` 必须是向量**（`["--gtest_filter=X"]`）。传列表会被 dape 的
   `dape--config-eval-value` 当成 Lisp 代码求值吃掉，最后发出去的是 `"args":null`
   —— 于是 `--gtest_filter` 丢失，整个测试套件都会跑一遍。
   `my-dape-launch` 内部用 `vconcat` 兜住了这一点，调用方传列表没问题。
3. 附带一条：`command`（adapter 可执行文件）必须是**字符串**。dape 起 adapter 进程时
   是直接 `plist-get` 取 `command`、不会调用函数，给函数符号会报
   `Wrong type argument: stringp`。（`:cwd`、`command-cwd` 那些才走求值路径。）

## 附二：查键的方法

看**实际按下去会执行什么**（而不是配置里写了什么）：

```elisp
M-x eval-expression RET
(key-binding (kbd "C-x C-a b"))
```

在任意 buffer 里按 `C-c` 再按 `C-h`（help-char 机制，等价于 `describe-prefix-bindings`）
可以列出 `C-c` 这一层的全部绑定；想知道 dape 那一层就按 `C-x C-a` 再按 `C-h`。
