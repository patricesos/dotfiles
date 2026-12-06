;;; patsos-quickrun.el --- QuickRun -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package quickrun
  :straight t)

;; Was C-c r r, which `eglot-rename' (C-c r in eglot-mode-map) shadows in every LSP buffer.
(global-set-key (kbd "C-c q") #'quickrun)

(provide 'patsos-quickrun)
;;; patsos-quickrun.el ends here
