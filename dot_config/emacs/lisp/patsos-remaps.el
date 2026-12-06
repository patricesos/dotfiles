;;; patsos-remaps.el --- Keymaps file -*- lexical-binding: t; -*-
;;; Commentary:

;;; Code:

(defun patsos/reset-text-scale ()
  "."
  (interactive)
  (text-scale-set 0))

;;(global-set-key (kbd "<escape>") 'keyboard-escape-quit)
(global-set-key (kbd "C-c w") #'whitespace-mode)

;; Add Meta-o as C-x-o two switch between windows.
(global-set-key (kbd "M-o") 'other-window)
;; M-_ / M-+ zoom out / in.  `M--' (negative-argument) and `M-='
;; (count-words-region) are deliberately NOT rebound: they shadow useful defaults.
(global-set-key (kbd "M-_") 'text-scale-decrease)
(global-set-key (kbd "M-+") 'text-scale-increase)

;; NB: C-<tab> is `tab-next' by default (tab-bar); this replaces it.
(global-set-key (kbd "C-<tab>") 'indent-relative)
(global-set-key [remap list-buffers] 'ibuffer)

(provide 'patsos-remaps)
;;; patsos-remaps.el ends here
