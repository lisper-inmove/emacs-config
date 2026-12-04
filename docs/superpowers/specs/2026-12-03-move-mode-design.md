# move mode（自制移动模式）设计

日期：2026-12-03
状态：已与用户逐段确认
取代：`docs/superpowers/specs/2026-12-02-evil-mode-design.md`（evil-mode 方案作废）

## 目标

卸掉 evil，用自建的一个极小 modal 层提供 vim 风格的**纯移动**按键：

1. `ESC` 启用 move mode
2. move mode 下 26 个字母不可写入
3. `h j k l w e $ %` 按 vim 语义映射

不提供 operator（`d`/`y`/`c`）、不提供 visual state、不提供 search、不提供新 leader 键。现有 ivy / helm / projectile / corfu / git-gutter / treemacs / magit 工作流一律不动。

## 实测依据（不是推测）

1. **终端里 `ESC h` 与 `M-h` 是同一个 keymap 槽位。**
   真实 pty 输入实验（`/tmp/ptydrive.py` + `emacs -nw`）：
   - 绑 `[27 104]`（ESC h）后，`ESC h` 与 `M-h` 都命中同一个函数；`lookup-key` 查 `(kbd "M-h")` 返回的也是它。
   - 先绑 `[27 110]`（ESC n）再 `(global-set-key (kbd "M-n") nil)`，`ESC n` 一并失效 —— 同一格被清掉。
   结论：「ESC+字母」和「Meta+字母」不可能各走各的路。任何以 ESC 为入口的方案，都必须让入口用到的那几个字母的 Meta 组合永久让位。

2. **终端事件不融合**：`read-event` 读到的原始事件是 `(27 104 27 …)`，即 ESC 与字母分开送达；meta 语义是 key lookup 阶段合成的，所以 C 层不是问题，keymap 才是。

3. **目标 8 键无局部冲突**：在 `c-mode` 缓冲里 `h j k l w e $ %` 的 local 与 global 绑定都是 `self-insert-command`，没有任何 mode 命令占用。

4. **Meta 组合的实际占用**：该配置下 26 个字母里 23 个有真实 Meta 命令（`M-b` backward-word、`M-f`、`M-d`、`M-h`、`M-j`、`M-k`、`M-l`、`M-q`、`M-v`、`M-w`、`M-x`、`M-y`、`M-z`、`M-g`/`M-s` 是前缀 keymap、`M-$`、`M-%`…），只有 `M-n`/`M-o`/`M-p` 空。

5. **`load-org` 递归扫描 `plugins/*.org`**（init.el:99-110），新增 `plugins/move.org`、删除 `plugins/evil.org` 都不需要改 `init.el`。

6. **keymap 优先级**（Elisp 手册 19.7.2）：`emulation-mode-map-alists` 高于 `minor-mode-map-alist`、buffer-local、global。isearch 用的是 `minor-mode-map-alist`（isearch.el:995），所以自建 mode 的 map 会盖住它 —— 必须用「minibuffer 豁免」兜住（见下）。viper / cua 同样使用 `emulation-mode-map-alists`，是有先例的做法。

7. **终端无 DECSCUSR**：`infocmp xterm-256color` 有 `civis/cnorm` 但没有改变光标形状的 cap，所以状态可见性只能靠 modeline 标签。

## 用户已确认的取舍

- **要 ESC 作开关入口**，接受「mode 外也必须让位」的键尽量少的方案；不打算给 Meta 命令另找新家 —— 除被入口占用的那 8 格之外，其它按键在退出 move mode 时自动恢复（它们本来就没被搬走）。
- **永久让位的 8 格**（硬约束，不是选择）：
  `M-h` mark-paragraph、`M-j` default-indent-new-line、`M-k` kill-sentence、`M-l` downcase-word、`M-w` kill-ring-save、`M-e` forward-sentence、`M-$` ispell-word、`M-%` query-replace。
  保留可用：`M-x`（helm-M-x）、`M-b`/`M-f`（词）、`M-d`、`M-q`、`M-v`、`M-y`、`M-z`、`M-g` 前缀（goto-line/next-error）、`M-s` 前缀（occur/isearch-symbol/hi-lock）。
- **退出键是 `i`**（不插入 `i` 自身）。不接受「ESC 再按一次关闭」，也不接受「任意非绑定键自动关闭」。

## 方案

### 结构

新建 `plugins/move.org`，tangle 成 `plugins/move.el`：

- `my-move-mode`：`define-minor-mode`，`:global t`（一个全局开关，不是每 buffer 一份）。
- keymap 挂 `emulation-mode-map-alists`，**用 `add-to-list ... append` 放在末尾**，让 viper/cua/bind-key 等已有条目优先级更高。
- mode OFF 时：`global-map` 里只增加 8 条 `ESC <motion>` 绑定（即那 8 个 Meta 格），语义为「锁存 move mode 并立刻执行该 motion」。
- mode ON 时：mode 的 keymap 接管 `a–z A–Z $ % i`。

### 统一派发规则（一个函数解决「封锁」与「不砸别人」）

mode keymap 里每个字母都绑到派发器，派发器按「这个键原本是不是写入」决定：

```
若 (minibufferp) 或 major-mode ∈ 豁免表        → 交回原绑定（字母继续能打字/能当命令）
否则 原绑定是 self-insert-command 或 nil：
     键 ∈ {h j k l w e $ %}                    → 执行我们的 motion
     否则                                        → 封锁（不可写入），echo 提示一次「move mode：按 i 打字」
否则（原绑定是真实命令，如 magit/treemacs/dired 的字母命令） → 执行原绑定
```

这样 requirement 2 的字面含义（字母无法**写入**）成立，而 treemacs / magit / dired 这类「字母即命令」的 buffer 不会被砸坏。

豁免表：`minibufferp` + `isearch-mode` + `treemacs-mode magit-mode dired-mode helm-major-mode ibuffer-mode special-mode help-mode completion-in-region-mode`。

### motion 语义

| 键 | 行为 | 实现方向 |
|----|------|----------|
| `h` `l` | 左/右一个字符，停在行边界不跨行 | `backward-char` / `forward-char`（用 `bolp`/`eolp` 夹住） |
| `j` `k` | 上/下一个**显示行**（折行时逐行走，与 vim 一致），保留列 | `line-move ±N`（原计划写 `vertical-motion`，实测它不带 CUR-COL 时不保留列） |
| `w` | 下一个词的起点 | `right-word` 派生；若标点样本与 vim 不符则自建扫描 |
| `e` | 当前词的结尾；已在词尾则下一个词的结尾 | 自建（`skip-chars-forward` + `skip-chars-backward` 组合） |
| `$` | 当前**文本行**最后一个字符（不含换行）—— vim 的 `$` 就是文本行尾，屏幕行尾是 `g$`（不在本模式范围） | `move-end-of-line`（实测它走逻辑行尾，与 vim 的 `$` 一致；原注「visual-line-mode 开着时即视觉行尾」错） |
| `%` | 跳到匹配的 `( ) { } [ ]`；光标不在括号上时先向前找最近的括号 | `scan-lists` / `forward-sexp`；v1 不做 `#if/#else/#endif` |
| `i` | 关闭 move mode，不插入 | `my-move-mode 0` |

数字仍是 Emacs 的 prefix argument（`5j` = 下移 5 行），因为 motion 命令都是 `interactive` 且读 `current-prefix-arg`。

### 状态可见性

- modeline lighter：mode ON 时显示 `<M>`（`my-move-mode` 的 `:lighter`），OFF 时无。
- 终端不改光标形状（无 DECSCUSR）；若将来用图形帧，再单独考虑。
- 首次封锁某个字母时在 echo 区提示一次，之后静默，避免刷屏。
- 逃生口：mode ON 时 `C-q` 插入一个字面字符（`C-q` 在 `preload/basic.org` 里是故意空出来的），不必退出 mode 也能写出字母。

### evil 收尾

- 删除 `plugins/evil.org` 与其 tangle 产物 `plugins/evil.el`
- `package-delete` 卸载 `evil`（`~/.emacs.d/elpa/evil-20261116.845`）
- `shortcut.md`：evil 段落整段替换为 move mode 段落，并明确列出永久让位的 8 个 Meta 组合
- `docs/superpowers/specs/2026-12-02-evil-mode-design.md`、`docs/superpowers/plans/2026-12-02-evil-mode.md` 顶部标注「已废弃：2026-12-03 起被 my-move-mode 取代」，保留历史
- 历史 6 个 evil 提交不动

## 验证策略

Batch 层（`emacs -Q --batch --load init.el --load 测试.el`）：

- 启动 0 error、0 warning、0 missing-lexical-cookie
- `emulation-mode-map-alists` 含 `my-move-mode` 且在末尾
- 那 8 个 Meta 格已指向 my-move 命令；`M-x`/`M-b`/`M-f`/`M-d`/`M-q`/`M-v`/`M-y`/`M-z`/`M-g`/`M-s` 绑定未被改动
- treemacs 主题仍是 `("Default" "nvim-mini")`、`.c` 图标仍 `U+F0671`、`Dockerfile` 仍 `U+F0868`
- 既有键回归：`C-s` swiper、`C-f b` helm-buffers、`<f8>` treemacs、`C-c p` projectile、`C-n`/`C-p` git-gutter、`C-w` kill-region、cpp `C-c C-c`
- 豁免表生效：minibuffer / treemacs / magit / dired 里字母派发不封锁

真实 pty 层（`/tmp/ptydrive.py`，喂真实字节序列）：

- `ESC h` → mode ON，point 左移
- mode ON 后裸按 `j k l w e $ %` 生效（不需要再按 ESC）
- mode ON 按 `q`/`u`/`z` → 缓冲区内容不变（证明字母写不进去）+ echo 提示
- mode ON 按 `i` → mode OFF，再按 `x` → 缓冲区出现 `x`（证明能正常打字）
- mode OFF 按 `ESC x` → helm-M-x 仍打开（证明 Meta 没被搬走）
- mode OFF 按 `ESC b` → backward-word 仍生效
- `5j` → 下移 5 行
- 长行折行处 `$` 与 `j` 的行为与 vim 一致（用固定样本文件逐格核对）
- `%` 在 `foo(bar)[baz]{qux}` 样本上跳转正确
- isearch（`C-s`）期间字母仍能输入搜索串

## 风险

| 风险 | 缓解 |
|------|------|
| `emulation-mode-map-alists` 优先级盖过 isearch/其它 mode | 条目 append 到末尾 + `minibufferp`/`isearch-mode` 豁免 + pty 实测 isearch 输入 |
| 某些 buffer 里字母命令与 motion 撞车（magit `h`、treemacs `j`） | 派发器「原绑定是真实命令就让路」；实测 magit / treemacs |
| 词边界与 vim 不完全一致（标点密集处） | 样本逐格比对，必要时自建扫描函数 |
| `ESC` 入口让 8 个 Meta 组合永久消失 | 已在 spec 明示并被用户接受；文档写明 |
| 全局 minor mode 意外影响特殊 buffer（help/ibuffer） | 豁免表 + 实测 |
| 卸载 evil 后残留（`evil.el` 产物、`shortcut.md` 旧段落） | 收尾清单逐项核对 |

## 明确不做

- operator / text object / visual state / 寄存器 / macro
- search（`/` `?`）、`f`/`t`、`0`/`^`/`g^`/`g$`（将来可加，不在本次）
- `evil-collection` 或任何第三方 modal 包
- 新的 leader 键体系、光标形状、GUI 专属装饰
