;;; patsos-completion.el --- Code Completion -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package orderless
  :straight t
  :config
  (setq completion-styles '(orderless basic)
		;; keep ~/s/l/f and TRAMP host completion working for file names
		completion-category-overrides '((file (styles basic partial-completion)))))

(use-package company
  :straight t
  :config
  (add-hook 'after-init-hook 'global-company-mode))

;; (use-package corfu
;;   :straight t
;;   :custom
;;   (corfu-count 8)
;;   (corfu-max-width 40)
;;   (corfu-separator ?\s)
;;   ;; (corfu-mouse-mode t)
;;   (corfu-auto t)
;;   (corfu-auto-prefix 2)
;;   (corfu-auto-delay 0.15)
;;   (corfu-cycle t)
;;   (corfu-preselect 'prompt)
;;   (corfu-quit-no-match 'separator)
;;   (tab-always-indent 'complete)

;;   (corfu-popupinfo-hide nil)
;;   ;; (corfu-popupinfo-max-width 40)
;;   :init
;;   (global-corfu-mode 1)
;;   (corfu-history-mode 1)
;;   (corfu-popupinfo-mode 1)
;;   :bind
;;   (:map corfu-map
;;		("TAB" . corfu-next)
;;		("S-TAB" . corfu-previous)))

;; (use-package kind-icon
;;   :straight t
;;   :after corfu
;;   :custom
;;   (kind-icon-default-face 'corfu-bar)
;;   (kind-icon-blend-background nil)
;;   :config
;;   (add-to-list 'corfu-margin-formatters #'kind-icon-margin-formatter))

(use-package helm
  :straight t)

;; (global-set-key (kbd "C-x r b") #'helm-filtered-bookmarks)
;; (global-set-key (kbd "C-x C-f") #'helm-find-files)

(use-package marginalia
  :straight t
  :config
  (marginalia-mode))

(use-package vertico
  :straight t
  :init
  (vertico-mode)
  :custom
  (vertico-count 8))

(use-package electric
  :ensure nil
  :config
  (electric-pair-mode 1))

(use-package consult
  :straight t )

(define-key global-map (kbd "M-s r") 'consult-recent-file)
(define-key global-map (kbd "M-s g") 'consult-ripgrep)

(use-package abbrev
  :ensure nil
  :config
  (add-hook 'text-mode-hook 'abbrev-mode))

(use-package breadcrumb
  :straight t
  :hook (eglot-managed-mode . breadcrumb-local-mode))

(use-package cape
  :straight t
  :init
  (add-hook 'completion-at-point-functions #'cape-dabbrev)
  (add-hook 'completion-at-point-functions #'cape-file)
  (add-hook 'completion-at-point-functions #'cape-keyword))


(provide 'patsos-completion)
;;; patsos-completion.el ends here
