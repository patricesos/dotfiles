;;; patsos-crux.el --- CRUX  -*- lexical-binding: t; -*-
;;; Commentary:
;;; Code:

(use-package crux
  :straight t)

(global-set-key [remap move-beginning-of-line] #'crux-move-beginning-of-line)
(global-set-key (kbd "C-c o") #'crux-open-with)

(global-set-key (kbd "C-c d") #'crux-duplicate-current-line-or-region)
(global-set-key (kbd "C-c M-d") #'crux-duplicate-and-comment-current-line-or-region)

(global-set-key (kbd "C-c b") #'crux-switch-to-previous-buffer)
(global-set-key (kbd "M-o") #'crux-other-window-or-switch-buffer)

(global-set-key [(shift return)] #'crux-smart-open-line)
(global-set-key (kbd "<C-S-return>") #'crux-smart-open-line-above)
(global-set-key (kbd "s-r") #'crux-recentf-find-file)

(global-set-key [remap kill-whole-line] #'crux-kill-whole-line)
(global-set-key (kbd "C-<backspace>") #'crux-kill-line-backwards)
;;(global-set-key (kbd "C-k") #'crux-smart-kill-line)

(global-set-key [remap keyboard-quit] #'crux-keyboard-quit-dwim)


(provide 'patsos-crux)
;;; patsos-crux.el ends here
