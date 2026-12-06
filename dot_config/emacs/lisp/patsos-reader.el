;;; patsos-reader.el --- Reader -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package olivetti
  :straight t)

(global-set-key (kbd "C-c so") #'olivetti-mode)

(use-package doc-view
  :ensure nil
  :custom
  (doc-view-resolution 200))


(provide 'patsos-reader)
;;; patsos-reader.el ends here
