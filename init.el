;;; -*- lexical-binding: t; -*-
;;; 网络出口：本机（B）不能直接出网，靠 netproxy 的反向隧道借用 A 的出口。
;; 实测（netproxy test，127.0.0.1:17892，forward 模式）：
;;   SOCKS5 可用 / HTTP 也可用（上游 7897 是 mixed 端口），
;;   https://www.google.com.hk 200、https://www.baidu.com 200。
;;
;; 为什么这里喂给 Emacs 的是 HTTP 代理而不是 socks5h：
;;   lisp/url/url-proxy.el 的 url-default-find-proxy-for-url 只会产出
;;   "PROXY host:port"（里面还留着 ";; Should check for socks" 的注释），
;;   即 url-lib 只实现 HTTP 代理语义；lisp/url/url-http.el 的
;;   url-https-proxy-connect 先 CONNECT 再 gnutls-negotiate，所以 https
;;   走 HTTP 代理是通的（本次构建带 GnuTLS，gnutls-available-p 为 t）。
;;   另外 lisp/url/url-methods.el 的 url-scheme-register-proxy 读 *_proxy
;;   环境变量时会把 socks5h://host:port 改写成 host:port 当 HTTP 代理用，
;;   所以 shell 里 eval "$(netproxy env)" 与这里的设置效果一致。

(defvar url-proxy-services)          ; url-vars.el 里的 defcustom，先声明以免赋值时报警告

(defvar my-netproxy-config-file
  (or (getenv "NETPROXY_CONFIG") "~/.config/netproxy/config")
  "netproxy 的配置文件；端口以它为准，避免写死在 init.el 里。")

(defun my-netproxy-local-port ()
  "netproxy 在本机的监听端口：环境变量优先，其次配置文件，都没有就 nil。"
  (let ((from-env (getenv "NETPROXY_LOCAL_PORT")))
    (if (and from-env (string-match "\\`[0-9]+\\'" from-env))
        (string-to-number from-env)
      (with-temp-buffer
        (ignore-errors (insert-file-contents (expand-file-name my-netproxy-config-file)))
        (and (re-search-forward "^NETPROXY_LOCAL_PORT=\\([0-9]+\\)" nil t)
             (string-to-number (match-string 1)))))))

(defun my-tcp-port-open-p (host port)
  "PORT 能连上吗？代理没开时不让 Emacs 白等（make-network-process 同步连接）。"
  (condition-case nil
      (let ((proc (make-network-process :name "netproxy-probe" :host host
                                        :service port)))
        (delete-process proc)
        t)
    (error nil)))

(defun my-enable-netproxy (host port)
  "把 HOST:PORT 设为 url-lib 的 http/https 代理，内网地址直连。"
  (let ((proxy (format "%s:%d" host port)))
    (setq url-proxy-services
          (list (cons "http" proxy)
                (cons "https" proxy)
                ;; url.el 会把 no_proxy 环境变量转成正则；这里直接给正则，
                ;; 匹配对象是主机名（见 url-default-find-proxy-for-url）。
                (cons "no_proxy"
                      "\\(127\\.0\\.0\\.1\\|localhost\\|\\.local\\|10\\.100\\.[0-9]+\\.[0-9]+\\)")))))

(when-let* ((port (my-netproxy-local-port))
            ((my-tcp-port-open-p "127.0.0.1" port)))
  (my-enable-netproxy "127.0.0.1" port))

(setq inhibit-startup-message t)
(require 'package)
(setq package-enable-at-startup nil)
; 使用清华源源: https://mirrors.tuna.tsinghua.edu.cn/help/elpa/
;; (setq package-archives '(("gnu" . "http://mirrors.tuna.tsinghua.edu.cn/elpa/gnu/")
;;                          ("org" . "http://mirrors.tuna.tsinghua.edu.cn/elpa/org/")
;;                          ("melpa" . "http://mirrors.tuna.tsinghua.edu.cn/elpa/stable-melpa/")
;;                          ))
;; (setq package-archives '(("gnu"   . "http://1.15.88.122/gnu/")
;;                          ("melpa" . "http://1.15.88.122/melpa/")))

;; 经 netproxy 实测（2026-12-01）：
;;   elpa.gnu.org      200   archive-contents 191 KB / 1.7 s
;;   elpa.nongnu.org   200   archive-contents 109 KB / 1.2 s
;;   melpa.org         200   archive-contents 2.6 MB / 6.2 s
;;   orgmode.org/elpa  403   （被上游拒绝，留着只会让 package-refresh-contents 报错）
;;   mirrors.tuna.tsinghua.edu.cn  连不上（http/https 都 000），清华源在这台机器上不可用
;; Emacs 31 自带 Org，MELPA 也有 org，所以先不挂 org 归档。
(setq package-archives
      '(("gnu" . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa" . "https://melpa.org/packages/")))

(setq package-archives
      '(("gnu" . "https://elpa.gnu.org/packages/")
        ("nongnu" . "https://elpa.nongnu.org/nongnu/")
        ("melpa" . "https://melpa.org/packages/")))

;; 签名：默认 'allow-unsigned 已够用——实测 gnu / nongnu 的 archive-contents
;; 经 gpg 验签通过（见 ~/.emacs.d/elpa/archives/gnu/archive-contents.signed：
;; “Good signature from 645357D2883A0966 GNU ELPA Signing Agent (2023)”），
;; melpa 无签名则自动放行。以前用 http 镜像才需要关掉，现在交给默认值。
;; (setq package-check-signature nil)
(package-initialize)
(unless (package-installed-p 'use-package)
  (package-refresh-contents)
  (package-install 'use-package))
(require 'use-package-ensure)
(setq use-package-always-ensure t)

(setq org-babel-default-header-args:org '((:result . "silent")))

(defun load-org (directory)
  (setq dirname (expand-file-name directory))
  (setq config-files (mapc (lambda (x)) (directory-files-recursively dirname "\.org$")))
  (dolist (file config-files) (org-babel-load-file file))
  )

(load-org "~/.emacs.d/themes")

(load-org "~/.emacs.d/preload")
(load-org "~/.emacs.d/plugins")
(load-org "~/.emacs.d/program-language")
(load-org "~/.emacs.d/postload")


(custom-set-variables
 ;; custom-set-variables was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 '(custom-safe-themes
   '("d97ac0baa0b67be4f7523795621ea5096939a47e8b46378f79e78846e0e4ad3d"
     "c9d837f562685309358d8dc7fccb371ed507c0ae19cf3c9ae67875db0c038632"
     default))
 '(git-gutter:added-sign "☀")
 '(git-gutter:ask-p nil)
 '(git-gutter:deleted-sign "☂")
 '(git-gutter:disabled-modes '(asm-mode image-mode))
 '(git-gutter:lighter " GG")
 '(git-gutter:modified-sign "☁")
 '(git-gutter:separator-sign "|")
 '(git-gutter:update-interval 1)
 '(git-gutter:window-width 2)
 '(package-selected-packages nil)
 '(safe-local-variable-values
   '((eval setq flycheck-gcc-include-path
           (list "/home/inmove/.opt/opencv_cuda/include/opencv4"
                 "/usr/local/include"))
     (eval setq flycheck-clang-include-path
           (list "/home/inmove/.opt/opencv_cuda/include/opencv4"
                 "/usr/local/include"))
     (eval setq flycheck-gcc-include-path
           (list "/home/inmove/.opt/opencv-qt/include/opencv4"
                 "/usr/local/include"))
     (eval setq flycheck-clang-include-path
           (list "/home/inmove/.opt/opencv-qt/include/opencv4"
                 "/usr/local/include"))
     (eval setq flycheck-gcc-include-path
           (list "/home/inmove/.opt/opencv/include/opencv4"
                 "/usr/local/include"))
     (eval setq flycheck-clang-include-path
           (list "/home/inmove/.opt/opencv/include/opencv4"
                 "/usr/local/include")))))
(custom-set-faces
 ;; custom-set-faces was added by Custom.
 ;; If you edit it by hand, you could mess it up, so be careful.
 ;; Your init file should contain only one such instance.
 ;; If there is more than one, they won't work right.
 )

(setq warning-suppress-log-types '((mule)))
(setq confirm-nonexistent-file-or-buffer nil)
