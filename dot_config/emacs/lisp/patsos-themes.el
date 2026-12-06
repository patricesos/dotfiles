;;; patsos-themes.el --- Themes -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(setq custom-safe-themes t)
;; (load-theme 'newcomers-presets);;
;; (load-theme 'leuven)
;; (load-theme 'modus-operandi)
;; Fallback only: replaced below as soon as doom-themes is available.
(load-theme 'tsdh-light t)

;; (use-package doom-themes
;;   :straight t
;;   :custom
;;   (doom-themes-enable-bold t)
;;   (doom-themes-enable-italic t)
;;   :config
;;   ;; load-theme stacks themes; drop the fallback so its faces don't bleed through.
;;   (mapc #'disable-theme custom-enabled-themes)
;;   (load-theme 'doom-molokai t)
;;   (doom-themes-visual-bell-config)
;;   (doom-themes-org-config))

(use-package ultra-scroll
  :straight t
  :init
  (setq scroll-conservatively 3)
  :config
  (ultra-scroll-mode 1))


;; (use-package indent-bars
;;   :straight t
;;   :custom
;;   (indent-bars-treesit-support t)
;;   (indent-bars-treesit-ignore-blank-lines-types '("module"))
;;   (indent-bars-treesit-wrap '((c
;;							   argument_list
;;							   parameter_list
;;							   init_declarator
;;							   parenthesized_expression)))
;;   :hook
;;   ((python-base-mode yaml-mode c-mode c-ts-mode) . indent-bars-mode))


;; (use-package batppuccin
;;   :straight t
;;   :config
;;   (load-theme 'batppuccin-latte t))

;; (use-package tokyo-night
;;   :straight t
;;   :config
;;   (load-theme 'tokyo-night-day t))

(provide 'patsos-themes)
;;; patsos-themes.el ends here
