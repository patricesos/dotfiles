;;; patsos-perpective.el --- Perpective -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package perspective
  :straight t
  ;; :bind
  ;; ("C-x C-b" . persp-list-buffers)
  :custom
  (persp-mode-prefix-key (kbd "C-c M-p"))
  :init
  (persp-mode))

(provide 'patsos-perpective)
;;; patsos-perpective.el ends here
