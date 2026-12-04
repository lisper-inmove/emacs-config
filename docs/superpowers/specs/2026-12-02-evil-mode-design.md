# 给终端 Emacs 加 evil-mode（normal 态 vim 运动键）— 设计

> ⚠ 已废弃：2026-12-04 移除 evil（收尾按 `2026-12-03-move-mode-design.md` 执行），本文仅作历史记录。
日期：2026-12-02　范围：小改动（1 个新配置文件 + 1 处文档补充）

## 意图与为什么

你要的是**手指能放在 HOME 行**：normal 态用 vim 的运动键（`h j k l`、`w b e`、`0 ^ $`、`f t F T`、`/ ?` 搜索、`C-o`/`C-i` 跳转后退、visual 选择），insert 态回到现在的 Emacs。
现有的 ivy（`C-s` swiper、`C-c a` counsel-ag）、helm（`M-x`、`C-f b/s/a/p`）、projectile（`C-c p`）、corfu 补全、git-gutter（`C-n`/`C-p`）全部保持不变。

## 目标

- `evil-mode` 全局开启，normal/insert/visual 三态可用。
- 运动键、删除/复制（`d y p x`）、visual 选择符合 vim 直觉。
- 现有全局键、前缀键、minibuffer 补全、特殊 buffer 的键表不被破坏。
- 状态可见（modeline 标签 + 光标形状，终端下能降级）。

## 非目标

- 不引入 `evil-collection`（不改 magit/treemacs/dired/ivy 的键表）。
- 不引入 leader 键体系，不照搬 LazyVim 的 `<Space>` 前缀。
- 不动 `preload/basic.org` 里已经腾出来的键。

## 反目标（做不到就算失败）

- normal 态打字打不出字母、或必须手动切态才能输入。
- swiper/counsel/helm 的 minibuffer 导航（`C-n`/`C-p`/`M-x`）失效。
- treemacs / magit / help 这类 buffer 里键表变得不可预期。

## 约束

- Emacs 是自编译的 31.1 纯终端版（`window-system=nil`，无 X/GTK，无 fringe/PNG）。
- 配置是 Org 驱动：`init.el` → `load-org` 把各 `.org` 里的 emacs-lisp 块 tangle 成同名 `.el` 再加载；**改 `.org`，不改 `.el`**。
- 网络只能走 `netproxy`（`url-proxy-services` 已在 `init.el` 自动配好，端口 `NETPROXY_LOCAL_PORT=17892`）。
- 包可用性（MELPA，已在本机索引里确认）：`evil` 版本 `20261116.845`，要求 Emacs ≥ 24.1；`evil-collection` `20261113.1808`（要求 ≥ 29.1）本次不用。

## 方案（三条里选了第 1 条）

1. **裸装 evil**（选定）：只装 `evil`，靠 evil 自带的状态键表提供 vim 运动；特殊 buffer 用 `evil-emacs-state-modes` 保持在 Emacs 态。改动最小，风险面只集中在 evil 的 state map。
2. **evil + evil-collection 精选模块**：特殊 buffer 也 vim 化，但键表改动大、`shortcut.md` 要大改，且和 helm+ivy 并存有重叠。你只要能运动 → 不值。
3. **evil 全局开、逐 buffer 关**：用 `evil-local-mode` 手动开关。零风险但每次开 buffer 都要手动，日常难受。

## 实现要点（我替你做的决定，附理由）

- 新建 `plugins/evil.org`，一个 `use-package evil`，`:ensure t`、`:init (evil-mode 1)`。放在 `plugins/` 里符合现有目录约定，`load-org` 会自动 tangle。
- **让开你的前缀键**：在 `evil-normal-state-map` 与 `evil-motion-state-map` 里把 `C-f`、`C-b` 置 nil（翻页改用 evil 已有的 `C-u`/`C-d`），否则你的 `C-f b/s/a/p` 前缀在 normal 态会被 evil 的翻页抢走。
- **`C-w` 也置 nil**：evil normal 态默认把 `C-w` 当窗口前缀，你会以为它还是 `kill-region`。vim 侧你用 `y`/`d` 就够。
- `C-o` 你本来就解绑了 → 白捡 evil 的 jumplist 后退（`C-o`/`C-i`）。
- **minibuffer 保持 insert 态**：`(evil-set-initial-state 'minibuffer-mode 'insert)`，这样 ivy/helm 的导航与读取不受 modal 影响。
- **特殊 buffer 保持 emacs 态**：`treemacs-mode`、`helm-major-mode`、`magit-mode`、`dired-mode`、`ibuffer-mode`、`special-mode`、`help-mode` 加进 `evil-emacs-state-modes`——它们各自的键表（treemacs 的 `n`/`E`/`R`、magit 的 `s`/`u`/`c`、dired 的 `d`/`h`）在 normal 态会和 evil 的运动/操作键撞车。文本与编程 buffer 默认进 normal 态。
- undo 用 Emacs 原生（`undo-tree` 在你的配置里是注释掉的）→ evil 默认 `undo-history`，`u`/`U`/`C-r` 按原生 undo 语义走，不假装是 vim 的 u。文档里写清楚这点。
- 状态显示：modeline 标签设成 `<N>`/`<I>`/`<V>`/`<E>`（`evil-normal-state-tag` 等）；光标形状 normal=box、insert=bar，终端下若 DECSCUSR 不支持就只保留 modeline 标签——实测决定。
- `shortcut.md` 增加一节「evil 模式按键」，并在第 1 节注明 `C-f`/`C-b`/`C-w` 在 normal 态的取舍。

## 实现时要现场验证的点（不预先假设）

- `C-n`/`C-p`（git-gutter 上下处修改）在 normal 态是否被 evil 抢走 → 若抢走就在 state map 里置 nil。
- corfu 补全在 insert 态是否照旧（`completion-in-region-function` 已是 `corfu-completion-in-region`）。
- buffer-local 的 `C-c C-c`/`C-c C-b`（cpp.org 那套）在 normal 态仍可用。
- which-key 对 `C-c p` 前缀菜单的显示不受影响。
- 批处理启动与真实 tty 会话都 0 错误、0 新警告（延续之前的 `*Warnings*` = 0 基线）。

## 回滚

删掉 `plugins/evil.org` 并重新 `load-org`（或临时 `(evil-mode -1)`）。改动不碰其它配置。
