;;; patsos-evil.el --- Evil -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package evil
  :straight t
  :defer t
  :init
  (evil-mode 1)
  :custom
  (evil-default-state 'normal))

(provide 'patsos-evil)
;;; patsos-evil.el ends here
