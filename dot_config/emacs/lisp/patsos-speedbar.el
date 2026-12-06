;;; patsos-speedbar.el --- Buffer explorer -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package speedbar
  :ensure nil
  :config
  (setq speedbar-use-images nil)
  (setq speedbar-prefer-window t)
  (setq speedbar-window-side 'left))

(global-set-key (kbd "C-c ss") #'speedbar)
(global-set-key (kbd "C-c sf") #'speedbar-get-focus)

(provide 'patsos-speedbar)
;;; patsos-speedbar.el ends here
